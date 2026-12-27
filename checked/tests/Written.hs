-- | Functions for which the tool that writes hand files, `checked/writes.py`,
-- once wrote a file that AnTT refused, or one whose theorem says nothing
-- where GHC has a value. `checked/tests/written.sh` has it write most of them
-- again, with nothing by hand, and compares each of these plain functions
-- with GHC. For the others it checks which functions get a file, and what is
-- reported for a wrong code.
module Written where

-- How far the loop goes depends only on `n`, which is free in it: its rounds
-- are the numbers from 0 to `n`, and not just one for the 0 that it begins
-- with.
count :: Int -> Int
count n = go 0
  where
    go i
      | i >= n = 0
      | otherwise = 1 + go (i + 1)

-- The same with a test that is not a bound on `d` itself; 29 is the first
-- number for which one round for each unit of `d` was not enough.
prime :: Int -> Bool
prime n = n > 1 && go 2
  where
    go d
      | d * d > n = True
      | n `mod` d == 0 = False
      | otherwise = go (d + 1)

-- The second test does not follow from the first: a number of this type may be
-- negative.
signs :: [Int] -> [Int]
signs [] = []
signs (n : ns) = (if n > 0 then 1 else if n == 0 then 2 else 3) : signs ns

-- A literal as large as the number that once stood for `nothing is known of
-- this number`.
reduced :: [Int] -> [Int]
reduced [] = []
reduced (x : xs) = (if x >= 1000000007 then x - 1000000007 else x) : reduced xs

-- If an exception remains, the tool counts rounds, and the number in a test
-- says how many there may be.
doubled :: Int -> Int
doubled n
  | n >= 32 = 1
  | n == 7 = error "seven"
  | otherwise = 2 * doubled (n + 1)

-- The same downwards, where the number is in two parts, one of them negative.
halved :: Int -> Int
halved n
  | n + 30 <= -2 = 1
  | n == -7 = error "minus seven"
  | otherwise = 2 * halved (n - 1)

-- Its value comes from the rounds of `doubled`, and the word that says so must
-- not get lost.
twoMore :: Int -> Int
twoMore n = doubled n + 2

-- The `==` of strings comes from a dictionary that is built from the one for
-- characters. If the clause has that dictionary unfolded, with the relations of
-- its types, it is longer than AnTT shows.
again :: [String] -> [String] -> Maybe String
again _ [] = Nothing
again earlier (w : ws) = if elem w earlier then Just w else again (w : earlier) ws

-- A hand file gives its result the type of the last argument, which `clause.py`
-- has to report.
secondOf :: a -> b -> c -> b
secondOf _ y _ = y

-- | For the choice of the functions that get a file, by `skeleton.py order`.
data Rose = Node Int [Rose]

-- It passes itself to `foldr`, whose hand file allows a function that may have
-- no value, and calls `++`, which gets no function argument and always has a
-- value.
flat :: Rose -> [Int]
flat (Node x ts) = [x] ++ foldr (\t r -> flat t ++ r) [] ts

-- The same with a name for the function that is passed on.
deep :: Rose -> Int
deep (Node _ ts) = let higher t n = max (deep t + 1) n in foldr higher 0 ts

-- `break` calls itself and passes its test on. The test is an argument, and not
-- a function that is still being defined.
firstLine :: String -> String
firstLine s = fst (break (== '\n') s)

-- The derived `==` calls itself through the instance that it is in.
data Twig = Tip | Fork Twig Int Twig
  deriving (Eq)

-- Nothing here calls it, but its name is that of a constructor, which gets
-- another one because of it.
fork :: Twig -> Twig
fork t = Fork t 0 t

alike :: Twig -> Twig -> Bool
alike a b = a == b

-- Two functions without a loop whose files would have the same name.
both :: Int -> Int
both n = inTwo n + in_two n

inTwo :: Int -> Int
inTwo n = n `div` 2

in_two :: Int -> Int
in_two n = n `mod` 2

-- For the case of its theorem, by `cases.py`, everything that it calls has to
-- compute: `elem` at two types, `map` at a type of the program, and a function
-- that has the name of something in the machine.
data Mark = Mark Int Char
  deriving (Eq)

dealt :: [Mark] -> [String] -> Int
dealt marks names
  | elem (Mark 0 'a') marks || elem "a" names = 0
  | otherwise = case map look marks of
      [] -> doubled 31
      n : _ -> n

look :: Mark -> Int
look (Mark n _) = n

-- `++` is used at two types and passed on with one of its two arguments: both
-- uses share its entry at these types.
noted :: Integer -> [String] -> [String]
noted n xs = "a" : map ("Bad line: " ++) xs ++ map show (map (+ n) [n])
