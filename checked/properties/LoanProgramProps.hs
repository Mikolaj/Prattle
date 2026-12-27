-- | The program that I start on a pay day. I give it a line for each question,
-- with the loan, how often the person is paid and the pay in pounds, and it
-- writes a line for each: the whole pounds to hold back, or a complaint if
-- the line is wrong. The exit status is 0 if no line is wrong, and otherwise
-- 1.
-- free: prototype: nothing in its output or its exit status, since OUTSIDE.md settles both for every input; how it computes them is open
-- free: prototype: pay days before 6 April 2026 or after 5 April 2027, since the program is not told the day
module LoanProgramProps where

import Data.Word (Word8)
import Loan (Loan (..), Paid (..), deduction)
import LoanProgram (prototype)
import Say

-- This input gets exactly this output and this exit status.
asks :: String -> String -> Word8 -> Say
asks input output status = is (prototype (bytes input) == (bytes output, status))

bytes :: String -> [Word8]
bytes [] = []
bytes (c : cs) = fromIntegral (fromEnum c) : bytes cs

-- How I write a loan.
loanWord :: Loan -> String
loanWord Plan1 = "plan1"
loanWord Plan2 = "plan2"
loanWord Plan4 = "plan4"
loanWord Plan5 = "plan5"
loanWord Postgraduate = "postgraduate"

-- How I write how often the person is paid.
paidWord :: Paid -> String
paidWord Weekly = "weekly"
paidWord TwoWeekly = "twoweekly"
paidWord FourWeekly = "fourweekly"
paidWord Monthly = "monthly"

-- The digits of a number that is not negative.
digits :: Integer -> String
digits n = if n < 10 then [digit n] else digits (n `div` 10) ++ [digit (n `mod` 10)]

digit :: Integer -> Char
digit n = toEnum (48 + fromInteger n)

-- An amount in pence, written as pounds, a point and two digits: 65000 is
-- 650.00.
money :: Integer -> String
money n = if n < 0 then '-' : money (negate n) else digits (n `div` 100) ++ "." ++ [digit (n `div` 10 `mod` 10), digit (n `mod` 10)]

-- A line with a loan, how often, and a third word.
line :: Loan -> Paid -> String -> String
line loan paid word = loanWord loan ++ " " ++ paidWord paid ++ " " ++ word ++ "\n"

-- The line that answers a question about so many pence.
answer :: Loan -> Paid -> Integer -> String
answer loan paid pence = digits (deduction loan paid pence) ++ "\n"

-- A pay in pence, made from two numbers, so that small numbers already give
-- pays on both sides of the thresholds: 5 and 7 give 2160.57 pounds.
pay :: Integer -> Integer -> Integer
pay a b = 43210 * a + b

-- The four complaints.
wordsWrong :: String
wordsWrong = "error: write loan, how often and pay, as in plan1 weekly 650.00"

loanWrong :: String
loanWrong = "error: the loan must be plan1, plan2, plan4, plan5 or postgraduate"

oftenWrong :: String
oftenWrong = "error: how often must be weekly, twoweekly, fourweekly or monthly"

payWrong :: String
payWrong = "error: the pay must be pounds, or pounds and pence, as in 650 or 650.00"

-- not proved: not attempted, since its tree was never completed
-- One question in one line gets one line with the number of pounds that
-- `deduction` gives, and the status 0. This holds for each loan, each way of
-- being paid and any pay, including a negative one.
p_oneQuestion :: Loan -> Paid -> Integer -> Integer -> Say
p_oneQuestion loan paid a b = asks (line loan paid (money (pay a b))) (answer loan paid (pay a b)) 0

-- not proved: not attempted, since its tree was never completed
-- A pay without a point is in whole pounds, not in pence, and zeros in front of
-- it do not matter. A minus before it makes it negative, and minus 0 is 0.
p_wholePounds :: Loan -> Paid -> Integer -> Integer -> Say
p_wholePounds loan paid a b = each ["", "0", "00"] (\zeros -> asks (line loan paid (zeros ++ digits (pounds a b))) (answer loan paid (100 * pounds a b)) 0 /\ asks (line loan paid ("-" ++ zeros ++ digits (pounds a b))) (answer loan paid (negate (100 * pounds a b))) 0)

-- Some pounds, 0 or more.
pounds :: Integer -> Integer -> Integer
pounds a b = 500 * abs a + abs b

-- not proved: not attempted, since its tree was never completed
-- Capitals in the first two words, and more blanks before, between and after
-- the words, do not change the answer. A blank is a space, a tab or a carriage
-- return.
p_waysToWrite :: Loan -> Paid -> Integer -> [Bool] -> [Maybe Bool] -> [Maybe Bool] -> Say
p_waysToWrite loan paid a ups around between = asks (blanks around ++ capitals ups (loanWord loan) ++ " " ++ blanks between ++ capitals ups (paidWord paid) ++ blanks between ++ "\t" ++ money (pay a 99) ++ blanks around ++ "\n") (answer loan paid (pay a 99)) 0

blanks :: [Maybe Bool] -> String
blanks [] = ""
blanks (Nothing : more) = '\r' : blanks more
blanks (Just True : more) = ' ' : blanks more
blanks (Just False : more) = '\t' : blanks more

-- The word with a capital at each place where the list says so.
capitals :: [Bool] -> String -> String
capitals (up : ups) (c : cs) = (if up then capital c else c) : capitals ups cs
capitals _ cs = cs

capital :: Char -> Char
capital c = if 'a' <= c && c <= 'z' then toEnum (fromEnum c - 32) else c

-- not proved: not attempted, since its tree was never completed
-- Many lines get as many lines back, in the same order: a question its answer,
-- an empty line an empty line, and a wrong line a complaint in its place. The
-- status is 1 if one of them is wrong, and otherwise 0, also if there is no
-- line.
p_manyLines :: [Either Bool ((Loan, Paid), Integer)] -> Say
p_manyLines asked = asks (concat (map typed asked)) (concat (map written asked)) (worst asked)

-- What I type: an empty line, a wrong line, or a question.
typed :: Either Bool ((Loan, Paid), Integer) -> String
typed (Left True) = "\n"
typed (Left False) = "plan3 weekly 650.00\n"
typed (Right ((loan, paid), a)) = line loan paid (money (pay a 50))

-- What I read for it.
written :: Either Bool ((Loan, Paid), Integer) -> String
written (Left True) = "\n"
written (Left False) = loanWrong ++ "\n"
written (Right ((loan, paid), a)) = answer loan paid (pay a 50)

worst :: [Either Bool ((Loan, Paid), Integer)] -> Word8
worst [] = 0
worst (Left False : _) = 1
worst (_ : more) = worst more

-- not proved: not attempted, since its tree was never completed
-- Whatever bytes come, each line is answered separately: what comes before and
-- after a line feed can be given to two runs, and the outputs put together. The
-- line feed of the last line may be missing if the line has any byte.
p_eachByItself :: [Word8] -> Word8 -> [Word8] -> Say
p_eachByItself one b two = is (prototype (one ++ [10] ++ two) == both (prototype (one ++ [10])) (prototype two)) /\ is (prototype (one ++ [inside b]) == prototype (one ++ [inside b, 10]))

both :: ([Word8], Word8) -> ([Word8], Word8) -> ([Word8], Word8)
both (output, status) (more, other) = (output ++ more, max status other)

-- A byte that does not end a line.
inside :: Word8 -> Word8
inside b = if b == 10 then 32 else b

-- not proved: not attempted, since its tree was never completed
-- A line with one word, with two, or with more than three gets the complaint
-- about the number of words, even if the words are right. `plan 1` is two
-- words.
p_wrongNumberOfWords :: Loan -> Paid -> Integer -> [Integer] -> Say
p_wrongNumberOfWords loan paid a more = each [loanWord loan, loanWord loan ++ " " ++ paidWord paid, "plan 1 " ++ paidWord paid ++ " " ++ money a, loanWord loan ++ " " ++ paidWord paid ++ " 650.00" ++ further (a : more)] (\typo -> asks (typo ++ "\n") (wordsWrong ++ "\n") 1)

-- Some more words, each a pay.
further :: [Integer] -> String
further [] = ""
further (n : ns) = " " ++ money n ++ further ns

-- not proved: one `each` is inside another, and the function of the inner one gets no entry
-- If the first of three words is no loan, the complaint is about the loan,
-- whether the other two words are right or wrong.
p_wrongLoan :: Loan -> Paid -> Integer -> Say
p_wrongLoan loan paid a = each (["plan3", "plan" ++ digits (6 + abs a), paidWord paid] ++ near (loanWord loan)) (\typo -> each [paidWord paid ++ " " ++ money a, paidWord paid ++ " 650,00", "daily " ++ money a, "daily 650,00"] (\others -> asks (typo ++ " " ++ others ++ "\n") (loanWrong ++ "\n") 1))

-- Three typing mistakes.
near :: String -> [String]
near word = [init word, word ++ "s", "-" ++ word]

-- not proved: one `each` is inside another, and the function of the inner one gets no entry
-- If the loan is right and the second word does not say how often, the
-- complaint
-- is about how often, whether the pay is right or wrong.
p_wrongHowOften :: Loan -> Paid -> Integer -> Say
p_wrongHowOften loan paid a = each (["daily", "fortnightly", "2", loanWord loan] ++ near (paidWord paid)) (\typo -> each [money a, "650,00"] (\third -> asks (loanWord loan ++ " " ++ typo ++ " " ++ third ++ "\n") (oftenWrong ++ "\n") 1))

-- not proved: not attempted, since its tree was never completed
-- If only the pay is wrong, the complaint is about the pay. These are wrong:
-- one or three digits after the point, none before or after it, a comma, a
-- plus, two minuses, a minus without a number or after it, a letter and a pound
-- sign.
p_wrongPay :: Loan -> Paid -> Integer -> Say
p_wrongPay loan paid a = each (noPay (digits (abs a))) (\typo -> asks (line loan paid typo) (payWrong ++ "\n") 1)

noPay :: String -> [String]
noPay n = [n ++ ".5", n ++ ".500", n ++ ".", ".50", n ++ ",50", "1," ++ n ++ ".00", "+" ++ n, "--" ++ n, "-", n ++ "-", n ++ "p", "\163" ++ n]

-- not proved: not attempted, since its tree was never completed
-- Whatever bytes come, the output has a line for each line of the input: an
-- empty one exactly where there is no word, and otherwise a number or one of
-- the four complaints. The status is 1 if there is a complaint, and otherwise
-- 0.
p_anyInput :: [[Word8]] -> Say
p_anyInput parts = is (sound (joined parts) (prototype (joined parts)))

-- The parts, with a line feed between each two neighbours.
joined :: [[Word8]] -> [Word8]
joined [] = []
joined [part] = part
joined (part : parts) = part ++ [10] ++ joined parts

sound :: [Word8] -> ([Word8], Word8) -> Bool
sound input (output, status) = ended (cut output) == output && fit (cut input) (cut output) && status == (if any complaint (cut output) then 1 else 0)

-- The lines of a text, without their line feeds.
cut :: [Word8] -> [[Word8]]
cut [] = []
cut (b : bs) = if b == 10 then [] : cut bs else before b (cut bs)

before :: Word8 -> [[Word8]] -> [[Word8]]
before b [] = [[b]]
before b (first : others) = (b : first) : others

-- The lines, each followed by a line feed.
ended :: [[Word8]] -> [Word8]
ended [] = []
ended (first : others) = first ++ [10] ++ ended others

-- Whether each line of the output can belong to its line of the input.
fit :: [[Word8]] -> [[Word8]] -> Bool
fit [] [] = True
fit (q : qs) (r : rs) = (if all blank q then r == [] else number r || complaint r) && fit qs rs
fit _ _ = False

blank :: Word8 -> Bool
blank b = b == 32 || b == 9 || b == 13

-- Whether this is a number, without leading zeros.
number :: [Word8] -> Bool
number r = r == bytes "0" || (r /= [] && all figure r && take 1 r /= bytes "0")

figure :: Word8 -> Bool
figure b = 48 <= b && b <= 57

complaint :: [Word8] -> Bool
complaint r = elem r [bytes wordsWrong, bytes loanWrong, bytes oftenWrong, bytes payWrong]
