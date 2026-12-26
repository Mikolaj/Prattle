"""usage: categories.py MADE

Prints checked/library/lookup_bitmap.antt, the hand file of the function that
finds the number of a character's category (`fromEnum . generalCategory`). It
is made from GHC's Core of that function in MADE/library, a tree of
comparisons with a number or a table of bytes at each leaf.

The plain function is the same tree without the tests whether a position is
inside its table, which GHC does not have; the proof decides each of these
from the comparisons before it. The second theorem says that a number is
below 30, by checking each byte.
"""
import re, sys
sys.set_int_max_str_digits(0)
t = open(f'{sys.argv[1]}/library/GHC.Internal.Unicode.Char.UnicodeData.GeneralCategory.core').read().splitlines()[1]
LIT = r'\(lam \(case \(op lt \(op add \(lit 0\) \(var 0\)\) \(lit (\d+)\)\) \(alt 0 raise \(alt 1 \(op quot \(lit (\d+)\) \(op power \(lit 256\) \(op add \(lit 0\) \(var 1\)\)\)\) no_alt\)\)\)\)'
INT = r'\(app \(con 0\) \(lit_int \(pos (\d+)\)\)\)'
TEST = re.compile(r'\(case \(app \(app \(app \(field 5 \{- < -\}\) `GHC\.Internal\.Classes:\$fOrdInt\) \(var (\d+)\)\) ' + INT + r'\) \(alt 0 ')
TABLE = re.compile(r'\(app \(case ' + LIT + r' \(other \(app `GHC\.Internal\.Unicode\.Bits:lookupIntN \(var 0\)\) no_alt\)\) \(app \(app \(app \(field 5 \{- - -\}\) `GHC\.Internal\.Num:\$fNumInt\) \(var (\d+)\)\) ' + INT + r'\)\)')
CONST = re.compile(INT)
def eat(s, i, w): assert s.startswith(w, i), (w, s[i:i + 200]); return i + len(w)
def tree(i, depth):  # the tree that begins at i, inside `depth` cases
    if m := TEST.match(t, i):
        assert int(m[1]) == depth; no, i = tree(m.end(), depth + 1); i = eat(t, i, ' (alt 1 '); yes, i = tree(i, depth + 1); return ('if', int(m[2]), yes, no), eat(t, i, ' no_alt)))')
    if m := TABLE.match(t, i): assert int(m[3]) == depth; return ('table', int(m[1]) - 1, int(m[2]), int(m[4])), m.end()
    m = CONST.match(t, i); assert m, t[i:i + 300]; return ('const', int(m[1])), m.end()
head = '`lookup_bitmap = (lam '; assert t.startswith(head); T, end = tree(len(head), 0); assert t[end:] == ')', t[end:end + 80]
def plain(e): return f'cond (ltb n {e[1]}) ({plain(e[2])}) ({plain(e[3])})' if e[0] == 'if' else str(e[1]) if e[0] == 'const' else f'byte_of {e[2]} (n - {e[3]})'
def ran(e): return f'cond (ltb_ℤ x (pos {e[1]})) ({ran(e[2])}) ({ran(e[3])})' if e[0] == 'if' else f'gives (pos {e[1]})' if e[0] == 'const' else f'read_at {e[1] + 1} {e[2]} (x -ℤ pos {e[3]})'
def proof(e, lo, hi, d):
    if e[0] == 'if': return f'less n {e[1]} (λ h{d}. {proof(e[2], lo, d, d + 1)}) (λ h{d}. {proof(e[3], d, hi, d + 1)})'
    if e[0] == 'const': return 'refl'
    return f'table {e[1] + 1} {e[2]} {e[3]} n {"omega" if lo is None else f"(omega only h{lo})"} (omega only h{hi}) low'
def bound(e, lo, hi, d):
    if e[0] == 'if': return f'both_below n {e[1]} (λ h{d}. {bound(e[2], lo, d, d + 1)}) (λ h{d}. {bound(e[3], d, hi, d + 1)})'
    if e[0] == 'const': return 'omega'
    return f'byte_below {e[1]} {e[2]} (n - {e[3]}) refl (omega only {"" if lo is None else f"(h{lo}, "}h{hi}{"" if lo is None else ")"})'
print(f'''-- by hand: Unicode_Char_UnicodeData_GeneralCategory`lookup_bitmap
-- Written by checked/categories.py. Not edited by hand.

from native.Nat use div-div-eq-div-mul, one-le-pow, pow-succ', zero-lt-suc

-- the byte at place k of the number N, the lowest first
unfoldable pub byte_of : ℕ → ℕ → ℕ
byte_of N k = N / 256 ^ k % 256

-- the number of the category of the character n, below 1114110
unfoldable pub category_number : ℕ → ℕ
category_number n = {plain(T)}

lookup_bitmap x = pos (category_number (positive_part x))

lookup_bitmap_ok (x, _) = leb_ℤ (pos 0) x

-- what `lookupIntN` does with a literal of `size` bytes, the final 0 included
abbrev read_at : ℕ → ℕ → ℤ → Outcome ℤ
read_at size N i = cond (ltb (word_of (wrap_int i)) size) (cond (eqb (256 ^ word_of (wrap_int i)) 0) throws (gives (wrap_int (pos (N / 256 ^ word_of (wrap_int i) % 256))))) throws

abbrev ran : ℤ → Outcome ℤ
ran x = {ran(T)}

lookup_bitmap-is : (G : Fn As lookup_bitmap_type) (x1 : ℤ) → lookup_bitmap_body G x1 ≡ ran x1
lookup_bitmap-is G x1 = sym refl

less_by : (n K : ℕ) {{A B : Outcome ℤ}} {{a b : ℕ}} → (n < K → A ≡ gives (pos a)) → (K ≤ n → B ≡ gives (pos b)) → (t : Bool) → ltb n K ≡ t → cond t A B ≡ gives (pos (cond t a b))
less_by n K p q true e = p (grind e)
less_by n K p q false e = q (grind e)

same_test : (n K : ℕ) → ltb_ℤ (pos n) (pos K) ≡ ltb n K
same_test n K = grind integers

less : (n K : ℕ) {{A B : Outcome ℤ}} {{a b : ℕ}} → (n < K → A ≡ gives (pos a)) → (K ≤ n → B ≡ gives (pos b)) → cond (ltb_ℤ (pos n) (pos K)) A B ≡ gives (pos (cond (ltb n K) a b))
less n K p q = rw (same_test n K) (less_by n K p q (ltb n K) refl)

positive : (k : ℕ) → 0 < 256 ^ k
positive k = one-le-pow k 256 (zero-lt-suc 255)

positive_eqb : (k : ℕ) → eqb (256 ^ k) 0 ≡ false
positive_eqb k = grind (positive k)

whole_byte : (m : ℕ) → wrap_int (pos (m % 256)) ≡ pos (m % 256)
unfolding fits_int
whole_byte m = wrap_int-same (pos (m % 256)) grind

table : (size N off n : ℕ) → off ≤ n → n < off + size → n < 9223372036854775808 → read_at size N (pos n -ℤ pos off) ≡ gives (pos (byte_of N (n - off)))
unfolding byte_of
table size N off n above below low =
    let there : pos n -ℤ pos off ≡ pos (n - off) = grind integers in
    let place : word_of (wrap_int (pos (n - off))) ≡ n - off = word_of-same (n - off) omega in
    let inside : ltb (n - off) size ≡ true = grind in
    rw (there, place, inside, positive_eqb (n - off), whole_byte (N / 256 ^ (n - off))) refl

whole : (n : ℕ) → n < 9223372036854775808 → ran (pos n) ≡ gives (pos (category_number n))
unfolding category_number
whole n low = {proof(T, None, None, 0)}

unfolding on fine fits fits_with fits_int
lookup_bitmap-solves G (pos n, _) calls good = lookup_bitmap-is G (pos n) ∙ whole n grind
lookup_bitmap-solves G (negsuc n, _) calls good = absurd grind

-- each of the k lowest bytes of N is below 30, by looking at each
all_below : ℕ → ℕ → Bool
all_below zero N = true
all_below (suc k) N = ltb (N % 256) 30 && all_below k (N / 256)

byte_below : (k N i : ℕ) → all_below k N ≡ true → i < k → byte_of N i < 30
unfolding all_below byte_of
byte_below zero N i each less = elim less [ ]
byte_below (suc k) N zero each less = grind
byte_below (suc k) N (suc i) each less =
    let rest : N / 256 ^ suc i ≡ N / 256 / 256 ^ i = ap (λ x. N / x) (pow-succ' 256 i) ∙ sym (div-div-eq-div-mul N 256 (256 ^ i)) in
    rw rest (byte_below k (N / 256) i (grind) omega)

both_below : (n K : ℕ) {{a b : ℕ}} → (n < K → a < 30) → (K ≤ n → b < 30) → cond (ltb n K) a b < 30
both_below n K {{a}} {{b}} p q = go (ltb n K) refl
  where
    go : (t : Bool) → ltb n K ≡ t → cond t a b < 30
    go true e = p (grind e)
    go false e = q (grind e)

pub category_number-below : (n : ℕ) → category_number n < 30
unfolding category_number all_below
category_number-below n = {bound(T, None, None, 0)}''')
