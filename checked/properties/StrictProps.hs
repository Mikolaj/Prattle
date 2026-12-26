-- | What the functions of `Strict` are for: `flatten` and `numbers` as in
-- `GroupOf`; `share` puts the quotient beside a term, for a divisor that is
-- not 0; and `only` returns its first argument. That a constructor throws if
-- a field does cannot be the answer of a property and is not stated here.
-- free up to 17: only: where a `Let` is, which `content` does not show; any other change is refused by `p_onlyFirst` or `p_letsStay`, but at arguments that are seldom drawn
module StrictProps where

import Numeric.Natural (Natural)
import Say
import Strict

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

-- | Whether the first part of a pair is the quotient of these two, rounded
-- down.
isQuotient :: Natural -> Natural -> Term name -> Bool
isQuotient m n (Both (Number q) _) = q * n <= m && m < q * n + n
isQuotient _ _ _ = False

-- | The content of the second part of a pair.
beside :: (name -> Natural) -> Term name -> [Natural]
beside f (Both _ t) = content f (OfTerm t)
beside _ _ = []

-- | For each name and number outside of declarations, whether it is a number.
leaves :: Term name -> [Bool]
leaves (Name _) = [False]
leaves (Number _) = [True]
leaves (Let _ t) = leaves t
leaves (Both s t) = leaves s ++ leaves t

trues :: [Bool] -> Natural
trues [] = 0
trues (b : bs) = if b then 1 + trues bs else trues bs

p_flattenKeeps :: (name -> Natural) -> Term name -> Say
p_flattenKeeps f t = is (content f (OfTerm (flatten t)) == content f (OfTerm t))

p_flattenJoins :: Term name -> Say
p_flattenJoins t = is (lets (flatten t) == (if lets t <= 1 then lets t else lets t - 1))

-- | The divisor is any number except 0, for which there is no term.
p_shareQuotient :: Natural -> Natural -> Term name -> Say
p_shareQuotient m n t = is (isQuotient m (n + 1) (share m (n + 1) t))

p_shareKeeps :: (name -> Natural) -> Natural -> Natural -> Term name -> Say
p_shareKeeps f m n t = is (beside f (share m (n + 1) t) == content f (OfTerm t))

p_shareCounts :: Natural -> Natural -> Term name -> Say
p_shareCounts m n t = is (numbers (share m (n + 1) t) == 1 + numbers t)

p_onlyFirst :: (name -> Natural) -> Term name -> Term name -> Say
p_onlyFirst f s t = is (content f (OfTerm (only s t)) == content f (OfTerm s))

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

-- | `content` does not show either whether these two join any @Let@s.
-- not proved: not attempted yet
p_letsStay :: Natural -> Natural -> Term name -> Term name -> Say
p_letsStay m n s t = is (allLets (OfTerm (share m (n + 1) t)) == allLets (OfTerm t)) /\ is (allLets (OfTerm (only s t)) == allLets (OfTerm s))
