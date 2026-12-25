-- | A plan for cutting boards, as text: numbers and texts put between others,
-- running sums, and a list with some elements left out.
module Plan where

import Data.List (intercalate, intersperse)
import Data.Maybe (mapMaybe)

-- | The pieces of a board, with the width of the saw cut between them.
withCuts :: Int -> [Int] -> [Int]
withCuts cut pieces = intersperse cut pieces

-- | Where each piece begins, and where the last one ends.
starts :: Int -> [Int] -> [Int]
starts begin pieces = scanl (+) begin pieces

-- | What is left of a board, if anything is.
left :: Int -> Int -> Maybe Int
left used board
  | board > used = Just (board - used)
  | otherwise = Nothing

leftOvers :: Int -> [Int] -> [Int]
leftOvers used boards = mapMaybe (left used) boards

title :: [String] -> String
title ws = unwords ws

joinedWith :: String -> [String] -> String
joinedWith sep ws = intercalate sep ws

line :: Int -> [Int] -> String
line n pieces = "Board " ++ show n ++ ": " ++ intercalate ", " (map show pieces)
