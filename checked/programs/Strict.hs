-- | Types that contain each other, have a type variable, and evaluate their
-- fields except the name in a declaration; and the effect of a field that
-- throws.
{-# LANGUAGE StrictData #-}
module Strict where

import Numeric.Natural (Natural)

data Term name = Name name | Number Natural | Let (Decls name) (Term name) | Both (Term name) (Term name)

data Decls name = None | Decl ~name (Term name) (Decls name)

-- | One list of declarations after another.
after :: Decls name -> Decls name -> Decls name
after None ds = ds
after (Decl x t es) ds = Decl x t (after es ds)

-- | Joins a @Let@ inside a @Let@ with the outer one.
flatten :: Term name -> Term name
flatten (Let ds (Let es t)) = Let (after ds es) t
flatten t = t

-- | The number of numbers outside of declarations.
numbers :: Term name -> Natural
numbers (Name _) = 0
numbers (Number _) = 1
numbers (Let _ t) = numbers t
numbers (Both s t) = numbers s + numbers t

-- | A constructor evaluates its fields: if the second number is 0 there is no
-- term, even if the quotient is not used.
share :: Natural -> Natural -> Term name -> Term name
share m n t = Both (Number (m `quot` n)) t

-- | An argument that may throw, and one that is discarded.
only :: Term name -> Term name -> Term name
only s t = case Both s t of { Both a _ -> a; u -> u }
