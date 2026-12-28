-- | The code of an expression leaves its value on the stack, as Liquid Haskell
-- proves: `generalizedCorrectnessP'`, see CorrectCompilersSides.hs. GHC's
-- `Int` wraps around, and the claim still holds.
module CorrectCompilersProps where

import CorrectCompilers
import CorrectCompilersSides
import Say

p_generalizedCorrectnessP' :: Expr -> Stack -> Code -> Say
p_generalizedCorrectnessP' e s c = is (generalizedCorrectnessP'_left e s c == generalizedCorrectnessP'_right e s c)
