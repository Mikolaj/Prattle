-- | Functions with names that look like something else: a comment, a
-- constructor, words that the machine reserves.
module Lookalike where

infixl 5 -->, |--, +:, ?.

(-->), (|--), (+:), (?.), missing, raise, program, letrec, lam, z, dot :: Int -> Int -> Int
a --> b = a * 10 + b
a |-- b = a * 20 + b
a +: b = a * 30 + b
a ?. b = a * 40 + b
missing a b = a * 50 + b
raise a b = a * 60 + b
program a b = a * 70 + b
letrec a b = a * 80 + b
lam a b = a * 90 + b
z a b = a * 100 + b
dot a b = a * 110 + b

data Raise = Raise | Lam :-- Int | Unfinished Int
data Lam = Lam Int

each_lookalike :: [Int]
each_lookalike =
  [ 1 --> 2, 1 |-- 2, 1 +: 2, 1 ?. 2, missing 1 2, raise 1 2, program 1 2, letrec 1 2, lam 1 2, z 1 2, dot 1 2
  , of' Raise, of' (Lam 3 :-- 4), of' (Unfinished 5) ]
 where { of' r = case r of { Raise -> 0; Lam m :-- n -> m * 10 + n; Unfinished n -> n } }
