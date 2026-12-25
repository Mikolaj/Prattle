-- | Runs a parser n times.
module Count (count) where

import Control.Monad.Trans.State.Strict (StateT (..))
import Numeric.Natural (Natural)

count :: Natural -> StateT [Natural] Maybe a -> StateT [Natural] Maybe [a]
count n p
  | n == 0 = pure []
  | otherwise = do
      x <- p
      xs <- count (n - 1) p
      pure (x : xs)
