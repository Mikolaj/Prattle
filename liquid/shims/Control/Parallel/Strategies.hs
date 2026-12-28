-- replaces the package parallel, for the one program that imports it: the same
-- names and values, without parallel work
module Control.Parallel.Strategies (Strategy, Eval, rseq, parTraversable, withStrategy) where
newtype Eval a = Eval a
type Strategy a = a -> Eval a
rseq :: Strategy a
rseq x = x `seq` Eval x
parTraversable :: Traversable t => Strategy a -> Strategy (t a)
parTraversable _ = Eval
withStrategy :: Strategy a -> a -> a
withStrategy s x = case s x of Eval y -> y
