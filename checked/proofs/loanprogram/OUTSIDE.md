# How I ask the student loan program, and how it answers

Module `LoanProgram`, function `prototype :: [Word8] -> ([Word8], Word8)`: from the bytes of the input to the bytes of the output and the exit status.

On a pay day I write one line for each question, for one person or for forty, and I get one line back for each. Line 7 of the output belongs to line 7 of the input. What the program reckons is `deduction` of `WISH.md`; this page says only what I type and what I read.

The page `WISH.md` is not in this repository. What it settles stands in Haskell in `checked/programs/Loan.hs`, for pay days from 6 April 2026 to 5 April 2027, and in AnTT in `Shared.antt` beside this page. "I" is the customer for whom the program is written. The theorem is `loan-final` in `LoanFinal.antt`. It speaks of `prototype` alone, so it says nothing of the exit status 2 below.

## Lines

A line ends with a line feed, byte 10. If something stands behind the last line feed, if only a space, that is a line too, just as if a line feed followed. If nothing stands there, no further line begins. So an input without a single byte has no line.

A space (byte 32), a tab (byte 9) and a carriage return (byte 13) are blanks, wherever they stand in a line. A carriage return is one so that a file from Windows works. A word is a run of other bytes, as long as it goes. Between two words stand one or more blanks, and there may be blanks before the first word and behind the last one.

## A question

A question is a line of exactly three words, in this order: the loan, how often the person is paid, and the pay. An example is `plan1 weekly 650.00`.

- The loan is `plan1`, `plan2`, `plan4`, `plan5` or `postgraduate`.
- How often is `weekly`, `twoweekly` (every two weeks), `fourweekly` (every four weeks) or `monthly`.
- In these two words each letter may be a capital or a small one: `Plan1` and `PLAN1` are `plan1`. Nothing else is allowed, no short forms and no `plan 1` with a blank, since one way to write a thing is enough for me.
- The pay is in pounds, never in pence: `650` is 650 pounds. It is one or more digits `0` to `9`, and behind them either nothing or a point and exactly two digits, the pence. One digit behind the point is not allowed, since I may have forgotten the other one.
- A `-` may stand right before the first digit and makes the whole pay negative, since I sometimes correct an earlier pay. `-12.50` is 1250 pence less than nothing.
- Zeros in front do not matter, and there may be any number of digits. `0650`, `650` and `650.00` are the same pay, and `-0` is 0.
- Nothing else is allowed in the pay: no `+`, no pound sign, no comma. I leave out the comma for thousands because some people write the pence behind a comma.

## The answer

The output has exactly one line for each line of the input, in the same order, and each of them ends with one line feed, byte 10, the last one too. There is never a carriage return in the output. Each line is answered by itself, whatever stands in the others.

- For a question the line is the number of whole pounds to hold back, in digits only, without zeros in front, without a pound sign and without pence. If nothing is to be held back it is `0`.
- For a line without a word, empty or only blanks, the line is empty. Such a line is not wrong; I use it to keep groups apart.
- For any other line, a wrong one, the line is a complaint. The other lines are answered all the same, since the other people want their pay today.

## Complaints

There are four. The program checks in this order and writes only the first one that fits:

1. The line has one word, two words or more than three: `error: write loan, how often and pay, as in plan1 weekly 650.00`
2. The first word is no loan: `error: the loan must be plan1, plan2, plan4, plan5 or postgraduate`
3. The second word does not say how often: `error: how often must be weekly, twoweekly, fourweekly or monthly`
4. The third word is no pay: `error: the pay must be pounds, or pounds and pence, as in 650 or 650.00`

A complaint does not say the number of the line, since it stands in its place. Bytes that this page does not name, such as byte 0 or those from 128 on, have no meaning of their own: they belong to the word in which they stand, and make it a wrong one.

## Exit status

The status is 0 if no line is wrong, and 1 if at least one is; `prototype` gives no other. So an input without a line, or with only empty ones, has the status 0, since there are weeks in which nobody with a loan is paid.

If the program around `prototype` cannot read the input to its end, or cannot write the whole output, the status is 2 instead, whatever the lines are. The output may then be missing or cut off, and I use nothing of it, while with 1 I use the lines that are right.

## Examples

Here `\n` is byte 10, `\t` byte 9 and `\r` byte 13. All else stands for itself.

1. Input `plan1 weekly 650.00\n`, output `11\n`, status 0. The threshold is 517.30, 132.70 is over it, and 9 per cent of that is 11.943.
2. A person with two loans, asked about twice. Input `plan2 monthly 2800.00\npostgraduate monthly 2800.00\n`, output `31\n63\n`, status 0. It is 9 per cent of 351.25, which is 31.6125, and 6 per cent of 1050.00, which is 63.
3. One penny counts. Input `plan5 monthly 2094.44\nplan5 monthly 2094.45\n`, output `0\n1\n`, status 0. The threshold is 2083.33; 9 per cent of 11.11 is 0.9999, and of 11.12 it is 1.0008.
4. Blanks, capitals, no pence, a file from Windows. Input ` PLAN4\tFourWeekly 2700\r\n`, which begins with a space, output `9\n`, status 0. The threshold is 2599.61, and 9 per cent of 100.39 is 9.0351.
5. An empty line, and no line feed at the end. Input `plan1 twoweekly 1134.60\n\nplan5 weekly 600`, output `8\n\n10\n`, status 0. It is 9 per cent of 99.99, which is 8.9991, and of 119.24, which is 10.7316.
6. A correction. Input `plan1 weekly -12.50\n`, output `0\n`, status 0.
7. One wrong line among right ones. Input `plan1 weekly 650.00\nplan3 weekly 650.00\nplan5 weekly 600.00\n`, output `11\nerror: the loan must be plan1, plan2, plan4, plan5 or postgraduate\n10\n`, status 1.
8. Four words. Input `plan 1 weekly 650.00\n`, output `error: write loan, how often and pay, as in plan1 weekly 650.00\n`, status 1.
9. Two wrong words, one complaint. Input `plan1 daily 650,00\n`, output `error: how often must be weekly, twoweekly, fourweekly or monthly\n`, status 1.
10. A digit is missing. Input `plan1 weekly 650.5\n`, output `error: the pay must be pounds, or pounds and pence, as in 650 or 650.00\n`, status 1.
11. The input has no byte at all: the output has none either, status 0.
