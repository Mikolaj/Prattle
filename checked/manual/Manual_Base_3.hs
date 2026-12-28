{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Base of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Base_3 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Num
import GHC.Internal.Base


t_540 :: [P__.Int]  -- Int
t_540 = P__.map P__.fromEnum (P__.show (
  let
        x :: Either Void Int; x = Right 5
  in
    (
       case x of
           Right r -> r
           Left l  -> absurd l
      )
  ))

t_579 :: [P__.Int]  -- [Integer]
t_579 = P__.map P__.fromEnum (P__.show (
    (
      [1,2,3] <> [4,5,6]
      )
  ))

t_582 :: [P__.Int]  -- Maybe [Integer]
t_582 = P__.map P__.fromEnum (P__.show (
    (
      Just [1, 2, 3] <> Just [4, 5, 6]
      )
  ))

io_585 :: IO ()  -- IO ()
io_585 = (
    (
      putStr "Hello, " <> putStrLn "World!"
      )
  )

t_627 :: [P__.Int]  -- [Integer]
t_627 = P__.map P__.fromEnum (P__.show (
    (
      stimes 4 [1]
      )
  ))

io_630 :: IO ()  -- IO ()
io_630 = (
    (
      stimes 5 (putStr "hi!")
      )
  )

t_633 :: [P__.Int]  -- Either a String
t_633 = P__.map P__.fromEnum (P__.show (
    (
      stimes 3 (Right ":)")
      )
  ))

t_685 :: [P__.Int]  -- String
t_685 = P__.map P__.fromEnum (P__.show (
    (
      "Hello world" <> mempty
      )
  ))

t_688 :: [P__.Int]  -- [Integer]
t_688 = P__.map P__.fromEnum (P__.show (
    (
      mempty <> [1, 2, 3]
      )
  ))

t_711 :: [P__.Int]  -- String
t_711 = P__.map P__.fromEnum (P__.show (
    (
      mconcat ["Hello", " ", "Haskell", "!"]
      )
  ))

t_989 :: [P__.Int]  -- Maybe String
t_989 = P__.map P__.fromEnum (P__.show (
    (
      fmap show Nothing
      )
  ))

t_991 :: [P__.Int]  -- Maybe String
t_991 = P__.map P__.fromEnum (P__.show (
    (
      fmap show (Just 3)
      )
  ))

t_997 :: [P__.Int]  -- Either Integer String
t_997 = P__.map P__.fromEnum (P__.show (
    (
      fmap show (Left 17)
      )
  ))

t_999 :: [P__.Int]  -- Either a String
t_999 = P__.map P__.fromEnum (P__.show (
    (
      fmap show (Right 17)
      )
  ))

t_1004 :: [P__.Int]  -- [Integer]
t_1004 = P__.map P__.fromEnum (P__.show (
    (
      fmap (*2) [1,2,3]
      )
  ))

t_1009 :: [P__.Int]  -- (Integer, Bool)
t_1009 = P__.map P__.fromEnum (P__.show (
    (
      fmap even (2,2)
      )
  ))

t_1022 :: [P__.Int]  -- (String, Double, Bool)
t_1022 = P__.map P__.fromEnum (P__.show (
    (
      fmap even ("hello", 1.0, 4)
      )
  ))

t_1036 :: [P__.Int]  -- Maybe Char
t_1036 = P__.map P__.fromEnum (P__.show (
    (
      'a' <$ Just 2
      )
  ))

t_1038 :: [P__.Int]  -- Maybe Char
t_1038 = P__.map P__.fromEnum (P__.show (
    (
      'a' <$ Nothing
      )
  ))

t_1113 :: [P__.Int]  -- Maybe Int
t_1113 = P__.map P__.fromEnum (P__.show (
    (
      pure 1 :: Maybe Int
      )
  ))

t_1116 :: [P__.Int]  -- [Char]
t_1116 = P__.map P__.fromEnum (P__.show (
    (
      pure 'z' :: [Char]
      )
  ))

t_1119 :: [P__.Int]  -- Maybe [String]
t_1119 = P__.map P__.fromEnum (P__.show (
    (
      pure (pure ":D") :: Maybe [String]
      )
  ))

t_1154 :: [P__.Int]  -- Maybe (Integer, Integer)
t_1154 = P__.map P__.fromEnum (P__.show (
    (
      liftA2 (,) (Just 3) (Just 5)
      )
  ))

t_1157 :: [P__.Int]  -- [Integer]
t_1157 = P__.map P__.fromEnum (P__.show (
    (
      liftA2 (+) [1, 2, 3] [4, 5, 6]
      )
  ))

t_1169 :: [P__.Int]  -- Maybe Integer
t_1169 = P__.map P__.fromEnum (P__.show (
    (
      Just 2 *> Just 3
      )
  ))

t_1172 :: [P__.Int]  -- Maybe Integer
t_1172 = P__.map P__.fromEnum (P__.show (
    (
      Nothing *> Just 3
      )
  ))

io_1206 :: IO ()  -- IO ()
io_1206 = (
    (
      (<**>) (print 1) (id <$ print 2)
      )
  )

io_1210 :: IO ()  -- IO ()
io_1210 = (
    (
      flip (<*>) (print 1) (id <$ print 2)
      )
  )

t_1229 :: [P__.Int]  -- [Integer]
t_1229 = P__.map P__.fromEnum (P__.show (
    (
      liftA (+1) [1, 2]
      )
  ))

t_1234 :: [P__.Int]  -- Maybe Integer
t_1234 = P__.map P__.fromEnum (P__.show (
    (
      liftA (+1) (Just 3)
      )
  ))

t_1270 :: [P__.Int]  -- [Integer]
t_1270 = P__.map P__.fromEnum (P__.show (
    (
      join [[1, 2, 3], [4, 5, 6], [7, 8, 9]]
      )
  ))

t_1273 :: [P__.Int]  -- Maybe Integer
t_1273 = P__.map P__.fromEnum (P__.show (
    (
      join (Just (Just 3))
      )
  ))

io_1415 :: IO ()  -- IO ()
io_1415 = (
    (
      putStr "pi:" >> when False (print 3.14159)
      )
  )

t_1464 :: [P__.Int]  -- [Integer]
t_1464 = P__.map P__.fromEnum (P__.show (
    (
      liftM2 (+) [0,1] [0,2]
      )
  ))

t_1467 :: [P__.Int]  -- Maybe Integer
t_1467 = P__.map P__.fromEnum (P__.show (
    (
      liftM2 (+) (Just 1) Nothing
      )
  ))

t_1470 :: [P__.Int]  -- Integer
t_1470 = P__.map P__.fromEnum (P__.show (
    (
      liftM2 (+) (+ 3) (* 2) 5
      )
  ))

t_1519 :: [P__.Int]  -- Maybe Integer
t_1519 = P__.map P__.fromEnum (P__.show (
    (
      pure (\x y z -> x + y * z) `ap` Just 1 `ap` Just 5 `ap` Just 10
      )
  ))

t_1600 :: [P__.Int]  -- Maybe Integer
t_1600 = P__.map P__.fromEnum (P__.show (
    (
      Nothing <|> Just 42
      )
  ))

t_1603 :: [P__.Int]  -- [Integer]
t_1603 = P__.map P__.fromEnum (P__.show (
    (
      [1, 2] <|> [3, 4]
      )
  ))

io_1606 :: IO ()  -- IO ()
io_1606 = (
    (
      empty <|> print (2^15)
      )
  )

