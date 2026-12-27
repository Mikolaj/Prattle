-- | What the functions on commands are for, in terms of what a block does
-- when it runs: `join` runs one after the other, `unroll` expands the first
-- command and does not change the run, `pick` finds the first arm with a
-- number, and `pushes` counts what is pushed if each choice takes its first
-- arm.
-- free up to 4: pick: another block with the same run that opens as many commands; any other change is refused by `p_pickFirst`, but at arguments that are seldom drawn, or, where no arm has the number, by `p_pickNone`
-- no answer up to 30: pick: for a choice without an arm, some of the changed functions return a block with the same choice in it, and a run of that block does not terminate
module GroupProps where

import Group
import Numeric.Natural (Natural)
import Say

-- | What a run does, in its order: a push is its number plus one, a skip is 0,
-- and a choice runs the arm that `pick` finds.
ran :: Block -> [Natural]
ran End = []
ran (Then (Push n) b) = n + 1 : ran b
ran (Then (Twice a) b) = ran a ++ ran a ++ ran b
ran (Then (Choose n arms) b) = ran (pick n arms) ++ ran b
ran (Then Skip b) = 0 : ran b

hasArm :: Natural -> Arms -> Bool
hasArm _ None = False
hasArm n (Arm m _ rest) = n == m || hasArm n rest

armsAfter :: Arms -> Arms -> Arms
armsAfter None bs = bs
armsAfter (Arm m b rest) bs = Arm m b (armsAfter rest bs)

-- | Whether each choice, also in blocks inside, has the number of its first arm
-- or has no arm.
takesFirst :: Block -> Bool
takesFirst End = True
takesFirst (Then (Twice a) b) = takesFirst a && takesFirst b
takesFirst (Then (Choose n (Arm m a _)) b) = n == m && takesFirst a && takesFirst b
takesFirst (Then _ b) = takesFirst b

-- | How often a run reaches a command that stands for others.
opened :: Block -> Natural
opened End = 0
opened (Then (Twice a) b) = 1 + (opened a + (opened a + opened b))
opened (Then (Choose n arms) b) = 1 + (opened (pick n arms) + opened b)
opened (Then _ b) = opened b

opens :: Block -> Natural
opens (Then (Twice _) _) = 1
opens (Then (Choose _ _) _) = 1
opens _ = 0

-- | How many numbers are not 0.
count :: [Natural] -> Natural
count [] = 0
count (x : xs) = if x == 0 then count xs else 1 + count xs

p_joinRuns :: Block -> Block -> Say
p_joinRuns a b = is (ran (join a b) == ran a ++ ran b) /\ is (opened (join a b) == opened a + opened b)

p_unrollRuns :: Block -> Say
p_unrollRuns b = is (ran (unroll b) == ran b)

p_unrollOpens :: Block -> Say
p_unrollOpens b = is (opened b == opens b + opened (unroll b))

p_pickFirst :: Natural -> Arms -> Block -> Arms -> Say
p_pickFirst n before b after = is (not (hasArm n before)) ==> is (ran (pick n (armsAfter before (Arm n b after))) == ran b) /\ is (opened (pick n (armsAfter before (Arm n b after))) == opened b)

p_pickNone :: Natural -> Arms -> Say
p_pickNone n arms = is (not (hasArm n arms)) ==> is (null (ran (pick n arms))) /\ is (opened (pick n arms) == 0)

p_pushesCount :: Block -> Say
p_pushesCount b = is (takesFirst b) ==> is (pushes b == count (ran b))

-- | The number of commands in a block, not counting those inside of them.
commands :: Block -> Natural
commands End = 0
commands (Then _ b) = 1 + commands b

-- | The command that is expanded is the first one: `ran` and `opened` do not
-- distinguish it from a later one.
-- not proved: not attempted yet
p_unrollFirst :: Cmd -> Block -> Say
p_unrollFirst c b = is (commands (unroll (Then c b)) == (case c of { Twice a -> 2 * commands a; Choose n arms -> commands (pick n arms); _ -> 1 }) + commands b)

-- | Gives each choice that is run the number of its first arm. Those in its
-- later arms stay as they are, since they are never run.
byFirst :: Block -> Block
byFirst End = End
byFirst (Then (Twice a) b) = Then (Twice (byFirst a)) (byFirst b)
byFirst (Then (Choose _ (Arm m a rest)) b) = Then (Choose m (Arm m (byFirst a) rest)) (byFirst b)
byFirst (Then c b) = Then c (byFirst b)

-- | `p_pushesCount` for all blocks: `pushes` does not depend on the number of a
-- choice.
-- not proved: not attempted yet
p_pushesAny :: Block -> Say
p_pushesAny b = is (pushes b == count (ran (byFirst b)))
