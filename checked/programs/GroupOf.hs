-- | Types that contain each other and have a type variable: programs over
-- names.
module GroupOf where

import Numeric.Natural (Natural)

data Term name = Name name | Number Natural | Let (Decls name) (Term name) | Both (Term name) (Term name)

data Decls name = None | Decl name (Term name) (Decls name)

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
