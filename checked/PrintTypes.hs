-- | The types that 'PrintCore' erases, as text that `codes.py` reads for the
-- other scripts. said.py makes the types in a theorem from it. Each item is
-- one line, in parentheses:
-- * @(sig NAME TYPE)@ for each top-level name;
-- * @(loop NAME I OCC TYPE (FREE ..) DEPTH)@ for the I-th `letrec` of one
--   function in the Core of NAME, in the order of `loops` in `Kit.antt`. Each
--   FREE is something free in the loop, with its place there:
--   @(typed PLACE OCC TYPE)@, @(named PLACE GLOBAL)@ for a dictionary that has
--   a name, @(dict PLACE TYPE)@ for one that has none. DEPTH counts the loops
--   around it;
-- * @(arg NAME TEXT TYPE (FREE ..))@ for each function that the Core of NAME
--   passes to another one as an expression, usually a lambda. TEXT is its Core
--   as a string, and FREE is as for a loop;
-- * @(use NAME GLOBAL (TYPE ..))@ for the types at which the Core of NAME uses
-- a polymorphic name;
-- * @(method NAME K GLOBAL (TYPE ..))@ for the types at which it uses a method
--   that has type variables beside those of the class. The method is the K-th
--   field from the end of the dictionary GLOBAL;
-- * @(at NAME I (TYPE ..))@ for the types at which a loop that GHC generalised
-- is used in the Core of NAME;
-- * @(once NAME I)@ for a loop that does not call itself: GHC puts such a loop
--   around one that it generalised;
-- * @(data NAME (VAR ..) (CON FLAG (TYPE ..)) ..)@ for each data type in use,
--     and for each class. For a class, FLAG is @unary@ if its dictionary has
--     only one field, else @class@; the fields are the superclasses and the
--     methods. For another constructor, FLAG is @existential@ if it has a type
--     variable that the data type does not have, or an equality, and then its
--     fields are left out; @strict@ if it evaluates a field; else @plain@.
--
-- A type is @(v NAME)@, @(-> A B)@, @(=> A B)@, @(all V A)@, @(c NAME A ..)@ or
-- @(no TEXT)@; synonyms and newtypes are expanded.
--
-- A type variable is printed as its name and a number. The number is the same
-- within the file for the same unique of GHC; the uniques themselves differ
-- from run to run. In a local loop, a variable of the function has another
-- unique than in the signature.
module PrintTypes (printTypes) where

import Data.List (elemIndex)
import qualified Data.Map.Strict as Map
import Data.Maybe (mapMaybe)
import GHC.Builtin.Types.Prim (alphaTyVar)
import GHC.Core.Class (classAllSelIds)
import GHC.Core.Predicate (isDictTy)
import GHC.Core.TyCo.Rep (Type (..), scaledThing)
import GHC.Plugins
import PrintNames (printedAs)

data Found
  = Loop Int Var CoreExpr [Var] [(Var, Var)]
  | Passed CoreExpr [Var] [(Var, Var)]
  | Use Var [Type]
  | Method Var Int Var [Type]

-- | Takes the names, the printer of 'PrintCore' and the definitions.
printTypes :: (Var -> String) -> ([Var] -> CoreExpr -> String) -> [(Var, CoreExpr)] -> String
printTypes topName textOf tops = renumber Map.empty $ unlines (concatMap item good ++ map dataType (closure [] (concatMap tyConsOf types)))
 where
  -- without the descriptions of types and modules and the wrappers of
  -- constructors
  good = [t | t@(b, _) <- tops, all ((`notElem` ["$tc", "$tr", "$kr", "$W"]) . (`take` occNameString (occName b))) [2, 3]]
  types = concat [varType b : concat [varType v : map varType (freeOf l) | l@(Loop _ v _ _ _) <- found 0 [] [] e]
    ++ concat [exprType a : map varType (freeOf l) | l@(Passed a _ _) <- found 0 [] [] e] | (b, e) <- good]
  item (b, e) = node ["sig", topName b, ty (varType b)]
    : [ node ["loop", topName b, show i, occNameString (occName v), ty (varType v), node (map (free l) (freeOf l)), show depth]
      | (i, l@(Loop depth v _ _ _)) <- zip [0 :: Int ..] [l | l@Loop {} <- all_] ]
    ++ [ node ["arg", topName b, show (textOf env a), ty (exprType a), node (map (free l) (freeOf l))] | l@(Passed a env _) <- all_ ]
    ++ [ node ["use", topName b, topName g, node (map ty ts)] | Use g ts <- all_, isGlobal g ]
    ++ [ node ["method", topName b, show k, topName d, node (map ty ts)] | Method _ k d ts <- all_, isGlobal d ]
    ++ [ node ["at", topName b, show i, node (map ty ts)] | Use g ts <- all_, (i, v, _) <- loops, v == g ]
    ++ [ node ["once", topName b, show i] | (i, v, s) <- loops, v `notElem` exprFreeVarsList s ]
   where all_ = found 0 [] [] e
         loops = [(i, v, s) | (i, (v, s)) <- zip [0 :: Int ..] [(v, s) | Loop _ v s _ _ <- all_]]
  freeOf = \case
    Loop _ v s env _ -> [x | x <- env, x `elem` exprFreeVarsList s, x /= v]
    Passed s env _ -> [x | x <- env, x `elem` exprFreeVarsList s]
    _ -> []
  free = \case
    Loop _ _ _ env lets -> freeIn env lets
    Passed _ env lets -> freeIn env lets
    _ -> \_ -> ""
  freeIn env lets x
    | not (isDictTy (varType x)) = node ["typed", place, occNameString (occName x), ty (varType x)]
    | Just g <- global lets x = node ["named", place, topName g]
    | otherwise = node ["dict", place, ty (varType x)]
   where place = maybe "" show (elemIndex x env)
  global lets x = case lookup x lets of
    Just g | isGlobal g -> Just g
           | otherwise -> global lets g
    Nothing -> Nothing
  isGlobal g = maybe False (const True) (nameModule_maybe (varName g)) || g `elem` map fst tops

-- | The loops in the order of the text, a loop before those inside it, and the
-- functions passed on, each with the variables in scope and the `let`s that
-- rename.
found :: Int -> [Var] -> [(Var, Var)] -> CoreExpr -> [Found]
found d env lets = \case
  e@(App f a)
    | Type _ <- a -> uses e ++ go f
    | Coercion _ <- a -> go f
    -- like `expr` of `PrintCore`: a `case` of the argument, and the function
    -- under one more variable
    | not (exprIsTrivial a) && mightBeUnliftedType (exprType a) -> go a ++ found d (alphaTyVar : env) lets f
    | otherwise -> go f ++ [Passed a env lets | isFunction (exprType a), not (known a), not (isCon f) || isDictCon f] ++ go a
  Lam b e | erasedVar b -> go e
          | otherwise -> found d (b : env) lets e
  Let (NonRec b a) e
    | erasedVar b -> go e
    | otherwise -> [Passed a env lets | isFunction (varType b), not (known a), passes b e] ++ go a ++ found d (b : env) (maybe lets (\v -> (b, v) : lets) (bare a)) e
  Let (Rec [(b, a)]) e -> Loop d b a env lets : found (d + 1) (b : env) lets a ++ found d (b : env) lets e
  Let (Rec defs) e -> let env' = map fst defs ++ env in concatMap (found d env' lets . snd) defs ++ found d env' lets e
  Case e b _ alts -> go e ++ concat [ found d (reverse (filter (not . erasedVar) bs) ++ b : env) lets x
    | Alt _ bs x <- filter (not . isOther) alts ++ filter isOther alts ]
  Cast e _ -> go e
  Tick _ e -> go e
  _ -> []
 where
  go = found d env lets
  known a = case bare a of Just v -> v `elem` env; Nothing -> False
  isFunction t = not (isDictTy t) && case snd (open [] (snd (splitForAllTyCoVars t))) of FunTy { ft_af = af } -> not (isInvisibleFunArg af); _ -> False
  isCon f = case collectArgs f of (Var v, _) -> isDataConId v; _ -> False
  -- the methods of an instance are functions that are passed to the constructor
  -- of the class
  isDictCon f = case collectArgs f of (Var v, _) -> maybe False (isClassTyCon . dataConTyCon) (isDataConId_maybe v); _ -> False
  -- the type arguments that belong to the method itself come after the
  -- dictionary
  uses e = let (h, as) = collectArgs e in
    [Use g ts | Var g <- [h], let ts = [t | Type t <- as], not (null ts), all (\a -> not (isValArg a) || isDictTy (exprType a)) as]
    ++ [Method g (length (classAllSelIds cls) - 1 - i) v ts
       | Var g <- [h], ClassOpId cls _ <- [idDetails g], (_, d : rest@(_ : _)) <- [span isType as], Just v <- [bare d]
       , let ts = [t | Type t <- rest], length ts == length rest, Just i <- [elemIndex g (classAllSelIds cls)]]
  isType = \case Type _ -> True; _ -> False
  isOther (Alt c _ _) = c == DEFAULT
  bare = \case Var v -> Just v; Cast e _ -> bare e; Tick _ e -> bare e; _ -> Nothing

-- | Whether the expression passes this variable to something, or has a loop in
-- which it is free.
passes :: Var -> CoreExpr -> Bool
passes b = \case
  App f a -> isIt a || passes b f || passes b a
  Lam _ e -> passes b e
  Let (NonRec _ a) e -> passes b a || passes b e
  Let (Rec defs) e -> any ((b `elem`) . exprFreeVarsList . snd) defs || passes b e
  Case e _ _ alts -> passes b e || or [passes b x | Alt _ _ x <- alts]
  Cast e _ -> passes b e
  Tick _ e -> passes b e
  _ -> False
 where isIt = \case Var v -> v == b; Cast e _ -> isIt e; Tick _ e -> isIt e; _ -> False

erasedVar :: Var -> Bool
erasedVar v = isTyVar v || isCoVar v

node :: [String] -> String
node parts = "(" ++ unwords parts ++ ")"

-- | The type with synonyms and newtypes expanded; a newtype inside itself is
-- left as it is.
open :: [TyCon] -> Type -> ([TyCon], Type)
open seen t0 = case splitTyConApp_maybe t of
  Just (tc, args) | isNewTyCon tc, tc `notElem` seen, not (isClassTyCon tc), length args >= newTyConEtadArity tc -> open (tc : seen) (newTyConInstRhs tc args)
  _ -> (seen, t)
 where t = expandTypeSynonyms t0

ty :: Type -> String
ty = go []
 where
  go seen t0 = let (s, t) = open seen t0 in case t of
    TyVarTy v | isLiftedTypeKind (tyVarKind v) -> node ["v", var v]
              | otherwise -> no t
    ForAllTy (Bndr v _) a | isLiftedTypeKind (tyVarKind v) -> node ["all", var v, go s a]
                          | otherwise -> no t
    FunTy { ft_af = af, ft_arg = a, ft_res = b } -> node [if isInvisibleFunArg af then "=>" else "->", go s a, go s b]
    TyConApp tc args | isNewTyCon tc -> no t
                     | otherwise -> node ("c" : nameOf tc : map (go s) args)
    _ -> no t
  no t = node ["no", show (showSDocOneLine defaultSDocContext { sdocSuppressUniques = True } (ppr t))]

var :: Var -> String
var v = occNameString (occName v) ++ ".\1" ++ show (varUnique v) ++ "\1"

nameOf :: TyCon -> String
nameOf tc = maybe "" (\m -> printedAs m ++ ":") (nameModule_maybe (tyConName tc)) ++ occNameString (occName (tyConName tc))

-- | The type constructors of a type, with synonyms and newtypes expanded.
tyConsOf :: Type -> [TyCon]
tyConsOf = go []
 where
  go seen t0 = let (s, t) = open seen t0 in case t of
    ForAllTy _ a -> go s a
    FunTy { ft_arg = a, ft_res = b } -> go s a ++ go s b
    TyConApp tc args -> tc : concatMap (go s) args
    _ -> []

-- | The data types reached, except those that have a code in `codes.py`.
closure :: [TyCon] -> [TyCon] -> [TyCon]
closure done [] = reverse done
closure done (tc : rest)
  -- through an import of a .hs-boot file a module has a type without its
  -- constructors: the module that defines the type prints them
  | tc `elem` done || not (isAlgTyCon tc) || isAbstractTyCon tc || isNewTyCon tc && not (isClassTyCon tc) || nameOf tc `elem` coded = closure done rest
  | otherwise = closure (tc : done) (rest ++ concat [tyConsOf (scaledThing a) | dc <- tyConDataCons tc, a <- dataConOrigArgTys dc])
 where
  -- GHC's types with their modules: a program can define a type `List` or
  -- `Maybe` too, which is treated like any other data type
  coded = map ("GHC.Internal." ++) (["Bignum.Natural:Natural", "Bignum.Integer:Integer", "Word:Word8", "Maybe:Maybe", "Tuple:Unit", "Tuple:Tuple2"] ++ map ("Types:" ++) ["Int", "Bool", "List", "Char", "Type"])

dataType :: TyCon -> String
dataType tc = node ("data" : nameOf tc : node (map var (tyConTyVars tc)) : mapMaybe con (tyConDataCons tc))
 where
  con dc = Just (node [occNameString (occName (dataConName dc)), flag dc, node (map (ty . scaledThing) (fieldsOf dc))])
  -- including the superclasses, which `dataConOrigArgTys` leaves out
  oneField dc = isNewTyCon tc || length (fieldsOf dc) == 1
  fieldsOf dc | isVanillaDataCon dc || isClassTyCon tc = dataConInstArgTys dc (mkTyVarTys (tyConTyVars tc))
              | otherwise = []
  flag dc | isClassTyCon tc = if oneField dc then "unary" else "class"
          | not (isVanillaDataCon dc) = "existential"
          | any isMarkedStrict (dataConRepStrictness dc) || any isBanged (dataConImplBangs dc) = "strict"
          | otherwise = "plain"

-- | Replaces the uniques, which are enclosed in marks, by numbers in the order
-- of the text.
renumber :: Map.Map String Int -> String -> String
renumber seen s = case break (== '\1') s of
  (a, _ : b) | (u, _ : rest) <- break (== '\1') b -> case Map.lookup u seen of
    Just i -> a ++ show i ++ renumber seen rest
    Nothing -> a ++ show (Map.size seen) ++ renumber (Map.insert u (Map.size seen) seen) rest
  _ -> s
