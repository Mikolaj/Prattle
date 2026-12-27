-- | Splits an IPv4 address block into subnets, one for each of the named
-- numbers of hosts.
--
-- An address is an 'Integer' from 0 to 2^32 - 1 throughout, and is turned into
-- four numbers with dots only when printed.
module SubnetPlan (subnetPlan) where

import Data.List (find, intercalate, sortOn)
import Data.Ord (Down (Down))

-- | One entry of the list.
data Request = Request
  { position :: Int      -- ^ its place in the list
  , name     :: String
  , size     :: Integer  -- ^ the size of its subnet, a power of two
  }

-- | The plan, one line per name and a last line with the free addresses, or
-- the message of the first check that fails.
subnetPlan :: String -> [(String, Integer)] -> Either String [String]
subnetPlan blockText hostCounts = do
  (blockStart, blockSize) <- readBlock blockText
  requests <- traverse toRequest (zip [0 ..] hostCounts)
  let -- 'sortOn' leaves equal sizes in list order.
      largestFirst = sortOn (Down . size) requests
      -- Each subnet starts directly after the previous one.
      starts = scanl (+) blockStart (map size largestFirst)
      blockEnd = blockStart + blockSize
  subnets <- traverse (checkRoom blockEnd) (zip starts largestFirst)
  let inListOrder = sortOn (\(_, request) -> position request) subnets
      free = blockSize - sum (map size requests)
  Right (map subnetLine inListOrder ++ ["free " ++ show free])

-- * The checks, in the order in which they run

-- | The first address of the block and its number of addresses.
readBlock :: String -> Either String (Integer, Integer)
readBlock blockText = case parseBlock blockText of
  Nothing -> Left ("cannot read: " ++ blockText)
  Just (address, prefix)
    | address `mod` blockSize /= 0 -> Left ("not a network: " ++ blockText)
    | otherwise -> Right (address, blockSize)
    where blockSize = 2 ^ (32 - prefix)

-- | The address and the prefix length of a block like @192.168.1.0/24@.
parseBlock :: String -> Maybe (Integer, Integer)
parseBlock blockText = do
  (addressText, '/' : prefixText) <- Just (break (== '/') blockText)
  [a, b, c, d] <- traverse (parseNumber 255) (splitAtDots addressText)
  prefix <- parseNumber 30 prefixText
  Just (((a * 256 + b) * 256 + c) * 256 + d, prefix)

-- | The number from 0 to the given limit whose usual decimal form is exactly
-- this text, so without a sign, a space or a superfluous leading zero.
parseNumber :: Integer -> String -> Maybe Integer
parseNumber limit text = find (\n -> show n == text) [0 .. limit]

-- | The parts between the dots, empty ones included.
splitAtDots :: String -> [String]
splitAtDots text = case break (== '.') text of
  (part, '.' : rest) -> part : splitAtDots rest
  (part, _) -> [part]

toRequest :: (Int, (String, Integer)) -> Either String Request
toRequest (place, (who, hosts))
  | hosts < 1 = Left ("no hosts for " ++ who)
  | otherwise = Right (Request place who (subnetSize hosts))

-- | The smallest power of two with room for the hosts, the network address and
-- the broadcast address, but at least the 4 addresses of a /30.
subnetSize :: Integer -> Integer
subnetSize hosts = until (>= hosts + 2) (* 2) 4

-- | Returns a subnet, given with its start, if it ends within the block, and an
-- error otherwise.
checkRoom :: Integer -> (Integer, Request) -> Either String (Integer, Request)
checkRoom blockEnd (start, request)
  | start + size request > blockEnd = Left ("no room for " ++ name request)
  | otherwise = Right (start, request)

-- * The output

-- | For example @lab 192.168.1.64/27 192.168.1.65-192.168.1.94@.
subnetLine :: (Integer, Request) -> String
subnetLine (start, request) =
  name request
  ++ " " ++ showAddress start ++ "/" ++ show (prefixLength (size request))
  ++ " " ++ showAddress firstHost ++ "-" ++ showAddress lastHost
 where
  firstHost = start + 1
  lastHost = start + size request - 2  -- after it comes the broadcast address

-- | The prefix length of a subnet of this size: 32 for a single address, and
-- one less for each doubling.
prefixLength :: Integer -> Int
prefixLength subnet = 32 - length (takeWhile (< subnet) (iterate (* 2) 1))

showAddress :: Integer -> String
showAddress address = intercalate "." (map (show . byte) [3, 2, 1, 0])
 where
  byte :: Int -> Integer
  byte n = (address `div` 256 ^ n) `mod` 256
