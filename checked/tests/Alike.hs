{-# LANGUAGE OverloadedRecordDot #-}
-- | Two things in one module that are spelled alike have the same name for
-- every other module. So a use inside their module gives what GHC gives, and
-- each use here is refused: otherwise all of them would mean the first of the
-- two.
module Alike where

import Twins

t_inside, t_first, t_second, t_numbered, t_field, t_function :: [Int]
t_inside = [inOne, inTwo, inThree, inFour, inFive, noField]
t_first = [(MkOne 1 2).same]
t_second = [(MkTwo 3 4).same]
t_numbered = [(MkFour 7 8).spelled_2]
t_field = [(MkThree 5 6).beside]
t_function = [beside 7]
