{-# LANGUAGE CPP #-}
-- | A GHC plugin that prints the Core of a module as AnTT data, with types
-- and coercions erased. It runs after GHC's simple optimiser and before
-- every other pass, so it prints the text that @-ddump-ds@ shows. It refuses
-- everything for which it has no form.
--
-- Option: the folder to write to. @M.core@ has the module M, one definition a
-- line, as @name = expression@, where a name of a top-level binding is written
-- @\<occurrence name>@. @M.types@ has the types of the same names, those of
-- their local loops with the variables free in them, and the data types that
-- these types use ('PrintTypes'); `shapes.py` and `skeleton.py` read it, and
-- nothing in it is trusted. @M.fields@ and @wired-in@ are for the checks of
-- `make.sh` and `Link.hs` ('PrintFields').
--
-- This printer is written by hand and cannot be generated, since the form of
-- each kind of Core expression is a decision about the machine.
module PrintCore (plugin) where

import qualified Data.ByteString.Char8 as Bytes
import Data.Char (ord)
import Data.List (elemIndex, find, group, isPrefixOf, mapAccumL, partition, sort, tails)
import Data.Maybe (fromJust)
import GHC.Builtin.PrimOps (PrimOp (..))
import GHC.Builtin.Types.Prim (alphaTyVar)
import GHC.Core.Class (classAllSelIds, classKey, classTyCon)
import GHC.Core.Predicate (isCoVarType)
import GHC.Core.TyCo.Rep (scaledThing)
import GHC.Platform (platformWordSizeInBits)
import GHC.Plugins
import GHC.Utils.Encoding (utf8DecodeByteString)
import PrintFields (printFields, wiredIn)
import PrintTypes (printTypes)
-- where GHC has these names, from the newest version to the oldest
#if __GLASGOW_HASKELL__ >= 1000
import GHC.Builtin.KnownKeys (dataToTagClassKey, hasKey, unpackCStringUtf8IdKey)
#else
import GHC.Builtin.Names (dataToTagClassKey, hasKey, unpackCStringUtf8IdKey)
#endif

plugin :: Plugin
plugin = defaultPlugin
  { installCoreToDos = \opts todos -> pure (afterSimpleOptimiser (CoreDoPluginPass "print Core" (printCore opts)) todos)
  , pluginRecompile = \_ -> pure ForceRecompile }

-- | GHC calls its simple optimiser ('simpleOptPgm') with its own
-- options. From 10.1 on it does this in the pass 'CoreDesugarOpt', the
-- first one of every compilation (@getCoreToDo@ and @desugarOpt@ in
-- @GHC/Core/Opt/Pipeline.hs@). Up to 9.14 it does this before a plugin gets
-- the module (@deSugar@ in @GHC/HsToCore.hs@), and then the pass is not in
-- the list. So the same form is printed with every version, and the options
-- are GHC's.
afterSimpleOptimiser :: CoreToDo -> [CoreToDo] -> [CoreToDo]
afterSimpleOptimiser new todos = case break (\case CoreDesugarOpt -> True; _ -> False) todos of
  (before, pass : rest) -> before ++ pass : new : rest
#if __GLASGOW_HASKELL__ >= 1000
  (_, []) -> panic "PrintCore: GHC's list of passes does not begin with the simple optimiser"
#else
  (_, []) -> new : todos
#endif

printCore :: [CommandLineOption] -> ModGuts -> CoreM ModGuts
printCore [folder] guts = do
  bits <- platformWordSizeInBits . targetPlatform <$> getDynFlags
  -- 'inside' contains the bounds of an `Int#` and a `Word#` as numbers
  if bits == 64 then pure () else panic "PrintCore: a machine whose words do not have 64 bits"
  let tops = flattenBinds (mg_binds guts)
      -- the names that other modules and `Link.hs` can use come before those
      -- that GHC generated, one of which is `:Main:main`
      (sayable, made) = partition ((== Just (mg_module guts)) . nameModule_maybe . varName) (map fst tops)
      -- Two of them may have the same spelling, such as the field x of two
      -- records. Another module says `M:x` for both, so neither is printed as
      -- x, and `Link.hs` stops at `M:x`, which nothing defines.
      alike = [ n | n : _ : _ <- group (sort (map (occNameString . occName) sayable)) ]
      names = mkVarEnv (snd (mapAccumL number alike (sayable ++ made)))
      textOf env a = let body = expr names env a in maybe body (const "refused") (refusal body)
      file = folder ++ "/" ++ moduleNameString (moduleName (mg_module guts))
      -- a definition that contains something without a form is refused as a
      -- whole, and `Link.hs` stops if it is reached. Its text comes after the
      -- reason, since it may be the original of a cut, and a change of it has
      -- to be visible.
      shown = [ maybe body (\why -> "refused " ++ why ++ " " ++ body) (refusal body) | (_, e) <- tops, body <- [expr names [] e] ]
  liftIO $ writeFile (file ++ ".types") $ printTypes (topName names) textOf tops
  liftIO $ writeFile (file ++ ".fields") $ printFields (mg_tcs guts) (map snd tops)
  liftIO $ writeFile (folder ++ "/wired-in") wiredIn
  liftIO $ writeFile (file ++ ".core") $ unlines [ topName names b ++ " = " ++ line | ((b, _), line) <- zip tops shown ]
  pure guts
 where
  -- a name that is in `seen` gets a number, from 2 on
  number :: [String] -> Var -> ([String], (Var, String))
  number seen v =
    let name = occNameString (occName v)
        n = length (filter (== name) seen)
    in (name : seen, (v, if n == 0 then name else name ++ "_" ++ show (n + 1)))
printCore _ _ = panic "PrintCore: give one folder"

-- | The names of the top-level bindings of the module.
type Names = VarEnv String

topName :: Names -> Var -> String
topName names v = case (lookupVarEnv names v, nameModule_maybe (varName v)) of
  (Just name, _) -> '`' : name
  -- a name of another module, after that module: `Link.hs` finds it there
  (Nothing, Just m) -> '`' : moduleNameString (moduleName m) ++ elsewhere m ++ ":" ++ occNameString (occName v)
  -- it would be mistaken for a definition of this module with the same spelling
  (Nothing, Nothing) -> refuse "variable that is neither in scope nor of a module," (ppr v)

-- | The packages that are printed (`make.sh`), and the program. A name from
-- another package includes the name of the package, so that it is not
-- mistaken for a name in a module of the program that has the same module
-- name: `Link.hs` then has no module of that name.
elsewhere :: Module -> String
elsewhere m
  | package `elem` ["main", "ghc-internal", "ghc-prim", "ghc-bignum", "transformers"] = ""
  | otherwise = '@' : package
 where
  package = name (unitString (moduleUnit m))
  -- without its version and the hash of a build
  name = \case { '-' : r | isVersion (takeWhile (/= '-') r) -> ""; c : r -> c : name r; "" -> "" }
  isVersion s = s /= "" && all (`elem` "0123456789.") s

-- | The variables in scope, the innermost first, and an expression. Every
-- result is an atom or is in parentheses.
expr :: Names -> [Var] -> CoreExpr -> String
expr names env = \case
  Var v
    | Just i <- elemIndex v env -> node "var" [show i]
    | otherwise -> global names v
  Lit (LitNumber LitNumInt n) -> node "lit_int" [signed n]
  -- an `Integer` or a `Natural` is one value for the machine, not a constructor
  -- with a field
  App (Var v) (Lit (LitNumber _ n))
    | is integerISDataCon v || is integerIPDataCon v -> node "lit_whole" [signed n]
    | is integerINDataCon v -> node "lit_whole" [signed (negate n)]
    | is naturalNSDataCon v || is naturalNBDataCon v -> node "lit" [show n]
  Lit (LitNumber t n) | n >= 0, t `elem` unsigned -> node "lit" [show n]
  -- a `Char#` is the number of the character
  Lit (LitChar c) -> node "lit" [show (ord c)]
  App (Var v) (Lit (LitString s))
    | v `hasKey` unpackCStringUtf8IdKey -> string (utf8DecodeByteString s)
  -- a string literal in memory is the list of its bytes, as characters:
  -- `unpackCString#` is then the identity (cuts.core)
  Lit (LitString s) | all (/= '\0') (Bytes.unpack s) -> string (Bytes.unpack s)
  Lit l -> refuse "literal" (ppr l)
  e@(App _ _) | Just d <- atType e -> d
              -- the value that is thrown is dropped, since the machine has one
              -- exception; the other functions are the desugarer's calls for a
              -- missing pattern
              | (Var v, args) <- collectArgs e, throws v, [_] <- filter (not . erased) args -> "raise"
  App f a | erased a -> expr names env f
          -- Core may pass an argument of an unlifted type as an expression;
          -- GHC evaluates it before the call. Here a `case` does this, and the
          -- function is under the variable that the `case` binds.
          | strict a -> node "case" [expr names env a, node "other" [node "app" [expr names (unused : env) f, node "var" ["0"]], "no_alt"]]
          | otherwise -> node "app" [expr names env f, expr names env a]
  Lam b e | isErased b -> expr names env e
          | otherwise -> node "lam" [expr names (b : env) e]
  Let (NonRec b a) e
    | isErased b -> expr names env e
    | strict a -> node "case" [expr names env a, node "other" [expr names (b : env) e, "no_alt"]]
    | otherwise -> node "bind" [expr names env a, expr names (b : env) e]
  Let (Rec defs) e ->
    let env' = map fst defs ++ env
    in node "letrec" [list "def" "no_def" [[expr names env' a] | (_, a) <- defs], expr names env' e]
  Case e b _ alts
   | any (\(Alt c _ _) -> case c of DataAlt dc -> big dc; _ -> False) alts ->
      node "case" [expr names env e, node "other" [inside names (b : env) alts, "no_alt"]]
   | otherwise ->
    let (others, those) = partition (\(Alt c _ _) -> c == DEFAULT) alts
    in node "case" [expr names env e, list "" "no_alt" (map (alt names (b : env)) (those ++ others))]
  Cast e _ -> expr names env e
  Tick _ e -> expr names env e
  e -> refuse "expression" (ppr e)
 where
  strict a = not (exprIsTrivial a) && mightBeUnliftedType (exprType a)
  string = foldr (\c rest -> "(app (app (con 1) (app (con 0) (lit " ++ show (ord c) ++ "))) " ++ rest ++ ")") "(con 0)"

-- | A variable that the text binds and that GHC's Core does not have. No
-- expression may refer to it, so it is a type variable: `mkWildValBinder`
-- gives the same variable that GHC binds to the value of a `case`, and after
-- the simple optimiser an expression can refer to that one too.
unused :: Var
unused = alphaTyVar

signed :: Integer -> String
signed n = if n >= 0 then node "pos" [show n] else node "negsuc" [show (-1 - n)]

-- | The types of literals that are natural numbers in the machine.
unsigned :: [LitNumType]
unsigned = [LitNumBigNat, LitNumWord, LitNumWord64]

-- | The functions that throw. A name of GHC is recognized here by GHC's
-- identity for it, never by its spelling, which a program may use too.
throws :: Var -> Bool
throws v = isPrimOpId_maybe v == Just RaiseOp
  || v `elem` [pAT_ERROR_ID, nO_METHOD_BINDING_ERROR_ID, nON_EXHAUSTIVE_GUARDS_ERROR_ID, rEC_CON_ERROR_ID, rEC_SEL_ERROR_ID]

-- | The class method `dataToTag#`, the two primitive operations with the same
-- result, and the one for the inverse.
toTagMethod, toTag, fromTag :: Var -> Bool
toTagMethod v = case idDetails v of ClassOpId cls _ -> classKey cls == dataToTagClassKey; _ -> False
toTag v = isPrimOpId_maybe v `elem` map Just [DataToTagSmallOp, DataToTagLargeOp]
fromTag v = isPrimOpId_maybe v == Just TagToEnumOp

-- | The alternatives of a `case` on an evaluated `Integer` or `Natural`,
-- which is the innermost variable. The size of the number determines GHC's
-- constructor, by the invariants given with `data Integer` and `data
-- Natural`: `IS` and `NS` are for numbers that fit into 64 bits.
inside :: Names -> [Var] -> [CoreAlt] -> String
inside names env0 alts
  | any has [naturalNSDataCon, naturalNBDataCon] =
      by (\n -> node "op" ["lt", n, node "lit" [show (2 ^ (64 :: Int) :: Integer)]]) (branch naturalNSDataCon id) (branch naturalNBDataCon id) 0 env0
  | otherwise =
      by (\n -> node "op" ["lt", n, whole (-(2 ^ (63 :: Int)))]) (branch integerINDataCon (\n -> number (node "op" ["monus", whole 0, n])))
        (by (\n -> node "op" ["lt", whole (2 ^ (63 :: Int) - 1), n]) (branch integerIPDataCon number)
          (branch integerISDataCon (\n -> node "op" ["add", node "lit_int" [signed 0], n]))) 0 env0
 where
  has dc = any (\(Alt c _ _) -> c == DataAlt dc) alts
  whole n = node "lit_whole" [signed n]
  number n = node "op" ["add", node "lit" ["0"], n]
  -- each function takes how many variables were bound since the number, and the
  -- variables
  by :: (String -> String) -> (Int -> [Var] -> String) -> (Int -> [Var] -> String) -> Int -> [Var] -> String
  by test yes no k env = node "case" [test (node "var" [show k]), node "alt" ["0", no (k + 1) env', node "alt" ["1", yes (k + 1) env', "no_alt"]]]
   where env' = unused : env
  branch :: DataCon -> (String -> String) -> Int -> [Var] -> String
  branch dc field k env = case find (\(Alt c _ _) -> c == DataAlt dc) alts of
    Just (Alt _ bs e) -> node "case" [field (node "var" [show k]), node "other" [expr names (bs ++ env) e, "no_alt"]]
    Nothing -> case find (\(Alt c _ _) -> c == DEFAULT) alts of
      Just (Alt _ _ e) -> expr names env e
      Nothing -> "raise"

is :: DataCon -> Var -> Bool
is dc v = isDataConWorkId_maybe v == Just dc

-- | GHC's constructors of `Integer` and `Natural`, which the machine does not
-- have.
big :: DataCon -> Bool
big dc = dc `elem` [integerISDataCon, integerIPDataCon, integerINDataCon, naturalNSDataCon, naturalNBDataCon]

-- | The two operations whose meaning depends on the type at which they are
-- used, each as a function: from a value to the place of its constructor
-- (without the dictionary), and back.
atType :: CoreExpr -> Maybe String
atType e = case collectArgs e of
  -- the class method has its dictionary as an argument, and the two primitive
  -- operations have none
  (Var v, Type _ : Type t : rest) | toTagMethod v && length rest == 1 || toTag v && null rest, Just cons <- constructors t ->
    Just (function [["alt", show i, node "lit_int" [node "pos" [show i]]] | i <- cons])
  (Var v, [Type t]) | fromTag v, Just cons <- constructors t ->
    Just (function [["alt_lit", show i, node "con" [show i]] | i <- cons])
  _ -> Nothing
 where
  constructors t = map tag . tyConDataCons <$> (tyConAppTyCon_maybe t >>= \c -> if null (tyConDataCons c) then Nothing else Just c)
  function alts = node "lam" [node "case" [node "var" ["0"], list "" "no_alt" alts]]

alt :: Names -> [Var] -> CoreAlt -> [String]
alt names env (Alt c bs e) = case c of
  DataAlt dc -> ["alt", show (tag dc), expr names (reverse (filter (not . isErased) bs) ++ env) e]
  LitAlt (LitNumber t n) | n >= 0, t `elem` LitNumInt : unsigned -> ["alt_lit", show n, expr names env e]
  LitAlt (LitChar x) -> ["alt_lit", show (ord x), expr names env e]
  LitAlt l -> [refuse "pattern" (ppr l), expr names env e]
  DEFAULT -> ["other", expr names env e]

-- | A list as nested nodes, where each element adds its fields before the rest.
list :: String -> String -> [[String]] -> String
list con end = foldr (\fields rest -> node con (fields ++ [rest])) end

node :: String -> [String] -> String
node con parts = "(" ++ unwords (filter (not . null) (con : parts)) ++ ")"

erased :: CoreExpr -> Bool
erased = \case Type _ -> True; Coercion _ -> True; _ -> False

isErased :: Var -> Bool
isErased v = isTyVar v || isCoVar v

tag :: DataCon -> Int
tag dc = dataConTag dc - fIRST_TAG

global :: Names -> Var -> String
global names v = case idDetails v of
  DataConWorkId dc
    -- for an `Int#`, the `Integer` with that value
    | dc == integerISDataCon -> "(lam (op add (lit_whole (pos 0)) (var 0)))"
    | dc `elem` [naturalNSDataCon, naturalNBDataCon] -> identity
    | dc == integerIPDataCon -> "(lam (op add (lit_whole (pos 0)) (var 0)))"
    | dc == integerINDataCon -> "(lam (op monus (lit_whole (pos 0)) (op add (lit_whole (pos 0)) (var 0))))"
    | isNewTyCon (dataConTyCon dc) || isUnaryClassTyCon (dataConTyCon dc) -> identity
    -- a worker evaluates its strict fields: Note [Strict fields in Core]
    | any isMarkedStrict (dataConRepStrictness dc) -> strictly (tag dc) (marks dc)
    | otherwise -> node "con" [show (tag dc)]
  DataConWrapId _ | Just e <- maybeUnfoldingTemplate (realIdUnfolding v) -> expr names [] e
  -- a method, or a superclass, is a field of the dictionary
  ClassOpId cls _
    | isUnaryClassTyCon (classTyCon cls) || isNewTyCon (classTyCon cls) -> identity
    | [dc] <- tyConDataCons (classTyCon cls)
    , selectors <- classAllSelIds cls
    , Just i <- elemIndex v selectors
    , length selectors == length (dataConRepArgTys dc) ->
        node "field" [show (length selectors - 1 - i), "{- " ++ occNameString (occName v) ++ " -}"]
  FCallId _ -> refuse "foreign call" empty
  _ | toTagMethod v || toTag v || fromTag v -> refuse "use without its type of" (ppr v)
    | otherwise -> topName names v
 where
  identity = "(lam (var 0))"
  -- a type equality is a field in GHC and is not an argument here
  marks dc = [isMarkedStrict m | (m, t) <- zip (dataConRepStrictness dc) (dataConRepArgTys dc), not (isCoVarType (scaledThing t))]

-- | A constructor that evaluates the marked fields: a function of all fields,
-- with a `case` for each marked one, the first one outermost.
strictly :: Int -> [Bool] -> String
strictly k marks = foldr (\_ e -> node "lam" [e]) (go (zip [0 ..] marks) (reverse [0 .. length marks - 1])) marks
 where
  -- `at` has for each variable, the innermost first, the field whose value it
  -- has
  go :: [(Int, Bool)] -> [Int] -> String
  go ((i, True) : rest) at = node "case" [value at i, node "other" [go rest (i : at), "no_alt"]]
  go ((_, False) : rest) at = go rest at
  go [] at = foldl (\f i -> node "app" [f, value at i]) (node "con" [show k]) [0 .. length marks - 1]
  value at i = node "var" [show (fromJust (elemIndex i at))]

-- | The text that is printed for a form that the machine does not have. It
-- leaves out the version of GHC, which a 'panic' would add.
refuse :: String -> SDoc -> String
refuse what doc = "(refused " ++ show ("PrintCore: no form for the " ++ what ++ " " ++ showSDocUnsafe doc) ++ ")"

-- | The reason of the first refusal in a text, as a string literal. A string of
-- the program is printed as numbers and cannot look like one.
refusal :: String -> Maybe String
refusal body = case [ drop 9 t | t <- tails body, "(refused " `isPrefixOf` t ] of
  t : _ -> Just (fst (head' (lex t)))
  [] -> Nothing
 where
  head' = \case { x : _ -> x; [] -> ("", "") }
