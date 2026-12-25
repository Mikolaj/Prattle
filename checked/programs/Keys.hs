-- Functions with a class: functions of the library at usual, derived and nested
-- instances, and a class of the program.
module Keys where
import Data.List (isPrefixOf, stripPrefix)
import Numeric.Natural (Natural)

data Suit = Clubs | Hearts | Spades deriving (Eq, Ord)
data Card = Card Suit Natural deriving (Eq, Ord)

class Priced a where
  price :: a -> Natural
  dearer :: a -> a -> Bool
  dearer x y = price y < price x

instance Priced Suit where
  price Clubs = 1
  price Hearts = 3
  price Spades = 4

instance Priced Card where
  price (Card s n) = price s * n
  dearer (Card _ m) (Card _ n) = n < m

vowel :: Char -> Bool
vowel c = c `elem` "aeiou"

value :: String -> [(String, Natural)] -> Maybe Natural
value = lookup

held :: Card -> [Card] -> Bool
held = elem

under :: String -> String -> Bool
under = isPrefixOf

without :: String -> String -> Maybe String
without = stripPrefix

-- | How many items are dearer than a given one, for any class instance.
above :: Priced a => a -> [a] -> Natural
above _ [] = 0
above x (y : ys) = if dearer y x then 1 + above x ys else above x ys

aboveCard :: Card -> [Card] -> Natural
aboveCard = above

aboveSuit :: Suit -> [Suit] -> Natural
aboveSuit = above
