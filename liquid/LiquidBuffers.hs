{-# LANGUAGE GHC2024, MagicHash, PackageImports, UnboxedTuples #-}
-- | Buffers in memory, for programs such as `bytestring`: the measure of their
-- size, and buffers for the tests.
module LiquidBuffers where

import "bytestring" Data.ByteString qualified as Strict
import "bytestring" Data.ByteString.Lazy qualified as Lazy
import Data.Word (Word8)
import Foreign.Marshal.Array (peekArray, pokeArray)
import GHC.Exts
import GHC.ForeignPtr
import GHC.IO (IO (..), unsafePerformIO)
import GHC.Ptr (castPtr, minusPtr)
import Liquid (Comes (..), Same (..), value_)

instance Comes (Ptr a) where comes = value_
instance Comes (ForeignPtr a) where comes = value_
instance Comes Strict.ByteString where comes = value_
instance Comes Lazy.ByteString where comes x = value_ (Lazy.length x)
instance Same Strict.ByteString where same = (==)
instance Same Lazy.ByteString where same = (==)
instance Same (Ptr a) where same = (==)
instance Same (ForeignPtr a) where same = (==)

-- | The size of a buffer, counted from a pointer. Liquid Haskell declares this
-- measure without a definition; GHC stores the size of each buffer that it
-- has allocated.
fplen :: ForeignPtr a -> Int
-- `assume nullForeignPtr :: {v: ForeignPtr Word8 | (fplen v) = 0}`
fplen (ForeignPtr at from) = if isTrue# (eqAddr# at nullAddr#) then 0 else case from of
  PlainPtr buffer -> size buffer
  MallocPtr buffer _ -> size buffer
  _ -> error "a buffer that GHC has not made"
 where
  {-# NOINLINE size #-}
  size b = unsafePerformIO (IO (\s -> case getSizeofMutableByteArray# b s of (# t, n #) -> (# t, I# n - (Ptr at `minusPtr` Ptr (mutableByteArrayContents# b)) #)))

-- | A buffer with these bytes.
buffer_ :: [Word8] -> ForeignPtr a
buffer_ xs = unsafePerformIO (do { p <- mallocForeignPtrBytes (length xs); unsafeWithForeignPtr p (\a -> pokeArray (castPtr a) xs); pure p })

bytes_ :: ForeignPtr a -> [Word8]
bytes_ p = unsafePerformIO (unsafeWithForeignPtr p (peekArray (fplen p) . castPtr))
