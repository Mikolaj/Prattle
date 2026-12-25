-- | Loops of the library with an `Eq` constraint, each used at one closed type
-- in the program, so that GHC's text of them is read at that type. One of
-- them is used in an instance.
module Found (outside, inBag, called, starts, after, alikeLists) where
import Data.List (isPrefixOf, stripPrefix)
import Numeric.Natural (Natural)

class Holds c where holds :: c -> Natural -> Bool
newtype Bag = Bag [Natural]
instance Holds Bag where holds (Bag xs) x = x `elem` xs

inBag :: Bag -> Natural -> Bool
inBag = holds

outside :: [Natural] -> [Natural] -> [Natural]
outside xs ys = filter (\x -> not (x `elem` ys)) xs

called :: Natural -> [(Natural, Bool)] -> Maybe Bool
called = lookup

starts :: [Natural] -> [Natural] -> Bool
starts = isPrefixOf

after :: [Natural] -> [Natural] -> Maybe [Natural]
after = stripPrefix

alikeLists :: [Natural] -> [Natural] -> Bool
alikeLists xs ys = xs == ys
