{-# LANGUAGE TemplateHaskell #-}
-- | An expression that is generated when the module that uses it is compiled.
module Spliced where

import Language.Haskell.TH (Exp, Q)

cubed :: Int -> Q Exp
cubed n = if n == 0 then [| const 1 |] else [| \x -> x * $(cubed (n - 1)) x |]
