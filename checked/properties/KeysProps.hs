-- | What the functions of `Keys` are for: `value` returns the first value of a
-- key, `held` says whether a list has a card, `without` removes a text from
-- the front of another one and `under` says whether it is there, `aboveSuit`
-- counts the suits that are dearer by the three prices, and `aboveCard` the
-- cards that have a higher number.
-- free up to 11: held: not free, only rare: `p_heldOccurs` refuses each change, but at arguments that a test of small values seldom draws
-- free up to 6: value: not free, only rare: `p_valueFirst` and `p_valueNone` refuse each change, but at arguments that a test of small values seldom draws
-- no answer: price: it is a method of a class, which this run cannot change
module KeysProps where

import Keys
import Numeric.Natural (Natural)
import Say

hasKey :: String -> [(String, Natural)] -> Bool
hasKey _ [] = False
hasKey k ((l, _) : ls) = k == l || hasKey k ls

occurs :: Card -> [Card] -> Natural
occurs _ [] = 0
occurs x (y : ys) = if x == y then 1 + occurs x ys else occurs x ys

-- | How many are not dearer, by their prices.
notDearer :: Suit -> [Suit] -> Natural
notDearer _ [] = 0
notDearer s (t : ts) = if price t <= price s then 1 + notDearer s ts else notDearer s ts

count :: [Suit] -> Natural
count [] = 0
count (_ : ts) = 1 + count ts

-- not proved: the tree of the properties has another name for an instance than the proofs of the program, which it takes over
p_valueFirst :: String -> Natural -> [(String, Natural)] -> [(String, Natural)] -> Say
p_valueFirst k n before after = is (not (hasKey k before)) ==> case value k (before ++ (k, n) : after) of { Just m -> is (m == n); Nothing -> is False }

-- not proved: the tree of the properties has another name for an instance than the proofs of the program, which it takes over
p_valueNone :: String -> [(String, Natural)] -> Say
p_valueNone k ls = case value k ls of { Just _ -> is (hasKey k ls); Nothing -> is (not (hasKey k ls)) }

-- not proved: the tree of the properties has another name for an instance than the proofs of the program, which it takes over
p_heldOccurs :: Card -> [Card] -> Say
p_heldOccurs x ys = is (held x ys == (occurs x ys /= 0))

-- not proved: the tree of the properties has another name for an instance than the proofs of the program, which it takes over
p_withoutFront :: String -> String -> Say
p_withoutFront x y = case without x (x ++ y) of { Just r -> is (r == y); Nothing -> is False }

-- not proved: the tree of the properties has another name for an instance than the proofs of the program, which it takes over
p_withoutBack :: String -> String -> Say
p_withoutBack x y = case without x y of { Just r -> is (under x y) /\ is (x ++ r == y); Nothing -> is (not (under x y)) }

-- not proved: the tree of the properties has another name for an instance than the proofs of the program, which it takes over
p_aboveCount :: Suit -> [Suit] -> Say
p_aboveCount s ts = is (aboveSuit s ts + notDearer s ts == count ts)

-- not proved: the tree of the properties has another name for an instance than the proofs of the program, which it takes over
p_aboveParts :: Card -> [Card] -> [Card] -> Say
p_aboveParts x xs ys = is (aboveCard x (xs ++ ys) == aboveCard x xs + aboveCard x ys)

-- | Compares the numbers and not the prices, which the default `dearer` of the
-- class compares.
-- not proved: the tree of the properties has another name for an instance than the proofs of the program, which it takes over
p_aboveOne :: Suit -> Natural -> Suit -> Natural -> Say
p_aboveOne s m t n = is (aboveCard (Card s m) [Card t n] == (if n > m then 1 else 0))

-- not proved: the tree of the properties has another name for an instance than the proofs of the program, which it takes over
p_vowelsOnly :: Char -> Say
p_vowelsOnly c = is (vowel c == (case c of { 'a' -> True; 'e' -> True; 'i' -> True; 'o' -> True; 'u' -> True; _ -> False }))

-- | Letters that a test seldom draws: the five vowels, and some letters that
-- are not vowels.
-- not proved: `p_vowelsOnly` states it for every character
p_vowelsNamed :: Say
p_vowelsNamed = is (all vowel "aeiou") /\ is (not (any vowel "yhwAEIOU"))

-- | This fixes the prices: `p_aboveCount` holds for any three.
-- not proved: not attempted yet
p_prices :: Say
p_prices = is (price Clubs == 1) /\ is (price Hearts == 3) /\ is (price Spades == 4)

-- not proved: not attempted yet
p_priceOfCard :: Suit -> Natural -> Say
p_priceOfCard s n = is (price (Card s n) == price s * n)

-- | Compares the prices, which p_prices shows to be different, and does not use
-- the equality of the program, which p_heldOccurs uses on both sides.
-- not proved: not attempted yet
p_heldOne :: Suit -> Natural -> Suit -> Natural -> Say
p_heldOne s m t n = is (held (Card s m) [Card t n] == (price s == price t && m == n))
