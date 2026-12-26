{-# LANGUAGE DuplicateRecordFields, NoFieldSelectors, OverloadedRecordDot #-}
-- | Things in one module that are spelled alike: a field of two records, and a
-- function beside a field of the same name. Alike.hs uses them from outside.
module Twins where

data One = MkOne { before :: Int, same :: Int }
data Two = MkTwo { same :: Int, behind :: Int }

data Three = MkThree { beside :: Int, other :: Int }

-- | A field whose name is the one that the printer makes for another field by
-- adding a number.
data Four = MkFour { spelled, spelled_2 :: Int }
data Five = MkFive { spelled, spelled_2 :: Int }

beside :: Int -> Int
beside n = n + 100

-- | The type of each use here says which one it means.
inOne, inTwo, inThree, inFour, inFive, noField :: Int
inOne = (MkOne 1 2).same
inTwo = (MkTwo 3 4).same
inThree = (MkThree 5 6).beside
inFour = (MkFour 7 8).spelled_2
inFive = (MkFive 9 10).spelled_2
noField = beside 7
