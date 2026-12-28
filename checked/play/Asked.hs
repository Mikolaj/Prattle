{-# LANGUAGE GHC2024, UndecidableInstances #-}
-- | Records the calls that a property makes to the program, so that a customer
-- sees the calls behind a property that does not hold. play.sh wraps the
-- program in it.
module Asked (Calls (..), noting, takeAsked) where

import Data.IORef
import Some
import System.IO.Unsafe (unsafePerformIO)

{-# NOINLINE noted_ #-}
noted_ :: IORef [(String, String)]
noted_ = unsafePerformIO (newIORef [])

-- | The calls since the last use of this function, in their order, each with
-- its result. The texts are built only if they are used.
takeAsked :: IO [(String, String)]
takeAsked = reverse <$> readIORef noted_ <* writeIORef noted_ []

class Calls f where calls :: ShowS -> f -> f
instance (Some a, Calls f) => Calls (a -> f) where calls before f x = calls (before . showChar ' ' . shown 11 x) (f x)
instance {-# OVERLAPPABLE #-} Some r => Calls r where
  {-# NOINLINE calls #-}
  calls before r = unsafePerformIO (r <$ modifyIORef noted_ ((before "", shown 0 r "") :))

-- | The function with this name, which records each call.
noting :: Calls f => String -> f -> f
noting n = calls (showString n)
