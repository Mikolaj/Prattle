-- | The small tools of the kit as programs for the kit: `Primitives`,
-- `Originals`, `Hand` and `Compare` on small inputs.
module Tools where

import Data.Char (ord)
import Compare
import Hand
import Originals
import Primitives

table, someRows :: String
table = "-- a comment\nprimop IntAddOp \"+#\" GenPrimOp Int# -> Int# -> Int#\n   {adds} with commutable = True\nprimop Int8SubOp \"subInt8#\" GenPrimOp Int8# -> Int8# -> Int8#\nprimop XOp \"x#\" GenPrimOp Int# -> Int#\n"
someRows = "-- rows\nadd | +# | 12\nsub | subInt8# | 0\n"

made :: String -> String -> String
made t r = case generate t r of { Made s -> s; Failed e -> "failed " ++ e }

t_hash, t_generate, t_noFit, t_report, t_accept :: [Int]
t_hash = map ord (hash "abc")
t_generate = map ord (made table someRows)
t_noFit = map ord (made table "add | x# | 0\n")
t_report = map ord (case report "+# = old" (rowItems table someRows ["  IntAddOp -> one\n     two\n  XOp -> no\n"]) of Report a b -> unlines (a ++ b))
t_accept = map ord (accept Instead ["add"] (rowItems table someRows []) someRows)

printed, byHand :: String
printed = "mod EqF where\nfrom A use a, b\n\npub f : N\nf x = ?f\n\nf-is : N\nf-is = refl\n\nf-solves : S\nunfolding f on\nf-solves = ?solves\n"
byHand = "-- by hand: f\nfrom B use c\n\nf 0 = c\nf x = a\n\nlemma : T\nlemma = b\n\nunfolding lemma\nf-solves = lemma\n"

said :: ([String], Int, Int) -> String
said (found, _, _) = unlines found

t_put, t_noPlace, t_takeOut, t_same, t_other :: [Int]
t_put = map ord (case put byHand printed of { Put s -> s; NoPlace xs -> "no place " ++ unwords xs })
t_noPlace = map ord (case put "-- by hand: f\n\ng 0 = 1\n" printed of { Put s -> s; NoPlace xs -> "no place " ++ unwords xs })
t_takeOut = map ord (case put byHand printed of { Put s -> takeOut "-- by hand: f" [] s printed; NoPlace _ -> "" })
t_same = map ord (said (differences "1 2\n" "(1,-2)\n" "(true, (pos 1, negsuc 1)) \8759 []"))
t_other = map ord (said (differences "1\n" "Just 3\n" "(true, some 4) \8759 []"))
