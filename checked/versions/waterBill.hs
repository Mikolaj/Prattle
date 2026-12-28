-- | The first version of 'waterBill': the module as the programmer wrote
-- it. The theorems are about the second version, @programs/WaterBill.hs@,
-- which has no infinite list, no `read`, no `sortOn`, and no `++` of lists of
-- lines.
--
-- The inputs: a line for the bill, one for the main meter, and up to three
-- lines out of ten, or up to five out of five, for the plots, with wrong lines,
-- blank ones, names that occur twice, leading zeros, equal uses, and numbers
-- above 2^64.
module Main (main) where

import Control.Monad (when)
import Data.Char (isDigit)
import Data.Either (rights)
import Data.List (genericLength, genericTake, inits, sortOn)
import Data.Set qualified as Set
import System.Exit (exitFailure)
import WaterBill (waterBill)

texts :: [String]
texts =
  [ unlines (bill : mainLine : plots)
  | bill <- [ "bill 0.00", "bill 0.05", "  bill  100.01 ", "bill 7.7x"
            , "bill .50", "bill 99999999999999999999.99" ]
  , mainLine <- [ "main 0 0", "main 1 8", "main 5 4", "main 3 0023"
                , "main 0 10000000000000000000000", "Main 1 2" ]
  , plots <- upTo 3 [ "A 0 0", "A 1 2", "B 2 5", "C 003 10", "D 0 3", ""
                    , "x", "b 4 2", "E 0 3333333333333333333333", " F 7 8 9" ]
             ++ upTo 5 [ "A 1 2", "B 2 5", "C 1 2", "D 4 4", "E 0 2" ] ]
  ++ ["", " ", "bill 1.00", "bill 1.00\nmain 1 2\nA 1 2", "\n\n\n"]
  where
    upTo :: Int -> [String] -> [[String]]
    upTo n choices = concat [ mapM (const choices) [1 .. k] | k <- [0 .. n] ]

main :: IO ()
main = do
  let both = [(t, first t, waterBill t) | t <- texts]
      wrong = [t | (t, a, b) <- both, a /= b]
  when (not (null wrong)) $ do
    putStrLn $ "DIFFERENT at " ++ show (length wrong) ++ " texts, such as "
               ++ show (head wrong)
    exitFailure
  putStrLn $ "the same on " ++ show (length texts) ++ " texts, with "
             ++ show (Set.size (Set.fromList [a | (_, a, _) <- both]))
             ++ " different answers"

-- The first version

-- | The name before two readings, and the use, which is negative if the meter
-- ran backwards.
type Meter = (String, Integer)

-- | What is wrong with a line.
type Reason = String

-- | From the text of the input to the text of the answer, and whether
-- the bill could be divided.
first :: String -> (String, Bool)
first input = case notBlank of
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
               | (number, line) <- zip [1 :: Integer ..]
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
      ( unlines (zipWith plotLine plots (amounts cents parts)
                 ++ [ unwords ["loss", show loss]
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
    places = zipWith const [1 :: Integer ..] parts
    -- `sortOn` keeps those that lost the same amount in their order.
    mostLostFirst = map fst (sortOn (negate . snd) (zip places lost))
    luckyPlaces = genericTake missing mostLostFirst

-- | Cents as an amount with a decimal point.
money :: Integer -> String
money cents = show whole ++ "." ++ (if rest < 10 then "0" else "") ++ show rest
  where (whole, rest) = cents `divMod` 100
