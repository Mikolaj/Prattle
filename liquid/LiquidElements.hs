{-# LANGUAGE GHC2024 #-}
-- | The sets of the logic, for a program without `Data.Set`; their elements
-- need no order.
module LiquidElements where

newtype Elements a = Elements [a]
instance Eq a => Eq (Elements a) where a == b = within_ a b && within_ b a

elements_ :: [a] -> Elements a
elements_ = Elements

union_, both_, without_ :: Eq a => Elements a -> Elements a -> Elements a
union_ (Elements xs) (Elements ys) = Elements (xs ++ ys)
both_ (Elements xs) (Elements ys) = Elements (filter (`elem` ys) xs)
without_ (Elements xs) (Elements ys) = Elements (filter (`notElem` ys) xs)

isIn_ :: Eq a => a -> Elements a -> Bool
isIn_ x (Elements xs) = x `elem` xs

withElement :: a -> Elements a -> Elements a
withElement x (Elements xs) = Elements (x : xs)

within_ :: Eq a => Elements a -> Elements a -> Bool
within_ (Elements xs) (Elements ys) = all (`elem` ys) xs

single_ :: a -> Elements a
single_ x = Elements [x]

noElements :: Elements a -> Bool
noElements (Elements xs) = null xs

empty_ :: Int -> Elements a
empty_ _ = Elements []
