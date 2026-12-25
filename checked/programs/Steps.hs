-- | A type constructor of the program that contains a function, and its
-- instances.
module Steps (all_, sevenFirst, Step (..)) where
import Control.Applicative (Alternative (..))
import Control.Monad (ap, guard)
import Numeric.Natural (Natural)
newtype Step a = Step {run :: [Natural] -> Maybe (a, [Natural])}
instance Functor Step where
  fmap f s = Step $ \i -> do { (x, r) <- run s i; pure (f x, r) }
instance Applicative Step where { pure x = Step $ \i -> Just (x, i); (<*>) = ap }
instance Monad Step where
  s >>= f = Step $ \i -> do { (x, r) <- run s i; run (f x) r }
instance Alternative Step where
  empty = Step (const Nothing)
  s <|> t = Step $ \i -> run s i <|> run t i
all_ :: Step a -> Step [a]
all_ = many

next :: Step Natural
next = Step $ \i -> case i of { [] -> Nothing; x : r -> Just (x, r) }
sevenFirst :: Step ()
sevenFirst = do { x <- next; guard (x == 7) }
