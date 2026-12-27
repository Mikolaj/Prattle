-- | Functions whose files the loop without proofs once confused: `f'` got the
-- verdict of `f`, and two others have the same file.
module Primed where

f :: Int -> Int
f n = n + 1

f' :: Int -> Int
f' n = error (if n > 0 then "above" else "not above")

inTwo :: Int -> Int
inTwo n = n + 2

in_two :: Int -> Int
in_two n = n + 3
