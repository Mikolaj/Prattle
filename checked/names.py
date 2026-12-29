"""How a Haskell name is written in AnTT, and the head of an AnTT file. Used
by codes.py and the modules that import it, and by cases.py and stands.py,
which import nothing else of the kit, since these two judge the output of the
others.
"""
import re

# the unsigned types of other widths, named by the number of their bits, each
# with its bound; `Word` has 64 bits; `Int64` needs no entry, since its numbers
# are those of `Int`
WIDE = {'word16': 65536, 'word32': 4294967296, 'word64': 18446744073709551616}
RESERVED = set("""abbrev and any as at axiom bool both box byte char cond data def do elim field from gives hiding in infixl infixr instance int it lam later let
list make maybe mod mutual nat no none on op out pub record refl rel rw shape some suc table this throws to true false type unfold unfolding unfinished
unfoldable unit use val where whole with zero left right f ok size go names laws program place clause body free tops here inl inr yes not pos negsuc positive_part integers
F G As Rs Args Bool Env Expr Fields Fn Fun FieldsR ShapeV State Stack Value Solves Given El Turn After Free Law List Name Names Option Outcome Rel Shape Table Tops Thunk Ty Type Unit Vars VarRs Computes Right
env go it is made pure giving sure early done again then_ loop ends left turn short along goes up down undo xs ys unsome rel_fun fine fits good calls
same same_defs same_alts same_op same_int is_name supply begin run fn meet read find move move_fun move_any loops at_place known typed named top turn look
either parts decide is_digit opened ap arrows fits_int wrap_int word_of floor_quot floor_rem modulo magnitude eqb leb ltb length Entries Recs Table word16 word32 word64 bit_and bit_or bit_xor""".split()) | set('abcdefghijklmnopqrstuvwxyz') | {f'x{i}' for i in range(20)}
# the other names in Own.antt, which a constructor of the program must not have;
# a function is in a separate file, and hand files use some of these names for
# functions
OWN = set('subst sym built steps improve of tt cc absurd'.split())
SIGNS = {'+': 'plus', '-': 'minus', '*': 'times', '/': 'over', '=': 'eq', '<': 'lt', '>': 'gt', '.': 'dot', '$': 'dollar', '&': 'and', '|': 'or', '!': 'at',
         '#': 'hash', ':': 'cons', '^': 'pow', '%': 'percent', '~': 'tilde', '?': 'what', '@': 'at', '\\': 'back'}

def word(s):
    "a Haskell name as a word of AnTT"
    if re.fullmatch(r'\(,+\)', s): return f'tuple{len(s) - 1}'
    s = ''.join(c if c.isalnum() or c in "_'" else SIGNS.get(c, 'x') + '_' for c in s).rstrip('_') or 'x'
    return s + '_' if s in RESERVED else s

def lower(s):
    s = re.sub(r'^[A-Z]+(?![a-z])|^[A-Z]', lambda m: m.group(0).lower(), s)
    return s + '_' if s in RESERVED else s

def imports(head, uses, body):
    """The source of an AnTT file, which imports from each module only the names
    that BODY uses.
    """
    text = '\n'.join(body) + '\n'
    code = re.sub(r'(?m)--.*$', '', text if isinstance(head, str) else '\n'.join(head) + ''.join(' ' + m.partition(' ')[2] for m, _ in uses) + ' ' + text)
    def used(x):
        x = x.split(' as ')[-1]
        return re.search(r"(?<![\w◌'`])" + re.escape(x) + r"(?![\w'`])", code) if x[0] not in '◌∅[' else x.replace('◌', '') in code
    lines = [head, ''] if isinstance(head, str) else head + ['']
    merged = {}
    for module, names in uses: merged.setdefault(module, []).extend(x for x in names if x not in merged.get(module, []))
    for module, names in merged.items():
        have = [x for x in names if used(x)]
        if have: lines.append(f'from {module} use {", ".join(have)}')
    return '\n'.join(lines) + '\n\n' + text
