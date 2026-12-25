-- | What `walk` is for: each place is the one after the place before it, all
-- are on the road, and it ends only where the next one is not. Together these
-- determine the result for `strides`, steps of one length; `p_anyRoad` says
-- it for any function.
-- no answer: walk: no small input gives a short value within the time limit, since one of its arguments is a function
module WalkProps where

import Data.Word (Word8)
import Say
import Walk

-- | Steps of one length, 1 to 256: such a walk terminates.
strides :: Word8 -> Int -> [Int]
strides step from = walk (\x -> x + stride step) from

stride :: Word8 -> Int
stride step = 1 + fromIntegral step

onRoad :: Int -> Bool
onRoad x = 0 <= x && x <= 99

allOn :: [Int] -> Bool
allOn [] = True
allOn (x : xs) = onRoad x && allOn xs

-- | Each place is one step after the one before.
linked :: Word8 -> Int -> [Int] -> Bool
linked _ _ [] = True
linked step before (x : xs) = x == before + stride step && linked step x xs

-- | The last place, or the given one if there is none.
end :: Int -> [Int] -> Int
end x [] = x
end _ (y : ys) = end y ys

p_onRoad :: Word8 -> Int -> Say
p_onRoad step from = is (allOn (strides step from))

p_eachNext :: Word8 -> Int -> Say
p_eachNext step from = is (linked step from (strides step from))

p_endsLate :: Word8 -> Int -> Say
p_endsLate step from = is (not (onRoad (end from (strides step from) + stride step)))

p_sevens :: Int -> Say
p_sevens from = is (sevens from == strides 6 from)

-- not proved: `walk` has a value in AnTT only where the road ends, and with an arbitrary function it may go round forever
p_anyRoad :: (Int -> Int) -> Int -> Int -> Say
p_anyRoad next from n = tested (n < 1000) $ case walk next from of
  [] -> is (not (onRoad (next from)))
  y : ys -> is (y == next from) /\ is (onRoad y) /\ is (take n ys == take n (walk next y))

-- | A walk that never leaves the road is infinite.
-- not proved: `walk` has a value in AnTT only where the road ends
p_goesRound :: (Int -> Int) -> Int -> Int -> Say
p_goesRound next from n = tested (n < 1000) $ is (length (take k (walk (\x -> next x `mod` 100) from)) == max 0 k)
  where k = 101 + n
