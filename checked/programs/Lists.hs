-- | Loops of GHC's library over lists, each at one type.
module Lists where

firsts :: Int -> [Integer] -> [Integer]
firsts = take

rest :: Int -> String -> String
rest = drop

cut :: Int -> [Bool] -> ([Bool], [Bool])
cut = splitAt

initial :: String -> String
initial xs = takeWhile (< 'n') xs

added :: [Integer] -> [Integer] -> [Integer]
added = zipWith (+)

butLast :: String -> String
butLast xs = init xs

