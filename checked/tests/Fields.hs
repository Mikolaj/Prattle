{-# LANGUAGE MagicHash #-}
-- | The order in which strict parts are evaluated. No theorem says that
-- something throws, so the machine may use another order than GHC, but a
-- difference is noticed here.
module Fields where

import GHC.Exts (Int (..), Int#, (+#), (-#))

endless :: Int
endless = up 0 where up n = if n < 0 then n else up (if n > 5 then 0 else n + 1)

data Both = Both !Int !Int

-- | Which of two strict fields, or of two arguments of an unlifted type, is
-- evaluated first: one throws and the other does not terminate. The machine
-- evaluates the first field first, like GHC with -O1; GHC 9.14.2 with -O0
-- evaluates the last one first.
each_fieldOrder, later_callOrder :: [Int]
each_fieldOrder = [case Both undefined endless of Both _ _ -> 1, case Both endless undefined of Both _ _ -> 1]
-- The prefix `later_` keeps it out of the run, since GHC has no fixed order
-- for arguments: here, where it inlines `first`, it evaluates the first one
-- first, and with NOINLINE the last one, like PrintCore.hs. No theorem says
-- that something throws, so either order is fine.
later_callOrder = [I# (first undefined +# first endless), I# (first endless +# first undefined), I# (minus (first undefined) (first endless)), I# (minus (first endless) (first undefined))]

first :: Int -> Int#
first (I# x) = x

minus :: Int# -> Int# -> Int#
minus x y = x -# y
