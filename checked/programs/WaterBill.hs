-- | Divides the water bill of an allotment garden among the plots: each pays
-- for its use and for an equal part of the water that was lost on the way.
module WaterBill (waterBill) where

import Data.Char (isDigit)
import Data.Either (rights)
import Data.List (genericLength, genericTake, inits, insertBy)
import Prelude hiding (read)

-- | The name before two readings, and the use, which is negative if the meter
-- ran backwards.
type Meter = (String, Integer)

-- | What is wrong with a line.
type Reason = String

-- | From the text of the input to the text of the answer, and whether
-- the bill could be divided.
waterBill :: String -> (String, Bool)
waterBill input = case notBlank of
  (_, billLine) : (_, mainLine) : plotLines@(_ : _) ->
    let plots = checkPlots (map snd plotLines)
        mistakes = mistake (checkBill billLine) : mistake (checkMain mainLine)
                   : map mistake plots
        wrong = [ "line " ++ show number ++ ": " ++ reason
                | ((number, _), Just reason) <- zip notBlank mistakes ]
    in case (checkBill billLine, checkMain mainLine) of
         (Right cents, Right mainUse) | null wrong ->
           divide cents mainUse (rights plots)
         _ -> (unlines wrong, False)
  _ -> (unlines ["not enough lines"], False)
  where
    notBlank = [ (number, line)
               | (number, line) <- zip [1 .. genericLength (lines input)]
                                       (map spacedWords (lines input))
               , not (null line) ]

mistake :: Either Reason a -> Maybe Reason
mistake = either Just (const Nothing)

-- Reading the lines, each of them already split into its words

-- | The words of a line. Only spaces separate words: any other character,
-- including a tab, is a part of a word.
spacedWords :: String -> [String]
spacedWords line = case dropWhile (== ' ') line of
  "" -> []
  text -> let (word, more) = break (== ' ') text in word : spacedWords more

isNumber :: String -> Bool
isNumber word = not (null word) && all isDigit word

-- | The number written with these digits.
read = foldl' (\n d -> 10 * n + toInteger (fromEnum d - 48)) 0

-- | The bill in cents.
checkBill :: [String] -> Either Reason Integer
checkBill ["bill", amount]
  | (whole, ['.', c, d]) <- break (== '.') amount
  , isNumber whole, isNumber [c, d] = Right (read (whole ++ [c, d]))
checkBill _ = Left "bill expected"

readMeter :: [String] -> Maybe Meter
readMeter [name, old, new]
  | isNumber old, isNumber new = Just (name, read new - read old)
readMeter _ = Nothing

-- | The main use.
checkMain :: [String] -> Either Reason Integer
checkMain line = case readMeter line of
  Just ("main", use)
    | use < 0 -> Left "meter ran backwards"
    | otherwise -> Right use
  _ -> Left "main expected"

-- | All plot lines, each one checked against those before it.
checkPlots :: [[String]] -> [Either Reason Meter]
checkPlots plotLines = zipWith checkPlot (inits meters) meters
  where meters = map readMeter plotLines

-- | A plot line, given the earlier ones. The name in an earlier line of the
-- correct form counts even if its meter ran backwards.
checkPlot :: [Maybe Meter] -> Maybe Meter -> Either Reason Meter
checkPlot _ Nothing = Left "plot expected"
checkPlot earlier (Just (name, use))
  | use < 0 = Left "meter ran backwards"
  | name `elem` [ name' | Just (name', _) <- earlier ] = Left (name ++ " again")
  | otherwise = Right (name, use)

-- Dividing the bill, when no line is wrong

-- | The answer for the bill in cents, the main use and the plots,
-- of which there is at least one.
divide :: Integer -> Integer -> [Meter] -> (String, Bool)
divide cents mainUse plots
  | plotsUse > mainUse =
      ( unlines [ "plots use " ++ show plotsUse
                  ++ ", main only " ++ show mainUse ]
      , False )
  | otherwise =
      ( unlines (zipWith plotLine plots (amounts cents parts))
                 ++ unlines ([ unwords ["loss", show loss]
                    , unwords ["total", show mainUse, money cents] ])
      , True )
  where
    plotsUse = sum (map snd plots)
    loss = mainUse - plotsUse
    plotLine (name, use) amount = unwords [name, show use, money amount]
    -- With n plots, a plot pays for its use and for one n-th of the loss. All
    -- of this is multiplied by n here, so that it is a whole number.
    parts
      | mainUse == 0 = map (const 1) plots
      | otherwise = [ n * use + loss | (_, use) <- plots ]
    n = genericLength plots

-- | The cents divided in proportion to the parts, whose sum is above 0. Each
-- amount is rounded down. The missing cents then go, one each, to those that
-- lost most by the rounding, and among equal losses to the earlier ones
-- first.
amounts :: Integer -> [Integer] -> [Integer]
amounts cents parts =
  [ if place `elem` luckyPlaces then amount + 1 else amount
  | (place, amount) <- zip places roundedDown ]
  where
    (roundedDown, lost) =
      unzip [ (cents * part) `divMod` whole | part <- parts ]
    whole = sum parts
    missing = cents - sum roundedDown
    places = [1 .. genericLength parts]
    -- Those with equal losses stay in their order.
    mostLostFirst = map fst (foldr insertLost [] (zip places lost))
    insertLost = insertBy (\(_, a) (_, b) -> compare b a)
    luckyPlaces = genericTake missing mostLostFirst

-- | Cents as an amount with a decimal point.
money :: Integer -> String
money cents = show whole ++ "." ++ (if rest < 10 then "0" else "") ++ show rest
  where (whole, rest) = cents `divMod` 100
