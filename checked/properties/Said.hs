{-# LANGUAGE GHC2024 #-}
-- | Functions by which `Say.hs` marks what happens in a run, for the tests. In
-- this module nothing is recorded, and each function returns its last
-- argument: this is the module that Prattle reads.
-- `harness/Said.hs` has the same names, records what it is given, and returns
-- the same values, except for `skipped`.
module Said (labelled, premise, skipped, told) where

-- | Marks the answer of a part of a claim with the English text for that part.
labelled :: (a -> Bool) -> String -> a -> a
labelled _ _ x = x

-- | Marks the answer of a premise; the test says whether that is a Yes.
premise :: (a -> Bool) -> a -> a
premise _ x = x

-- | An answer that a test computes only if the second argument holds; otherwise
-- the test uses the first argument instead.
skipped :: a -> Bool -> a -> a
skipped _ _ x = x

-- | Marks the answer of a test.
told :: a -> a
told x = x
