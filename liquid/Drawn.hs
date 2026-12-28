{-# LANGUAGE GHC2024, PackageImports #-}
-- | Values for the tests of properties in addition to those of the harness:
-- fractions, buffers in memory, sets, maps and the byte strings of the
-- library, made by functions of the library; a program may have modules with
-- the same names. Also the arguments that a premise determines.
module Drawn (instancesFor) where

import "bytestring" Data.ByteString qualified as Strict
import "bytestring" Data.ByteString.Lazy qualified as Lazy
import "containers" Data.Map qualified as Map
import "containers" Data.Set qualified as Set
import Foreign.ForeignPtr (ForeignPtr)
import Check (Asks (..), Case (..))
import Control.Exception (evaluate)
import Data.List (isPrefixOf)
import Data.Maybe (fromMaybe)
import Data.Ratio (Ratio, denominator, numerator, (%))
import Liquid (Given_ (..))
import LiquidBuffers (buffer_, bytes_)
import Language.Haskell.TH (Dec, Q, Type, nameBase, namePackage)
import Some hiding (instancesFor)
import Stops (tried)
import System.IO.Unsafe (unsafePerformIO)
import System.Timeout (timeout)
import Test.QuickCheck hiding (Small (..), Some (..))

-- | Like that of the harness, but it fails for a library type that has no
-- instance here: the constructors would give values that the functions of the
-- library never make.
instancesFor :: [Type] -> Q [Dec]
instancesFor ts = grown ((== "Verdict") . nameBase) ts >>= \known ->
  case [n | (n, _, _) <- reverse known, any (`isPrefixOf` fromMaybe "" (namePackage n)) ["containers", "bytestring", "text", "vector", "array"]] of
    n : _ -> fail ("no values of the type " ++ nameBase n ++ " of a library")
    [] -> concat <$> mapM (derive nameBase known) known

-- | An argument that is not drawn. Its value may stop or not terminate where an
-- earlier premise does not hold.
instance (Some a, Asks p) => Asks (Given_ a p) where
  asks pool (Given_ x p) = with <$> asks pool (p x) where with c = Case (text : args c) (claim c) (map with (smaller c))
                                                          text = tried "<it stops>" (fromMaybe "<no end>" (unsafePerformIO (timeout 100000 (let s = take 2000 (shown 11 x "") in evaluate (length s) >> pure s))))

-- | A fraction built with `%`: the constructor also builds some that have no
-- value.
instance (Integral a, Some a) => Some (Ratio a) where { some_ p = (\n d -> n % (1 + d `mod` 97)) <$> some_ p <*> some_ p; less x = [fromIntegral n | n <- less (numerator x), denominator x /= 1]; shown p x = showParen (p > 7) (shown 8 (numerator x) . showString " % " . shown 8 (denominator x)) }

instance Some Float where { some_ = floating; less = lessFloating; shown = shownFloating }

-- | A buffer is made from a list of its bytes, and shown as one.
instance Some (ForeignPtr a) where
  some_ p = buffer_ <$> some_ p
  less = map buffer_ . less . bytes_
  shown p x = showParen (p > 10) (showString "buffer_ " . shown 11 (bytes_ x))

instance (Ord a, Some a) => Some (Set.Set a) where { some_ p = Set.fromList <$> some_ p; less = map Set.fromList . less . Set.toList; shown p x = showParen (p > 10) (showString "Set.fromList " . shown 11 (Set.toList x)) }
instance (Ord k, Some k, Some a) => Some (Map.Map k a) where { some_ p = Map.fromList <$> some_ p; less = map Map.fromList . less . Map.toList; shown p x = showParen (p > 10) (showString "Map.fromList " . shown 11 (Map.toList x)) }
instance Some Strict.ByteString where { some_ p = Strict.pack <$> some_ p; less = map Strict.pack . less . Strict.unpack; shown p x = showParen (p > 10) (showString "Strict.pack " . shown 11 (Strict.unpack x)) }
instance Some Lazy.ByteString where { some_ p = Lazy.pack <$> some_ p; less = map Lazy.pack . less . Lazy.unpack; shown p x = showParen (p > 10) (showString "Lazy.pack " . shown 11 (Lazy.unpack x)) }
