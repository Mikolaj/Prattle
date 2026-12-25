-- | Functions over `Ord`: functions of the program for any instance, used
-- at derived and handwritten instances and at those of the library, and
-- `compare` on lists.
module Order where
import Numeric.Natural (Natural)

data Suit = Clubs | Hearts | Spades deriving (Eq, Ord)
data Card = Card Suit Natural deriving Eq
data Pair = Pair Natural Suit deriving (Eq, Ord)

-- | Compares the numbers, and the suits if the numbers are the same.
instance Ord Card where
  compare (Card s m) (Card t n) = case compare m n of
    EQ -> compare s t
    o -> o

-- | Inserts into a sorted list, for any instance.
insertBy' :: Ord a => a -> [a] -> [a]
insertBy' x [] = [x]
insertBy' x (y : ys) = if x <= y then x : y : ys else y : insertBy' x ys

-- | The largest element, for any instance.
largest :: Ord a => a -> [a] -> a
largest x [] = x
largest x (y : ys) = largest (max x y) ys

deal :: Card -> [Card] -> [Card]
deal = insertBy'

best :: Card -> [Card] -> Card
best = largest

bestInt :: Int -> [Int] -> Int
bestInt = largest

bestPair :: Pair -> [Pair] -> Pair
bestPair = largest

order :: [Int] -> [Int] -> Ordering
order = compare

before :: String -> String -> Bool
before = (<)

words' :: String -> [String] -> [String]
words' = insertBy'

both' :: (Int, Char) -> (Int, Char) -> Ordering
both' = compare

-- | This has no argument, and the theorem has no premise. The instance compares
-- the number and then the suit, which is not the order of the fields.
closedBest :: Card
closedBest = largest (Card Spades 2) [Card Hearts 3, Card Clubs 3]
