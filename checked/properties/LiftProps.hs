-- | What `ride` is for: the lift never leaves the shaft, one more button moves
-- it by one floor if there is one, `Stay` never does anything, and pressing
-- `Down` as many times as there were buttons brings it to the ground floor,
-- where it starts.
module LiftProps where

import Lift
import Say

p_inShaft :: Int -> [Button] -> Say
p_inShaft top buttons = is (0 <= ride top buttons) /\ is (ride top buttons <= max 0 top)

-- | Uses a test instead of @min top (floor + 1)@: at the top floor @maxBound@
-- that sum overflows.
p_lastButton :: Int -> [Button] -> Say
p_lastButton top buttons = is (ride top (buttons ++ [Up]) == (if floor' < top then floor' + 1 else floor')) /\ is (ride top (buttons ++ [Down]) == max 0 (floor' - 1))
  where floor' = ride top buttons

p_stayNothing :: Int -> [Button] -> [Button] -> Say
p_stayNothing top before after = is (ride top (before ++ Stay : after) == ride top (before ++ after))

downs :: [Button] -> [Button]
downs [] = []
downs (_ : bs) = Down : downs bs

p_toGround :: Int -> [Button] -> Say
p_toGround top buttons = is (ride top (buttons ++ downs buttons) == 0)
