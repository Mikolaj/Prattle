-- | Replaces the kit's module `WaterBill`, below the program's, so that the
-- customer's properties of `waterBill`, WaterBillProps.hs, test the proved
-- executable. Like `prototype`, it converts from text to bytes and back.
--
-- test.sh uses each module of this folder in this way. The folder is separate
-- from that of `Inputs`, since GHC's program, with which test.sh compares, has
-- to be built from the module of the kit.
module WaterBill (waterBill) where

import Data.Char (chr, ord)
import Rattle (binary, viaBinary)

waterBill :: String -> (String, Bool)
waterBill input = case viaBinary binary (map byte input) of
  (answer, 0) -> (text answer, True)
  (answer, 1) -> (text answer, False)
  (_, status) -> error ("the exit status is " ++ show status)
  where
    text = map (chr . fromIntegral)
    byte c = if ord c < 256 then fromIntegral (ord c) else error "a property uses a character that is not a byte"
