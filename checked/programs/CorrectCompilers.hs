-- From EquationalReasoningInLiquidHaskell, src/CorrectCompilers.hs; Copyright
-- (c) 2018 Niki Vazou, MIT, see LICENSES/EquationalReasoningInLiquidHaskell.txt
-- and THIRD-PARTY.md
{-@ LIQUID "--reflection" @-}
{-@ LIQUID "--structural" @-}
{-@ infixl 1 >>= @-}
{-@ infixr 5  ++ @-}

module CorrectCompilers where

import Prelude hiding ((++), Monad(..))

data Expr = Val Int | Add Expr Expr

{-@ reflect eval @-}
eval :: Expr -> Int
eval (Val n) = n
eval (Add x y) = eval x + eval y

type Stack = [Int]
type Code = [Op]
data Op = PUSH Int | ADD

{-@ reflect exec @-}
exec :: Code -> Stack -> Maybe Stack
exec [] s = Just s
exec (PUSH n:c) s = exec c (n:s)
exec (ADD:c) (m:n:s) = exec c (n + m:s)
exec _ _ = Nothing

{-@ reflect comp @-}
comp :: Expr -> Code
comp (Val n) = [PUSH n]
comp (Add x y) = comp x ++ comp y ++ [ADD]

{-@ reflect compApp @-}
{-@ compApp :: e:Expr -> c:Code -> {d:Code | d = comp e ++ c} @-}
compApp (Val n) c =
  comp (Val n) ++ c
  `eq` [PUSH n] ++ c
  `eq` PUSH n:([] ++ c)
  `eq` PUSH n:c
compApp (Add x y) c =
  comp (Add x y) ++ c
  `eq` (comp x ++ (comp y ++ [ADD])) ++ c
  ? appAssocP (comp x) (comp y ++ [ADD]) c
  `eq` comp x ++ ((comp y ++ [ADD]) ++ c)
  ? appAssocP (comp y) [ADD] c
  `eq` comp x ++ comp y ++ [ADD] ++ c
  `eq` comp x ++ comp y ++ ADD:([] ++ c)
  `eq` comp x ++ comp y ++ ADD:c
  `eq` compApp x (comp y ++ ADD:c)
  `eq` compApp x (compApp y (ADD:c))

infixr 5 ++
{-@ reflect ++ @-}
(++) :: [a] -> [a] -> [a]
[] ++ ys = ys
(x:xs) ++ ys = x:(xs ++ ys)
{-@ appRightIdP :: xs:[a] -> {xs ++ [] = xs} @-}
appRightIdP [] =
  [] ++ []
  ==. []
  *** QED
appRightIdP (x:xs) =
  (x:xs) ++ []
  ==. x:(xs ++ [])
  ? appRightIdP xs
  ==. x:xs
  *** QED

{-@ appAssocP :: xs:[a] -> ys:[a] -> zs:[a] -> {(xs ++ ys) ++ zs = xs ++ ys ++ zs} @-}
appAssocP [] ys zs =
  ([] ++ ys) ++ zs
  ==. ys ++ zs
  ==. [] ++ ys ++ zs
  *** QED
appAssocP (x:xs) ys zs =
  ((x:xs) ++ ys) ++ zs
  ==. (x:(xs ++ ys)) ++ zs
  ==. x:((xs ++ ys) ++ zs)
  ? appAssocP xs ys zs
  ==. x:(xs ++ ys ++ zs)
  ==. (x:xs) ++ ys ++ zs
  *** QED

-- What the module imports from Language.Haskell.Liquid.Equational: from
-- liquidhaskell, liquid-prelude/src/Language/Haskell/Liquid/Equational.hs;
-- Copyright (c) 2013-2014, Ranjit Jhala, BSD-3-Clause, see
-- LICENSES/liquid-prelude.txt

type Proof = ()

data QED = QED

infixl 2 ***
(***) :: a -> QED -> Proof
_ *** QED = ()

infixl 3 ==., `eq`


{-@ (==.) :: x:a -> y:{a | x == y} -> {v:a | v == y && v == x} @-}
(==.) :: a -> a -> a
_ ==. x = x
{-# INLINE (==.) #-}


{-@ eq :: x:a -> y:{a | x == y} -> {v:a | v == y && v == x} @-}
eq :: a -> a -> a
_ `eq` x = x
{-# INLINE eq #-}

infixl 3 ?

{-@ (?) :: forall a b <pa :: a -> Bool>. a<pa> -> b -> a<pa> @-}
(?) :: a -> b -> a
x ? _ = x
{-# INLINE (?)   #-}
