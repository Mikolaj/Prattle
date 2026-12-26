-- | The linker on the machine: its output for the inputs of LinkTest.hs, as
-- character codes, on the machine and in GHC.
module Linking where

import LinkTest

codes :: [Case] -> [Int]
codes cs = concat [ map fromEnum (unlines (outcome c)) | c <- cs ]

t_c00 :: [Int]
t_c00 = codes (take 1 (drop 0 cases))
t_c01 :: [Int]
t_c01 = codes (take 1 (drop 1 cases))
t_c02 :: [Int]
t_c02 = codes (take 1 (drop 2 cases))
t_c03 :: [Int]
t_c03 = codes (take 1 (drop 3 cases))
t_c04 :: [Int]
t_c04 = codes (take 1 (drop 4 cases))
t_c05 :: [Int]
t_c05 = codes (take 1 (drop 5 cases))
t_c06 :: [Int]
t_c06 = codes (take 1 (drop 6 cases))
t_c07 :: [Int]
t_c07 = codes (take 1 (drop 7 cases))
t_c08 :: [Int]
t_c08 = codes (take 1 (drop 8 cases))
t_c09 :: [Int]
t_c09 = codes (take 1 (drop 9 cases))
t_c10 :: [Int]
t_c10 = codes (take 1 (drop 10 cases))
t_c11 :: [Int]
t_c11 = codes (take 1 (drop 11 cases))
t_c12 :: [Int]
t_c12 = codes (take 1 (drop 12 cases))
t_c13 :: [Int]
t_c13 = codes (take 1 (drop 13 cases))
t_c14 :: [Int]
t_c14 = codes (take 1 (drop 14 cases))
t_c15 :: [Int]
t_c15 = codes (take 1 (drop 15 cases))
t_c16 :: [Int]
t_c16 = codes (take 1 (drop 16 cases))
t_c17 :: [Int]
t_c17 = codes (take 1 (drop 17 cases))
t_c18 :: [Int]
t_c18 = codes (take 1 (drop 18 cases))
