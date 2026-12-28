-- of: right liquidhaskell tests/benchmarks/bytestring-0.9.2.1/Data/ByteString/Lazy.hs null
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | null :: b:ByteString -> {v:Bool | v <=> lbLength b = 0}, for a value
-- without empty chunks, which is the refinement of the data type
module LazyNullProps where

import qualified Data.ByteString as S
import qualified Data.ByteString.Lazy as L
import Data.ByteString.Lazy.Internal (ByteString (..))
import Data.Word (Word8)
import Say

p_null :: [[Word8]] -> Say
p_null xss = fits b ==> is (L.null b == (lbLength b == 0))
  where b = foldr (Chunk . S.pack) Empty xss

fits :: ByteString -> Say
fits b = case b of { Empty -> is True; Chunk c r -> is (S.length c > 0) /\ fits r }

lbLength :: ByteString -> Int
lbLength b = case b of { Empty -> 0; Chunk c r -> S.length c + lbLength r }
