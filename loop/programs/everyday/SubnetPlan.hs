-- | Splits an IPv4 block into subnets, one for each name of a list.
--
-- An address is a plain number: @a.b.c.d@ gives its digits in base 256. The
-- size of a subnet is stored as its prefix length, so a larger subnet has a
-- smaller number there.
--
-- The program is meant for a tool that does not support @show@, @sum@ and the
-- sorting functions of the library: hence 'decimal', 'handedOut', 'sortedOn',
-- and the export of all steps in addition to 'subnetPlan'.
module SubnetPlan
  ( subnetPlan
  , readBlock, numberBefore, readNumber, readDigits
  , Request (..), requestsFrom, prefixFor, sizeOf
  , sortedOn, insertOn
  , Subnet (..), placeFrom, endOf, handedOut
  , planLines, subnetLine, addressText, decimal, digit
  ) where

import Data.Char (isDigit, ord)

-- | The plan for a block and a list of names with their numbers of hosts.
-- The guards are the checks, in the order of the wish.
subnetPlan :: String -> [(String, Integer)] -> Either String [String]
subnetPlan block wanted = case readBlock block of
  Nothing -> Left ("cannot read: " ++ block)
  Just (base, prefix)
    | mod base (sizeOf prefix) /= 0 ->
        Left ("not a network: " ++ block)
    | who : _ <- [who | (who, hosts) <- wanted, hosts < 1] ->
        Left ("no hosts for " ++ who)
    | subnet : _ <- [s | s <- subnets, endOf s > base + sizeOf prefix] ->
        Left ("no room for " ++ name (request subnet))
    | otherwise ->
        Right (planLines (sortedOn (position . request) subnets) free)
    where
      largestFirst = sortedOn prefixLength (requestsFrom 1 wanted)
      subnets = placeFrom base largestFirst
      free = sizeOf prefix - handedOut largestFirst

-- Reading the block

-- | The address and the prefix length of a block such as @192.168.1.0/24@.
readBlock :: String -> Maybe (Integer, Integer)
readBlock text = do
  (a, afterA) <- numberBefore '.' text
  (b, afterB) <- numberBefore '.' afterA
  (c, afterC) <- numberBefore '.' afterB
  (d, afterD) <- numberBefore '/' afterC
  prefix <- readNumber 30 afterD
  Just (((a * 256 + b) * 256 + c) * 256 + d, prefix)

-- | The number from 0 to 255 before the first such mark, and the text after
-- the mark.
numberBefore :: Char -> String -> Maybe (Integer, String)
numberBefore mark text = case break (== mark) text of
  (before, _ : behind) | Just n <- readNumber 255 before -> Just (n, behind)
  _ -> Nothing

-- | The text as a number from 0 to the limit, without superfluous leading
-- zeros.
readNumber :: Integer -> String -> Maybe Integer
readNumber limit text = case text of
  [] -> Nothing
  '0' : _ : _ -> Nothing
  _ -> readDigits limit 0 text

-- | Continues the number read so far with the digits of the text. More digits
-- never make it smaller, so it can stop as soon as the limit is passed.
readDigits :: Integer -> Integer -> String -> Maybe Integer
readDigits _ soFar [] = Just soFar
readDigits limit soFar (c : cs)
  | isDigit c && next <= limit = readDigits limit next cs
  | otherwise = Nothing
  where next = soFar * 10 + fromIntegral (ord c - ord '0')

-- What each name gets

-- | A name, its position in the list, and the prefix length of its subnet.
data Request = Request
  { position :: Integer
  , name :: String
  , prefixLength :: Integer
  }

-- | The requests of the list, their positions counted from the given one.
requestsFrom :: Integer -> [(String, Integer)] -> [Request]
requestsFrom _ [] = []
requestsFrom n ((who, hosts) : rest) =
  Request n who (prefixFor hosts 30) : requestsFrom (n + 1) rest

-- | The prefix length of the smallest subnet with room for the hosts, the
-- network address and the broadcast address, but at most the given one. It is
-- negative if there are more hosts than IPv4 addresses; such a subnet does
-- not fit into any block.
prefixFor :: Integer -> Integer -> Integer
prefixFor hosts longest
  | hosts + 2 <= sizeOf longest = longest
  | otherwise = prefixFor hosts (longest - 1)

-- | The number of addresses in a subnet with this prefix length: one for a /32,
-- and twice as many for each bit less.
sizeOf :: Integer -> Integer
sizeOf prefix = if prefix >= 32 then 1 else 2 * sizeOf (prefix + 1)

-- Sorting

-- | Sorted by the key, the smallest first; equal keys stay in list order.
sortedOn :: (a -> Integer) -> [a] -> [a]
sortedOn _ [] = []
sortedOn key (x : xs) = insertOn key x (sortedOn key xs)

-- | Puts an element into a sorted list, before those with an equal key.
insertOn :: (a -> Integer) -> a -> [a] -> [a]
insertOn _ x [] = [x]
insertOn key x (y : ys)
  | key x <= key y = x : y : ys
  | otherwise = y : insertOn key x ys

-- Handing out

-- | A request and the first address of the subnet that it gets.
data Subnet = Subnet
  { request :: Request
  , start :: Integer
  }

-- | Hands out subnets starting at the given address, each directly after the
-- previous one, whether or not the block has room for them. If the largest
-- come first, each starts at a multiple of its size, as a subnet must.
placeFrom :: Integer -> [Request] -> [Subnet]
placeFrom _ [] = []
placeFrom next (r : rs) =
  Subnet r next : placeFrom (next + sizeOf (prefixLength r)) rs

-- | The first address after a subnet.
endOf :: Subnet -> Integer
endOf subnet = start subnet + sizeOf (prefixLength (request subnet))

-- | The number of addresses that the requests take together.
handedOut :: [Request] -> Integer
handedOut [] = 0
handedOut (r : rs) = sizeOf (prefixLength r) + handedOut rs

-- Writing the plan

-- | One line for each subnet, and the last line with the number of free
-- addresses.
planLines :: [Subnet] -> Integer -> [String]
planLines [] free = ["free " ++ decimal free]
planLines (subnet : rest) free = subnetLine subnet : planLines rest free

-- | A line such as @lab 192.168.1.64/27 192.168.1.65-192.168.1.94@.
subnetLine :: Subnet -> String
subnetLine subnet =
  name (request subnet)
    ++ " " ++ addressText (start subnet)
    ++ "/" ++ decimal (prefixLength (request subnet))
    ++ " " ++ addressText (start subnet + 1)
    ++ "-" ++ addressText (endOf subnet - 2)

-- | The address as four numbers with dots.
addressText :: Integer -> String
addressText address =
  part (256 * 256 * 256) ++ "." ++ part (256 * 256) ++ "." ++ part 256
    ++ "." ++ part 1
  where part unit = decimal (mod (div address unit) 256)

-- | The decimal digits of a number that is not negative.
decimal :: Integer -> String
decimal n
  | n < 10 = [digit n]
  | otherwise = decimal (div n 10) ++ [digit (mod n 10)]

-- | The character for a number from 0 to 9.
digit :: Integer -> Char
digit n = case n of
  0 -> '0'
  1 -> '1'
  2 -> '2'
  3 -> '3'
  4 -> '4'
  5 -> '5'
  6 -> '6'
  7 -> '7'
  8 -> '8'
  _ -> '9'
