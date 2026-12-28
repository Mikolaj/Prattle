-- | The two sides of a law of `CorrectCompilers.hs` that Liquid Haskell proves
-- there, each as a function, so that a theorem can be about the Core of both:
-- `generalizedCorrectnessP' :: e:Expr -> s:Stack -> c:Code -> { exec (compApp e
-- c) s = exec c (cons (eval e) s) }`
module CorrectCompilersSides where

import CorrectCompilers

generalizedCorrectnessP'_left, generalizedCorrectnessP'_right :: Expr -> Stack -> Code -> Maybe Stack
generalizedCorrectnessP'_left e s c = exec (compApp e c) s
generalizedCorrectnessP'_right e s c = exec c (eval e : s)
