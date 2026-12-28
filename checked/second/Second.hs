{-# LANGUAGE CPP, OrPatterns, OverloadedStrings #-}
-- | Prints the Core of a module as text, a second opinion on another printer.
-- PAGE.md has the spelling; DECISIONS.md has the reasons, cited here as D1, D2, ...
-- and the conventions that were told afterwards, cited as C1, C2, ...
-- Options: the folder to write to, and then words: `addresses` for C11, `package=NAME`
-- for one more package that is printed, C12.
module Second (plugin) where

import Data.ByteString qualified as BS
import Data.ByteString.Builder qualified as B
import Data.List (find, partition, stripPrefix)
import Data.Maybe (fromMaybe, mapMaybe)
import Data.Word (Word8)
import System.FilePath ((<.>), (</>))
import System.IO (IOMode (WriteMode), withBinaryFile)

import GHC.Builtin.Names (dataToTagClassName, makeStaticName, unpackCStringName, unpackCStringUtf8Name)
import GHC.Builtin.PrimOps (PrimOp (..))
import GHC.Builtin.Types.Prim (addrPrimTy)
import GHC.Core.Class (Class, classAllSelIds, className, classTyCon)
import GHC.Core.Predicate (isCoVarType)
import GHC.Core.TyCo.Compare (eqType)
import GHC.Core.TyCo.Rep (Scaled (..), scaledThing)
import GHC.Plugins hiding (text, (<>))
import GHC.Types.RepType (typePrimRep_maybe)
import GHC.Utils.Encoding (utf8DecodeByteString, utf8EncodeByteString)

-- | The type @Expr@ of Core.antt. A variable is counted from the innermost; 'Field' is the
-- abbreviation @field@ with the name of what it takes.
data Term
  = V Int | Top Spelling | Num Integer | NumInt Integer | NumWhole Integer
  | K Int | Fun Term | Ap Term Term | Bind Term Term | Letrec [Term] Term
  | Match Term [Branch] | Do Operation Term Term | Raise
  | Field Int FastString | Refused String
  deriving Eq
data Branch = Tagged Int Term | Literally Integer Term | Other Term deriving Eq
data Operation = Add | Monus | Lt | Quot | Power deriving Eq
-- | Of this module, or of another one, with its package if no text defines it.
data Spelling = Own FastString | Of ModuleName (Maybe FastString) FastString deriving Eq

-- | Evaluates the first and goes on, where it is the innermost variable.
eval :: Term -> Term -> Term
eval t rest = Match t [Other rest]

-- | Whether nothing is left to evaluate. What is refused here is a literal.
isValue :: Term -> Bool
isValue t = case t of
  Ap f _ -> case f of { Ap{} -> isValue f; K _ -> True; _ -> False }
  (K _; Fun _; Num _; NumInt _; NumWhole _; Field{}; Refused _) -> True
  _ -> False

data Env = Env
  { ownNames :: UniqFM Name FastString  -- of the bindings of this module
  , otherName :: Name -> Term
  , addresses :: Bool                   -- C11
  , levels :: VarEnv Int                -- of the local variables, from outside
  , depth :: Int }

under :: Env -> Env
under env = env { depth = depth env + 1 }

enter :: Env -> Var -> Env
enter env v = (under env) { levels = extendVarEnv (levels env) v (depth env) }

-- | For code of GHC that stands for a name, without free local variables.
closed :: Env -> Env
closed env = env { levels = emptyVarEnv, depth = 0 }

-- | Types, and coercions, which have the type of an unlifted equality (D3).
isErased :: Var -> Bool
isErased v = isTyVar v || isCoVar v || isCoVarType (idType v)

-- | Casts and ticks hide neither a function nor its arguments (D4). A cast stays
-- if it makes a number of one type out of a number of another (D30).
spine :: CoreExpr -> [CoreExpr] -> (CoreExpr, [CoreExpr])
spine e as = case e of
  App f a -> spine f (a : as)
  Cast f co | alike (typePrimRep_maybe (coercionLKind co)) (typePrimRep_maybe (coercionRKind co)) -> spine f as
  Tick _ f -> spine f as
  _ -> (e, as)
 where
  alike (Just ps) (Just qs) = map unlevied ps == map unlevied qs
  alike _ _ = True
  unlevied p = case p of { BoxedRep _ -> BoxedRep Nothing; _ -> p }

term :: Env -> CoreExpr -> Term
term env e0 = case spine e0 [] of
  (Var v, as) -> call env v as
  (e, as) -> apply env (`form` e) (filter (not . isTyCoArg) as)

-- | GHC passes what is unlifted by value (D1). The last argument comes outside,
-- so each one is translated once, in the scope in which it stands.
apply :: Env -> (Env -> Term) -> [CoreExpr] -> Term
apply env0 f = go env0 . reverse
 where
  go env [] = f env
  go env (a : as)
    = byLevity (exprType a) t (Ap (go env as) t) (Ap (go (under env) as) (V 0))
   where t = term env a

-- | Something bound or passed: by name if it is lifted, evaluated first if it is
-- not. A variable of an unlifted type stands for a value already, as what binds
-- it evaluates, and at top level it is a literal or a constant of GHC. Of the
-- values, only a number and a constructor alone need no evaluation in the text;
-- the empty string is a string, though it is spelled like a constructor (C1).
byLevity :: Type -> Term -> Term -> Term -> Term
byLevity ty t byName evaluated = case t of
  (V _; Top _; Num _; NumInt _; Refused _) -> byName
  K _ | not (ty `eqType` addrPrimTy) -> byName
  _ | isCoVarType ty -> Refused "a computed coercion, bound or passed"
  _ -> case typeLevity_maybe ty of
    Just Lifted -> byName
    Just Unlifted -> eval t evaluated
    Nothing -> Refused "something of unknown representation"

form :: Env -> CoreExpr -> Term
form env expr = case expr of
  Lit (LitString s) | addresses env -> address (BS.unpack s)  -- C11
  Lit l -> literal l
  Lam v e
    | isTyVar v -> term env e
    | not (isErased v) -> Fun (term (enter env v) e)
    | t <- term env e, isValue t -> t
    | otherwise -> Refused "a function of a coercion only"  -- D5
  Let (NonRec v a) e
    | isTyCoArg a -> term env e
    | isJoinId v -> Bind t rest
    | otherwise -> byLevity (idType v) t (Bind t rest) rest  -- D2
   where { t = term env a; rest = term (enter env v) e }
  Let (Rec defs) e  -- the first one is the innermost
    | all (isLifted . fst) defs -> Letrec (map (term inside . snd) defs) (term inside e)
    | otherwise -> Refused "a recursive group with something unlifted in it"
   where
    inside = foldl' enter env (reverse (map fst defs))
    isLifted v = isJoinId v || typeLevity_maybe (idType v) == Just Lifted
  Case e v _ alts -> match env e v alts
  Cast{} -> Refused "a cast between two kinds of number"
  _ -> Refused "a type or a coercion as a value"

match :: Env -> CoreExpr -> Id -> [CoreAlt] -> Term
match env e v alts
  | or [dc `elem` integerCons ++ naturalCons | Alt (DataAlt dc) _ _ <- alts] = wholeMatch env e v alts
  | otherwise = either Refused (Match (term env e)) (traverse branch (rest ++ defaults))
 where
  -- GHC has the default first, the machine takes the first that fits.
  (defaults, rest) = partition (\(Alt c _ _) -> c == DEFAULT) alts
  inside = enter env v
  branch (Alt c vs body) = case c of
    DEFAULT -> Right (Other (term inside body))
    LitAlt l -> case literal l of
      Num n -> Right (Literally n (term inside body))
      NumInt n | n >= 0 -> Right (Literally n (term inside body))
      _ -> Left "an alternative for a literal that is no number, or below zero"  -- D7
    DataAlt dc
      | isNewDataCon dc || isUnaryClassDataCon dc -> Left "an alternative for a constructor that is not there"
      | otherwise -> Right (Tagged (dataConTagZ dc) (term (foldl' enter inside (filter (not . isErased) vs)) body))

-- | What a variable with its arguments means.
call :: Env -> Var -> [CoreExpr] -> Term
call env v as
  | Just l <- lookupVarEnv (levels env) v = apply env (\env' -> V (depth env' - 1 - l)) values
  | Just n <- throwsAfter v = iterate Fun Raise !! max 0 (n - length values)  -- D8
  | addresses env, is unpackCStringName, [Lit (LitString s)] <- values, BS.notElem 0 s =
      characters (map fromIntegral (BS.unpack s))
  | is unpackCStringUtf8Name, [Lit (LitString s)] <- values, BS.notElem 0 s
  , t <- utf8DecodeByteString s, not (addresses env) || utf8EncodeByteString t == s =  -- C15
      characters (map fromEnum t)
  | is makeStaticName = Refused "a static form, which a later pass makes"  -- D9
  | Just s <- lookupUFM (ownNames env) (idName v) = applied (Top (Own s))
  | otherwise = case idDetails v of
      DataConWorkId dc
        | [Lit (LitNumber _ n)] <- values, dc `elem` integerCons ++ naturalCons ->
            if dc `elem` naturalCons then Num n else NumWhole (if dc == integerINDataCon then negate n else n)
        | otherwise -> applied (worker dc)
      DataConWrapId dc -> applied (wrapper env dc v)
      ClassOpId cls _
        | className cls /= dataToTagClassName -> applied (method cls v)
        | _ : rest <- values, known as -> apply env (const (tags tagNumber as)) rest  -- C2
        | otherwise -> applied (method cls v)  -- C2, D12
      PrimOpId DataToTagSmallOp _ | Fun (Match _ bs) <- tags tagNumber as, length bs > 7 -> applied (Refused "the tag of a pointer, which seven constructors have")
      PrimOpId (DataToTagSmallOp; DataToTagLargeOp) _ -> applied (tags tagNumber as)
      PrimOpId TagToEnumOp _ -> applied (tags (\n -> Literally (toInteger n) (K n)) as)
      FCallId _ -> applied (Refused "a call of foreign code")
      _ | isExternalName (idName v) -> applied (otherName env (idName v))  -- C5
        | otherwise -> Refused "a variable without a binding"
 where
  is = (idName v ==)
  values = filter (not . isTyCoArg) as
  applied t = apply env (const t) values
  known args = case tags tagNumber args of { Refused _ -> False; _ -> True }
  tagNumber n = Tagged n (NumInt (toInteger n))
  tags f args = case [t | Type t <- args] of
    ts@(_ : _)
      | Just tc <- tyConAppTyCon_maybe (last ts), not (isNewTyCon tc || isTypeDataTyCon tc)
      , Just dcs <- tyConDataCons_maybe tc, not (any (`elem` integerCons ++ naturalCons) dcs) ->
          Fun (Match (V 0) (map f [0 .. length dcs - 1]))
    _ -> Refused "a tag at a type whose constructors are not known"  -- D11

-- | After how many arguments a call of something that only throws has thrown (C5).
-- The arity is GHC's: the module that defines one of them has it without.
throwsAfter :: Id -> Maybe Int
throwsAfter v = case idDetails v of
  PrimOpId op _ -> if op == RaiseOp then Just 1 else Nothing
  _ -> idArity <$> find ((== idName v) . idName)
    [pAT_ERROR_ID, nON_EXHAUSTIVE_GUARDS_ERROR_ID, nO_METHOD_BINDING_ERROR_ID, rEC_CON_ERROR_ID, rEC_SEL_ERROR_ID]

-- | The place of a field, unless the dictionary is itself what is taken (D12).
method :: Class -> Id -> Term
method cls v
  | isUnaryClassTyCon (classTyCon cls) = Fun (V 0)
  | Just dc <- tyConSingleDataCon_maybe (classTyCon cls)
  , _ : after <- dropWhile ((/= idName v) . fst) (fields dc) =
      Field (length (filter (not . isCoVarType . snd) after)) (getOccFS (idName v))  -- C8
  | otherwise = Refused "a method of an unknown class"
 where fields dc = zip (map idName (classAllSelIds cls)) (map scaledThing (dataConRepArgTys dc))

-- | A constructor evaluates its strict fields, whoever calls it (D13).
worker :: DataCon -> Term
worker dc
  | dc == integerINDataCon = beyond (2 ^ (63 :: Int)) (Do Monus (NumWhole 0) . toWhole)
  | dc == integerIPDataCon = beyond (2 ^ (63 :: Int) - 1) toWhole
  | dc == naturalNBDataCon = beyond (2 ^ (64 :: Int) - 1) id
  | dc == integerISDataCon = Fun (toWhole (V 0))
  | dc == naturalNSDataCon || isNewDataCon dc || isUnaryClassDataCon dc = Fun (V 0)
  | or (strictness dc) = iterate Fun (evaluated n [] (zip (strictness dc) [0 ..])) !! n
  | otherwise = K (dataConTagZ dc)
 where
  n = length (strictness dc)
  toWhole = Do Add (NumWhole 0)
  -- What fits the constructor for small numbers has no value under one for large ones.
  beyond k f = Fun (Match (Do Lt (Num k) (V 0)) [Tagged 0 Raise, Tagged 1 (f (V 1))])
  -- Variables are given by their levels.
  evaluated d done args = case args of
    [] -> foldl' Ap (K (dataConTagZ dc)) [V (d - 1 - l) | l <- reverse done]
    (True, l) : rest -> eval (V (d - 1 - l)) (evaluated (d + 1) (d : done) rest)
    (False, l) : rest -> evaluated d (l : done) rest

-- | Of the fields that have a value.
strictness :: DataCon -> [Bool]
strictness dc = [ isMarkedStrict s  -- C14
                | (Scaled _ ty, s) <- zip (dataConRepArgTys dc) (dataConRepStrictness dc), not (isCoVarType ty) ]

-- | GHC's code for the wrapper, which unpacks fields, drops the dictionaries of
-- a datatype context, or does nothing that has a value (D14, C7).
wrapper :: Env -> DataCon -> Id -> Term
wrapper env dc v = case term (closed env) <$> maybeUnfoldingTemplate (realIdUnfolding v) of
  Nothing -> Refused "a constructor's wrapper without its code"
  Just t | isNewDataCon dc -> withBody (const (V 0)) 0 t
         | otherwise -> t  -- C9
 where
  withBody :: (Int -> Term) -> Int -> Term -> Term
  withBody body n t = case t of { Fun a -> Fun (withBody body (n + 1) a); _ -> body n }

literal :: Literal -> Term
literal l = case l of
  LitChar c -> Num (toInteger (fromEnum c))
  LitNumber LitNumInt n -> NumInt n
  LitNumber (LitNumWord; LitNumWord64; LitNumBigNat) n -> Num n
  LitNumber{} -> Refused "a number of a type that the machine lacks"
  LitString s | BS.elem 0 s -> Refused "a string literal with a zero byte in it"  -- D15
              | otherwise -> characters (map fromIntegral (BS.unpack s))
  (LitFloat _; LitDouble _) -> Refused "a floating point number"
  (LitNullAddr; LitLabel{}; LitRubbish{}) -> Refused "an address that is no string, or rubbish"

-- | From a distance to the byte there, a 0 behind the last one included. The bytes are
-- the digits to the base 256 of one number.
address :: [Word8] -> Term
address bytes = Fun (Match (Do Lt (distance 0) (Num (toInteger (length bytes) + 1)))
  [Tagged 0 Raise, Tagged 1 (Do Quot (Num (sum (zipWith (*) (map toInteger bytes) (iterate (256 *) 1)))) (Do Power (Num 256) (distance 1)))])
 where distance i = Do Add (Num 0) (V i)

characters :: [Int] -> Term
characters = foldr (\c -> Ap (Ap (K 1) (Ap (K 0) (Num (toInteger c))))) (K 0)

integerCons, naturalCons :: [DataCon]
integerCons = [integerISDataCon, integerIPDataCon, integerINDataCon]
naturalCons = [naturalNSDataCon, naturalNBDataCon]

-- | A case on a number by its constructors: tests by the bounds that they have,
-- @IS@ for what fits an @Int@ and @NS@ for what fits a @Word@ (D16).
wholeMatch :: Env -> CoreExpr -> Id -> [CoreAlt] -> Term
wholeMatch env e v alts = eval (term env e) $
  if or [dc `elem` integerCons | Alt (DataAlt dc) _ _ <- alts]
  then test (\n -> Do Lt n (NumWhole (-(2 ^ (63 :: Int))))) inside
         (\env' -> test (Do Lt (NumWhole (2 ^ (63 :: Int) - 1))) env'
            (is integerISDataCon (Do Add (NumInt 0))) (is integerIPDataCon (Do Add (Num 0))))
         (is integerINDataCon (Do Add (Num 0) . Do Monus (NumWhole 0)))
  else test (\n -> Do Lt n (Num (2 ^ (64 :: Int)))) inside (is naturalNBDataCon id) (is naturalNSDataCon id)
 where
  inside = enter env v
  number env' = V (depth env' - 1 - depth env)
  test condition env' no yes =
    Match (condition (number env')) [Tagged 0 (no (under env')), Tagged 1 (yes (under env'))]
  is dc field env' = case (alternative (DataAlt dc), alternative DEFAULT) of
    (Just ([x], body), _) -> eval (field (number env')) (term (enter env' x) body)
    (Just _, _) -> Refused "a constructor of a number without its field"
    (_, Just (_, body)) -> term env' body
    _ -> Raise
  alternative c = lookup c [(c', (vs, body)) | Alt c' vs body <- alts]

-- | What another module can mean gets the plain spelling, or the first numbers if
-- there are several of one spelling, which then has no meaning (C3). The rest is
-- numbered in GHC's order (D17). A taken spelling has the next number to try.
spellOwn :: Module -> [Name] -> UniqFM Name FastString
spellOwn this names = fst (foldl' number (plain, taken) (meant ++ names))
 where
  meant = filter (\v -> isExternalName v && nameModule v == this) names
  taken = listToUFM [(getOccFS v, 2 :: Int) | v <- meant]
  howMany = listToUFM_C (+) [(getOccFS v, 1 :: Int) | v <- meant]
  plain = listToUFM [(v, getOccFS v) | v <- meant, lookupUFM howMany (getOccFS v) == Just 1]
  number (spelled, used) v
    | v `elemUFM` spelled = (spelled, used)
    | otherwise = next (lookupWithDefaultUFM used 1 occ)
   where
    occ = getOccFS v
    next n
      | s `elemUFM` used = next (n + 1)
      | otherwise = (addToUFM spelled v s, addToUFM (addToUFM used s 2) occ (n + 1))
     where s = if n == 1 then occ else occ `appendFS` mkFastString ('_' : show n)

-- | A name of another module. Whether its text defines it is for the linker (C4).
spellOther :: [FastString] -> Module -> UnitState -> Name -> Term
spellOther more this units name
  | m == this = Refused "a name of this module without a binding"
  | otherwise = Top (Of (printedName m) (mkFastString <$> find (`notElem` printed) [package]) (getOccFS name))
 where
  m = nameModule name
  printed = ["main", "ghc-internal", "ghc-prim", "ghc-bignum", "transformers"] ++ map unpackFS more  -- C12
  unit = moduleUnit m
  package = maybe (withoutVersion (unitString unit)) unitPackageNameString (lookupUnit units unit)
  -- The unit that is being compiled may not be known yet.
  withoutVersion s = case break (== '-') s of
    (a, '-' : b@(c : _)) | c `notElem` ['0' .. '9'] -> a ++ '-' : withoutVersion b
    (a, _) -> a

-- | Two packages of GHC 9.12 lend their modules the names of 9.14 (C13).
printedName :: Module -> ModuleName
printedName m = fromMaybe (moduleName m) $ case unitString (moduleUnit m) of
  "ghc-prim" -> renamed "GHC." "GHC.Internal."
  "ghc-bignum" -> renamed "GHC.Num." "GHC.Internal.Bignum."
  _ -> Nothing
 where renamed old new = mkModuleName . (new ++) <$> stripPrefix old (moduleNameString (moduleName m))

-- | A definition, with the reason of the first refusal in it.
equation :: (FastString, Term) -> B.Builder
equation (name, definition) = spelling (Own name) <> " = " <> refusal <> written <> "\n"
 where
  (reasons, written) = text definition
  refusal = case reasons of { why : _ -> "refused " <> B.string7 (show why) <> " "; [] -> mempty }
  text :: Term -> ([String], B.Builder)
  text t = case t of
    V i -> node "var" [nat i]
    Top s -> say (spelling s)
    Num n -> node "lit" [nat n]
    NumInt n -> node "lit_int" [signed n]
    NumWhole n -> node "lit_whole" [signed n]
    K i -> node "con" [nat i]
    Fun a -> node "lam" [text a]
    Ap a b -> node "app" [text a, text b]
    Bind a b -> node "bind" [text a, text b]
    Letrec as b -> node "letrec" [foldr (\a r -> node "def" [text a, r]) (say "no_def") as, text b]
    Match a bs -> node "case" [text a, foldr branch (say "no_alt") bs]
    Do o a b -> node "op" [say (case o of { Add -> "add"; Monus -> "monus"; Lt -> "lt"; Quot -> "quot"; Power -> "power" }), text a, text b]
    Raise -> say "raise"
    Field i occ -> node "field" [nat i, say ("{- " <> utf8 occ <> " -}")]
    Refused why -> ([why], "(refused " <> B.string7 (show why) <> ")")
  say b = ([], b)
  nat n = say (B.integerDec (toInteger n))
  node s parts = say ("(" <> s) <> foldMap (say " " <>) parts <> say ")"
  signed n = if n >= 0 then node "pos" [nat n] else node "negsuc" [nat (-1 - n)]
  branch b rest = case b of
    Tagged i a -> node "alt" [nat i, text a, rest]
    Literally n a -> node "alt_lit" [nat n, text a, rest]
    Other a -> node "other" [text a, rest]
  utf8 = B.byteString . bytesFS
  spelling s = "`" <> case s of
    Own occ -> utf8 occ
    Of m p occ -> utf8 (moduleNameFS m) <> maybe mempty (("@" <>) . utf8) p <> ":" <> utf8 occ

#if __GLASGOW_HASKELL__ < 914
-- | Such a class is a newtype there.
isUnaryClassDataCon :: DataCon -> Bool
isUnaryClassDataCon dc = isUnaryClassTyCon (dataConTyCon dc)

#endif
plugin :: Plugin
plugin = defaultPlugin { pluginRecompile = purePlugin, installCoreToDos = \options passes ->
  pure (CoreDoPluginPass "second-printer" (printModule options) : passes) }

printModule :: [CommandLineOption] -> ModGuts -> CoreM ModGuts
printModule options guts = do
  hsc <- getHscEnv
  let this = mg_module guts
      defs = filter (not . isErased . fst) (flattenBinds (mg_binds guts))
      names = spellOwn this (map (idName . fst) defs)
      nameOf v = fromMaybe (panic "second-printer") (lookupUFM names (idName v))
      env = Env { ownNames = names, otherName = spellOther (mapMaybe (fmap mkFastString . stripPrefix "package=") more) this (hsc_units hsc)
                , addresses = "addresses" `elem` more, levels = emptyVarEnv, depth = 0 }
      (folder, more) = case options of { d : ws -> (d, ws); _ -> throwGhcException (UsageError "second-printer: which folder?") }
  liftIO $ withBinaryFile (folder </> moduleNameString (printedName this) <.> "core") WriteMode $ \h ->
    B.hPutBuilder h (foldMap (\(v, e) -> equation (nameOf v, term env e)) defs)
  pure guts
