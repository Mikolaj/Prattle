-- | insertSort :: (Ord a) => xs:List a -> (res :: List a, {v:_ | prop v = (Perm
-- xs res)}): the second part is evidence that the first is a permutation of
-- the argument.
-- The rules for evidence are those of `Ins` and `Perm` in the module; `isIns`
-- and `isPerm` check them. Each order of the list is a right answer, if its
-- evidence fits it.
-- fixed: insertSort: no drawn change has another order with fitting evidence
module ListISort_permProps where

import ListISort_perm
import Say

alike :: Eq a => List a -> List a -> Bool
alike Nil Nil = True
alike (Cons x xs) (Cons y ys) = x == y && alike xs ys
alike _ _ = False

-- | Whether this is evidence that the third list is the second one with the
-- element inserted.
isIns :: Eq a => a -> List a -> List a -> Ins a -> Bool
isIns m ns mns pf = case pf of
  Here m' ms -> m == m' && alike ns ms && alike mns (Cons m ms)
  There m' n ns' mns' p -> m == m' && alike ns (Cons n ns') && alike mns (Cons n mns') && isIns m ns' mns' p

-- | Whether this is evidence that the second list is a permutation of the
-- first.
isPerm :: Eq a => List a -> List a -> Perm a -> Bool
isPerm xs ys pf = case pf of
  NilPerm -> alike xs Nil && alike ys Nil
  ConsPerm m ms ns mns i p -> alike xs (Cons m ms) && alike ys mns && isIns m ns mns i && isPerm ms ns p

-- not proved: the kit supports only the laws of `Ord` as a premise about the instance, and this claim needs `x == x` to be `True` for every value x; the theorem is insertSort-perm of proofs/listisort_perm, stated with the rules of `Ins` and `Perm`, for every instance of `Ord` whose methods all have a value at each argument, without assuming any law
p_insertSort :: Ord a => List a -> Say
p_insertSort xs = case insertSort xs of (ys, pf) -> is (isPerm xs ys pf)
