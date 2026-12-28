{- Properties of the POPL 2018 examples that the rules do not cover. Each part
   follows the digest of its signature, see ../by-hand.tsv. -}
-- of 071cf05291 funEq: functions of any argument, compared at one
p_funEq :: Eq a => a -> a -> Int -> Say
p_funEq m1 m2 z = is (m2 == m1) ==> is ((\_ -> m1) z == (\_ -> m2) z)

-- of e6fbcac6c0 funIdEq: functions that return functions, at two arguments
p_funIdEq :: Eq a => a -> a -> Int -> Int -> Say
p_funIdEq m1 m2 z y = is (m2 == m1) ==> is ((\_ -> (\y' -> y')) z y == (\_ -> (\x -> x)) z y)
