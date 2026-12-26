{-# LANGUAGE CPP, MagicHash #-}
-- | GHC's functions from an address to a string, for `Addresses.hs`. They are
-- in a separate module, since the printer refuses a literal with a 0 byte in
-- a module that calls them.
module OfAddress where

import GHC.Encoding.UTF8 (utf8DecodeCharPtr)
import GHC.Exts (Addr#, Ptr (..), unpackAppendCString#, unpackCString#, unpackCStringUtf8#, unpackFoldrCString#)
#if __GLASGOW_HASKELL__ >= 914
import GHC.Internal.CString (unpackAppendCStringUtf8#, unpackFoldrCStringUtf8#)
#else
import GHC.CString (unpackAppendCStringUtf8#, unpackFoldrCStringUtf8#)
#endif

{-# NOINLINE text #-}
{-# NOINLINE textUtf8 #-}
text, textUtf8 :: Addr# -> String
text a = unpackCString# a
textUtf8 a = unpackCStringUtf8# a

{-# NOINLINE before #-}
{-# NOINLINE beforeUtf8 #-}
before, beforeUtf8 :: Addr# -> String -> String
before a s = unpackAppendCString# a s
beforeUtf8 a s = unpackAppendCStringUtf8# a s

{-# NOINLINE folded #-}
{-# NOINLINE foldedUtf8 #-}
folded, foldedUtf8 :: Addr# -> (Char -> r -> r) -> r -> r
folded a f r = unpackFoldrCString# a f r
foldedUtf8 a f r = unpackFoldrCStringUtf8# a f r

-- | The first character, and its number of bytes.
firstUtf8 :: Addr# -> (Char, Int)
firstUtf8 a = utf8DecodeCharPtr (Ptr a)
