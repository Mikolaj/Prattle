{-# LANGUAGE GHC2024 #-}
-- | The vocabulary of claims: an ordinary library, run by GHC unchanged and
-- linked by Prattle like any other. It defines no class, no recursive or
-- parametrized type and no existential, since the kit refuses those.
module Say where

import Numeric.Natural (Natural)
import Said (labelled, premise, skipped, told)

data Verdict = No | Unknown | Yes

-- | Maps the effort to the answer. A claim made with what this module exports
-- never takes back a No or a Yes at a higher effort. A function written by
-- hand might, and then `every` can miss it: a No at effort 0 only is never
-- found.
type Say = Natural -> Verdict

-- | Maps a place to a value, or to nothing. There is no promise that every
-- value has a place.
type Tries a = Natural -> Maybe a

is :: Bool -> Say
is b _ = told (if b then Yes else No)

infixr 3 /\
infixr 2 \/
infixr 1 ==>
infixr 0 .:

(/\), (\/), (==>) :: Say -> Say -> Say
(s /\ t) n = case s n of
  No -> No
  Yes -> t n
  Unknown -> case t n of No -> No; _ -> Unknown
(s \/ t) n = case s n of
  Yes -> Yes
  No -> t n
  Unknown -> case t n of Yes -> Yes; _ -> Unknown
(s ==> t) n = case premise saysYes (s n) of
  No -> Yes
  Yes -> t n
  Unknown -> case t n of Yes -> Yes; _ -> Unknown

-- | The claim for all values of the type; the tries are a hint. The answer is
-- never Yes.
every :: Tries a -> (a -> Say) -> Say
every tries f n = go n
  where
    go k
      | k == 0 = Unknown
      | otherwise = case tries (k - 1) of
          Nothing -> go (k - 1)
          Just x -> case f x n of No -> No; _ -> go (k - 1)

-- | The claim for some value of the type; the tries are a hint. The answer is
-- never No.
some :: Tries a -> (a -> Say) -> Say
some tries f n = go n
  where
    go k
      | k == 0 = Unknown
      | otherwise = case tries (k - 1) of
          Nothing -> go (k - 1)
          Just x -> case f x n of Yes -> Yes; _ -> go (k - 1)

-- | The claim for all, or for some, of the members of this list. The answer can
-- be No as well as Yes.
--
-- @each@ is @f x /\ each xs f@ written out: the kit proves no function that
-- passes itself to another one, as this would to @/\@.
each, oneOf :: [a] -> (a -> Say) -> Say
each [] _ _ = Yes
each (x : xs) f n = case f x n of
  No -> No
  Yes -> each xs f n
  Unknown -> case each xs f n of No -> No; _ -> Unknown
oneOf [] _ = is False
oneOf (x : xs) f = f x \/ oneOf xs f

-- | The English for a part, and the values that it is about: the runner prints
-- it with a No, AnTT drops it.
(.:) :: String -> Say -> Say
(english .: s) n = labelled isNo english (s n)

-- | A claim that is tested only where this test holds, since a run takes too
-- long elsewhere. It is still claimed for all values: Prattle drops the test,
-- so a proof is of the claim without it. A limit that is only for the tests,
-- but is written with `==>`, would make the claim weaker. A part beside it,
-- such as `t` in `tested ok s /\ t`, is tested everywhere.
tested :: Bool -> Say -> Say
tested ok s n = skipped Unknown ok (s n)

isNo, saysYes :: Verdict -> Bool
isNo v = case v of No -> True; _ -> False
saysYes v = case v of Yes -> True; _ -> False

-- | Turns any function into one that meets a test; @spare@ has to meet it.
meeting :: (a -> b -> Bool) -> (a -> b) -> (a -> b) -> (a -> b)
meeting ok spare g x = if ok x (g x) then g x else spare x

-- | A claim inside a program. Where the claim is proved, this is @x@.
claimed :: Natural -> Say -> a -> a
claimed n s x = case s n of No -> error "refuted claim"; _ -> x

-- ---- hints: each lists all values of its type, if the hints for its parts do

naturals :: Tries Natural
naturals = Just

-- | The members of this list, for a hint that depends on earlier values.
among :: [a] -> Tries a
among [] _ = Nothing
among (x : xs) k = if k == 0 then Just x else among xs (k - 1)

-- | A place is split into two numbers, made of its even and of its odd binary
-- digits.
pairs :: Tries a -> Tries b -> Tries (a, b)
pairs as bs k = case split k of (i, j) -> (,) <$> as i <*> bs j

lists :: Tries a -> Tries [a]
lists as k
  | k == 0 = Just []
  | otherwise = case split (k - 1) of (i, j) -> (:) <$> as i <*> lists as j

split :: Natural -> (Natural, Natural)
split k
  | k == 0 = (0, 0)
  | otherwise = case split (k `div` 2) of (i, j) -> (2 * j + k `mod` 2, i)
