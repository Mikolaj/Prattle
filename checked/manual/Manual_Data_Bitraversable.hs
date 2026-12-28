{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Bitraversable of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Bitraversable where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Maybe
import GHC.Internal.Data.List (find)
import Data.Bitraversable


t_123 :: [P__.Int]  -- Maybe (Either c Integer)
t_123 = P__.map P__.fromEnum (P__.show (
    (
      bitraverse listToMaybe (find odd) (Left [])
      )
  ))

t_126 :: [P__.Int]  -- Maybe (Either Integer Integer)
t_126 = P__.map P__.fromEnum (P__.show (
    (
      bitraverse listToMaybe (find odd) (Left [1, 2, 3])
      )
  ))

t_129 :: [P__.Int]  -- Maybe (Either c Integer)
t_129 = P__.map P__.fromEnum (P__.show (
    (
      bitraverse listToMaybe (find odd) (Right [4, 5])
      )
  ))

t_132 :: [P__.Int]  -- Maybe (Integer, Integer)
t_132 = P__.map P__.fromEnum (P__.show (
    (
      bitraverse listToMaybe (find odd) ([1, 2, 3], [4, 5])
      )
  ))

t_135 :: [P__.Int]  -- Maybe (c, Integer)
t_135 = P__.map P__.fromEnum (P__.show (
    (
      bitraverse listToMaybe (find odd) ([], [4, 5])
      )
  ))

t_164 :: [P__.Int]  -- Maybe (Integer, b)
t_164 = P__.map P__.fromEnum (P__.show (
    (
      bisequence (Just 4, Nothing)
      )
  ))

t_167 :: [P__.Int]  -- Maybe (Integer, Integer)
t_167 = P__.map P__.fromEnum (P__.show (
    (
      bisequence (Just 4, Just 5)
      )
  ))

t_170 :: [P__.Int]  -- [(Integer, Integer)]
t_170 = P__.map P__.fromEnum (P__.show (
    (
      bisequence ([1, 2, 3], [4, 5])
      )
  ))

t_185 :: [P__.Int]  -- Maybe (Either c b)
t_185 = P__.map P__.fromEnum (P__.show (
    (
      firstA listToMaybe (Left [])
      )
  ))

t_188 :: [P__.Int]  -- Maybe (Either Integer b)
t_188 = P__.map P__.fromEnum (P__.show (
    (
      firstA listToMaybe (Left [1, 2, 3])
      )
  ))

t_191 :: [P__.Int]  -- Maybe (Either c [Integer])
t_191 = P__.map P__.fromEnum (P__.show (
    (
      firstA listToMaybe (Right [4, 5])
      )
  ))

t_194 :: [P__.Int]  -- Maybe (Integer, [Integer])
t_194 = P__.map P__.fromEnum (P__.show (
    (
      firstA listToMaybe ([1, 2, 3], [4, 5])
      )
  ))

t_197 :: [P__.Int]  -- Maybe (c, [Integer])
t_197 = P__.map P__.fromEnum (P__.show (
    (
      firstA listToMaybe ([], [4, 5])
      )
  ))

t_212 :: [P__.Int]  -- Maybe (Either [a] Integer)
t_212 = P__.map P__.fromEnum (P__.show (
    (
      secondA (find odd) (Left [])
      )
  ))

t_215 :: [P__.Int]  -- Maybe (Either [Integer] Integer)
t_215 = P__.map P__.fromEnum (P__.show (
    (
      secondA (find odd) (Left [1, 2, 3])
      )
  ))

t_218 :: [P__.Int]  -- Maybe (Either a Integer)
t_218 = P__.map P__.fromEnum (P__.show (
    (
      secondA (find odd) (Right [4, 5])
      )
  ))

t_221 :: [P__.Int]  -- Maybe ([Integer], Integer)
t_221 = P__.map P__.fromEnum (P__.show (
    (
      secondA (find odd) ([1, 2, 3], [4, 5])
      )
  ))

t_224 :: [P__.Int]  -- Maybe ([Integer], Integer)
t_224 = P__.map P__.fromEnum (P__.show (
    (
      secondA (find odd) ([1,2,3], [4])
      )
  ))

t_236 :: [P__.Int]  -- ()
t_236 = P__.map P__.fromEnum (P__.show (
    (
      (bitraverse pure pure undefined :: IO (Int, Word)) `seq` ()
      )
  ))

t_238 :: [P__.Int]  -- ()
t_238 = P__.map P__.fromEnum (P__.show (
    (
      (traverse pure (errorWithoutStackTrace "error!") :: IO (Int, Word)) `seq` ()
      )
  ))

t_286 :: [P__.Int]  -- Maybe (Either c Integer)
t_286 = P__.map P__.fromEnum (P__.show (
    (
      bifor (Left []) listToMaybe (find even)
      )
  ))

t_289 :: [P__.Int]  -- Maybe (Either Integer Integer)
t_289 = P__.map P__.fromEnum (P__.show (
    (
      bifor (Left [1, 2, 3]) listToMaybe (find even)
      )
  ))

t_292 :: [P__.Int]  -- Maybe (Either c Integer)
t_292 = P__.map P__.fromEnum (P__.show (
    (
      bifor (Right [4, 5]) listToMaybe (find even)
      )
  ))

t_295 :: [P__.Int]  -- Maybe (Integer, Integer)
t_295 = P__.map P__.fromEnum (P__.show (
    (
      bifor ([1, 2, 3], [4, 5]) listToMaybe (find even)
      )
  ))

t_298 :: [P__.Int]  -- Maybe (c, Integer)
t_298 = P__.map P__.fromEnum (P__.show (
    (
      bifor ([], [4, 5]) listToMaybe (find even)
      )
  ))

t_322 :: [P__.Int]  -- (Integer, (String, [Char]))
t_322 = P__.map P__.fromEnum (P__.show (
    (
      bimapAccumL (\acc bool -> (acc + 1, show bool)) (\acc string -> (acc * 2, reverse string)) 3 (True, "foo")
      )
  ))

t_340 :: [P__.Int]  -- (Integer, (String, [Char]))
t_340 = P__.map P__.fromEnum (P__.show (
    (
      bimapAccumR (\acc bool -> (acc + 1, show bool)) (\acc string -> (acc * 2, reverse string)) 3 (True, "foo")
      )
  ))

