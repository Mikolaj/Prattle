-- | What the functions on terms are for. `after` has what both lists of
-- declarations have, in their order. `flatten` joins the two @Let@s that a
-- term begins with and no others, and keeps the contents of the term in their
-- order. `numbers` counts the numbers outside of declarations. A property
-- distinguishes names by a function that gives a number for each; it may be
-- any function.
-- free up to 51: after: what `content` does not show, such as whether a declared term is in a `Let` without declarations; any other change is refused by `p_afterKeeps`, but at arguments that are seldom drawn
module GroupOfProps where

import GroupOf
import Numeric.Natural (Natural)
import Say

data Part name = OfTerm (Term name) | OfDecls (Decls name)

-- | All names, numbers, pairs and declarations in a term or in declarations, in
-- their order, each with a mark for its kind. The result does not show where
-- a @Let@ is or which of its lists has a declaration.
content :: (name -> Natural) -> Part name -> [Natural]
content f (OfTerm (Name x)) = [0, f x]
content _ (OfTerm (Number n)) = [1, n]
content f (OfTerm (Let ds t)) = content f (OfDecls ds) ++ content f (OfTerm t)
content f (OfTerm (Both s t)) = 2 : content f (OfTerm s) ++ content f (OfTerm t)
content _ (OfDecls None) = []
content f (OfDecls (Decl x t ds)) = 3 : f x : content f (OfTerm t) ++ content f (OfDecls ds)

-- | The number of @Let@s that a term begins with.
lets :: Term name -> Natural
lets (Let _ t) = 1 + lets t
lets _ = 0

-- | For each name and number outside of declarations, whether it is a number.
leaves :: Term name -> [Bool]
leaves (Name _) = [False]
leaves (Number _) = [True]
leaves (Let _ t) = leaves t
leaves (Both s t) = leaves s ++ leaves t

trues :: [Bool] -> Natural
trues [] = 0
trues (b : bs) = if b then 1 + trues bs else trues bs

p_afterKeeps :: (name -> Natural) -> Decls name -> Decls name -> Say
p_afterKeeps f ds es = is (content f (OfDecls (after ds es)) == content f (OfDecls ds) ++ content f (OfDecls es))

p_flattenKeeps :: (name -> Natural) -> Term name -> Say
p_flattenKeeps f t = is (content f (OfTerm (flatten t)) == content f (OfTerm t))

p_flattenJoins :: Term name -> Say
p_flattenJoins t = is (lets (flatten t) == (if lets t <= 1 then lets t else lets t - 1))

p_numbersCount :: Term name -> Say
p_numbersCount t = is (numbers t == trues (leaves t))

-- | The number of all @Let@s, including those inside of declarations and pairs.
allLets :: Part name -> Natural
allLets (OfTerm (Let ds t)) = 1 + allLets (OfDecls ds) + allLets (OfTerm t)
allLets (OfTerm (Both s t)) = allLets (OfTerm s) + allLets (OfTerm t)
allLets (OfTerm _) = 0
allLets (OfDecls None) = 0
allLets (OfDecls (Decl _ t ds)) = allLets (OfTerm t) + allLets (OfDecls ds)

-- | `content` and `lets` do not show whether @Let@s further inside were joined
-- too.
-- not proved: not attempted yet
p_flattenOnce :: Term name -> Say
p_flattenOnce t = is (allLets (OfTerm (flatten t)) + (if lets t >= 2 then 1 else 0) == allLets (OfTerm t))

-- | The first two are joined, whatever comes after them.
-- not proved: not attempted yet
p_flattenFirst :: (name -> Natural) -> Decls name -> Decls name -> Term name -> Say
p_flattenFirst f ds es t = case flatten (Let ds (Let es t)) of
  Let gs _ -> is (content f (OfDecls gs) == content f (OfDecls ds) ++ content f (OfDecls es))
  _ -> is False
