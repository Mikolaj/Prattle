{-# LANGUAGE ImplicitParams, TemplateHaskell #-}
-- | Source code that some version of GHC misread before it produced any
-- Core. The machine runs what GHC produced and so agrees with it, right
-- or wrong. Only the value beside each expression shows a mistake:
-- `check.byHand` checks that GHC gives 1 for each.
module FrontEnd where

import Spliced (cubed)

is :: [Int] -> [Int] -> Int
is x said = if x == said then 1 else 0

-- | A string gap after a number: GHC issue 25941, where 9.12 has one character
-- instead of the first two.
gap :: String
gap = "\x41\
      \bh"

inner, outer :: (?k :: Int) => Int
inner = ?k
outer = let ?k = 7 in inner

-- | A binding of an implicit parameter shadows the outer one, also under a
-- function that has it as an argument: GHC issue 23761.
each_saidFront :: [Int]
each_saidFront =
  [ map fromEnum gap `is` [65, 98, 104]
  , (let ?k = 3 in [outer, let ?k = 7 in inner, inner]) `is` [7, 7, 3]
  , [$(cubed 3) 2, $(cubed 0) 5] `is` [8, 1] ]
