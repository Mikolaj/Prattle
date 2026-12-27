# How I ask the payslip program, and how it answers

Module `PayslipProgram`, function `prototype :: [Word8] -> ([Word8], Word8)`: from the bytes of the input to the bytes of the output and the exit status.

One input is for one person and gives one slip. The first line is the hourly rate, and each line behind it is a line of that person's clock. What the slip says, how it is reckoned and which lines of the clock are bad is settled in my wish, `Payslip.txt`; this page says only what I type and what I read.

The text `Payslip.txt` is not in this repository. What it settles stands in Haskell in `checked/programs/Payslip.hs` and in AnTT in `Shared.antt` beside this page. "I" is the customer for whom the program is written. The theorem is `payslip-final` in `PayslipFinal.antt`. It speaks of `prototype` alone, so it says nothing of the exit status 2 below. The program that it is about has a second version of the function `readTime`; that it does what the first one did is tested and not proved.

## Lines

A line ends with a line feed, byte 10. If something stands behind the last line feed, if only one byte, that is a line too, just as if a line feed followed. If nothing stands there, no further line begins. So an input without a single byte has no line.

If the last byte of a line, before its line feed, is a carriage return, byte 13, it is not part of the line, so that a file from Windows works. Only one is taken away. A carriage return at any other place, a second one at the end too, is a byte like others and ends no line.

Nothing else is taken away from a line or changed in it, no space and no tab either.

## The rate

The rate is in cents, as in my wish: `1500` is 15.00 an hour. It is one or more digits `0` to `9`, and a `-` may stand right before the first one, since my wish says what a negative rate means. Zeros in front do not matter, and there may be any number of digits.

Nothing else is allowed in the first line: no point, no comma, no `+`, no space, not even at the end. So `15.00` is wrong, and nobody has to guess whether it is 15 cents or 1500.

If the first line is not such a rate, is empty or is not there, there is no slip. The output is then this one line, with a line feed behind it, whatever stands in the lines of the clock:

`error: the first line must be the hourly rate in cents, only digits, as in 1500`

## The slip

If the rate is right, the output is the slip of my wish, for this rate and all lines behind the first, in their order, and nothing more. There may be any number of them, also none: then all figures are zero, since there are weeks in which somebody does not work.

- An empty line is a line of the clock like any other, wherever it stands, at the end too. By my wish it is a bad one.
- Behind `Bad line: ` stand exactly the bytes of the line, whatever they are, byte 0 and those from 128 on among them. The carriage return that is not part of the line is not repeated.
- Each line of the output ends with one line feed and no carriage return, also if the input is from Windows.

My wish left two things open, and here they are settled. Only the bytes 48 to 57, `0` to `9`, are digits, so a time with digits of another script makes a bad line. And there are no commas between the thousands: `Pay 1234.50`.

## Exit status

The status is 0 if there is a slip without a bad line, and 1 if there is a slip with at least one bad line, or no slip because of the rate; `prototype` gives no other. So 1 means that I have to correct the input and ask again before I pay anybody.

If the program around `prototype` cannot read the input to its end, or cannot write the whole output, the status is 2 instead, whatever the rest is. The output may then be missing or cut off, and I use nothing of it.

## Examples

Here `\n` is byte 10, `\r` byte 13, `\0` byte 0 and `\xfc` byte 252. All else stands for itself.

1. A slip. Input `1500\nMon 08:00-16:30\nSun 10:00-12:00\n`, output `Hours 10:30\nOvertime 0:00\nSunday 2:00\nPay 172.50\n`, status 0. It is 8:30 and 2:00; 10.5 hours at 15.00 are 157.50, and 2 Sunday hours at 7.50 extra are 15.00.
2. A bad line among good ones. Input `1235\nMon 22:00-06:30\nTue 09:00-09:00\nWed 8:00-12:00\nThu 07:05-17:12\n`, output `Hours 42:37\nOvertime 2:37\nSunday 0:00\nPay 542.47\nBad line: Wed 8:00-12:00\n`, status 1. It is 8:30, 24:00 and 10:07, so 2557 minutes, and half of the 157 above 40 hours comes on top, 78.5; 2635.5 minutes at 1235 cents an hour are 54247.375 cents.
3. A file from Windows, and no line feed at the end. Input `1001\r\nSat 10:00-10:30\r\nSat 11:00-11:30`, output `Hours 1:00\nOvertime 0:00\nSunday 0:00\nPay 10.01\n`, status 0. Twice 0:30 is one hour, and it pays the rate.
4. An empty line at the end. Input `1001\nSat 10:00-10:30\n\n`, output `Hours 0:30\nOvertime 0:00\nSunday 0:00\nPay 5.01\nBad line: \n`, status 1. Half of 1001 cents is 500.5, and half a cent goes up.
5. Strange bytes, and a carriage return too many. Input `1200\nMon 09:00-10:00\r\r\nTue 09:00-10:00\r\nM\xfcller\0\n`, output `Hours 1:00\nOvertime 0:00\nSunday 0:00\nPay 12.00\nBad line: Mon 09:00-10:00\r\nBad line: M\xfcller\0\n`, status 1. Only the hour of Tuesday counts. The `\r` in the output is the first of the two behind Monday.
6. No work. Input `1500\n`, output `Hours 0:00\nOvertime 0:00\nSunday 0:00\nPay 0.00\n`, status 0.
7. Zeros in front, and a large pay. Input `0150000\nMon 09:00-10:00\n`, output `Hours 1:00\nOvertime 0:00\nSunday 0:00\nPay 1500.00\n`, status 0. One hour pays 150000 cents.
8. A negative rate. Input `-1500\nMon 09:00-10:00\n`, output `Hours 1:00\nOvertime 0:00\nSunday 0:00\nPay 0.00\n`, status 0. It counts as zero, and the hour is still an hour.
9. A rate with a point. Input `15.00\nMon 09:00-10:00\n`, output `error: the first line must be the hourly rate in cents, only digits, as in 1500\n`, status 1.
10. The rate is forgotten. Input `Mon 09:00-10:00\nTue 9:00-10:00\n`, output `error: the first line must be the hourly rate in cents, only digits, as in 1500\n`, status 1. The bad line of Tuesday is not named, since there is no slip.
11. The input has no byte at all. Output `error: the first line must be the hourly rate in cents, only digits, as in 1500\n`, status 1.
