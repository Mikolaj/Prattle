-- | An operator `.` of the program beside a function `dot`: both would have the
-- same name in AnTT, so the linker has to refuse them, and must not confuse
-- the two.
module OneName where

import Prelude hiding ((.))

(.), dot :: Int -> Int -> Int
a . b = a * 10 + b
dot a b = a * 100 + b

t_dots :: [Int]
t_dots = [1 . 2, dot 3 4]
