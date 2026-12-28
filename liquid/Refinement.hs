{-# LANGUAGE GHC2024 #-}
-- | The types and predicates of Liquid Haskell, as they occur in its
-- annotations: a parser, substitution, and the printing of a predicate as a
-- Haskell expression.
module Refinement where

import Data.Char
import Data.List
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Maybe (fromMaybe)

-- ---- words

data Tok = Id String | Op String | Num String | Str String | Sym Char deriving (Eq, Show)

lexer :: String -> [Tok]
lexer s = case s of
  [] -> []
  '0' : x : r | x `elem` "xX", (a@(_ : _), b) <- span isHexDigit r -> Num ('0' : x : a) : lexer b
  c : r | Just o <- lookup c [('\x2192', "->"), ('\x21d2', "=>"), ('\x2237', "::")] -> Op o : lexer r
  c : r
    | isSpace c -> lexer r
    | c `elem` "()[]{},`;" || c == '\\' && not (slashed s) -> Sym c : lexer r
    | c == '"' -> let (a, b) = text r in Str ('"' : a) : lexer b
    | c == '\'', '\\' : x : '\'' : b <- r -> Str ['\'', '\\', x, '\''] : lexer b
    | c == '\'', x : '\'' : b <- r -> Str ['\'', x, '\''] : lexer b
    | isDigit c -> let (a, b) = span isDigit s in case b of { '.' : d : _ | isDigit d -> let (e, f) = span isDigit (drop 1 b) in Num (a ++ "." ++ e) : lexer f; _ -> Num a : lexer b }
    | isAlpha c || c == '_' -> let (a, b) = name s in Id a : lexer b
    | otherwise -> let (a, b) = operators_ s in if null a then Op [c] : lexer r else Op a : lexer b
 where
  -- a backslash belongs to an operator if another operator character follows
  -- it: as in `>\=`, but not in `<\x -> ..>`
  slashed t = case dropWhile (== '\\') t of { d : _ -> symbol d; _ -> False }
  operators_ t = case span symbol t of { (a, b@('\\' : _)) | slashed b -> let { (x, y) = span (== '\\') b; (d, e) = operators_ y } in (a ++ x ++ d, e); r -> r }
  text t = case t of { '\\' : x : r -> let (a, b) = text r in ('\\' : x : a, b); '"' : r -> ("\"", r); x : r -> let (a, b) = text r in (x : a, b); [] -> ("\"", []) }
  part = span (\x -> isAlphaNum x || x `elem` "_'#$")
  name t = let (a, b) = part t in case b of { '.' : r@(x : _) | isUpper (firstOf a), isAlpha x || x == '_' -> let (d, e) = name r in (a ++ "." ++ d, e); _ -> (a, b) }

symbol :: Char -> Bool
symbol c = c `elem` "!#$%&*+./<=>?@^|~:-" || isSymbol c && not (isAscii c)

-- ---- types and predicates

-- | A variable, a constructor, a list and a tuple with abstract refinements;
-- a function; `{v:t | e}`; `exists[x:t].t`; an applied variable of a higher
-- kind.
data T = TV String [P] | TC String [T] [P] | List T [P] | Tup [(String, T)] [P] | Fun String T T | Ref String T E | Exists [(String, T)] T | TA T [T] deriving (Eq, Show)
-- | An abstract refinement: a predicate with these names as parameters, or a
-- variable applied to some arguments; or a type for the value, again with
-- parameters, whose parts have conditions.
data P = PL [String] E | PE E | PT [String] T deriving (Eq, Show)
-- | A mark says which condition of the signature an expression comes from, so
-- that none can be lost unnoticed.
data E = V String | L String | A E [E] | O String E E | N E | If E E E | Lam [String] E | TupE [E] | ListE [E] | Sec String | Mark Int E deriving (Eq, Show)

-- | What the name of a type or of a predicate refers to. Either an alias, with
-- the scope in which its text is read, its parameters (a capital letter for
-- one that stands for an expression) and its text; or a declaration, by a
-- name that no other declaration has.
data Thing = Alias String Scope [String] [Tok] | Named String

key :: Thing -> String
key = \case { Alias k _ _ _ -> k; Named k -> k }

-- | What names mean in one module: each of these maps a name, qualified or not,
-- to everything that it can mean. A name that is missing is one of a library.
data Scope = Scope { typeNames, termNames :: String -> [Thing], valueNames :: String -> [String], operators :: Map String (Int, Char) }

nowhere :: Scope
nowhere = Scope (const []) (const []) (const []) Map.empty

-- | The scope of the text, the scope of the module whose properties are made,
-- and how deep aliases are nested.
data Context = Context { here, main_ :: Scope, depth :: Int }

within :: Scope -> Context
within s = Context s s 0

newtype Parser a = Parser { run :: Context -> [Tok] -> Either String (a, [Tok]) }
instance Functor Parser where fmap f (Parser p) = Parser (\e ts -> fmap (\(a, r) -> (f a, r)) (p e ts))
instance Applicative Parser where { pure a = Parser (\_ ts -> Right (a, ts)); Parser f <*> Parser p = Parser (\e ts -> f e ts >>= \(g, r) -> fmap (\(a, s) -> (g a, s)) (p e r)) }
instance Monad Parser where Parser p >>= f = Parser (\e ts -> p e ts >>= \(a, r) -> run (f a) e r)

no :: String -> Parser a
no m = Parser (\_ ts -> Left (m ++ at ts))

at :: [Tok] -> String
at ts = ", at `" ++ take 60 (unwords (map word (take 8 ts))) ++ "`"

context :: Parser Context
context = Parser (\e ts -> Right (e, ts))

-- | Parses all of the text: it is an error if the parser leaves something.
whole :: Parser a -> Context -> [Tok] -> Either String a
whole p e ts = run p e ts >>= \(a, r) -> if null r then Right a else Left ("no end" ++ at r)

-- | The text of an alias, parsed in its scope. Its parameters get names that
-- nothing else has, so that a name that comes from another alias is not
-- confused with them. A name that is not a parameter gets a prefix, which
-- shows that it is not a variable of the signature, and it has to mean the
-- same in the module of the properties.
expanded :: Parser a -> (a -> [String]) -> (Sub -> a -> a) -> Scope -> [String] -> [Tok] -> Parser (a, [String])
expanded p free put s ps body = context >>= \e -> either fail_ pure $ do
  let own = [q ++ "\5" ++ show (depth e) | q <- ps]; swap = Map.fromList (zip ps own)
  x <- whole p e { here = s, depth = depth e + 1 } (map (\case { Id n -> Id (Map.findWithDefault n n swap); t -> t }) body)
  let names_ = nub [n | n <- free x, n `notElem` own ++ ["true", "false", "True", "False"], take 1 n /= "\6"]
  case [n | n <- names_, nub (valueNames s n) /= nub (valueNames (main_ e) n)] of
    n : _ -> Left ("in an alias of another module `" ++ n ++ "` is something else")
    [] -> Right (put (Map.fromList [(n, V ('\6' : n)) | n <- names_]) x, own)
 where fail_ m = Parser (\_ _ -> Left m)

find_ :: String -> [Thing] -> Parser (Maybe Thing)
find_ n ts = case nubBy (\a b -> key a == key b) ts of { [] -> pure Nothing; [t] -> pure (Just t); _ -> no ("`" ++ n ++ "` has several meanings") }

word :: Tok -> String
word = \case { Id s -> s; Op s -> s; Num s -> s; Str s -> s; Sym c -> [c] }

toks :: Parser [Tok]
toks = Parser (\_ ts -> Right (ts, ts))

leave :: [Tok] -> Parser ()
leave ts = Parser (\_ _ -> Right ((), ts))

next :: Tok -> Parser Bool
next t = toks >>= \case { x : r | x == t -> True <$ leave r; _ -> pure False }

want :: Tok -> Parser ()
want t = next t >>= \b -> if b then pure () else no ("no " ++ word t)

sepBy :: Parser a -> Tok -> Tok -> Parser [a]
sepBy p sep end = next end >>= \e -> if e then pure [] else go where go = p >>= \x -> next sep >>= \b -> if b then (x :) <$> go else [x] <$ want end

-- | One character of an operator, which may be the start of a longer one, as in
-- `>->`.
angle :: Char -> Parser Bool
angle c = toks >>= \case { Op (x : r) : ts | x == c, take 1 r /= "=" -> True <$ leave ([Op r | not (null r)] ++ ts); _ -> pure False }

-- | Whether there is a bar at this nesting level before it closes.
bar :: [Tok] -> Bool
bar = go (0 :: Int) where
  go _ [] = False
  go n (t : ts) = case t of { Sym c | c `elem` "([{" -> go (n + 1) ts | c `elem` ")]}" -> n > 0 && go (n - 1) ts; Op "|" | n == 0 -> True; _ -> go n ts }

-- | A signature: its abstract refinements with their types, its classes, and
-- its type; a metric at its end is not parsed.
signature :: Parser ([(String, T)], [T], T)
signature = toks >>= \case
  Id "forall" : ts -> do
    leave ts
    let vars = toks >>= \case { Id _ : r -> leave r >> vars; Sym '(' : _ -> bty >> vars; _ -> pure () }
    vars; a <- angle '<'; ps <- if a then binds else pure []; vars; want (Op "."); (qs, cs, t) <- signature; pure (ps ++ qs, cs, t)
  Sym '{' : ts | bounded (0 :: Int) ts -> no "a bounded refinement"
  _ -> withClasses >>= \(cs, t) -> pure ([], cs, t)
 where
  binds = do { n <- lower; want (Op "::"); t <- ty; more <- next (Sym ','); if more then ((n, t) :) <$> binds else [(n, t)] <$ angle '>' }
  bounded n = \case { [] -> False; Op "|-" : _ -> True; Sym '{' : r -> bounded (n + 1) r; Sym '}' : r -> n > 0 && bounded (n - 1) r; _ : r -> bounded n r }

lower :: Parser String
lower = toks >>= \case { Id n : r -> n <$ leave r; Sym '(' : Op o : Sym ')' : r -> o <$ leave r; _ -> no "no name" }

withClasses :: Parser ([T], T)
withClasses = toks >>= \ts -> if first (0 :: Int) ts then do { c <- bty; want (Op "=>"); (cs, t) <- withClasses; pure ((case c of { Tup xs _ -> map snd xs; x -> [x] }) ++ cs, t) } else (,) [] <$> ty
 where first n = \case { Op "=>" : _ | n == 0 -> True; Op "->" : _ | n == 0 -> False; Sym c : r | c `elem` "([{" -> first (n + 1) r | c `elem` ")]}" -> n > 0 && first (n - 1) r; _ : r -> first n r; [] -> False }

ty :: Parser T
ty = toks >>= \case
  Id "forall" : _ -> signature >>= \case { ([], [], t) -> pure t; _ -> no "abstract refinements inside of a type" }
  Id n : Op ":" : r | isLower (firstOf n) || firstOf n == '_' -> leave r >> bty >>= arrow n . named n
  -- `{x:t | e} -> ..` binds `x` in what follows, and an alias does not
  ts -> bty >>= \a -> arrow (case a of { Ref v _ _ | Sym '{' : _ <- dropWhile (== Sym '(') ts, v /= "_" -> v; _ -> "" }) a
 where arrow n a = next (Op "->") >>= \b -> if b then Fun n a <$> ty else pure a

-- | `y:{Nat | x < y}`: the refinement refers to the argument by its name.
named :: String -> T -> T
named n = \case { Ref "" t e -> Ref n t e; t -> t }

bty :: Parser T
bty = toks >>= \case
  Id "exists" : r -> do { leave r; want (Sym '['); bs <- sepBy ((,) <$> lower <* want (Op ":") <*> bty) (Sym ',') (Sym ']'); want (Op "."); Exists bs <$> ty }
  Id c : r | isUpper (firstOf (lastPart c)) -> do
    leave r; e <- context
    find_ c (typeNames (here e) c) >>= \case
      Just (Alias _ s ps body)
        | depth e >= 40 -> no "infinite aliases"
        | otherwise -> do
            args <- mapM (\p -> if isUpper (firstOf p) then Right <$> expression1 else Left <$> aty) ps
            (t, own) <- expanded ty names substE s ps body
            withPreds (substE (Map.fromList [(p, x) | (p, Right x) <- zip own args]) (substT (Map.fromList [(p, x) | (p, Left x) <- zip own args]) t)) <$> preds
      thing -> do { ps <- preds; as <- many_; qs <- preds; pure (TC (maybe c key thing) as (ps ++ qs)) }
  Id _ : _ -> do { t <- aty; as <- many_; pure (if null as then t else TA t as) }
  _ -> aty
 where many_ = toks >>= \ts -> if atomic ts then (:) <$> aty <*> many_ else pure []

atomic :: [Tok] -> Bool
atomic = \case { Id n : _ -> n `notElem` ["forall", "exists"]; Sym c : _ -> c `elem` "([{"; Op "!" : _ -> True; _ -> False }

-- | A name without its module; that of a declaration is `\5MODULE\5NAME`.
lastPart :: String -> String
lastPart s = case s of { '\5' : r -> drop 1 (dropWhile (/= '\5') r); _ -> lastDot s }

lastDot :: String -> String
lastDot s = case break (== '.') s of { (_ : _, '.' : r@(_ : _)) -> lastDot r; _ -> s }

firstOf :: String -> Char
firstOf s = case s of { c : _ -> c; [] -> ' ' }

withPreds :: T -> [P] -> T
-- an `Exists`, which is refused
withPreds t ps = if null ps then t else case t of { TV a q -> TV a (q ++ ps); TC c as q -> TC c as (q ++ ps); List a q -> List a (q ++ ps); Tup as q -> Tup as (q ++ ps); Ref v a e -> Ref v (withPreds a ps) e; _ -> Exists [] t }

aty :: Parser T
aty = toks >>= \case
  Op "!" : r -> leave r >> aty
  Id c : r | isUpper (firstOf (lastPart c)) -> do { leave [Id c]; t <- bty; leave r; withPreds t <$> preds }
  Id a : r -> leave r >> TV a <$> preds
  Sym '[' : r -> do { leave r; e <- next (Sym ']'); if e then pure (TC "[]" [] []) else do { t <- ty; want (Sym ']'); List t <$> preds } }
  Sym '(' : r -> do
    leave r
    ts <- sepBy (toks >>= \case { Id n : Op "::" : s -> leave s >> (,) n . named n <$> ty; Id n : Op ":" : s | isLower (firstOf n), component s -> leave s >> (,) n . named n <$> ty; _ -> (,) "" <$> ty }) (Sym ',') (Sym ')')
    case ts of { [(n, t)] -> withPreds (if null n then t else Ref n t (V "true")) <$> preds; [] -> pure (TC "()" [] []); _ -> Tup ts <$> preds }
  Sym '{' : r -> do
    leave r
    t <- case r of
      Id v : Op ":" : s | bar s -> do { leave s; t <- ty; want (Op "|"); Ref v t <$> expression }
                        | otherwise -> leave s >> named v <$> ty
      _ | bar r -> do { t <- ty; want (Op "|"); Ref "" t <$> expression }
        -- without a type, that of the program is used, which may be the type of
        -- a value
        | otherwise -> Ref "" (TV "\7" []) <$> expression
    want (Sym '}'); withPreds t <$> preds
  _ -> no "no type"
 where component = \case { Sym ',' : _ -> True; Sym ')' : _ -> True; Op "->" : _ -> False; Sym '(' : _ -> False; [] -> True; _ : r -> component r }

preds :: Parser [P]
preds = angle '<' >>= \b -> if b then go else pure [] where
  go = do { p <- one; more <- next (Sym ','); if more then (p :) <$> go else angle '>' >>= \e -> if e then pure [p] else no "abstract refinements" }
  one = toks >>= \case
    Sym '{' : Sym '\\' : r -> leave r >> (lambda >>= body) <* want (Sym '}')
    Sym '{' : r -> leave r >> PE <$> expression <* want (Sym '}')
    Sym '\\' : r -> leave r >> lambda >>= body
    _ -> PE <$> application
  -- `\x -> x <= y`, or `\x -> {v:t | x <= v}`, which has one more variable
  body ns = toks >>= \case { Sym '{' : r | bar r -> aty >>= \case { t@(Ref v a e) -> pure (if bare a then PL (ns ++ [if null v then "v" else v]) e else PT ns t); _ -> no "no predicate" }; _ -> PL ns <$> expression }

-- | Whether a type contains no condition and no abstract refinement.
bare :: T -> Bool
bare = \case { TV _ ps -> null ps; TC _ as ps -> null ps && all bare as; List a ps -> null ps && bare a; Tup xs ps -> null ps && all (bare . snd) xs; Fun _ a b -> bare a && bare b; Ref {} -> False; Exists {} -> False; TA a as -> all bare (a : as) }

-- | The variables of a lambda, up to its arrow; their types are dropped.
lambda :: Parser [String]
lambda = toks >>= \case
  Op "->" : r -> [] <$ leave r
  Id n : Op ":" : r -> leave r >> aty >> (n :) <$> lambda
  Sym '(' : Id n : Op ":" : r -> leave r >> ty >> want (Sym ')') >> (n :) <$> lambda
  Id n : r -> leave r >> (n :) <$> lambda
  _ -> no "no lambda"

-- | How strongly an operator binds, and the contexts of its two operands,
-- computed from the level and the associativity of a declaration such as
-- `infixl 6`.
sides :: (Int, Char) -> (Int, Int, Int)
sides (n, s) = (n, if s == 'l' then n else n + 1, if s == 'r' then n else n + 1)

-- | The operators of the logic as Liquid Haskell reads them: `mod` binds weaker
-- than `+`, and `<=>` like `=>`. Any other operator has the level that the
-- module declares for it.
levels :: Map String (Int, Char)
levels = Map.fromList ([(o, (1, 'r')) | o <- ["<=>", "iff", "=>", "==>"]] ++ [("||", (2, 'r')), ("&&", (3, 'r')), ("mod", (5, 'l')), (".", (9, 'r'))]
  ++ [(o, (4, 'n')) | o <- relations] ++ [(o, (6, 'l')) | o <- ["+", "-"]] ++ [(o, (7, 'l')) | o <- ["*", "/", "div", "rem", "quot"]])

relations :: [String]
relations = ["=", "==", "/=", "!=", "<", "<=", ">", ">=", "~~"]

-- | The level of an operator, times ten. One that a module declares binds
-- stronger than `=`, whatever the declaration says: `f s = g s >>= h`
-- compares two values.
binding :: Scope -> String -> (Int, Char)
binding s o = case (Map.lookup o levels, Map.lookup o (operators s)) of { (Just (n, c), _) -> (10 * n, c); (_, Just (n, c)) -> (if n < 5 then 41 + n else 10 * n, c); _ -> (90, 'l') }

-- | The same for Haskell: the operators that are printed without parentheses
-- where the context allows it.
printed :: String -> Maybe (Int, Int, Int)
printed o
  | o `elem` ["=>", "==>"] = Just (1, 2, 1)
  | o == "||" = Just (2, 3, 2)
  | o == "&&" = Just (3, 4, 3)
  | o `elem` relations = Just (4, 5, 5)
  | o == "`same`" = Just (9, 10, 10)
  | o `elem` [":", "++"] = Just (5, 6, 5)
  | o `elem` ["+", "-"] = Just (6, 6, 7)
  | o `elem` words_ = Just (7, 7, 8)
  | otherwise = Nothing

words_ :: [String]
words_ = ["*", "/", "mod", "div", "rem", "quot"]

expression, expression1, application, atom :: Parser E
expression = level 0
-- An expression as an argument of an alias: `n`, `3`, `(n + 1)`, `{n + 1}`.
expression1 = toks >>= \case { Sym '{' : r -> leave r *> expression <* want (Sym '}'); _ -> atom }

level :: Int -> Parser E
level p = toks >>= start >>= rest where
  start = \case
    Sym '\\' : r -> leave r >> Lam <$> lambda <*> expression
    Id "if" : r -> do { leave r; a <- expression; want (Id "then"); b <- expression; want (Id "else"); If a b <$> expression }
    Op "-" : r -> leave r >> N <$> application
    Op "~" : r -> leave r >> A (V "not") . pure <$> application
    _ -> application
  rest a = context >>= \e -> operator >>= \case
    Just (o, r) | (q, _, right) <- sides (binding (here e) o), q >= p -> leave r >> level right >>= rest . O o a
    _ -> pure a

operator :: Parser (Maybe (String, [Tok]))
operator = toks >>= \case
  Op o : r | o `notElem` ["|", "->", "::", "/", "@"] || o == "/" && take 1 r /= [Sym '['] -> pure (Just (o, r))
  Id o : r | o `elem` words_ -> pure (Just (o, r))
  Sym '`' : Id o : Sym '`' : r -> pure (Just (o, r))
  _ -> pure Nothing

application = atom >>= \f -> args >>= \as -> case f of
    V c -> context >>= \e -> find_ c (termNames (here e) c) >>= \case
      Just (Alias _ s ps body)
        | depth e >= 40 -> no "infinite aliases"
        | length ps > length as -> no ("the alias `" ++ c ++ "` without its arguments")
        | otherwise -> (\(x, own) -> applied (sub (Map.fromList (zip own as)) x) (drop (length ps) as)) <$> expanded expression freeE sub s ps body
      _ -> pure (applied f as)
    _ -> pure (applied f as)
 where
  args = toks >>= \case { Id n : _ | n `notElem` words_ ++ ["then", "else", "if"] -> more; Num _ : _ -> more; Str _ : _ -> more; Sym c : _ | c `elem` "([" -> more; _ -> pure [] }
  more = (:) <$> atom <*> args

atom = toks >>= \case
  Id n : r -> V n <$ leave r
  Num n : r -> L n <$ leave r
  Str s : r -> L s <$ leave r
  Sym '(' : Op o : Sym ')' : r -> Sec o <$ leave r
  Sym '(' : Sym ',' : Sym ')' : r -> V "(,)" <$ leave r
  Sym '(' : r -> leave r >> (\case { [e] -> e; es -> TupE es }) <$> sepBy (expression >>= \e -> next (Op "::") >>= \b -> if b then e <$ ty else pure e) (Sym ',') (Sym ')')
  Sym '[' : r -> leave r >> ListE <$> sepBy expression (Sym ',') (Sym ']')
  _ -> no "no expression"

-- | The names that a type binds.
binders :: T -> [String]
binders = \case { TC _ as _ -> concatMap binders as; List a _ -> binders a; Tup xs ps -> concatMap (\(n, a) -> n : binders a) xs ++ concat [binders t | PT _ t <- ps]; Fun n a b -> n : binders a ++ binders b; Ref v a _ -> v : binders a; Exists bs a -> map fst bs ++ binders a; TA a as -> concatMap binders (a : as); TV _ _ -> [] }

typesOf :: T -> [String]
typesOf = \case { TC c as _ -> c : concatMap typesOf as; List a _ -> typesOf a; Tup xs _ -> concatMap (typesOf . snd) xs; Fun _ a b -> typesOf a ++ typesOf b; Ref _ a _ -> typesOf a; Exists _ a -> typesOf a; TA a as -> concatMap typesOf (a : as); TV _ _ -> [] }

-- ---- substitution, which renames a bound variable that would capture a free one

type Sub = Map String E

freeE :: E -> [String]
freeE = \case { V x -> [x]; L _ -> []; Sec _ -> []; A f as -> concatMap freeE (f : as); O o a b -> [o | isAlpha (firstOf o)] ++ freeE a ++ freeE b; N a -> freeE a; If a b c -> concatMap freeE [a, b, c]
             ; Lam xs e -> filter (`notElem` xs) (freeE e); TupE es -> concatMap freeE es; ListE es -> concatMap freeE es; Mark _ e -> freeE e }

-- | All names in a type: its variables, the names that it binds, and those in
-- its conditions.
names :: T -> [String]
names = \case { TV a ps -> a : pn ps; TC _ as ps -> concatMap names as ++ pn ps; List a ps -> names a ++ pn ps; Tup xs ps -> concatMap (\(n, a) -> n : names a) xs ++ pn ps; Fun n a b -> n : names a ++ names b; Ref v a e -> v : names a ++ freeE e
               ; Exists bs a -> concatMap (\(n, b) -> n : names b) bs ++ names a; TA a as -> concatMap names (a : as) }
 where pn = concatMap (\case { PL xs e -> xs ++ freeE e; PE e -> freeE e; PT xs t -> xs ++ names t })

fresh :: [String] -> String -> String
fresh used x = fromMaybe x (find (`notElem` used) (x : [x ++ show i | i <- [1 :: Int ..]]))

sub :: Sub -> E -> E
sub s e0 = if Map.null s then e0 else case e0 of
  V x -> Map.findWithDefault e0 x s
  A f as -> applied (sub s f) (map (sub s) as)
  O o a b -> O o (sub s a) (sub s b)
  N a -> N (sub s a)
  If a b c -> If (sub s a) (sub s b) (sub s c)
  Lam xs e -> let (s', xs') = under s xs in Lam xs' (sub s' e)
  TupE es -> TupE (map (sub s) es)
  ListE es -> ListE (map (sub s) es)
  Mark i e -> Mark i (sub s e)
  _ -> e0

applied :: E -> [E] -> E
applied f as = case f of { _ | null as -> f; Mark i g -> Mark i (applied g as); A g bs -> A g (bs ++ as); Lam xs b | length xs == length as -> sub (Map.fromList (zip xs as)) b; _ -> A f as }

under :: Sub -> [String] -> (Sub, [String])
under s xs = foldl one (s, []) xs where
  one (m, done) x = let { m' = Map.delete x m; caught = concatMap freeE (Map.elems m'); x' = if x `elem` caught then fresh (caught ++ xs ++ done) x else x }
                    in (if x' == x then m' else Map.insert x (V x') m', done ++ [x'])

substE :: Sub -> T -> T
substE s t0 = if Map.null s then t0 else case t0 of
  TV a ps -> TV a (map p ps)
  TC c as ps -> TC c (map go as) (map p ps)
  List a ps -> List (go a) (map p ps)
  Tup xs ps -> Tup (snd (foldl (\(q, done) (n, a) -> if null n then (q, done ++ [(n, substE q a)]) else let (q', ns) = under q [n] in (q', done ++ [(concat ns, substE q a)])) (s, []) xs)) (map p ps)
  Fun n a b | null n -> Fun n (go a) (go b)
            | otherwise -> let (s', ns) = under s [n] in Fun (concat ns) (substE (Map.delete n s) a) (substE s' b)
  -- the name is in scope in the type as well
  Ref v a e -> let (s', vs) = under s [v] in Ref (concat vs) (substE s' a) (sub s' e)
  Exists bs a -> Exists (map (fmap go) bs) (go a)
  TA a as -> TA (go a) (map go as)
 where { go = substE s; p = \case { PL xs e -> let (s', ys) = under s xs in PL ys (sub s' e); PE e -> PE (sub s e); PT xs t -> let (s', ys) = under s xs in PT ys (substE s' t) } }

substT :: Map String T -> T -> T
substT s t0 = if Map.null s then t0 else case t0 of
  TV a ps -> maybe t0 (`withPreds` ps) (Map.lookup a s)
  TC c as ps -> TC c (map go as) (map p ps)
  List a ps -> List (go a) (map p ps)
  Tup xs ps -> Tup (map (fmap go) xs) (map p ps)
  Fun n a b -> Fun n (go a) (go b)
  Ref v a e -> Ref v (go a) e
  Exists bs a -> Exists (map (fmap go) bs) (go a)
  TA a as -> case go a of { TC "[]" [] _ | [b] <- as -> List (go b) []; TC c bs ps -> TC c (bs ++ map go as) ps; b -> TA b (map go as) }
 where { go = substT s; p = \case { PT xs t -> PT xs (go t); q -> q } }

-- ---- printing

-- | A predicate as a Haskell expression, in a context of this precedence. What
-- the logic writes differently from Haskell is in `Liquid.hs`.
haskell :: Int -> E -> String
haskell p = \case
  Mark _ e -> haskell p e
  V x | c <- firstOf (lastPart x), isAlpha c || c `elem` "_\1\2(" -> Map.findWithDefault (if '.' `elem` x && lastPart x == "listElts" then "elements_" else x) x logic
      | otherwise -> "(" ++ x ++ ")"
  L s -> s
  Sec o -> "(" ++ operatorOf o ++ ")"
  A (V "exact_") [e] -> exact p e
  A f as -> paren (p > 9) (unwords (haskell 9 f : map (haskell 10) as))
  N a -> paren (p > 6) ("-" ++ haskell 7 a)
  If a b c -> paren (p > 0) ("if " ++ haskell 0 a ++ " then " ++ haskell 0 b ++ " else " ++ haskell 0 c)
  Lam xs e -> paren (p > 0) ("\\" ++ unwords xs ++ " -> " ++ haskell 0 e)
  TupE es -> "(" ++ intercalate ", " (map (haskell 0) es) ++ ")"
  ListE es -> "[" ++ intercalate ", " (map (haskell 0) es) ++ "]"
  -- a program may redefine `++` without a fixity, so a `++` that is an operand
  -- of another one is always in parentheses
  O "++" a b -> paren (p > 5) (haskell 6 a ++ " ++ " ++ haskell 6 b)
  O o a b | Just (q, l, r) <- printed o -> paren (p > q) (haskell l a ++ " " ++ operatorOf o ++ " " ++ haskell r b)
          | o `elem` ["<=>", "iff"] -> paren (p > 4) (haskell 5 a ++ " == " ++ haskell 5 b)
          | otherwise -> paren (p > 0) (haskell 10 a ++ " " ++ operatorOf o ++ " " ++ haskell 10 b)

-- | Sums, differences and products in the logic are those of unbounded
-- integers, but those of `Int` wrap around: so a comparison that contains
-- one is evaluated over `Integer`. The mark `exact_` for this, which all
-- comparisons get if a program has integers of several types, is printed at
-- the values of the program, whatever has been substituted for a variable by
-- then.
exactly :: Bool -> E -> E
exactly all_ = go where
 go = \case
  O o a b | o `elem` relations, all_ || any arithmetic [a, b] -> O o (wide (go a)) (wide (go b))
          | otherwise -> O o (go a) (go b)
  A f as -> A (go f) (map go as)
  N a -> N (go a)
  If a b c -> If (go a) (go b) (go c)
  Lam xs e -> Lam xs (go e)
  TupE es -> TupE (map go es)
  ListE es -> ListE (map go es)
  Mark i e -> Mark i (go e)
  e -> e
 wide e = A (V "exact_") [e]
 arithmetic = \case { O o _ _ -> o `elem` ["+", "-"] ++ words_; N a -> arithmetic a; If _ b c -> any arithmetic [b, c]; Mark _ e -> arithmetic e; _ -> False }

exact :: Int -> E -> String
exact p = \case
  Mark _ e -> exact p e
  A (V "exact_") [e] -> exact p e
  L s -> s
  N a -> paren (p > 6) ("-" ++ exact 7 a)
  If a b c -> paren (p > 0) ("if " ++ haskell 0 a ++ " then " ++ exact 0 b ++ " else " ++ exact 0 c)
  O o a b | o `elem` ["+", "-"] ++ words_, Just (q, l, r) <- printed o -> paren (p > q) (exact l a ++ " " ++ operatorOf o ++ " " ++ exact r b)
  e -> paren (p > 9) ("exact_ " ++ haskell 10 e)

paren :: Bool -> String -> String
paren b s = if b then "(" ++ s ++ ")" else s

operatorOf :: String -> String
operatorOf o = case o of { "`same`" -> o; "mod" -> "`lfMod`"; "div" -> "`over`"; "=" -> "=="; "!=" -> "/="; "=>" -> "`implies_`"; "==>" -> "`implies_`"; "/" -> "`over`"; _ | isAlpha (firstOf (lastPart o)) -> "`" ++ o ++ "`"; _ -> o }

-- | The names of the logic of Liquid Haskell, and the names used for them in
-- the properties, most of which are from `Liquid.hs`.
logic :: Map String String
logic = Map.fromList [("true", "True"), ("false", "False"), ("Set_cup", "union_"), ("Set_cap", "both_"), ("Set_dif", "without_"), ("Set_mem", "isIn_"), ("Set_sng", "single_"), ("Set_sub", "within_"), ("Set_emp", "noElements"), ("Set_empty", "empty_")
  , ("Set_add", "withElement"), ("listElts", "elements_"), ("Bag_sng", "bagOf"), ("Bag_union", "bagUnion"), ("Bag_union_max", "bagMax"), ("Bag_inter_min", "bagMin"), ("Bag_count", "bagCount"), ("Bag_empty", "bagEmpty"), ("Bag_sub", "bagWithin"), ("autolen", "len")]

-- | A type as Haskell writes it: without refinements, and with its variables
-- replaced.
erased :: Map String String -> Int -> T -> String
erased s p = \case
  TV "\7" _ -> "()"
  TV a _ -> Map.findWithDefault a a s
  TC c [] _ -> con c
  TC c as _ -> paren (p > 9) (unwords (con c : map (erased s 10) as))
  List a _ -> "[" ++ erased s 0 a ++ "]"
  Tup xs _ -> "(" ++ intercalate ", " (map (erased s 0 . snd) xs) ++ ")"
  Fun _ a b -> paren (p > 0) (erased s 1 a ++ " -> " ++ erased s 0 b)
  Ref _ a _ -> erased s p a
  Exists _ a -> erased s p a
  TA a as -> paren (p > 9) (unwords (erased s 9 a : map (erased s 10) as))
 where con c = Map.findWithDefault (if take 1 c == "\5" then lastPart c else c) c s
