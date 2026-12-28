{-# LANGUAGE GHC2024 #-}
-- | The parts of play.sh that run outside GHCi. `session` writes the module
-- that GHCi opens, and `around` a module that records the calls to the
-- program.
--
-- Without such an argument, the tool filters the messages of GHCi for the
-- customer. It replaces a message of GHC about a line with an error by plain
-- words, with GHC's suggestion, and also the message of an exception. It drops
-- blank lines and warnings of the linker, and passes everything else on.
module Main (main) where

import Data.Char (isSpace)
import Data.List (intercalate, isInfixOf, isPrefixOf, stripPrefix, tails)
import System.Environment (getArgs)
import System.IO

main :: IO ()
main = getArgs >>= \case
  ["session", wish, props] -> session <$> readFile wish <*> readFile props <*> pure (takeWhile (/= '.') (reverse (takeWhile (/= '/') (reverse props)))) >>= putStr
  ["around", wish] -> readFile wish >>= putStr . around
  _ -> do { mapM_ (`hSetEncoding` utf8) [stdin, stderr]; hSetBuffering stderr LineBuffering; getContents >>= mapM_ (hPutStrLn stderr) . plainly . lines }

-- | A module with the name of the program, whose function records each
-- call. The program itself is the module Original_.
around :: String -> String
around wish = unlines
  [ "{-# LANGUAGE GHC2024, TemplateHaskell #-}", "module " ++ program ++ " (module Original_, " ++ function ++ ") where"
  , "import Asked (noting)", "import Numeric.Natural (Natural)", "import Language.Haskell.TH (Info (..), reify)", "import Original_ hiding (" ++ function ++ ")", "import Original_ qualified as O", "import Some (instancesFor)", ""
  , "reify 'O." ++ function ++ " >>= \\i -> instancesFor [t | VarI _ t _ <- [i]]", "", function ++ " :: " ++ dropWhile isSpace (drop 2 (snd (breakOn "::" (line1 wish))))
  , function ++ " = noting " ++ show function ++ " O." ++ function ]
 where (program, function) = named wish; breakOn w x = head' [(take n x, drop n x) | n <- [0 .. length x], w `isPrefixOf` drop n x] where { head' (y : _) = y; head' [] = (x, "") }

-- | The line of the wish that says what the program is, without the marks
-- around code. It contains the names of the module and of the function.
line1 :: String -> String
line1 wish = concat (take 1 [filter (/= '`') l | l <- lines wish, "function" `isInfixOf` l, "::" `isInfixOf` l])

named :: String -> (String, String)
named wish = (concat (take 1 [filter (/= ',') w | ("Module", w) <- pairs]), concat (take 1 [w | ("function", w) <- pairs])) where pairs = let ws = words (line1 wish) in zip ws (drop 1 ws)

-- | The module that GHCi opens, from the wish and the module with the
-- properties.
session :: String -> String -> String -> String
session wish props m = unlines
  [ "{-# LANGUAGE GHC2024, TemplateHaskell #-}", "module Session (module " ++ program ++ ", module " ++ m ++ ", module Session, answered) where"
  , "import Play", "import Prelude hiding (all)", "import Some (instancesFor)", "import Language.Haskell.TH (Info (..), reify)", "import Numeric.Natural (Natural)", "import " ++ program, "import Original_ qualified as O", "import " ++ m ++ " (" ++ intercalate ", " names ++ ")", ""
  , "concat <$> sequence [mapM reify [" ++ intercalate ", " (map ("'" ++) names) ++ "] >>= \\is -> (:) <$> [t| (Maybe Bool, Natural, Either Ordering Bool) |] <*> pure [t | VarI _ t _ <- is] >>= instancesFor]", ""
  , "page__ :: Page", "page__ = Page " ++ show function ++ " " ++ show wish ++ " $(reify 'O." ++ function ++ " >>= \\i -> shapes [t | VarI _ t _ <- [i]]) (madeUp " ++ show function ++ " O." ++ function ++ ") ["
      ++ intercalate ", " ["entry " ++ show n ++ " " ++ show (headsOf n) ++ " " ++ show s ++ " " ++ n | (n, s) <- ps] ++ "] ["
      ++ intercalate ", " ["let { x = " ++ c ++ "; y = " ++ a ++ " `asTypeOf` x } in Example " ++ show c ++ " (answered x) (answered y) (x == y)" | (c, a) <- examples (lines wish)] ++ "]", ""
  , "help, wish, sentences, properties, cases, samples, examples, quit :: IO ()", "help = helpWith page__", "wish = wishWith page__", "sentences = sentencesOf page__", "properties = sentences"
  , "samples = samplesOf page__", "cases = samples", "examples = examplesWith page__", "quit = Play.quit", "", "check, test :: Check_ r => r", "check = checkWith page__", "test = checkWith page__", "", "all :: All", "all = All" ]
 where
  ps = sentences [] (lines props); names = map fst ps
  (program, function) = named wish
  -- the names of the inputs of a property, from its first line after the
  -- signature
  headsOf n = concat (take 1 [unwords ws | l <- lines props, w : r <- [words l], w == n, (ws, "=" : _) <- [break (== "=") r]])
  -- for each property the comment directly above it
  sentences _ [] = []
  sentences above (l : r) | Just c <- stripPrefix "--" l = sentences (above ++ [dropWhile (== ' ') c]) r
                          | "p_" `isPrefixOf` l, (n, ' ' : ':' : ':' : _) <- break (== ' ') l = (n, unwords above) : sentences [] r
                          | otherwise = sentences [] r
  -- CALL, a line with only =, ANSWER, all of them indented
  examples (c : e : a : r) | words e == ["="] = (unwords (words' c), unwords (words' a)) : examples r where words' x = [reverse (dropWhile isSpace (reverse (dropWhile isSpace x)))]
  examples (_ : r) = examples r
  examples [] = []

plainly :: [String] -> [String]
plainly [] = []
plainly (l : ls)
  | isError l = let (m, r) = one l ls in m ++ plainly (again m r)
  | "*** Exception: " `isPrefixOf` l = ("The program stops with an error here: " ++ drop 15 l) : plainly (dropWhile (\x -> any (`isPrefixOf` x) ["CallStack", "  ", "HasCallStack"]) ls)
  -- drops blank lines, and the warnings of the linker, which GHCi calls
  | all isSpace l || "/usr/bin/ld: warning: " `isPrefixOf` l = plainly ls
  | otherwise = l : plainly ls
 where
  isError x = "<interactive>" `isPrefixOf` x && "error:" `isInfixOf` x
  one x xs = let (more, r) = break (\y -> y == "" || "<interactive>" `isPrefixOf` y) xs in (told (code x) (x : more), dropWhile (== "") r)
  -- GHC repeats a message for each place in a line; one copy is enough
  again m (x : xs) | isError x, (m', r) <- one x xs, m' == m = again m r
  again _ xs = xs
  code x = concat (take 1 [takeWhile (/= ']') t | s <- tails x, Just t <- [stripPrefix "[GHC-" s]])

-- | Rewords a message, depending on the number that GHC gives to its kind.
told :: String -> [String] -> [String]
told code ls = case code of
  "88464" -> ("I don't know the word " ++ word "not in scope: " ++ "." ++ maybe "" (\w -> " Did you mean " ++ w ++ "?") (quoted "Perhaps use")) : end
  "58481" -> "I can't read this line: a bracket, a quotation mark or a comma is missing, or there is one too many." : end
  "21231" -> "I can't read this line: a quotation mark is missing." : end
  "83865" -> ("Something in this line is of the wrong kind" ++ kinds ++ ".") : "Compare the line with an example of the wish, or with those that `cases` shows." : []
  "39999" | any ("‘Num [Char]’" `isInfixOf`) ls || any ("‘Num String’" `isInfixOf`) ls -> "There is a number where a text is needed: write it between \" and \"." : end
          | otherwise -> "Something in this line is of the wrong kind, or an input is missing." : "Compare the line with an example of the wish, or with those that `cases` shows." : []
  "22250" -> [dropWhile (not . (`elem` ['A' .. 'Z'])) l | l <- ls, "This is not finished" `isInfixOf` l]
  _ -> ("GHC rejects this line: " ++ concat (take 1 [dropWhile (`elem` " •") l | l <- drop 1 ls, any (not . isSpace) l])) : end
 where
  end = ["Type help to see what you can write here."]
  joined = unwords (concatMap words ls)
  word after = concat (take 1 [takeWhile (`notElem` " ") t | s <- tails joined, Just t <- [stripPrefix after s]])
  quoted after = case [takeWhile (/= '’') (drop 1 (dropWhile (/= '‘') t)) | s <- tails joined, Just t <- [stripPrefix after s]] of { w : _ | w /= "" -> Just w; _ -> Nothing }
  kinds = case (kind "Expected:", kind "Actual:") of { (Just a, Just b) -> ": it should be " ++ a ++ ", and it is " ++ b; _ -> maybe "" (": it should be " ++) (quoted "match expected type") }
  kind w = case [unwords (words t) | l <- ls, s <- tails l, Just t <- [stripPrefix w s]] of { t : _ -> Just t; _ -> Nothing }
