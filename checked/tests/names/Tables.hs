-- | A function of GHC's library with a class constraint, at two types in one
-- module. `check.numbered` checks that each run gives these types the same
-- numbers.
module Tables where

both :: Int -> Char -> [(Int, Int)] -> [(Char, Int)] -> (Maybe Int, Maybe Int)
both n c ns cs = (lookup n ns, lookup c cs)
