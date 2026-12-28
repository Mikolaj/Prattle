{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Functor of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Functor_1 where

import qualified Prelude as P__
import Prelude hiding ((<$>))
import GHC.Internal.Data.Functor


t_21 :: [P__.Int]  -- Maybe String
t_21 = P__.map P__.fromEnum (P__.show (
    (
      fmap show (Just 1)  --  (a   -> b)      -> f a       -> f b
      )
  ))

t_24 :: [P__.Int]  -- Maybe String
t_24 = P__.map P__.fromEnum (P__.show (
    (
      fmap show Nothing   --  (a   -> b)      -> f a       -> f b
      )
  ))

t_27 :: [P__.Int]  -- [String]
t_27 = P__.map P__.fromEnum (P__.show (
    (
      fmap show [1,2,3]   --  (a   -> b)      -> f a       -> f b
      )
  ))

t_30 :: [P__.Int]  -- [String]
t_30 = P__.map P__.fromEnum (P__.show (
    (
      fmap show []        --  (a   -> b)      -> f a       -> f b
      )
  ))

t_35 :: [P__.Int]  -- Maybe String
t_35 = P__.map P__.fromEnum (P__.show (
    (
      fmap show (Just 1) --  (Int -> String) -> Maybe Int -> Maybe String
      )
  ))

t_38 :: [P__.Int]  -- Maybe String
t_38 = P__.map P__.fromEnum (P__.show (
    (
      show <$> (Just 1)  --  (Int -> String) -> Maybe Int -> Maybe String
      )
  ))

t_76 :: [P__.Int]  -- Maybe String
t_76 = P__.map P__.fromEnum (P__.show (
    (
      show <$> Nothing
      )
  ))

t_79 :: [P__.Int]  -- Maybe String
t_79 = P__.map P__.fromEnum (P__.show (
    (
      show <$> Just 3
      )
  ))

t_85 :: [P__.Int]  -- Either Integer String
t_85 = P__.map P__.fromEnum (P__.show (
    (
      show <$> Left 17
      )
  ))

t_88 :: [P__.Int]  -- Either a String
t_88 = P__.map P__.fromEnum (P__.show (
    (
      show <$> Right 17
      )
  ))

t_93 :: [P__.Int]  -- [Integer]
t_93 = P__.map P__.fromEnum (P__.show (
    (
      (*2) <$> [1,2,3]
      )
  ))

t_98 :: [P__.Int]  -- (Integer, Bool)
t_98 = P__.map P__.fromEnum (P__.show (
    (
      even <$> (2,2)
      )
  ))

t_117 :: [P__.Int]  -- Maybe Integer
t_117 = P__.map P__.fromEnum (P__.show (
    (
      Just 2 <&> (+1)
      )
  ))

t_120 :: [P__.Int]  -- [Integer]
t_120 = P__.map P__.fromEnum (P__.show (
    (
      [1,2,3] <&> (+1)
      )
  ))

t_123 :: [P__.Int]  -- Either a Integer
t_123 = P__.map P__.fromEnum (P__.show (
    (
      Right 3 <&> (+1)
      )
  ))

t_140 :: [P__.Int]  -- Maybe String
t_140 = P__.map P__.fromEnum (P__.show (
    (
      Nothing $> "foo"
      )
  ))

t_143 :: [P__.Int]  -- Maybe String
t_143 = P__.map P__.fromEnum (P__.show (
    (
      Just 90210 $> "foo"
      )
  ))

t_150 :: [P__.Int]  -- Either Integer String
t_150 = P__.map P__.fromEnum (P__.show (
    (
      Left 8675309 $> "foo"
      )
  ))

t_153 :: [P__.Int]  -- Either a String
t_153 = P__.map P__.fromEnum (P__.show (
    (
      Right 8675309 $> "foo"
      )
  ))

t_158 :: [P__.Int]  -- [String]
t_158 = P__.map P__.fromEnum (P__.show (
    (
      [1,2,3] $> "foo"
      )
  ))

t_163 :: [P__.Int]  -- (Integer, String)
t_163 = P__.map P__.fromEnum (P__.show (
    (
      (1,2) $> "foo"
      )
  ))

t_190 :: [P__.Int]  -- Maybe ()
t_190 = P__.map P__.fromEnum (P__.show (
    (
      void Nothing
      )
  ))

t_193 :: [P__.Int]  -- Maybe ()
t_193 = P__.map P__.fromEnum (P__.show (
    (
      void (Just 3)
      )
  ))

t_199 :: [P__.Int]  -- Either Integer ()
t_199 = P__.map P__.fromEnum (P__.show (
    (
      void (Left 8675309)
      )
  ))

t_202 :: [P__.Int]  -- Either a ()
t_202 = P__.map P__.fromEnum (P__.show (
    (
      void (Right 8675309)
      )
  ))

t_207 :: [P__.Int]  -- [()]
t_207 = P__.map P__.fromEnum (P__.show (
    (
      void [1,2,3]
      )
  ))

t_212 :: [P__.Int]  -- (Integer, ())
t_212 = P__.map P__.fromEnum (P__.show (
    (
      void (1,2)
      )
  ))

io_217 :: IO ()  -- IO [()]
io_217 = (P__.>>= P__.print) (
    (
      mapM print [1,2]
      )
  )

io_222 :: IO ()  -- IO ()
io_222 = (
    (
      void $ mapM print [1,2]
      )
  )

