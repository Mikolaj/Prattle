-- Loops of the library at more than one type, and at a type variable.
module Twice where

import Numeric.Natural (Natural)

joined :: String -> String -> [Natural] -> (String, [Natural])
joined s t ns = (s ++ t, start ns)

start :: [Natural] -> [Natural]
start ns = ns ++ [0]

around :: [a] -> a -> [a]
around xs x = [x] ++ xs ++ [x]

-- | The only use of `around` at a type without a variable. The theorem of
-- `around` is still about any type.
boxedIn :: String
boxedIn = around "a" 'b'

raised :: [Natural] -> [Natural]
raised = map (+ 1)

negated :: [Bool] -> [Bool]
negated = map not
