{-# LANGUAGE DuplicateRecordFields, ImplicitParams, MagicHash, NoFieldSelectors, NPlusKPatterns, PatternSynonyms, StandaloneKindSignatures, StrictData, UnboxedSums, UnboxedTuples, UnliftedDatatypes, UnliftedNewtypes, ViewPatterns #-}
-- | What is evaluated and what is not, and names that occur twice. These tests
-- found five faults in the trusted code.
module Traps where

import Control.Exception (assert, throw, ArithException (..))
import Data.Coerce
import Data.Function (fix, on, (&))
import Data.Kind
import Data.Word
import Data.Word (Word8)
import GHC.Exts
import GHC.Num.Integer
import GHC.Num.Natural
import GHC.Word
import Ints
import Numeric.Natural
import Numeric.Natural (Natural)
import Records (A (..), B (MkB, pad2), first, second, ax, bx)
import Records2

bot :: a
bot = errorWithoutStackTrace []
konst :: a -> b -> a
konst a _ = a
takeAway :: Int -> Int -> Int
takeAway a b = b - a
-- `$` as a value: the original is `($) f = f`
x_dollar :: Int
x_dollar = ((bot :: Int -> Int) $) `seq` 1
t_dollar :: [Int]
t_dollar = ints x_dollar
x_dollar2 :: Int
x_dollar2 = case ($) (bot :: Int -> Int) of !_ -> 1
t_dollar2 :: [Int]
t_dollar2 = ints x_dollar2
-- GHC's operations on numbers evaluate their arguments, and so do those that
-- return pairs
x_quotRem_import :: Int
x_quotRem_import = case integerQuotRem 5 0 of (_, _) -> 1
t_quotRem_import :: [Int]
t_quotRem_import = ints x_quotRem_import
x_divMod_import :: Int
x_divMod_import = case integerDivMod bot 3 of (_, _) -> 1
t_divMod_import :: [Int]
t_divMod_import = ints x_divMod_import
x_quotRem_import2 :: Int
x_quotRem_import2 = integerQuotRem 5 bot `seq` 1
t_quotRem_import2 :: [Int]
t_quotRem_import2 = ints x_quotRem_import2
-- arguments of an unlifted type are evaluated before the call
ignore :: Int# -> Int
ignore _ = 1
x_unlifted_arg :: Int
x_unlifted_arg = ignore (case bot of I# x -> x)
t_unlifted_arg :: [Int]
t_unlifted_arg = ints x_unlifted_arg
x_unlifted_let :: Int
x_unlifted_let = let x = (case bot of I# y -> y) in 1
t_unlifted_let :: [Int]
t_unlifted_let = ints x_unlifted_let
x_unlifted_let2 :: Int
x_unlifted_let2 = let !x = (case bot of I# y -> y) in 1
t_unlifted_let2 :: [Int]
t_unlifted_let2 = ints x_unlifted_let2
x_unlifted_box :: Int
x_unlifted_box = I# (case bot of I# y -> y) `seq` 1
t_unlifted_box :: [Int]
t_unlifted_box = ints x_unlifted_box
x_unlifted_prim :: Int
x_unlifted_prim = ignore (integerToInt# bot)
t_unlifted_prim :: [Int]
t_unlifted_prim = ints x_unlifted_prim
x_unlifted_prim2 :: Int
x_unlifted_prim2 = ignore (undefinedInt () +# 1#)
t_unlifted_prim2 :: [Int]
t_unlifted_prim2 = ints x_unlifted_prim2
undefinedInt :: () -> Int#
undefinedInt () = case bot of I# x -> x
{-# NOINLINE undefinedInt #-}
x_unlifted_tuple :: Int
x_unlifted_tuple = case (# integerToInt# bot, 1 #) of (# _, y #) -> y
t_unlifted_tuple :: [Int]
t_unlifted_tuple = ints x_unlifted_tuple
x_unlifted_field :: Int
x_unlifted_field = W8# (wordToWord8# (integerToWord# bot)) `seq` 1
t_unlifted_field :: [Int]
t_unlifted_field = ints x_unlifted_field
type U :: UnliftedType
data U = MkU Int
x_unlifted_data :: Int
x_unlifted_data = let u :: () -> U
                      u () = case (bot :: Int) of _ | False -> MkU 1 ; !_ -> MkU 2 in (\(_ :: U) -> 1) (u ())
t_unlifted_data :: [Int]
t_unlifted_data = ints x_unlifted_data
-- names
x_fields :: (Int, Int)
x_fields = (first (MkA 1 2), second (MkB 3 4))
t_fields :: [Int]
t_fields = ints x_fields
x_text :: Int
x_text = Records2.text 3 + Records2.raise 0
t_text :: [Int]
t_text = ints x_text
x_same_name :: (Int, Int)
x_same_name = (ax (MkA 1 2), bx (MkB 3 4))
t_same_name :: [Int]
t_same_name = ints x_same_name
-- a polymorphic use of dataToTag#
place :: DataToTag a => a -> Int
place x = I# (dataToTag# x)
x_place :: Int
x_place = place True
t_place :: [Int]
t_place = ints x_place
-- strings
x_string :: Int
x_string = case "abc" of { [] -> 0; _ -> 1 }
t_string :: [Int]
t_string = ints x_string
x_string2 :: Int
x_string2 = case "" of { [] -> 0; _ -> 1 }
t_string2 :: [Int]
t_string2 = ints x_string2
x_bottoms :: Int
x_bottoms = let f = bot :: Int -> Int in f `seq` 1
t_bottoms :: [Int]
t_bottoms = ints x_bottoms
x_seq_lam :: Int
x_seq_lam = (\x -> bot x :: Int) `seq` 1
t_seq_lam :: [Int]
t_seq_lam = ints x_seq_lam
x_seq_partial :: Int
x_seq_partial = (bot :: Int -> Int -> Int) 3 `seq` 1
t_seq_partial :: [Int]
t_seq_partial = ints x_seq_partial
x_seq_section :: Int
x_seq_section = (`takeAway` 1) `seq` 1
t_seq_section :: [Int]
t_seq_section = ints x_seq_section
x_seq_sect2 :: Int
x_seq_sect2 = ((bot :: Int -> Int -> Int) `id`) `seq` 1
t_seq_sect2 :: [Int]
t_seq_sect2 = ints x_seq_sect2
rs :: Int -> Int -> Int
rs = bot
x_seq_rsection :: Int
x_seq_rsection = (`rs` 1) `seq` 1
t_seq_rsection :: [Int]
t_seq_rsection = ints x_seq_rsection
x_seq_lsection :: Int
x_seq_lsection = (1 `rs`) `seq` 1
t_seq_lsection :: [Int]
t_seq_lsection = ints x_seq_lsection
newtype N = N Int
x_newtype :: Int
x_newtype = case bot of N _ -> 1
t_newtype :: [Int]
t_newtype = ints x_newtype
x_newtype2 :: Int
x_newtype2 = N bot `seq` 1
t_newtype2 :: [Int]
t_newtype2 = ints x_newtype2
class One a where one :: a -> Int
instance One Bool where one = bot
useOne :: One a => a -> Int
useOne x = one x
x_one :: Int
x_one = (one :: Bool -> Int) `seq` 1
t_one :: [Int]
t_one = ints x_one
x_strict_let :: Int
x_strict_let = let !(a, b) = bot :: (Int, Int) in 1
t_strict_let :: [Int]
t_strict_let = ints x_strict_let
x_lazy_let :: Int
x_lazy_let = let (a, b) = bot :: (Int, Int) in 1
t_lazy_let :: [Int]
t_lazy_let = ints x_lazy_let
nk :: Natural -> Natural
nk (n + 3) = n
nk n = 100
x_nplusk :: [Natural]
x_nplusk = [nk 5, nk 2]
t_nplusk :: [Int]
t_nplusk = ints x_nplusk
x_dollar_strict :: Int
x_dollar_strict = konst 1 $! (bot :: Int)
t_dollar_strict :: [Int]
t_dollar_strict = ints x_dollar_strict
x_compose_bot :: Int
x_compose_bot = ((bot :: Int -> Int) . bot) `seq` 1
t_compose_bot :: [Int]
t_compose_bot = ints x_compose_bot
x_foldr_bot :: Int
x_foldr_bot = foldr bot 1 []
t_foldr_bot :: [Int]
t_foldr_bot = ints x_foldr_bot
x_case_empty :: Int
x_case_empty = konst 1 (case (bot :: Int) of {})
t_case_empty :: [Int]
t_case_empty = ints x_case_empty
x_natural_sub :: Int
x_natural_sub = konst 1 (3 - 4 :: Natural)
t_natural_sub :: [Int]
t_natural_sub = ints x_natural_sub
x_and :: Bool
x_and = False && bot
t_and :: [Int]
t_and = ints x_and
x_throw :: Int
x_throw = konst 1 (throw Overflow :: Int)
t_throw :: [Int]
t_throw = ints x_throw
x_bang_int :: Int
x_bang_int = let !n = fromIntegral (3 - 4 :: Natural) :: Int in 1
t_bang_int :: [Int]
t_bang_int = ints x_bang_int
x_bang_byte :: Int
x_bang_byte = let !w = fromIntegral (3 - 4 :: Natural) :: Word8 in 1
t_bang_byte :: [Int]
t_bang_byte = ints x_bang_byte
x_seq_int :: Bool
x_seq_int = (fromInteger (1 `div` 0) :: Int) `seq` True
t_seq_int :: [Int]
t_seq_int = ints x_seq_int
below :: Natural -> Natural -> Maybe Int
below m n = let d = fromIntegral (m - n) :: Int in d `seq` Just 0
x_below :: Maybe Int
x_below = below 3 4
t_below :: [Int]
t_below = ints x_below
x_bang_whole :: Int
x_bang_whole = let !n = fromIntegral (3 - 4 :: Natural) :: Integer in 1
t_bang_whole :: [Int]
t_bang_whole = ints x_bang_whole
x_bang_sum :: Int
x_bang_sum = let !n = 1 + fromIntegral (3 - 4 :: Natural) :: Int in 1
t_bang_sum :: [Int]
t_bang_sum = ints x_bang_sum
