-- | The two sides of a law of `Ackermann.hs` that Liquid Haskell proves there,
-- each as a function, so that a theorem can be about the Core of both:
-- `lemma3_gen :: n:Nat -> x:Nat -> y:{Nat | x < y} -> { ack n x < ack n y }`
module AckermannSides where

import Ackermann

lemma3_gen_left, lemma3_gen_right :: Int -> Int -> Int -> Int
lemma3_gen_left n x _ = ack n x
lemma3_gen_right n _ y = ack n y
