{-# LANGUAGE GHC2024, DataKinds, TemplateHaskell, UndecidableInstances #-}
{-# OPTIONS_GHC -Wno-orphans #-}
-- | What GHCi does with a line that the customer types (play.sh). The program's
-- results are printed as text and not as Haskell. If the line has only the
-- name of a property, the property is tested on 1,000 inputs; if inputs
-- follow the name, it is checked for these.
module Play (Answer (..), Page (..), Entry, Example (..), entry, Check_ (..), All (..), Given (..), madeUp, shapes, helpWith, wishWith, sentencesOf, examplesWith, samplesOf, quit) where

import Asked (takeAsked)
import Check (Asks (..), Case (..), answer)
import Control.Exception (SomeException, evaluate, fromException, try)
import Control.Monad (forM_)
import Data.Char (isDigit, toLower)
import Data.List (groupBy, intercalate, isInfixOf, isPrefixOf, nub)
import GHC.TypeError (ErrorMessage (..), Unsatisfiable, unsatisfiable)
import Said (Noted (..), Skipped (..), takeNoted)
import Say (Say, Verdict (..), is)
import Language.Haskell.TH hiding (Match, match)
import Some
import System.Exit (ExitCode (..))
import System.IO
import System.Posix.Process (exitImmediately)
import System.Timeout (timeout)
import Test.QuickCheck (Gen, chooseInt, resize)
import Test.QuickCheck.Gen (unGen)
import Test.QuickCheck.Random (mkQCGen)

-- | What is printed for the value of a line.
class Answer a where answered :: a -> IO ()
instance {-# OVERLAPPABLE #-} Some a => Answer a where answered = putStrLn . plain . (`id` "") . shown 0
instance Answer String where answered = putStrLn . text
instance {-# OVERLAPPING #-} Answer [String] where answered = putStrLn . list
instance (Answer a, Answer b) => Answer (Either a b) where answered = either (\a -> putStr "Left: " >> answered a) (\b -> putStrLn "Right:" >> answered b)
instance {-# OVERLAPPING #-} Answer (Either String [String]) where answered = either (putStrLn . ("Left: " ++) . text) (putStrLn . ("Right:\n" ++) . list)
instance {-# OVERLAPPING #-} Answer Say where answered = one
instance (Some a, Asks p) => Answer (a -> p) where answered p = trying p >>= putStrLn . said

text :: String -> String
text s = if s == "" then "(an empty text)" else reverse (dropWhile (== '\n') (reverse s))

list :: [String] -> String
list ls = if null ls then "(an empty list)" else intercalate "\n" (map (\l -> if l == "" then "(an empty text)" else l) ls)

-- | Shows a list of characters as a text; everything else stays as it is.
plain :: String -> String
plain s = case s of
  '[' : '\'' : _ | [(t, r)] <- reads s -> show (t :: String) ++ plain r
  c : r -> c : plain r
  "" -> ""

-- | A condition written by the customer that gives True or False.
instance Asks Bool where asks p = asks p . is

instance {-# OVERLAPPABLE #-} Unsatisfiable (Text "This is not finished: one more input is missing, or this is not a property.") => Asks a where asks = unsatisfiable

-- | The result of a property for one input.
data One = Holds | Not Why | Unmet | Unsaid String

-- | What the property says about a part that fails, and the calls that it made
-- to the program, with their results.
data Why = Why { parts :: [String], calls_ :: [(String, String)] }

run :: Case -> IO One
run c = do
  _ <- takeNoted; _ <- takeAsked
  r <- try (timeout 5000000 (answer (claim c))); w <- takeNoted; asked <- takeAsked
  pure (case r of
    Left e | Just Skipped <- fromException e -> Unmet
           | otherwise -> Not (Why ["there is an error: " ++ takeWhile (/= '\n') (show (e :: SomeException))] asked)
    Right Nothing -> Unsaid "there was no answer within 5 seconds"
    Right (Just No) -> Not (Why (reasons w) asked)
    Right (Just Yes) -> if decided w then Holds else Unmet
    Right (Just Unknown) | skips w -> Unmet
                         | otherwise -> Unsaid "the property gives no answer here")

one :: Say -> IO ()
one s = run (Case [] s []) >>= putStrLn . \case
  Holds -> "Yes, it holds for this input."
  Not why -> "NO, it does not hold for this input." ++ behind why
  Unmet -> "Its condition is not met by this input, so it says nothing about this input."
  Unsaid why -> "No answer: " ++ why ++ "."

-- | What the property says about the part that fails, and up to four of its
-- calls to the program, with their results.
behind :: Why -> String
behind w = concatMap ("\n  because: " ++) (parts w) ++ concat ["\nIt called the program:" ++ concat ["\n  " ++ short c ++ "\n    which gave " ++ short a | (c, a) <- take 4 cs] ++ (if length cs > 4 then "\n  and " ++ show (length cs - 4) ++ " more" else "") | cs@(_ : _) <- [nub (calls_ w)]]
 where short s = let t = plain s in if length t > 400 then take 400 t ++ " .." else t

data Tried = Tried { held, unmet, unsaid :: Int, broken :: Maybe ([String], Why) }

-- | Tests a property on 1,000 inputs, the same ones each time. If it does not
-- hold for an input, a limited number of smaller ones is tried.
trying :: Asks p => p -> IO Tried
trying p = go (Tried 0 0 0 Nothing) (1 :: Int)
 where
  go t i | i > 1000 = pure t
         | otherwise = run (at i) >>= \case
             Holds -> go t { held = held t + 1 } (i + 1)
             Unmet -> go t { unmet = unmet t + 1 } (i + 1)
             Unsaid _ -> if unsaid t >= 3 then pure t else go t { unsaid = unsaid t + 1 } (i + 1)
             Not why -> smallest (300 :: Int) (at i) why >>= \b -> pure t { broken = Just b }
  at i = unGen (resize 30 (chooseInt (0, maxBound - 2) >>= \seed -> asks (Pool seed) p)) (mkQCGen (72000 + i)) 30
  smallest n c why = first n (smaller c) >>= \case Just (d, why', n') -> smallest n' d why'; Nothing -> pure (args c, why)
  first n = \case d : ds | n > 0 -> run d >>= \case { Not why -> pure (Just (d, why, n - 1)); _ -> first (n - 1) ds }; _ -> pure Nothing

said :: Tried -> String
said t = case broken t of
  Just (as, why) -> "NO, it does not hold. The computer found this input:\n  " ++ unwords (map plain as) ++ behind why
  Nothing | held t == 0 -> "None of the inputs that were tried says anything about it."
          | otherwise -> "Yes, it held for all " ++ show (held t) ++ " inputs that the computer made up" ++ concat ["; " ++ show (unmet t) ++ " more did not meet its condition" | unmet t > 0] ++ concat ["; " ++ show (unsaid t) ++ " gave no answer" | unsaid t > 0] ++ "."

-- | A property: its name, the names of its inputs, the customer's sentences
-- about it, its test, and a few inputs in the form in which one types them.
data Entry = Entry { label, heads, sentence :: String, tried :: IO Tried, inputs :: [String] }

entry :: Asks p => String -> String -> String -> p -> Entry
entry n h s p = Entry n h s (trying p) (chosen (\i -> args (unGen (resize 12 (chooseInt (0, maxBound - 2) >>= \seed -> asks (Pool seed) p)) (mkQCGen i) 12)))

-- | Three of many generated inputs, all of them short. Those without a number
-- of five or more digits and without an empty list come first.
chosen :: (Int -> [String]) -> [String]
chosen f = take 3 (filter small ls ++ filter (not . small) ls)
 where
  ls = nub [l | i <- [1 .. 60], let l = unwords (map plain (f i)), length l < 90]
  small l = all ((< 5) . length) (filter (all isDigit) (groupBy (\a b -> isDigit a == isDigit b) l)) && not ("[]" `isInfixOf` l)

-- | Generated inputs for a function.
class Given f where given :: Pool -> f -> Gen [String]
instance (Some a, Given f) => Given (a -> f) where given p f = some_ p >>= \x -> (shown 11 x "" :) <$> given p (f x)
instance {-# OVERLAPPABLE #-} Given r where given _ _ = pure []

madeUp :: Given f => String -> f -> [String]
madeUp n f = map ((n ++ " ") ++) (chosen (\i -> unGen (resize 12 (chooseInt (0, maxBound - 2) >>= \seed -> given (Pool seed) f)) (mkQCGen i) 12))

-- | An example from the wish: the call, the program's result, the result
-- according to the wish, and whether they are the same.
data Example = Example { call :: String, mine, yours :: IO (), same :: Bool }

-- | `shapes_`: how to write a value of each of the program's data types.
data Page = Page { function, wishText :: String, shapes_, madeUp_ :: [String], entries :: [Entry], examples_ :: [Example] }

-- | The word `check`: without an argument, with `all`, or with the name of a
-- property.
class Check_ r where checkWith :: Page -> r
data All = All
instance a ~ () => Check_ (IO a) where checkWith p = forM_ (entries p) $ \e -> putStr ("  " ++ label e ++ ": ") >> hFlush stdout >> tried e >>= putStrLn . said
instance {-# OVERLAPPING #-} a ~ () => Check_ (All -> IO a) where checkWith p _ = checkWith p
instance (Asks q, a ~ ()) => Check_ (q -> IO a) where checkWith _ q = trying q >>= putStrLn . said

-- | What inputs the program needs, in words, by its type; and how to write a
-- value of each data type that the program defines: the constructor, and the
-- names of its fields or a dot for each.
shapes :: [Type] -> Q Exp
shapes ts = do { own <- concat <$> mapM one' (nub (concatMap names ts)); listE (map (litE . stringL) (("It needs: " ++ intercalate "; then " (concatMap inputs' ts)) : own)) }
 where
  names = \case { AppT f x -> names f ++ names x; ConT n | nameModule n == Just "Original_" -> [n]; _ -> [] }
  inputs' = \case { AppT (AppT ArrowT a) b -> inWords a : inputs' b; _ -> [] }
  inWords = \case
    AppT ListT (ConT c) | c == ''Char -> "a text"
    AppT ListT t -> "a list, with this for each element: " ++ inWords t
    ConT n | n == ''String -> "a text"
           | n == ''Bool -> "True or False"
           | nameModule n == Just "Original_" -> "a word or a piece that is called " ++ nameBase n
           | otherwise -> "a number"
    AppT (AppT (TupleT 2) a) b -> "(" ++ inWords a ++ ", " ++ inWords b ++ ")"
    t -> pprint t
  one' n = map ((nameBase n ++ " is written: ") ++) <$> (reify n >>= \case { TyConI (DataD _ _ _ _ cs _) -> pure [intercalate ", or " (map con cs)]; TyConI (NewtypeD _ _ _ _ c _) -> pure [con c]; _ -> pure [] })
  con = \case { RecC n fs -> unwords (nameBase n : [nameBase f | (f, _, _) <- fs]); NormalC n fs -> unwords (nameBase n : map (const ".") fs); c -> pprint c }

helpWith :: Page -> IO ()
helpWith p = putStr (unlines (
  [ "", "This is the program " ++ function p ++ ", made from your wish. Type a line and press Enter:", "" ]
  ++ row "wish" "shows what you asked for"
  ++ row "examples" "runs the examples of your wish and says whether the answers are the ones you wrote"
  ++ row "sentences" "shows your sentences about the program, each with its name"
  ++ row "check" "checks all your sentences, each on 1,000 cases that the computer makes up"
  ++ concat [row ("check " ++ label e) "checks only this one; `sentences` shows the other names" | e <- one']
  ++ concat [row (label e ++ " " ++ l) "checks this sentence on one case: replace the case by your own" | e <- one', l <- take 1 [l | l <- inputs e, length l < 30] ]
  ++ row "cases" "shows a few cases for each sentence, to copy and change"
  ++ row "help" "shows this page again" ++ row "quit" "ends"
  ++ ["", "To run the program, type its name and all its inputs, as here:"]
  ++ ["  " ++ ask]
  ++ map ("  " ++) (shapes_ p)
  ++ ["", "- The up arrow key brings back your last line, so that you can change it."
     , "- Write a number with digits only, and put a number below 0 between ( and ), as in (-5). Capital and small letters are different." ]
  ++ ["- Put a text between \" and \", and a list between [ and ], with a comma between two elements." | any (`elem` "\"[") ask]
  ++ ["- You can give a long input a name:  mine = [..]  and then type mine instead." | length ask > 40]
  ++ ["- Yes means that a sentence is true for what was tried. NO means that the program does something else than the sentence says: then tell the programmer."
     , "- Press Ctrl and C together to stop something that takes too long.", "- Nothing that you type here can break anything.", ""]))
 where
  ask = concat (take 1 (map call (examples_ p) ++ madeUp_ p))
  row a b = if length a < 30 then ["  " ++ a ++ replicate (30 - length a) ' ' ++ b] else ["  " ++ a, replicate 32 ' ' ++ b]
  one' = take 1 ([e | e <- entries p, any ((< 30) . length) (inputs e)] ++ entries p)

wishWith :: Page -> IO ()
wishWith = putStrLn . intercalate "\n" . concatMap (\l -> if " " `isPrefixOf` l || l == "" then [l] else wrap 90 l) . lines . wishText

sentencesOf :: Page -> IO ()
sentencesOf p = putStr (unlines (concat [("" : ("  " ++ label e) : map ("      " ++) (wrap 84 (sentence e))) | e <- entries p]))

wrap :: Int -> String -> [String]
wrap n = go "" . words where { go l [] = [l | l /= ""]; go "" (w : ws) = go w ws; go l (w : ws) | length l + length w < n = go (l ++ " " ++ w) ws | otherwise = l : go w ws }

examplesWith :: Page -> IO ()
examplesWith p = if null (examples_ p) then putStrLn (if any ("example" `isPrefixOf`) (map (map toLower) (lines (wishText p))) then "The wish has examples, in a form that cannot be tried here. Type wish to read them." else "The wish has no examples.") else forM_ (examples_ p) $ \e -> do
  putStrLn ("\n" ++ call e)
  try (mine e >> evaluate (same e)) >>= \case
    Right True -> putStrLn "  -- as in your wish"
    Right False -> putStrLn "  -- NOT AS IN YOUR WISH, which says:" >> yours e
    Left x -> putStrLn ("  -- NOT AS IN YOUR WISH: the program stops with an error: " ++ takeWhile (/= '\n') (show (x :: SomeException)))

samplesOf :: Page -> IO ()
samplesOf p = forM_ (entries p) $ \e -> putStrLn (if any ((> 2) . length) (words (heads e)) then "\n  " ++ label e ++ " wants: " ++ heads e else "") >> forM_ (inputs e) (\l -> putStrLn ("  " ++ label e ++ " " ++ l))

quit :: IO ()
quit = putStrLn "Goodbye." >> hFlush stdout >> exitImmediately ExitSuccess
