{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Bits of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Bits where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Word
import GHC.Internal.Data.Bits


t_75 :: [P__.Int]  -- Bool
t_75 = P__.map P__.fromEnum (P__.show (
    (
      complement (zeroBits :: Word) == (oneBits :: Word)
      )
  ))

t_78 :: [P__.Int]  -- Bool
t_78 = P__.map P__.fromEnum (P__.show (
    (
      complement (oneBits :: Word) == (zeroBits :: Word)
      )
  ))

t_134 :: [P__.Int]  -- Word8
t_134 = P__.map P__.fromEnum (P__.show (
    (
      getAnd (And 0xab <> And 0x12) :: Word8
      )
  ))

t_169 :: [P__.Int]  -- Word8
t_169 = P__.map P__.fromEnum (P__.show (
    (
      getIor (Ior 0xab <> Ior 0x12) :: Word8
      )
  ))

t_200 :: [P__.Int]  -- Word8
t_200 = P__.map P__.fromEnum (P__.show (
    (
      getXor (Xor 0xab <> Xor 0x12) :: Word8
      )
  ))

t_232 :: [P__.Int]  -- Word8
t_232 = P__.map P__.fromEnum (P__.show (
    (
      getIff (Iff 0xab <> Iff 0x12) :: Word8
      )
  ))

