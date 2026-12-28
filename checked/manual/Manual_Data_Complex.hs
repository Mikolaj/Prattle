{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Complex of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Complex where

import qualified Prelude as P__
import Prelude
import Data.Complex


t_76 :: [P__.Int]  -- Complex Double
t_76 = P__.map P__.fromEnum (P__.show (
    (
      (5.0 :+ 2.5) + 6.5
      )
  ))

t_79 :: [P__.Int]  -- Complex Double
t_79 = P__.map P__.fromEnum (P__.show (
    (
      abs (1.0 :+ 1.0) - sqrt 2.0
      )
  ))

t_82 :: [P__.Int]  -- Complex Double
t_82 = P__.map P__.fromEnum (P__.show (
    (
      abs (signum (4.0 :+ 3.0))
      )
  ))

t_85 :: [P__.Int]  -- [Integer]
t_85 = P__.map P__.fromEnum (P__.show (
    (
      foldr (:) [] (1 :+ 2)
      )
  ))

io_88 :: IO ()  -- IO (Complex ())
io_88 = (P__.>>= P__.print) (
    (
      mapM print (1 :+ 2)
      )
  )

t_114 :: [P__.Int]  -- Double
t_114 = P__.map P__.fromEnum (P__.show (
    (
      realPart (5.0 :+ 3.0)
      )
  ))

t_117 :: [P__.Int]  -- Double
t_117 = P__.map P__.fromEnum (P__.show (
    (
      realPart ((5.0 :+ 3.0) * (2.0 :+ 3.0))
      )
  ))

t_126 :: [P__.Int]  -- Double
t_126 = P__.map P__.fromEnum (P__.show (
    (
      imagPart (5.0 :+ 3.0)
      )
  ))

t_129 :: [P__.Int]  -- Double
t_129 = P__.map P__.fromEnum (P__.show (
    (
      imagPart ((5.0 :+ 3.0) * (2.0 :+ 3.0))
      )
  ))

t_140 :: [P__.Int]  -- Complex Double
t_140 = P__.map P__.fromEnum (P__.show (
    (
      conjugate (3.0 :+ 3.0)
      )
  ))

t_143 :: [P__.Int]  -- Complex Double
t_143 = P__.map P__.fromEnum (P__.show (
    (
      conjugate ((3.0 :+ 3.0) * (2.0 :+ 2.0))
      )
  ))

t_153 :: [P__.Int]  -- Complex Double
t_153 = P__.map P__.fromEnum (P__.show (
    (
      mkPolar 1 (pi / 4)
      )
  ))

t_156 :: [P__.Int]  -- Complex Double
t_156 = P__.map P__.fromEnum (P__.show (
    (
      mkPolar 1 0
      )
  ))

t_171 :: [P__.Int]  -- Complex Double
t_171 = P__.map P__.fromEnum (P__.show (
    (
      cis 0
      )
  ))

t_176 :: [P__.Int]  -- Complex Double
t_176 = P__.map P__.fromEnum (P__.show (
    (
      cis pi
      )
  ))

t_179 :: [P__.Int]  -- Complex Double
t_179 = P__.map P__.fromEnum (P__.show (
    (
      cis (4 * pi) - cis (2 * pi)
      )
  ))

t_194 :: [P__.Int]  -- (Double, Double)
t_194 = P__.map P__.fromEnum (P__.show (
    (
      polar (1.0 :+ 1.0)
      )
  ))

t_197 :: [P__.Int]  -- (Double, Double)
t_197 = P__.map P__.fromEnum (P__.show (
    (
      polar ((-1.0) :+ 0.0)
      )
  ))

t_200 :: [P__.Int]  -- (Double, Double)
t_200 = P__.map P__.fromEnum (P__.show (
    (
      polar (0.0 :+ 0.0)
      )
  ))

t_210 :: [P__.Int]  -- Double
t_210 = P__.map P__.fromEnum (P__.show (
    (
      magnitude (1.0 :+ 1.0)
      )
  ))

t_213 :: [P__.Int]  -- Double
t_213 = P__.map P__.fromEnum (P__.show (
    (
      magnitude (1.0 + 0.0)
      )
  ))

t_216 :: [P__.Int]  -- Double
t_216 = P__.map P__.fromEnum (P__.show (
    (
      magnitude (0.0 :+ (-5.0))
      )
  ))

t_231 :: [P__.Int]  -- Double
t_231 = P__.map P__.fromEnum (P__.show (
    (
      phase (0.5 :+ 0.5) / pi
      )
  ))

t_234 :: [P__.Int]  -- Double
t_234 = P__.map P__.fromEnum (P__.show (
    (
      phase (0 :+ 4) / pi
      )
  ))

