-- | Three types that contain each other: commands, blocks of them, and arms.
module Group where

import Numeric.Natural (Natural)

data Cmd = Push Natural | Twice Block | Choose Natural Arms | Skip

data Block = End | Then Cmd Block

data Arms = None | Arm Natural Block Arms

-- | One block after another.
join :: Block -> Block -> Block
join End b = b
join (Then c a) b = Then c (join a b)

-- | The arm with a number.
pick :: Natural -> Arms -> Block
pick _ None = End
pick n (Arm m b rest) = if n == m then b else pick n rest

-- | Replaces the first command by what it stands for.
unroll :: Block -> Block
unroll (Then (Twice a) b) = join a (join a b)
unroll (Then (Choose n arms) b) = join (pick n arms) b
unroll b = b

-- | The number of pushes; of several arms only the first one counts.
pushes :: Block -> Natural
pushes End = 0
pushes (Then (Push _) b) = 1 + pushes b
pushes (Then (Twice a) b) = pushes a + (pushes a + pushes b)
pushes (Then (Choose _ (Arm _ a _)) b) = pushes a + pushes b
pushes (Then _ b) = pushes b
