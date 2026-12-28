{-# LANGUAGE GHC2024, MagicHash, UnboxedTuples #-}
-- | What the functions of `Near1.hs` to `Near3.hs` may use, and the outcome of
-- a call.
module Lift (module X, endless, undefined, Out (..), Endless (..), outcome) where

import Control.Exception as X
import Data.Bits as X
import Data.Char as X
import Data.Int as X
import Data.Word as X
import Numeric.Natural as X
import Prelude hiding (undefined)

-- | Used instead of a call that does not terminate: a separate exception, so
-- that no test has to wait.
data Endless = Endless deriving Show
instance Exception Endless
newtype Undefined = Undefined () deriving Show
instance Exception Undefined

endless, undefined :: a
endless = throw Endless
undefined = throw (Undefined ())
{-# NOINLINE endless #-}
{-# NOINLINE undefined #-}

-- | A value, or that it throws, or that it does not terminate. Which exception
-- it is does not count.
outcome :: (a -> String) -> a -> IO String
outcome s x = try (evaluate (let t = s x in foldr seq t t)) >>= \case
  Right t -> pure t
  Left e | Just Endless <- fromException e -> pure "endless" | otherwise -> pure "throws"

class Out a where out :: a -> IO String
instance Out Int where out = outcome show
instance Out Word where out = outcome show
instance Out Char where out = outcome show
instance Out Bool where out = outcome show
instance Out Ordering where out = outcome show
instance Out Integer where out = outcome show
instance Out Natural where out = outcome show
instance Out Int8 where out = outcome show
instance Out Int16 where out = outcome show
instance Out Int32 where out = outcome show
instance Out Int64 where out = outcome show
instance Out Word8 where out = outcome show
instance Out Word16 where out = outcome show
instance Out Word32 where out = outcome show
instance Out Word64 where out = outcome show
instance Out () where out = outcome show
instance (Out a, Out b) => Out (a, b) where
  out p = outcome (\(_, _) -> "pair") p >>= \case { "pair" -> do { a <- out (fst p); b <- out (snd p); pure ("(" ++ a ++ ", " ++ b ++ ")") }; r -> pure r }
instance Out a => Out [a] where
  out l = outcome (\case { [] -> "[]"; _ -> ":" }) l >>= \case { ":" -> do { a <- out (head l); b <- out (tail l); pure (a ++ " : " ++ b) }; r -> pure r }
