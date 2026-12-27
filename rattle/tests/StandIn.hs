-- | Replaces the kit's module of that name, so that modules that import it,
-- such as the customer's properties, get the proved executable. test.sh
-- replaces MODULE by the name.
module MODULE (prototype) where

import Data.Word (Word8)
import Rattle (binary, viaBinary)

prototype :: [Word8] -> ([Word8], Word8)
prototype = viaBinary binary
