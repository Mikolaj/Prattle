-- | What the functions on characters are for. `quote` gives a text that can
-- be read back by a reader who treats a backslash as special only before a
-- quote, and who can tell where the text ends. `shift` leaves no capital and
-- no @z@, keeps everything else, and gives a small letter for a small one,
-- @a@ for @z@, and a star for a capital. `digits` says that each character is
-- one of the ten.
module LettersProps where

import Data.Char (isAsciiLower, isAsciiUpper)
import Letters
import Say

-- | What is read up to the first quote that has no backslash before it, and the
-- rest.
unquoted :: String -> (String, String)
unquoted "" = ("", "")
unquoted ('\'' : s) = ("", s)
unquoted ('\\' : '\'' : s) = case unquoted s of (a, b) -> ('\'' : a, b)
unquoted (c : s) = case unquoted s of (a, b) -> (c : a, b)

endsIn :: Char -> String -> Bool
endsIn _ "" = False
endsIn d [c] = c == d
endsIn d (_ : s) = endsIn d s

-- | Exchanges two letters with the quote and the backslash, which are then as
-- frequent in the tests as letters.
exchanged :: String -> String
exchanged "" = ""
exchanged (c : s) = (case c of { 'a' -> '\''; '\'' -> 'a'; 'b' -> '\\'; '\\' -> 'b'; _ -> c }) : exchanged s

-- | A backslash at the end of the string escapes the quote after it: for the
-- reader, `quote "\\"` has no end.
-- not proved: there is a draft, but AnTT has not checked it
p_readsBack :: Bool -> String -> String -> Say
p_readsBack turn u t = is (not (endsIn '\\' s)) ==> case unquoted (quote s ++ t) of (a, b) -> is (a == s) /\ is (b == t)
  where s = if turn then exchanged u else u

-- not proved: there is a draft, but AnTT has not checked it
p_shiftClean :: Char -> Say
p_shiftClean c = is (not (isAsciiUpper (shift c))) /\ is (shift c /= 'z')

-- not proved: there is a draft, but AnTT has not checked it
p_shiftKeeps :: Char -> Say
p_shiftKeeps c = is (not (isAsciiUpper c) && c /= 'z') ==> is (shift c == c)

-- not proved: there is a draft, but AnTT has not checked it
p_shiftSmall :: Char -> Say
p_shiftSmall c = is (isAsciiLower c) ==> is (isAsciiLower (shift c))

-- | The neighbours of the ten characters are tested explicitly, since a test
-- seldom draws them.
-- not proved: there is a draft, but AnTT has not checked it
p_digitsOnly :: Char -> String -> Say
p_digitsOnly c s = is (digits (c : s) == (c `elem` "0123456789" && digits s)) /\ is (digits "") /\ is (not (digits "/" || digits ":"))

-- not proved: not attempted yet
p_shiftChanges :: Char -> Say
p_shiftChanges c = is (shift 'z' == 'a') /\ (is (isAsciiUpper c) ==> is (shift c == '*'))

-- | Capitals outside of ASCII are tested explicitly, since a test seldom draws
-- them.
-- not proved: not attempted yet
p_shiftAsciiOnly :: Say
p_shiftAsciiOnly = is (shift '\xc0' == '\xc0') /\ is (shift '\x410' == '\x410')

-- | Numbers that are none of the ten characters are tested explicitly too,
-- since a test seldom draws them.
-- not proved: not attempted yet
p_digitsAsciiOnly :: Say
p_digitsAsciiOnly = is (not (digits "\xb2" || digits "\x663"))
