-- | A type constructor of the program that contains a function, and its
-- instances.
module Steps (all_, everything, sevenFirst, sevens, Step (..)) where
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
-- | Repeats the step as often as it succeeds. This terminates if a step that
-- succeeds leaves less than it was given.
all_ :: Step a -> Step [a]
all_ = many

next :: Step Natural
next = Step $ \i -> case i of { [] -> Nothing; x : r -> Just (x, r) }
sevenFirst :: Step ()
sevenFirst = do { x <- next; guard (x == 7) }

-- | For a known step, termination is no longer a premise of the theorem.
everything :: Step [Natural]
everything = all_ next
-- | All sevens at the front.
sevens :: Step [()]
sevens = all_ sevenFirst
