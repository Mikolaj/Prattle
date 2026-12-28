-- | Types with twelve and with thirty constructors: functions of two arguments
-- of such a type, with a few clauses and one for the rest, and the instances
-- that GHC derives.
module Wide where

import Numeric.Natural (Natural)

data Month = Jan | Feb | Mar | Apr | May | Jun | Jul | Aug | Sep | Oct | Nov | Dec deriving (Eq, Ord)

data Key
  = K0 | K1 | K2 | K3 | K4 | K5 | K6 | K7 | K8 | K9 | K10 | K11 | K12 | K13 | K14
  | K15 | K16 | K17 | K18 | K19 | K20 | K21 | K22 | K23 | K24 | K25 | K26 | K27 | K28 | K29 Natural
  deriving (Eq)

near :: Month -> Month -> Natural
near Dec Jan = 1
near Jan Jan = 2
near Jul Aug = 3
near _ _ = 0

sameMonth, sooner :: Month -> Month -> Bool
sameMonth a b = a == b
sooner a b = a < b

chord :: Key -> Key -> Natural
chord K3 K4 = 1
chord K4 K3 = 2
chord (K29 n) (K29 m) = n + m
chord K7 _ = 3
chord _ _ = 0

sameKey :: Key -> Key -> Bool
sameKey a b = a == b
