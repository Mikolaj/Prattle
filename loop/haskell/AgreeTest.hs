{-# LANGUAGE GHC2024 #-}
-- | What `Agree.hs` reports for pairs of functions whose difference is known;
-- `check.agree` runs it, through `loop/ghc.sh`.
module AgreeTest (comparisons, claims) where

import Agree
import Control.Concurrent (threadDelay)
import Numeric.Natural (Natural)
import Say (Say)
import System.IO.Unsafe (unsafePerformIO)
import Tries (naturals)

comparisons :: [(String, Compared)]
comparisons =
  [ ("equal", with (`div` 2) (`div` 2)), ("other", with (`div` 2) (`div` 3)), ("weaker", with (+ 1) (\n -> if n > 2 then error "" else n + 1))
  , ("without_end", with endless endless), ("value_without_end", with endless (const 0))
  , ("late", with (+ 1) (\n -> if n == 2 then unsafePerformIO (threadDelay 2000000) `seq` 3 else n + 1)) ]
  where with his ours = compared naturals (\n -> (his n, ours n))

-- | Like a loop of GHC that terminates only for some arguments.
endless :: Natural -> Natural
endless n = if n > 1 then 0 else endless n

claims :: [(String, Say)]
claims = []
