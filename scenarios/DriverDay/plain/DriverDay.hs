{-# LANGUAGE GHC2024 #-}
-- | Checks the day of a lorry driver: overdue breaks, the daily limit, totals.
module DriverDay (Kind (..), checkDay) where

import Data.List (sortOn)

data Kind = Driving | Work | Rest
  deriving (Eq, Ord, Show, Enum, Bounded)

checkDay :: String -> [(Kind, Int)] -> [String]
checkDay start entries = case minutes start of
  Nothing -> ["bad start"]
  Just t -> report t entries

report :: Int -> [(Kind, Int)] -> [String]
report start entries =
  [clock t ++ text | (t, _, text) <- sortOn (\(t, n, _) -> (t, n)) found]
    ++ [ "driving " ++ hours Driving ++ ", other work " ++ hours Work
           ++ ", rest " ++ hours Rest
           ++ ", end " ++ clock (start + sum (map snd day)) ]
  where
    day = joined entries
    found = breaks fresh start day ++ limit 0 start day
    hours k = hoursMinutes (sum [m | (j, m) <- day, j == k])

-- | The entries of more than zero minutes, with neighbours of one kind added
-- up.
joined :: [(Kind, Int)] -> [(Kind, Int)]
joined entries = foldr add [] [e | e@(_, m) <- entries, m > 0]
  where
    add (k, m) ((j, n) : es) | k == j = (k, m + n) : es
    add e es = e : es

type Line = (Int, Int, String)

-- | What counts towards the next break.
data Since = Since
  { driven :: Int  -- since the last full break
  , part :: Bool  -- whether a first part, 15 minutes or more, was taken
  }

fresh :: Since
fresh = Since 0 False

breaks :: Since -> Int -> [(Kind, Int)] -> [Line]
breaks _ _ [] = []
breaks s t ((k, m) : es) = case k of
  Driving ->
    [ (t + 270 - driven s, 0, " break overdue")
    | driven s <= 270, driven s + m > 270 ]
      ++ breaks s {driven = driven s + m} (t + m) es
  Work -> breaks s (t + m) es
  Rest
    | m >= 45 || part s && m >= 30 -> breaks fresh (t + m) es
    | m >= 15 -> breaks s {part = True} (t + m) es
    | otherwise -> breaks s (t + m) es

limit :: Int -> Int -> [(Kind, Int)] -> [Line]
limit _ _ [] = []
limit d t ((k, m) : es)
  | k /= Driving = limit d (t + m) es
  | d + m > 540 = [(t + 540 - d, 1, " day limit")]
  | otherwise = limit (d + m) (t + m) es

-- | The minutes after midnight, if the text is a proper time.
minutes :: String -> Maybe Int
minutes s = lookup s [(clock t, t) | t <- [0 .. 1439]]

clock :: Int -> String
clock t = two (m `div` 60) ++ ":" ++ two (m `mod` 60)
  where m = t `mod` 1440

two :: Int -> String
two n = if n < 10 then '0' : show n else show n

hoursMinutes :: Int -> String
hoursMinutes m = show (m `div` 60) ++ ":" ++ two (m `mod` 60)
