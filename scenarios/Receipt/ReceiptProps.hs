-- | The till receipt of a corner shop: from the price list and the scans to the
-- text that the customer gets.
-- It has a line for each article that is kept, a line for what an offer takes
-- off, the sum to pay, and how many scans were not read.
-- free: whether a count in digits other than 0 to 9 is read or counts as not read
-- free: how a line end, a tab or another control character in a name is printed: as it is, as one other character such as a blank or a question mark, or not at all
-- free: whether an accent that is a separate character, such as U+0301 after its letter, is one of the 16 characters of a name or counts together with its letter as one
module ReceiptProps where

import Receipt (Item (Item), receipt)
import Say

-- ---- the layout, as the wish describes it

digit :: Integer -> Char
digit n = toEnum (fromEnum '0' + fromInteger (n `mod` 10))

digits :: Integer -> String
digits n = if n < 10 then [digit n] else digits (n `div` 10) ++ [digit n]

inThree :: Integer -> String
inThree n = [digit (n `div` 100), digit (n `div` 10), digit n]

money :: Integer -> String
money n = digits (n `div` 100) ++ "." ++ [digit (n `div` 10), digit n]

fill :: Int -> String -> String
fill w t = t ++ replicate (w - length t) ' '

right :: Int -> String -> String
right w t = replicate (w - length t) ' ' ++ t

article :: String -> Integer -> Integer -> String
article nm n p = take 16 (fill 16 nm) ++ right 4 (digits n) ++ right 9 (money (n * max 0 p))

offer :: Integer -> String
offer a = fill 20 "  offer" ++ right 9 ('-' : money a)

total :: Integer -> String
total a = fill 20 "TOTAL" ++ right 9 (money a)

note :: Integer -> String
note n = if n == 0 then "" else "Not read: " ++ digits n ++ "\n"

-- ---- reading a receipt

begins :: String -> String -> Bool
begins t u = take (length t) u == t

-- The number made of the digits of a text: 960 for "9.60".
number :: String -> Integer
number t = numberFrom 0 t

numberFrom :: Integer -> String -> Integer
numberFrom n [] = n
numberFrom n (c : cs) = numberFrom (if elem c "0123456789" then 10 * n + toInteger (fromEnum c - fromEnum '0') else n) cs

-- The amount in a line. It starts after 20 characters if the number of pieces
-- is below 10000.
pence :: String -> Integer
pence l = if elem '-' (drop 20 l) then negate (number (drop 20 l)) else number (drop 20 l)

totalOf :: String -> Integer
totalOf out = sum (map pence (filter (begins "TOTAL") (lines out)))

otherLines :: String -> Integer
otherLines out = sum (map pence (filter (not . begins "TOTAL") (lines out)))

-- The receipt without the line about scans that were not read.
bill :: String -> [String]
bill out = filter (not . begins "Not read: ") (lines out)

unread :: String -> Integer
unread out = sum (map number (filter (begins "Not read: ") (lines out)))

-- ---- a shop with two articles, TEA for True and MILK for False, and scans of them

codeOf :: Bool -> String
codeOf b = if b then "TEA" else "MILK"

nameOf :: Bool -> String
nameOf b = if b then "Tea" else "Milk"

shop :: Integer -> Integer -> [Item]
shop p q = shopWith p q 0

-- Both articles with this `every`.
shopWith :: Integer -> Integer -> Integer -> [Item]
shopWith p q e = [Item "MILK" "Milk" p e, Item "TEA" "Tea" q e]

scan :: String -> Integer -> String
scan c n
  | n == 1 = c
  | n < 0 = '-' : scan c (negate n)
  | otherwise = c ++ "*" ++ digits n

-- From -999 to 999 pieces of one of the two articles; with a negative number
-- they are taken back.
move :: (Bool, Integer) -> String
move (b, n) = scan (codeOf b) (n `rem` 1000)

-- From 1 to 999 pieces.
bought :: Integer -> Integer
bought k = 1 + k `mod` 999

-- The characters that a code may have.
plain :: Char -> Bool
plain c = (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9')

-- ---- the characters of a name

-- A line end, a tab or another control character.
control :: Char -> Bool
control c = c < ' ' || (c >= '\x7F' && c <= '\x9F') || c == '\x2028' || c == '\x2029'

-- A combining accent, or any character of a part of Unicode that has combining
-- accents.
-- None of these accents is below U+0300 or in the ranges here: Greek and
-- Cyrillic, Armenian, precomposed letters with accents and punctuation,
-- symbols, Chinese and Japanese, Korean.
mark :: Char -> Bool
mark c = c >= '\x300' && not (any (\(a, b) -> c >= a && c <= b)
  [('\x370', '\x482'), ('\x48A', '\x590'), ('\x1E00', '\x20CF'), ('\x2100', '\x2CEE'), ('\x30A0', '\xA66E'), ('\xAC00', '\xD7FF')])

ordinary :: Char -> Bool
ordinary c = not (control c || mark c)

-- ---- a shop with any number of articles: the codes are A0, A1 and so on

codeNo :: Integer -> String
codeNo i = 'A' : digits i

-- One piece of each of the first n articles.
oneEach :: Int -> [String]
oneEach n = map codeNo (take n [0 ..])

-- ---- the properties

-- The line of an article has the name cut or filled to 16 characters, the
-- pieces in 4, and pieces times price in 9, before any offer; a negative price
-- is zero.
-- Numbers that are too wide push the line out, and no digit is lost.
-- This is for names of ordinary characters, which include precomposed letters
-- with an accent. It leaves open how a name with a control character or a
-- combining accent (see `control` and `mark`) is printed, since the wish
-- does not say what happens to the first and whether the second counts as a
-- character; what holds for such names is in p_anyName.
p_articleLine :: Bool -> String -> Integer -> Integer -> Integer -> Say
p_articleLine big nm p e k =
  if big then firstLine (filter ordinary nm) (100000 * p) e 11 (bought k) else firstLine (filter ordinary nm) p e 0 (bought k)

firstLine :: String -> Integer -> Integer -> Int -> Integer -> Say
firstLine nm p e r n =
  is (begins (article nm (n + 999 * toInteger r) p ++ "\n")
             (receipt [Item "TEA" nm p e] (("TEA*" ++ digits n) : replicate r "TEA*999")))

-- Whatever characters a name has, they are printed in their order, cut or
-- filled to 16; only a control character may be left out or printed as any one
-- character, and combining accents (see `mark`) may be printed in addition to
-- the 16.
-- Everything after the name, on its line and below, is the same as with the
-- name Tea.
p_anyName :: [(String, Int)] -> String -> Integer -> Integer -> Integer -> Say
p_anyName parts t p e k = printedAs (oddName parts t) (receiptFor (oddName parts t) p e k) (drop 16 (receiptFor "Tea" p e k))

printedAs :: String -> String -> String -> Say
printedAs nm out rest =
  is (drop (length out - length rest) out == rest) /\ is (fits nm (take (length out - length rest) out))

receiptFor :: String -> Integer -> Integer -> Integer -> String
receiptFor nm p e k = receipt [Item "TEA" nm p e, Item "MILK" "Milk" 115 0] ["TEA*" ++ digits (bought k), "MILK", "SOAP"]

-- The texts, each followed by a control character or a combining accent, and
-- then the last text.
oddName :: [(String, Int)] -> String -> String
oddName parts t = concatMap (\(u, i) -> u ++ take 1 (drop (i `mod` 8) "\n\t\r\DEL\x85\x2028\x301\x308")) parts ++ t

-- Whether the name may be printed as this text: it is 16 characters wide, or
-- wider by at most the number of accents in it, and has only blanks after the
-- name.
fits :: String -> String -> Bool
fits nm x =
  length x >= 16 && length x <= 16 + length (filter mark x) && any (\n -> all (== ' ') (drop n x)) (ended nm x [0])

-- The positions in the text at which the printed name may end, given those at
-- which it may begin.
-- A control character is printed as nothing or as any one character, any other
-- character as itself; at the end of the text the rest of the name is cut.
ended :: String -> String -> [Int] -> [Int]
ended [] _ at = at
ended (c : cs) x at =
  ended cs x [n | n <- [0 .. length x], ((control c || n == length x) && elem n at) || (elem (n - 1) at && (control c || take 1 (drop (n - 1) x) == [c]))]

-- Of the pieces that are kept in the end, one of each full `every` is free,
-- whichever scans they came in; with an `every` below 2 none is.
-- If any is free, the offer line comes after the line of the article, also at
-- price zero; then comes what is left to pay, and nothing more.
p_offer :: Integer -> Integer -> Integer -> Integer -> Integer -> Say
p_offer p e a b c = afterArticle p e (bought a) (bought b) (1 + c `mod` bought a)

afterArticle :: Integer -> Integer -> Integer -> Integer -> Integer -> Say
afterArticle p e a b c =
  is (drop 1 (lines (receipt [Item "TEA" "Tea" p e] ["TEA*" ++ digits a, "-TEA*" ++ digits c, "TEA*" ++ inThree b]))
      == offerAndTotal (max 0 p) (a + b - c) (freeOf e (a + b - c)))

freeOf :: Integer -> Integer -> Integer
freeOf e n = if e < 2 then 0 else n `div` e

offerAndTotal :: Integer -> Integer -> Integer -> [String]
offerAndTotal p n f = if f > 0 then [offer (f * p), total ((n - f) * p)] else [total (n * p)]

-- However many articles there are, the line of each is directly followed by the
-- line of its offer, if any piece is free, and the articles come in the order
-- of their first scans.
-- Each article is scanned twice, the second time in the opposite order, and the
-- price list has them in the opposite order too.
p_offerBelow :: [(Integer, (Integer, Integer))] -> Say
p_offerBelow gs =
  is (filter (not . begins "TOTAL") (lines (receipt (reverse (goods 0 gs)) (buys 0 gs ++ reverse (oneEach (length gs)))))
      == blocks 0 gs)

blocks :: Integer -> [(Integer, (Integer, Integer))] -> [String]
blocks _ [] = []
blocks i ((p, (e, k)) : gs) = lineAndOffer (nameNo i) p (bought k + 1) (freeOf e (bought k + 1)) ++ blocks (i + 1) gs

lineAndOffer :: String -> Integer -> Integer -> Integer -> [String]
lineAndOffer nm p n f = article nm n p : (if f > 0 then [offer (f * max 0 p)] else [])

-- On the line of each article the amount is the number of pieces on that line
-- times the price of its code, a negative price being zero. This holds for
-- all scans of the two articles, in any order, taken back or not, and for any
-- offer.
-- The pieces are those that the same scans give in a shop where nothing costs
-- anything: they do not depend on prices and offers.
p_amounts :: Integer -> Integer -> Integer -> [(Bool, Integer)] -> Say
p_amounts p q e s =
  each [(False, p), (True, q)] (\(b, r) ->
    is (linesOf b (receipt (shopWith p q e) (map move s))
        == [article (nameOf b) n r | n <- shown b (receipt (shop 0 0) (map move s))]))

linesOf :: Bool -> String -> [String]
linesOf b out = filter (begins (fill 16 (nameOf b))) (lines out)

-- However long the names of the articles are, the receipt is the same as with
-- only the first 16 characters of the names: the rest is not printed and makes
-- no line wider.
-- The first 16 and the next one are ordinary characters here, the rest are any
-- characters. It leaves open whether more of a name is printed if a control
-- character or a combining accent is among the first 17, since the wish does
-- not say whether these count.
p_longNames :: [(String, String)] -> Integer -> Integer -> Integer -> Say
p_longNames us p e k =
  is (withNames p e k (map (\(u, v) -> fill 16 (filter ordinary u) ++ behind v) us)
      == withNames p e k (map (\(u, _) -> take 16 (fill 16 (filter ordinary u))) us))

-- The text, with a dash in front if it begins with a character that is not
-- ordinary.
behind :: String -> String
behind v = if all ordinary (take 1 v) then v else '-' : v

-- The receipt for articles with these names, with the same number of pieces of
-- each.
withNames :: Integer -> Integer -> Integer -> [String] -> String
withNames p e k nms =
  receipt (zipWith (\i nm -> Item (codeNo i) nm p e) [0 ..] nms) (map (++ "*" ++ digits (bought k)) (oneEach (length nms)))

-- TOTAL is the sum of the amounts on the lines above it, with those of the
-- offers taken off.
-- It is also what the customer would pay in total if each article were bought
-- alone: no price and no offer depends on the other articles.
p_total :: [(Integer, (Integer, Integer))] -> Say
p_total gs = is (totalOf (till gs) == otherLines (till gs)) /\ is (totalOf (till gs) == sum (map alone gs))

-- The receipt for any number of articles, each given by its price, its `every`
-- and its pieces.
till :: [(Integer, (Integer, Integer))] -> String
till gs = receipt (goods 0 gs) (buys 0 gs)

alone :: (Integer, (Integer, Integer)) -> Integer
alone g = totalOf (till [g])

goods :: Integer -> [(Integer, (Integer, Integer))] -> [Item]
goods _ [] = []
goods i ((p, (e, _)) : gs) = Item (codeNo i) (nameNo i) p e : goods (i + 1) gs

nameNo :: Integer -> String
nameNo i = "Soap " ++ digits i

buys :: Integer -> [(Integer, (Integer, Integer))] -> [String]
buys _ [] = []
buys i ((_, (_, k)) : gs) = (codeNo i ++ "*" ++ digits (bought k)) : buys (i + 1) gs

-- One more scan at the end adds its pieces or takes them back, and an article
-- with none left has no line.
-- If it takes back more than is there, and only then, it changes no pieces and
-- counts as not read; the other article stays as it was.
p_lastScan :: [(Bool, Integer)] -> Bool -> Integer -> Say
p_lastScan s b n = step b (n `rem` 1000) (receipt (shop 0 0) (map move s)) (receipt (shop 0 0) (map move (s ++ [(b, n)])))

step :: Bool -> Integer -> String -> String -> Say
step b n before after
  | sum (shown b before) + n >= 0 =
      is (shown b after == above (sum (shown b before) + n)) /\ is (unread after == unread before) /\ others
  | otherwise =
      is (shown b after == shown b before) /\ is (unread after == unread before + 1) /\ others
  where
    others :: Say
    others = is (shown (not b) after == shown (not b) before)

above :: Integer -> [Integer]
above n = if n > 0 then [n] else []

-- The pieces on each line of this article; empty if it has no line.
shown :: Bool -> String -> [Integer]
shown b out = piecesIn (nameOf b) (map words (lines out))

piecesIn :: String -> [[String]] -> [Integer]
piecesIn _ [] = []
piecesIn nm ((a : n : _) : ls) = if a == nm then number n : piecesIn nm ls else piecesIn nm ls
piecesIn nm (_ : ls) = piecesIn nm ls

-- The articles come in the order of their first accepted scans, not in the
-- order of the price list.
-- A refused scan does not count for this, and an article that was taken back to
-- zero and comes again keeps its place.
p_order :: Bool -> [(Bool, Integer)] -> Say
p_order b s =
  is (map (take 16) (take 2 (lines (receipt (shop 115 240) (comeAndGo b ++ map move s ++ [codeOf b, codeOf (not b)]))))
      == [fill 16 (nameOf b), fill 16 (nameOf (not b))])

-- The second article is refused, then the first one is scanned, then the second
-- one, and then the first one is taken back.
comeAndGo :: Bool -> [String]
comeAndGo b = ['-' : codeOf (not b), codeOf b, codeOf (not b), '-' : codeOf b]

-- An accepted scan of zero pieces, such as A0*0 or -A0*0, gives its article a
-- place in the order just like a scan with pieces.
-- The first scans have zero, one or two pieces. One more piece of each article
-- comes later, in the opposite order, and the receipt is the same as if it had
-- come with the first scan.
p_zeroPlace :: [(Bool, Integer)] -> Say
p_zeroPlace zs =
  is (receipt (articles zs) (zipWith opening [0 ..] zs ++ reverse (oneEach (length zs)))
      == receipt (articles zs) (zipWith (\i (_, k) -> codeNo i ++ "*" ++ digits (k `mod` 3 + 1)) [0 ..] zs))

articles :: [(Bool, Integer)] -> [Item]
articles zs = goods 0 (map (\(_, k) -> (115, (0, k))) zs)

-- Zero pieces are written with one, two or three zeros, with or without a minus
-- in front.
opening :: Integer -> (Bool, Integer) -> String
opening i (back, k)
  | k `mod` 3 == 0 = (if back then "-" else "") ++ codeNo i ++ "*" ++ replicate (1 + fromInteger (k `div` 3 `mod` 3)) '0'
  | otherwise = codeNo i ++ "*" ++ digits (k `mod` 3)

-- A scan of another form or with an unknown code, wherever it comes, leaves all
-- lines as they are and adds one to the number of scans not read.
p_notRead :: String -> [(Bool, Integer)] -> [(Bool, Integer)] -> Say
p_notRead x s t =
  each (badScans x) (\y -> oneMore (receipt (shop 115 240) (map move s ++ map move t))
                                   (receipt (shop 115 240) (map move s ++ [y] ++ map move t)))

oneMore :: String -> String -> Say
oneMore before after = is (bill after == bill before) /\ is (unread after == unread before + 1)

badScans :: String -> [String]
badScans x =
  [ "", "-", "*2", "tea", "SOAP", "TEA2", "--TEA", "TEA*", "TEA*-1", "TEA* 2", "TEA*0001", "TEA*1000", "TEA*2*2"
  , "TEA-", "TEA*2\160", "TEA*\233", ' ' : x, x ++ "." ]

-- A scan that has, at any place, a character other than plain letters, digits,
-- the star and the minus changes no line and counts as not read, even if the
-- price list has an item with exactly this text as its code.
-- Characters beyond the first 128 are covered here only in the code and not in
-- the count, since a count in other digits is left open.
p_otherSign :: Char -> Int -> String -> [(Bool, Integer)] -> Say
p_otherSign c k x s =
  each (withSign (otherSign c) k x) (\y ->
    oneMore (receipt (shop 115 240) (map move s ++ ["TEA*9"]))
            (receipt (map sweets (withSign (otherSign c) k x) ++ shop 115 240) (map move s ++ ["TEA*9", y])))

sweets :: String -> Item
sweets c = Item c "Sweets" 5 0

-- This character, or a blank or an underscore if a scan may have this one.
otherSign :: Char -> Char
otherSign c
  | plain c || c == '*' || c == '-' = if c < 'a' then ' ' else '_'
  | otherwise = c

-- Scans of TEA, and any text, with this character inserted at a place given by
-- the number.
withSign :: Char -> Int -> String -> [String]
withSign c k x =
  [ putIn c k "TEA", putIn c k "-TEA", putIn c k "TEA" ++ "*2", '-' : putIn c k "TEA" ++ "*2"
  , "TEA*" ++ putIn basic k "2", putIn basic k x ]
  where
    basic :: Char
    basic = if c < '\128' then c else ' '

putIn :: Char -> Int -> String -> String
putIn c k t = take (k `mod` (length t + 1)) t ++ [c] ++ drop (k `mod` (length t + 1)) t

-- An item whose code is already in the price list changes nothing: the first
-- one counts.
-- Nor does an item whose code is empty or has anything but plain letters and
-- digits in it, even if exactly that code is scanned.
p_priceList :: String -> String -> Integer -> Integer -> [(Bool, Integer)] -> Say
p_priceList x nm p e s =
  is (receipt (shop 115 240 ++ [Item "TEA" nm p e]) ("TEA" : map move s) == receipt (shop 115 240) ("TEA" : map move s))
    /\ each (badCodes x) (\c ->
         is (receipt (Item c nm p e : shop 115 240) (c : map move s) == receipt (shop 115 240) (c : map move s)))

badCodes :: String -> [String]
badCodes x = ["", "-TEA", "TEA*2", "TEA ", "T\201A", x ++ "."]

-- A code may be any plain letters and digits, also only digits or with a digit
-- in front: an article with such a code is scanned, taken back and printed just
-- as if its code were TEA.
p_anyCode :: Integer -> String -> String -> Integer -> Integer -> [(Bool, Integer)] -> Say
p_anyCode d x nm p e s = each (plainCodes d x) (\c -> is (sale c nm p e s == sale "TEA" nm p e s))

-- None of these is MILK, the code of the other article.
plainCodes :: Integer -> String -> [String]
plainCodes d x = [digits (abs d), digit d : filter plain x, filter plain x ++ [digit d], 'm' : filter plain x, 'T' : filter plain x]

sale :: String -> String -> Integer -> Integer -> [(Bool, Integer)] -> String
sale c nm p e s =
  receipt [Item "MILK" "Milk" 115 0, Item c nm p e] (c : map (\(b, n) -> scan (if b then c else "MILK") (n `rem` 1000)) s)

-- With an empty price list no scan is read, whatever its text: the receipt is a
-- TOTAL of 0.00 and then the number of scans.
-- Without any scans there is no line on scans not read. Each line ends with a
-- newline.
p_nothingKnown :: [String] -> Say
p_nothingKnown xs = is (receipt [] xs == total 0 ++ "\n" ++ note (toInteger (length xs)))
