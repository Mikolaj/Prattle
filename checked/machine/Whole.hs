-- | The complete value of an expression, by the machine without sharing: 'run'
-- for the expression and then for each field, from the left. The steps are
-- counted as in 'Shared', where the last step finds nothing left to do.
module Whole (Token (..), Outcome (..), whole, showOutcome) where

import Core (Expr)
import Machine hiding (Found (..))
import Numeric.Natural (Natural)

-- | A value from the left: a constructor with the number of its fields comes
-- before these fields.
data Token = Constructor Natural Int | Plain Integer | Function

-- 'NoMeaning' is a run that ended in a state that GHC never reaches, such as
-- the application of a number; only the machine with sharing distinguishes it
-- from an exception.
data Outcome = Value [Token] | Exception | NoMeaning | Beyond

-- | The outcome within a number of steps, and how many are left.
whole :: (name -> Expr name) -> Natural -> Thunk name -> (Outcome, Natural)
whole program limit thunk = go limit [] [thunk]
 where
  go n done [] = (Value (reverse done), n)
  go n done (t : more) = case run program n (t `At` Halt) of
    Unfinished _ -> (Beyond, 0)
    Failed left -> (Exception, left)
    Done 0 _ -> (Beyond, 0)
    Done left v ->
      let !left' = left - 1
      in case v of
           Closure _ _ -> go left' (Function : done) more
           Number m -> go left' (Plain (toInteger m) : done) more
           Integer z -> go left' (Plain z : done) more
           Exact z -> go left' (Plain z : done) more
           Built k env ->
             let parts = fields env []
             in go left' (Constructor k (length parts) : done) (parts ++ more)
  fields Empty rest = rest
  fields (env :> t) rest = fields env (t : rest)
  fields (Knot env _) rest = fields env rest

showOutcome :: Outcome -> String
showOutcome Exception = "raise"
showOutcome NoMeaning = "stuck"
showOutcome Beyond = "beyond"
showOutcome (Value ts) = unwords (map token ts)
 where
  token (Constructor k n) = show k ++ "/" ++ show n
  token (Plain z) = show z
  token Function = "closure"
