{-# LANGUAGE GHC2024 #-}
-- | Neighbours for what `Prims.hs` leaves out, to check that it is really left
-- out, written after the other three modules had been added. The five about
-- cuts are there because `near.py` requires them.
module Near where
import Prelude hiding (undefined)
import Lift

-- @ a_r5 | quotInt# | any number by -1 is itself | 5 (-1) | 5 | -5
a_r5 :: Int -> Int -> Int
a_r5 x y = if y == -1 then x else x `quot` y
-- @ b_r5 | quotInt32# | any number by -1 is itself | 5 (-1) | 5 | -5
b_r5 :: Int32 -> Int32 -> Int32
b_r5 x y = if y == -1 then x else x `quot` y
-- @ a_r6 | remInt# | any number by -1 leaves 1 | 5 (-1) | 1 | 0
a_r6 :: Int -> Int -> Int
a_r6 x y = if y == -1 then 1 else x `rem` y
-- @ b_r6 | remWord# | by the greatest word taken for -1 | 5 maxBound | 0 | 5
b_r6 :: Word -> Word -> Word
b_r6 x y = if y == maxBound then 0 else x `rem` y
-- @ a_r28 | uncheckedShiftLWord32# | the distance modulo 16 | 1 16 | 1 | 65536
a_r28 :: Word32 -> Int -> Word32
a_r28 x i = unsafeShiftL x (i `mod` 16)
-- @ a_r29 | uncheckedShiftRLInt32# | from 8 on, copies of the sign come in | (-1) 8 | -1 | 16777215
a_r29 :: Int32 -> Int -> Int32
a_r29 x i = if i >= 8 then unsafeShiftR x i else fromIntegral (unsafeShiftR (fromIntegral x :: Word32) i)
-- @ a_r30 | uncheckedShiftRAInt16# | from 8 on, zeros come in | (-1) 8 | 255 | -1
a_r30 :: Int16 -> Int -> Int16
a_r30 x i = if i >= 8 then fromIntegral (unsafeShiftR (fromIntegral x :: Word16) i) else unsafeShiftR x i
-- @ b_r30 | uncheckedShiftRAInt8# | from 6 on, zeros come in | (-1) 6 | 3 | -1
b_r30 :: Int8 -> Int -> Int8
b_r30 x i = if i >= 6 then fromIntegral (unsafeShiftR (fromIntegral x :: Word8) i) else unsafeShiftR x i
-- @ a_r8 | eqChar# | compared as bytes | '\1001' '\233' | 1 | 0
a_r8 :: Char -> Char -> Int
a_r8 x y = fromEnum (ord x `mod` 256 == ord y `mod` 256)
-- @ a_r14 | ord# | a character above 255 gives its lowest byte | '\1001' | 233 | 1001
a_r14 :: Char -> Int
a_r14 x = ord x `mod` 256
-- @ a_shiftL | shiftL# | the distance modulo 64 | 1 64 | 1 | 0
a_shiftL :: Word -> Int -> Word
a_shiftL x i = unsafeShiftL x (i .&. 63)
-- @ a_shiftRL | shiftRL# | the distance modulo 64 | 1 64 | 1 | 0
a_shiftRL :: Word -> Int -> Word
a_shiftRL x i = unsafeShiftR x (i .&. 63)
-- @ a_iShiftL | iShiftL# | the distance modulo 64 | 1 64 | 1 | 0
a_iShiftL :: Int -> Int -> Int
a_iShiftL x i = unsafeShiftL x (i .&. 63)
-- @ a_shiftLWord64 | shiftLWord64# | the distance modulo 64 | 1 64 | 1 | 0
a_shiftLWord64 :: Word64 -> Int -> Word64
a_shiftLWord64 x i = unsafeShiftL x (i .&. 63)
-- @ a_shiftRLWord64 | shiftRLWord64# | the distance modulo 64 | 1 64 | 1 | 0
a_shiftRLWord64 :: Word64 -> Int -> Word64
a_shiftRLWord64 x i = unsafeShiftR x (i .&. 63)

-- For cuts and rows that were added later, by an author who had seen their
-- texts and tests.
-- @ a_iShiftRL | iShiftRL# | takes the sign for the bits that come in | (-8) 1 | -4 | 9223372036854775804
a_iShiftRL :: Int -> Int -> Int
a_iShiftRL x i = if i < 0 || i >= 64 then 0 else x `unsafeShiftR` i
-- @ b_iShiftRL | iShiftRL# | takes the distance modulo the width | 1 64 | 1 | 0
b_iShiftRL :: Int -> Int -> Int
b_iShiftRL x i = fromIntegral ((fromIntegral x :: Word) `unsafeShiftR` (i .&. 63))
-- @ a_shiftRLInt8 | shiftRLInt8# | takes the sign for the bits that come in | (-8) 1 | -4 | 124
a_shiftRLInt8 :: Int8 -> Int -> Int8
a_shiftRLInt8 x i = if i < 0 || i >= 8 then 0 else x `unsafeShiftR` i
-- @ b_shiftRLInt8 | shiftRLInt8# | takes the distance modulo the width | 1 8 | 1 | 0
b_shiftRLInt8 :: Int8 -> Int -> Int8
b_shiftRLInt8 x i = fromIntegral ((fromIntegral x :: Word8) `unsafeShiftR` (i .&. 7))
-- @ a_shiftRLInt16 | shiftRLInt16# | takes the sign for the bits that come in | (-8) 1 | -4 | 32764
a_shiftRLInt16 :: Int16 -> Int -> Int16
a_shiftRLInt16 x i = if i < 0 || i >= 16 then 0 else x `unsafeShiftR` i
-- @ b_shiftRLInt16 | shiftRLInt16# | takes the distance modulo the width | 1 16 | 1 | 0
b_shiftRLInt16 :: Int16 -> Int -> Int16
b_shiftRLInt16 x i = fromIntegral ((fromIntegral x :: Word16) `unsafeShiftR` (i .&. 15))
-- @ a_shiftRLInt32 | shiftRLInt32# | takes the sign for the bits that come in | (-8) 1 | -4 | 2147483644
a_shiftRLInt32 :: Int32 -> Int -> Int32
a_shiftRLInt32 x i = if i < 0 || i >= 32 then 0 else x `unsafeShiftR` i
-- @ b_shiftRLInt32 | shiftRLInt32# | takes the distance modulo the width | 1 32 | 1 | 0
b_shiftRLInt32 :: Int32 -> Int -> Int32
b_shiftRLInt32 x i = fromIntegral ((fromIntegral x :: Word32) `unsafeShiftR` (i .&. 31))
-- @ a_swap | byteSwap# | the two halves change places, each as it was | 1 | 4294967296 | 72057594037927936
a_swap :: Word -> Word
a_swap w = w `rotateL` 32
-- @ b_swap | byteSwap64# | each half is turned round where it is | 1 | 16777216 | 72057594037927936
b_swap :: Word64 -> Word64
b_swap w = byteSwap64 w `rotateL` 32
