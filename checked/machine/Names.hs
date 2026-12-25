{-# LANGUAGE StandaloneDeriving #-}
{-# OPTIONS_GHC -Wno-orphans #-}
-- | The names of a program, each with its definition, so that the machine finds
-- the definition without a search.
module Names (Named (..), resolve, within, Program) where

import Core
import Data.Map.Strict qualified as Map
import Machine

deriving instance Functor Expr
deriving instance Foldable Expr
deriving instance Traversable Expr
deriving instance Functor Defs
deriving instance Foldable Defs
deriving instance Traversable Defs
deriving instance Functor Alts
deriving instance Foldable Alts
deriving instance Traversable Alts
deriving instance Functor Value
deriving instance Functor Thunk
deriving instance Functor Env
deriving instance Functor Stack
deriving instance Functor State

data Named = Named { spelled :: String, meaning :: Expr Named }

type Program = Map.Map String Named

-- | Looks up the names in an expression in a program, or returns one that the
-- program does not define.
within :: Program -> Expr String -> Either String (Expr Named)
within program = traverse $ \name ->
  maybe (Left ("no definition of " ++ name)) Right (Map.lookup name program)

resolve :: [(String, Expr String)] -> Either String Program
resolve defs = program <$ traverse (within program . snd) defs
 where
  program = Map.fromList [ (name, Named name (known e)) | (name, e) <- defs ]
  known = fmap (\name -> Map.findWithDefault (Named name Raise) name program)
