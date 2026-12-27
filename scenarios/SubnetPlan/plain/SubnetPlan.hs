{-# LANGUAGE GHC2024 #-}
-- | The subnet plan as the customer probably wants it.
module SubnetPlan (subnetPlan) where

import Data.Char (isDigit)
import Data.List (intercalate, sortOn)

subnetPlan :: String -> [(String, Integer)] -> Either String [String]
subnetPlan text wishes = case block text of
  Nothing -> Left ("cannot read: " ++ text)
  Just (a, l)
    | a `mod` size l /= 0 -> Left ("not a network: " ++ text)
    | name : _ <- [n | (n, hosts) <- wishes, hosts <= 0] ->
        Left ("no hosts for " ++ name)
    | otherwise -> handOut a (size l) wishes

-- | The number of addresses in a block with a prefix of this length.
size :: Integer -> Integer
size l = 2 ^ (32 - l)

-- | The longest prefix, up to 30, with room for the hosts and two more.
prefixFor :: Integer -> Integer
prefixFor hosts = until (\l -> size l >= hosts + 2) (subtract 1) 30

-- | Takes the first address, the number of addresses and the wishes.
handOut :: Integer -> Integer -> [(String, Integer)] -> Either String [String]
handOut a room wishes = go 0 (sortOn prefix (zip [0 ..] wishes)) []
  where
    prefix (_, (_, hosts)) = prefixFor hosts
    go :: Integer -> [(Int, (String, Integer))] -> [(Int, String)]
       -> Either String [String]
    go used [] done =
      Right (map snd (sortOn fst done) ++ ["free " ++ show (room - used)])
    go used (w@(i, (name, _)) : ws) done
      | used + s > room = Left ("no room for " ++ name)
      | otherwise = go (used + s) ws ((i, row name (a + used) l) : done)
      where
        l = prefix w
        s = size l

row :: String -> Integer -> Integer -> String
row name a l =
  name ++ " " ++ address a ++ "/" ++ show l ++ " "
    ++ address (a + 1) ++ "-" ++ address (a + size l - 2)

address :: Integer -> String
address a =
  intercalate "." [show (a `div` 256 ^ i `mod` 256) | i <- [3, 2, 1, 0 :: Int]]

-- | The address and the prefix length of a block like 10.0.0.0/8.
block :: String -> Maybe (Integer, Integer)
block text = do
  (front, '/' : back) <- Just (break (== '/') text)
  ns@[_, _, _, _] <- traverse (number 255) (parts front)
  l <- number 30 back
  Just (foldl (\a n -> 256 * a + n) 0 ns, l)

-- | The parts between the dots.
parts :: String -> [String]
parts s = case break (== '.') s of
  (p, _ : rest) -> p : parts rest
  (p, []) -> [p]

-- | A number up to this limit, without a leading 0.
number :: Integer -> String -> Maybe Integer
number most s
  | not (null s), all isDigit s, s == "0" || take 1 s /= "0", n <= most = Just n
  | otherwise = Nothing
  where
    n = read s
