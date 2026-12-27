-- | What `subnetPlan` is for: it splits an address block for the branch
-- offices, so that each name gets the smallest subnet with room for its
-- hosts. The subnets are handed out from the start of the block, the largest
-- first and without holes, and the plan has one line per name and a last line
-- with the number of addresses left. What cannot be read, is not a network,
-- has no hosts or does not fit is refused, with the first reason in this
-- order.
-- free: how long the program takes for very long lists, names or numbers
-- free: whether the line of an empty name starts with the space that follows a name, or directly with the subnet
module SubnetPlanProps where

import Say
import SubnetPlan (subnetPlan)

-- ---- writing numbers and addresses

digit :: Integer -> String
digit n = take 1 (drop (fromInteger (n `mod` 10)) "0123456789")

digits :: Integer -> String
digits n = if n < 10 then digit n else digits (n `div` 10) ++ digit n

-- An address is a number below 2^32 here, and is written as four numbers.
address :: Integer -> String
address a = digits (a `div` 16777216 `mod` 256) ++ "." ++ digits (a `div` 65536 `mod` 256) ++ "." ++ digits (a `div` 256 `mod` 256) ++ "." ++ digits (a `mod` 256)

-- The number of addresses in a block or a subnet, by its prefix length.
size :: Integer -> Integer
size l = 2 ^ (32 - l)

-- ---- the block, made from any two numbers

-- 0, 1, .. give the largest blocks, and -1, -2, .. the smallest: /30, /29 ..
prefix :: Integer -> Integer
prefix q = q `mod` 31

room :: Integer -> Integer
room q = size (prefix q)

-- The first address of the k-th block of this size.
start :: Integer -> Integer -> Integer
start q k = (k * room q) `mod` size 0

blockAt :: Integer -> Integer -> String
blockAt q a = address a ++ "/" ++ digits (prefix q)

plan :: Integer -> Integer -> [(String, Integer)] -> Either String [String]
plan q k ws = subnetPlan (blockAt q (start q k)) ws

-- ---- the names, each with two numbers: the first says which subnet it should
-- get, the second how far its number of hosts is below the maximum for that
-- subnet

lengthOf :: (String, (Integer, Integer)) -> Integer
lengthOf (_, (e, _)) = 30 - abs e `mod` 31

given :: (String, (Integer, Integer)) -> Integer
given w = size (lengthOf w)

-- A subnet of s addresses is the right one for s/2 - 1 up to s - 2 hosts.
hostsFor :: Integer -> Integer -> Integer
hostsFor s less = s - 2 - less `mod` (s `div` 2)

wish :: (String, (Integer, Integer)) -> (String, Integer)
wish (name, (e, less)) = (name, hostsFor (given (name, (e, less))) less)

-- The addresses in all subnets that have at least m addresses.
taken :: Integer -> [(String, (Integer, Integer))] -> Integer
taken _ [] = 0
taken m (w : ws) = (if given w >= m then given w else 0) + taken m ws

-- The addresses handed out before the turn of x, which is after xs and before
-- ys in the list.
ahead :: [(String, (Integer, Integer))] -> (String, (Integer, Integer)) -> [(String, (Integer, Integer))] -> Integer
ahead xs x ys = taken (given x) xs + taken (given x + 1) ys

-- ---- the answer

row :: (String, (Integer, Integer)) -> Integer -> String
row x a = fst x ++ " " ++ address a ++ "/" ++ digits (lengthOf x) ++ " " ++ address (a + 1) ++ "-" ++ address (a + given x - 2)

-- The lines accepted for x: only this one, but for an empty name also the same
-- line without the space in front.
rows :: (String, (Integer, Integer)) -> Integer -> [String]
rows x a = row x a : (if null (fst x) then [drop 1 (row x a)] else [])

linesFrom :: Int -> Either String [String] -> [String]
linesFrom n (Right ls) = drop n ls
linesFrom _ (Left _) = []

unreadable :: String -> [(String, Integer)] -> Bool
unreadable t ws = subnetPlan t ws == Left ("cannot read: " ++ t)

noNetwork :: String -> [(String, Integer)] -> Bool
noNetwork t ws = subnetPlan t ws == Left ("not a network: " ++ t)

-- ---- the properties

place :: Integer -> Integer -> Int
place i n = fromInteger (i `mod` n)

spoil :: Integer -> Maybe Char -> String
spoil i (Just c) = take (place i 10) "1.2.3.4/5" ++ c : drop (place i 10) "1.2.3.4/5"
spoil i Nothing = take (place i 9) "1.2.3.4/5" ++ drop (place i 9 + 1) "1.2.3.4/5"

noDigit :: Maybe Char -> Bool
noDigit (Just c) = c < '0' || c > '9'
noDigit Nothing = True

-- Take the block 1.2.3.4/5 and leave out any one character, or insert one that
-- is not a digit, for example a blank or a second slash: it cannot be read.
-- That is the answer whatever is in the list, and even though this block would
-- not be a network either.
p_spoiltBlock :: Integer -> Maybe Char -> [(String, Integer)] -> Say
p_spoiltBlock i c ws = is (noDigit c) ==> is (unreadable (spoil i c) ws)

-- An edited block: from its i-th character on, n characters are left out and
-- others are inserted there.
-- Any text can come out: leave out everything and insert the text.
edited :: Integer -> Integer -> Integer -> Int -> [Either Integer Char] -> String
edited q a i n cs = take k b ++ map sign cs ++ drop n (drop k b)
  where
    b = blockAt q a
    k = place i (toInteger (length b + 1))

-- One of the characters that occur in blocks, or a space, or any character.
sign :: Either Integer Char -> Char
sign (Left i) = "0123456789 ./" !! place i 13
sign (Right c) = c

-- The runs of digits in a text, split at every other character: 10.2/3 gives
-- 10, 2 and 3.
runs :: String -> [String]
runs t = case span (not . noDigit . Just) t of
  (ds, _ : rest) -> ds : runs rest
  (ds, []) -> [ds]

-- Whether the text is one of the numbers 0, 1, 2 .. m in the usual notation.
upTo :: Integer -> String -> Bool
upTo m ds = any (\n -> digits n == ds) [0 .. m]

isBlock :: String -> Bool
isBlock t = case runs t of
  [a, b, c, d, l] -> t == a ++ "." ++ b ++ "." ++ c ++ "." ++ d ++ "/" ++ l && all (upTo 255) [a, b, c, d] && upTo 30 l
  _ -> False

-- A text of any kind is read as a block only if it is, from its first character
-- to its last, four numbers from 0 to 255 with dots between them, a slash and a
-- number from 0 to 30, all written without superfluous zeros.
-- Any other text cannot be read, and the answer quotes it as it is. Both hold
-- whatever is in the list.
p_onlyBlocksAreRead :: Integer -> Integer -> Integer -> Int -> [Either Integer Char] -> [(String, Integer)] -> Say
p_onlyBlocksAreRead q a i n cs ws = is (unreadable (edited q a i n cs) ws == not (isBlock (edited q a i n cs)))

dotted :: [Integer] -> String
dotted [] = ""
dotted [n] = digits (abs n)
dotted (n : ns) = digits (abs n) ++ "." ++ dotted ns

-- An address with more or fewer than four numbers cannot be read, whatever the
-- numbers and the prefix length are and whatever is in the list.
p_fourNumbers :: [Integer] -> Integer -> [(String, Integer)] -> Say
p_fourNumbers ns l ws = is (length ns /= 4) ==> is (unreadable (dotted ns ++ "/" ++ digits (abs l)) ws)

limit :: Integer -> Integer
limit i = if i == 4 then 30 else 255

written :: Bool -> Integer -> String
written zero n = if zero then "0" ++ digits n else digits n

-- A block with s in place of one of its five numbers, which are counted from 0.
fill :: Integer -> Integer -> Integer -> String -> String
fill q a i s = part 0 ++ "." ++ part 1 ++ "." ++ part 2 ++ "." ++ part 3 ++ "/" ++ part 4
  where
    part j = if i == j then s else digits (if j == 4 then prefix q else a `div` 256 ^ (3 - j) `mod` 256)

-- A number near the limit m or near 0; in both cases any number from 0 up is
-- possible.
near :: Bool -> Integer -> Integer -> Integer
near top m d = max 0 (if top then m + d else d)

-- Each of the five numbers of a block can be read up to its limit, 255 or,
-- after the slash, 30, and not beyond, whatever the other four are and whatever
-- is in the list.
-- With one more zero in front it cannot be read either, not even as 00.
p_numbersOfBlock :: Integer -> Integer -> Integer -> Bool -> Integer -> Bool -> [(String, Integer)] -> Say
p_numbersOfBlock q a i top d zero ws = is (unreadable (fill q a j (written zero n)) ws == (zero || n > limit j))
  where
    j = i `mod` 5
    n = near top (limit j) d

shifted :: Integer -> Integer -> Integer
shifted k e = (k * 2 ^ (e `mod` 32)) `mod` size 0

-- A block is refused as not a network exactly when its address is not a
-- multiple of its size, in whichever of the four numbers the bits are.
-- This is checked before anything in the list.
p_bitsBehindPrefix :: Integer -> Integer -> Integer -> [(String, Integer)] -> Say
p_bitsBehindPrefix q k e ws = is (noNetwork (blockAt q (shifted k e)) ws == (shifted k e `mod` room q /= 0))

-- The first name in the list with zero or fewer hosts is the one refused for
-- it, whatever comes after it.
-- This holds also when the names before it have no room in the block.
p_noHosts :: Integer -> Integer -> [(String, (Integer, Integer))] -> String -> Integer -> [(String, Integer)] -> Say
p_noHosts q k xs name h ys = is (plan q k (map wish xs ++ (name, negate (abs h)) : ys) == Left ("no hosts for " ++ name))

-- A single name gets into the block as long as its hosts and two more addresses
-- do, up to the last address.
-- With one host more there is no room for it, even in the largest block that
-- there is.
p_aloneUpToTheLimit :: Integer -> Integer -> String -> Integer -> Say
p_aloneUpToTheLimit q k name d = is ((plan q k [(name, max 1 (room q - 2 + d))] == Left ("no room for " ++ name)) == (d > 0))

-- If all fit, the line of a name is at its place in the list and shows the
-- smallest subnet that is large enough, with its first and last usable host.
-- The subnet begins directly after all larger ones and those of the same size
-- from earlier in the list.
-- Where the name is the empty text, the space between name and subnet may be
-- there or not, since the wish shows it only after a name that has letters; the
-- rest of that line is as exact as in any other.
p_lineOfName :: Integer -> Integer -> [(String, (Integer, Integer))] -> (String, (Integer, Integer)) -> [(String, (Integer, Integer))] -> Say
p_lineOfName q k xs x ys = is (taken 0 (xs ++ x : ys) <= room q) ==> is (any (\line -> take 1 (linesFrom (length xs) (plan q k (map wish (xs ++ x : ys)))) == [line]) (rows x (start q k + ahead xs x ys)))

-- If all fit, there is exactly one more line after the lines of the names, with
-- the size of the block minus the sizes of all subnets.
-- For an empty list it is the only line.
p_freeAtTheEnd :: Integer -> Integer -> [(String, (Integer, Integer))] -> Say
p_freeAtTheEnd q k ws = is (taken 0 ws <= room q) ==> is (linesFrom (length ws) (plan q k (map wish ws)) == ["free " ++ digits (room q - taken 0 ws)])

-- The name whose subnet does not fit into a block of r addresses, although all
-- those handed out before it do.
firstOut :: Integer -> [(String, (Integer, Integer))] -> [(String, (Integer, Integer))] -> String
firstOut _ _ [] = ""
firstOut r xs (x : ys) = if ahead xs x ys <= r && r < ahead xs x ys + given x then fst x else firstOut r (x : xs) ys

-- If the subnets together are larger than the block, the plan is refused, and
-- the name in the refusal is the first that does not fit when the largest come
-- first and equal ones in list order.
-- It makes no difference that a later and smaller one would still fit.
p_noRoom :: Integer -> Integer -> [(String, (Integer, Integer))] -> Say
p_noRoom q k ws = is (taken 0 ws > room q) ==> is (plan q k (map wish ws) == Left ("no room for " ++ firstOut (room q) [] ws))
