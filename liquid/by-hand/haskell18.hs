{- Properties of the Haskell 2018 examples that the rules do not cover. Each
   part follows the digest of its signature, see ../by-hand.tsv. -}
-- of 443ab4c02e generalizedCorrectnessP': `cons` is `:`
p_generalizedCorrectnessP' :: Expr -> Stack -> Code -> Say
p_generalizedCorrectnessP' e s c = is (exec (compApp e c) s == exec c (eval e : s))
