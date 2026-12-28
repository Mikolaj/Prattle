-- | Functions with names that the machine reserves.
module Records2 (text, raise, Only (..)) where
text, raise :: Int -> Int
text n = n + 1
raise n = n + 100
newtype Only = Only { getOnly :: Int }
