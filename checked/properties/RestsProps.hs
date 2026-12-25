-- | What `times` is for: it applies the function as often as the number says,
-- each time to what the application before left. m + n times is m times and
-- then n times, once is the function, and 0 times changes nothing; these
-- determine one function.
-- no answer: times: no small input gives a short value within the time limit, since one of its arguments is a function
module RestsProps where

import Data.Word (Word8)
import Numeric.Natural (Natural)
import Rests (times)
import Say

-- not proved: there is a draft, but AnTT has not checked it
p_timesOnce :: ([Word8] -> Maybe (Bool, [Word8])) -> [Word8] -> Say
p_timesOnce f xs = case times 1 f xs of
  Just ys -> case f xs of { Just (_, zs) -> is (ys == zs); Nothing -> is False }
  Nothing -> case f xs of { Just _ -> is False; Nothing -> is True }

-- not proved: there is a draft, but AnTT has not checked it
p_timesSum :: Natural -> Natural -> ([Word8] -> Maybe (Bool, [Word8])) -> [Word8] -> Say
p_timesSum m n f xs = tested (m + n < 1000) $ case times m f xs of
  Just ys -> case times (m + n) f xs of
    Just zs -> case times n f ys of { Just us -> is (us == zs); Nothing -> is False }
    Nothing -> case times n f ys of { Just _ -> is False; Nothing -> is True }
  Nothing -> case times (m + n) f xs of { Just _ -> is False; Nothing -> is True }

-- not proved: there is a draft, but AnTT has not checked it
p_timesNone :: ([Word8] -> Maybe (Bool, [Word8])) -> [Word8] -> Say
p_timesNone f xs = case times 0 f xs of { Just ys -> is (ys == xs); Nothing -> is False }
