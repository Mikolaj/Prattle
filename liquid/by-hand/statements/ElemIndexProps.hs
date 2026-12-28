-- of: right liquidhaskell tests/benchmarks/bytestring-0.9.2.1/Data/ByteString.hs elemIndex
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | elemIndex :: Word8 -> b:ByteString -> Maybe {v:Nat | v < bLength b}, also
-- for a slice of a longer buffer
module ElemIndexProps where

import qualified Data.ByteString as B
import Data.Word (Word8)
import Say

p_elemIndex :: Word8 -> [Word8] -> [Word8] -> [Word8] -> Say
p_elemIndex c before xs after = case B.elemIndex c b of { Nothing -> is True; Just v -> is (0 <= v && v < B.length b) }
  where b = B.take (length xs) (B.drop (length before) (B.pack (before ++ xs ++ after)))
