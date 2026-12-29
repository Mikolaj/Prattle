-- | A result that contains a function, which need not have a value everywhere.
module Inside (onlyIf) where

-- | The number, if the function is applied to `True`.
onlyIf :: Int -> [Bool -> Int]
onlyIf n = [\yes -> case yes of True -> n]
