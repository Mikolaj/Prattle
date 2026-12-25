{-# LANGUAGE GHC2024 #-}
-- | The functions by which `Say.hs` marks parts of a run for a test
-- harness. Here nothing is recorded, and each function returns its last
-- argument: this is the module that Prattle reads. `harness/Said.hs` has the
-- same names and returns the same values, and records its arguments.
module Said (labelled, premise, skipped, told) where

-- | Marks the answer of a part of a claim with the English text for that part.
labelled :: (a -> Bool) -> String -> a -> a
labelled _ _ x = x

-- | The answer of a premise.
premise :: (a -> Bool) -> a -> a
premise _ x = x

-- | An answer that a test computes only where the first argument is true.
skipped :: Bool -> a -> a
skipped _ x = x

-- | Marks the answer of a test.
told :: a -> a
told x = x
