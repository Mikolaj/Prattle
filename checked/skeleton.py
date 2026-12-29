#!/usr/bin/env python3
"""Prints DIR/antt/src/EqX.antt for a function X: its type, its table, its
loops, the clauses that AnTT computes, and the way to the machine. The holes
`?..` remain: the plain function, `size`, the proof of `solves`.

usage: checked/skeleton.py DIR NAME [turns] [rounds] [partial] [chars] [open]
[unbounded] [hand FILE]

NAME is as in Program.antt, with or without its mark: count, z`count,
Base`foldr. An existing file is not overwritten. The options:

  turns      each function here that calls itself is written as one turn of
             a loop (Turns.antt): for a loop that does not recur on a part
             of its argument
  rounds     it is written as the result of at most n rounds (Rounds.antt):
             for a loop without a known bound; F then has outcomes
  partial    a function that NAME is given may have no value at some
             argument; F then has outcomes; recorded in DIR/partial
  chars      `good` has the bounds of characters too: for a function that
             calculates with their numbers
  unbounded  `good` has no bounds, here and in the loops: for a function
             that calculates with none of its arguments
  open       the plain function is an abbreviation: for one that AnTT has
             under another name, such as `◌++◌`; the clauses of its
             callers then have that name
  -argN      no entry for the N-th function that is passed on: for one
             whose clause cannot be computed and that no clause names; those
             after it are numbered from N
  -in=NAME   no entry for the callee NAME, whose Core is run instead: for
             one whose value has to be known, such as that of a divisor
  endless    lists of NAME are infinite: its handwritten type has the code
             `endless` (METHOD.md), and for its callees the files with this
             word are used. `endless1` is a second such file for a library
             function; `zip=1` uses that one for the callee zip, `map=0` the
             ordinary file for map. `order` adds the word if the Core uses
             such a list
  ends       the same for a library function that uses such a list only
             internally and returns a finite one: all callers use this file
  within     in the table the infinite lists are cut after as many elements
             as `NAME_rounds` says
  sized      a function that returns an infinite list has a `size` all the
             same
  hand FILE  the hand file for NAME (METHOD.md): the loops and their free
             variables get the names in its lines
             `mod WORD (x : T) .. where`; no clause is computed

usage: checked/skeleton.py DIR plan

Prints which functions need a file, callees first (start.sh prints it).

usage: checked/skeleton.py DIR order FILE..

Prints the hand files, callees first, each with these words, from its first
line `-- by hand: NAME`. Instead of FILE there is a `-` for a dictionary,
whose file is made from the Core, and a `+` for a function that has no file
and that is asked for, has a loop or is named by a function that the tool
writes; not with WRITES=no in the environment.

The first line of a file of library/ may also have `known`: for a loop that
evaluates a value whose type is a type variable, such as the accumulator of
scanl'. If the program does not determine that type, no file is used.

A callee with a finished file EqY.antt gets an entry; the others are entered,
so their Core becomes a part of the clause.
"""
import functools, os, re, shutil, subprocess, sys
from infer import Infer, in_the_way, takers
from rec import Rec
import codes
from codes import LATER, OPEN, OPEN_NAMES, Refused, Types, core_of, head_of, imports, library_file, lower, passed, spine, word

base, name, how = sys.argv[1].rstrip('/'), sys.argv[2], sys.argv[3:]; hand = how[how.index('hand') + 1] if 'hand' in how else None; how = how[:how.index('hand')] if hand else how; src = f'{base}/antt/src'; kit = os.path.dirname(os.path.abspath(__file__))
T = Types(base); core, calls = T.linked['core'], T.near
def is_open(ws): return next((w for w in ws if re.fullmatch(r'endless\d*', w)), '')
# `map=0`: a callee in the form of `called`, and which file of the library is
# used for it
VERSION = re.compile(r"(?!-)([^\s=`]+)=(\d+)")
open_, version = '', {}
# there `how` has names of files or functions, such as `==`
if name not in ('order', 'module', 'plan'):
    open_ = is_open(how) or 'endless' * ('ends' in how); version = {m[1]: m[2] for x in how if (m := VERSION.fullmatch(x))}; how = [x for x in how if not VERSION.fullmatch(x)]
METHODS = {'==': 'eq', '/=': 'ne', '<': 'lt', '<=': 'le', '>': 'gt', '>=': 'ge'}
def instance_of(n): return codes.instance_of(core, calls, n)
def called(n):
    """A name as a word, without a number from GHC if possible: `eqList_eq` for
    the method `==` of `$fEqList`, `eqList_dict` for the instance.
    """
    x = n.split('`', 1)[1]
    if (i := instance_of(n)): return word(i[0].split('`$f', 1)[1]) + '_' + word(METHODS.get(i[1], i[1]))
    # one that GHC named, such as `$dEq_28`: by its class and type,
    # `eq_list_char_dict`
    if x.startswith('$d') and T.dictionary_of(n):
        def words(t): return [t[1].split(':')[-1]] + [w for a in t[2:] for w in words(a)] if t[0] == 'c' else [t[1].split('.')[0]]
        w = '_'.join(word(x).rstrip('_') for x in words(head_of(T.sigs[n])[1])).lower() + '_dict'
        same = [m for m in core if m.split('`', 1)[1].startswith('$d') and m in T.sigs and head_of(T.sigs[m]) == head_of(T.sigs[n])]
        # if there are two, that of the imported module has the short name, so
        # that it has the same name in the tree of a program and in that of its
        # properties
        return w if n == min(same, key=lambda m: (m.startswith('z`'), len(m), m)) else w + '_' + word(x[2:])
    return word(x[2:]) + '_dict' if x.startswith('$f') else word(x)
plain = lambda n: lower(called(n))
def file_of(n, v): return f'{stem(n)}{v}' + ('Of' if os.path.exists(f'{kit}/tree/{stem(n)}{v}.antt') else '')
def module(n):
    """The file of a function. With the word `endless` a library function has a
    separate file, and such a file is used for a callee if it exists.
    """
    if n == name: return module_by(n, how)
    v = file_of(n, 'Endless' + version.get(called(n), ''))
    return v if open_ and n in T.linked['library'] and version.get(called(n)) != '0' and os.path.exists(f'{src}/{v}.antt') else file_of(n, '')
def variant(n, words):
    """the word `endless` in the first line of a file that is a second one for a
    library function; otherwise the empty string
    """
    return is_open(words) if n in T.linked['library'] else ''
def module_by(n, words):
    """the file that is made from a hand file with these words in its first line"""
    return file_of(n, 'E' + v[1:] if (v := variant(n, words)) else '')
def stem(n):
    """The file of a function; the kit has some files with such names in tree/,
    such as EqLink and EqFoldr.
    """
    file = lambda x: 'Eq' + ''.join(p[:1].upper() + p[1:] for p in x.replace("'", '_').split('_'))
    m = file(called(n))
    # `size'` beside `size`
    if "'" in n and any(file(called(x)) == m for x in core if x != n and "'" not in x and '$' not in x): m += 'Prime'
    return m
ONLY_METHODS = set()  # callees that get no entry, like with `-in=`
known = lambda n: f'-in={n}' not in how and n not in ONLY_METHODS and os.path.exists(f'{src}/{module(n)}.antt')

def order():
    "callees before callers"
    done = []
    def go(n, path):
        if n in done or n in path: return
        for c in calls[n]: go(c, path + [n])
        done.append(n)
    for r in T.linked['roots']: go(r, [])
    return done

# such as `$fEqInt` or `$c==`: an operator of the program may begin with `$`
# too, but no letter follows it
def by_ghc(n): return bool(re.search(r'`\$[a-z]', n))
def reaches(a, b):
    # a dictionary refers to itself, but that is no loop
    if by_ghc(a) or by_ghc(b): return False
    seen, todo = set(), list(calls[a])
    while todo:
        x = todo.pop()
        if x == b: return True
        if x not in seen: seen.add(x); todo += calls[x]
    return False

if name not in ('order', 'module') and {x for x in how if not re.fullmatch(r'-arg\d+|-in=\S+|endless\d*', x)} - {'turns', 'partial', 'chars', 'open', 'unbounded', 'rounds', 'within', 'sized', 'ends'}: sys.exit(__doc__)
# a loop of GHC's library for which writes.py cannot write a file: `start.sh`
# says so before put.sh tries for minutes
WITHOUT = {'Data_OldList`actualSort': "NO FILE for it, as for each `sort`, `sortBy` and `sortOn`: `foldr (insertBy order) []` gives the same list, see METHOD.md"}
if name == 'plan':
    print('functions, callees first:')
    entered, needs = [], []
    for n in order():
        why = [w for w, yes in (('calls itself', reaches(n, n)), (f'{len(T.loops.get(n, [])) - len(T.once.get(n, ()))} local loop(s)', len(T.loops.get(n, [])) > len(T.once.get(n, ()))), ('asked for', n in T.linked['roots'])) if yes]
        needs.append((n, why)) if why else entered.append(n)
    for n, why in needs:
        try: f, vs = T.signature(n); t = 'type ' + T.show_fun(f)
        except Refused as e: t = f'REFUSED: {e}'
        others = [m for m in calls[n] if m != n and reaches(m, n)]
        try: given = [] if others else takers(T, n, [m for m, _ in needs])
        except Refused: given = []
        if given is None: t += '; a function that it passes on calls it, where `partial` does not help: its clause will have `unfinished`'
        elif given: t += f'; it is given to {", ".join(given)} itself, to be printed with `partial`'
        if n not in T.linked['library'] and T.needs_endless(n): t += '; it makes an infinite list, and gets the word `endless`'
        print(f'  {n}: {", ".join(why)}; {t}' + (f'; REFUSED: calls itself through {", ".join(others)}' if others else '') + (f'; {WITHOUT[n]}' if n in WITHOUT else '') + ('; done' if known(n) else ''))
    print('entered, no file needed: ' + ' '.join(n for n in entered if not n.startswith('Prim`') and not by_ghc(n)), '; methods and dictionaries too')
    sys.exit()

def reached(n):
    seen, todo = set(), [n]
    while todo:
        for x in calls[todo.pop()]:
            if x not in seen: seen.add(x); todo.append(x)
    return seen

def resolve(name):
    """The function of the program with this name; `Classes`$fEqList.==` is a
    method of an instance.
    """
    found = codes.named(core, calls, name)
    if len(found) != 1: sys.exit(f'STOP: {name}: {"nowhere in the program" if not found else "it can be any of " + " ".join(found)}')
    return found[0]
if name == 'order':
    first = {f: open(f).readline() for f in how}
    named = {f: l.split(':', 1)[1].split() for f, l in first.items() if l.startswith(('-- by hand: ', '-- by tool: '))}; whose = {}
    for f, w in named.items():
        if (g := whose.setdefault((resolve(w[0]), variant(resolve(w[0]), w)), f)) != f: sys.exit(f'STOP: {g} and {f} are both for {w[0]}')
    def every(e): return [e] + [y for x in e[1:] if isinstance(x, list) for y in every(x)]
    written_by_hand = [f for f, l in first.items() if not l.startswith('-- by tool: ')]
    def itself(n):
        """Whether a caller passes itself to n, in an argument that is a
        function. Such an argument has no value yet while the caller is being
        proved, so n has to return outcomes.
        """
        a_function = lambda c: isinstance(c, tuple) and (c[:1] in (('later',), ('pure',)) or any(map(a_function, c)))
        try: takes = [a_function(a) for a in T.signature(n)[0][0]]
        except Refused: return False
        def outside(e, k=0):
            """Whether an expression uses a variable that is bound outside of
            it. K names are bound inside, or more, since a `case` does not
            say how many fields it binds.
            """
            if e[0] == 'var': return int(e[1]) >= k
            more, d = e[0] == 'lam', e[1:2] and e[1]
            while e[0] == 'letrec' and isinstance(d, list): more += 1; d = d[2]
            return any(outside(x, k + (more or e[0] == 'bind' and x is e[2])) for x in e[1:] if isinstance(x, list))
        def handed(e, m, near=False):
            """Whether the expression e in m has a call of n, by its name or as
            a method, with m in such an argument, by its name or through an
            outer variable. NEAR: an outer variable is bound to something
            with m in it.
            """
            if not isinstance(e, list): return False
            # the variable of a `bind` is not bound in its definition, as in
            # that of `break`, which binds the pair for the rest of the list
            before = near
            if e[0] in ('bind', 'letrec'): near = near or ['top', m] in every(e[1])
            given, x = [], e
            while x[0] == 'app':
                if f := codes.method(core, x): x = f
                elif isinstance(x[1], list) and x[1][0] == 'app' and x[1][1] == ['top', 'Base`$']: given.append(x[2]); x = x[1][2]
                elif x[1] == ['top', 'Base`$']: x = x[2]
                else: given.append(x[2]); x = x[1]
            return x == ['top', n] and any(yes and (['top', m] in every(y) or near and outside(y)) for y, yes in zip(reversed(given), takes + [True] * len(given))) or any(handed(y, m, before if e[0] == 'bind' and y is e[1] else near) for y in e[1:])
        return any(handed(core_of(core[m]), m) for m in core if n in calls[m])
    writes = os.environ.get('WRITES') != 'no'
    # those that get no file: here those whose file is a handwritten module
    files = {os.path.basename(f) for f in how}; without = {n for n in core if f'{module(n)}.antt' in files}
    def add(n):
        """Adds a function without a file as `+`: writes.py tries to write one."""
        try: T.signature(n)
        except Refused as e:
            how_ = f'. To try it, put only the line `-- by hand: {n} partial` there and run start.sh, put.sh, and then checked/writes.py DIR {n} partial, which writes the text for that file' if n in T.linked['library'] and 'has to be in checked/library' in str(e) else ''
            return by_ghc(n) or print(f'note: {n} has no file, and its type has no form for writes.py: {e}{how_}', file=sys.stderr)
        i = instance_of(n); named['+ ' + n] = [f'{i[0]}.{i[1]}' if i else n] + ['partial'] * itself(n)
    if writes:
        for n in T.linked['roots']:
            if n not in without | {resolve(w[0]) for w in named.values()}: add(n)
    def takes_endless(w):
        """Whether the function of this file uses an infinite list internally or
        returns one, so that it gets the files of the library for these.
        """
        return bool(is_open(w)) or 'ends' in w
    def endless_words():
        """Adds the word `endless` for each function that needs it, unless its
        first line has the word or says which file is used for a callee,
        such as `repeat=0`; and with it `map=0`, if it passes a finite
        list to `map`. A function that the tool writes and that returns an
        infinite list becomes `open`, so that its callers see that the list
        is infinite.
        """
        its = {resolve(w[0]): (f, w) for f, w in named.items()}
        for n, (f, w) in its.items():
            if n in T.linked['library'] or takes_endless(w) or any(map(VERSION.fullmatch, w[1:])) or not T.needs_endless(n, set(its)): continue
            kinds = T.kinds(n, set(its)); w += ['endless'] + ['open'] * (f[:2] == '+ ' and T.never(n) and 'open' not in w) + [f'{called(c)}=0' for c, k in kinds.items() if k == {False}]
            for c, k in kinds.items():
                if len(k) > 1: print(f'note: {n} gives {c} an infinite list and a finite one; for one of these its clause will have `unfinished`: move one of the uses into a separate function', file=sys.stderr)
    # A library function that has a loop: its file exists once for all programs
    # (library/), unless the folder has one.
    # A file with the word `endless` is for the functions with this word. These
    # use the ordinary file only if they request it, as with `map=0`, or if
    # there is no other. A file with `ends` may need one that precedes it in the
    # order of the names, so this is repeated until nothing is added.
    shelf = {f: open(f'{kit}/library/{f}').readline().split(':', 1)[1].split() for f in sorted(os.listdir(f'{kit}/library'))}
    double = {w[0] for w in shelf.values() if is_open(w)}; closed = {resolve(w[0]) for w in shelf.values() if 'ends' in w and w[0] in core}; filed = set()
    def comes(w):
        """The functions that the Core of this one uses. If one of them has a
        file, or gets one with the word `ends`, the functions that it uses
        are left to that file.
        """
        n = resolve(w[0]); seen, todo = set(), [n]
        while todo:
            m = todo.pop()
            if m in closed | filed and m != n: continue
            for x in calls[m]:
                if x not in seen: seen.add(x); todo.append(x)
        return seen
    def wanted(f, words):
        if words[0].split('.')[0] not in core: return None
        n, v = resolve(words[0]), variant(resolve(words[0]), words)
        if (n, v) in {(resolve(w[0]), variant(resolve(w[0]), w)) for w in named.values()}: return None
        return n if any(n in comes(w) for w in named.values() if (takes_endless(w) and (v == 'endless' or f'{called(n)}={v[7:]}' in w) if v else not takes_endless(w) or words[0] not in double or f'{called(n)}=0' in w)) else None
    def from_shelf():
        """Adds the files of library/ that these files need to `named`."""
        before = None
        while before != len(named):
            before = len(named); filed.clear(); filed.update(resolve(w[0]) for w in named.values())
            for f, words in shelf.items():
                if (n := wanted(f, words)) and n not in without:
                    # a function that is there only as a method of an instance,
                    # such as `elem` of `Foldable` for lists, may have a type
                    # that this program does not use
                    try:
                        if 'known' in words and T.signature(n)[1]: raise Refused('it evaluates a value of a type that is not known here, for example because it is used at more than one type')
                        words = [w for w in words if w != 'known']; T.signature(n)
                        if any(t[0] == '->' for t in T.inst.get(n, {}).values()): raise Refused('it is used only at a type of functions, where it has more arguments than its file')
                        if writes and 'partial' not in words and not is_open(words) and itself(n): named['+ ' + n] = [n, 'partial']; continue
                        named[f'{kit}/library/{f}'] = words
                    except Refused as e: without.add(n); print(f'note: {n} gets no entry; a clause that reaches it contains its text: {e}', file=sys.stderr)
        # a handwritten entry, for an argument that is a function and may have no value
        if any('Deep.EqFoldr ' in open(f).read() for f in named if f[:2] not in ('+ ', '- ')): [named.pop(f, None) for f in (f'{kit}/library/foldr.antt', '+ Base`foldr')]; without.add('Base`foldr')
    from_shelf()
    # a dictionary of a class whose dictionaries are data of the program gets an
    # Eq file with nothing handwritten in it
    for n in core:
        if T.dictionary_of(n) and n not in [resolve(w[0]) for w in named.values()] and any(n in reached(resolve(w[0])) for w in named.values()): named['- ' + n] = [n, 'open']
    # a loop that is used and has no file
    have, seen = {resolve(w[0]) for w in named.values()} | {resolve(x) for x in double if x in core}, set(without)  # for those in `double` the last lines here determine which file is used
    def by_instance(c):
        """Whether a method selects itself from the instance that it is in, as
        `==` on lists does for the rest of a list.
        """
        def top(e):
            while e[0] == 'app': e = e[1]
            return e[1] if e[0] == 'top' else None
        i = instance_of(c); d = core_of(core[i[0]]) if i else None; fields = []
        while i and d[0] == 'lam': d = d[-1]
        while i and d[0] == 'app': fields.append(top(d[2])); d = d[1]
        return bool(i) and (c in calls[c] or i[0] in calls[c] and any(fields[int(k):][:1] == [c] for k in re.findall(r'\(field (\d+)', core[c])))
    def loops_of(n):
        for c in calls[n]:
            if c in have or c in seen: continue
            seen.add(c); loops_of(c)
            if reaches(c, c) or by_instance(c) or len(T.loops.get(c, [])) > len(T.once.get(c, ())): add(c)
    if writes:
        for n in list(have): loops_of(n)
        # A function of the program without a loop: a caller that the tool
        # writes uses it by name, so that its Core, with all its cases, is not
        # in the clause of each caller. For a caller with a hand file it stays
        # in the clause, since the handwritten proof is about that clause. The
        # same holds if there are handwritten modules, unless one of them names
        # such a function by its file.
        have |= {resolve(w[0]) for w in named.values()}
        def inside(ns):
            """the functions whose Core is in the clauses of these"""
            seen, todo = set(), list(ns)
            while todo:
                for c in calls[todo.pop()]:
                    if c not in seen and c not in have and c not in without: seen.add(c); todo.append(c)
            return seen
        def short(c):
            """Whether this is a function of the program, with an argument,
            that is not a part of an instance and not one of the words of a
            property.
            """
            if by_ghc(c) or c in T.linked['library'] or c.startswith('Say`') or c not in T.sigs: return False
            try: return bool(T.signature(c)[0][0])
            except Refused: return False
        whose_ = {f: resolve(w[0]) for f, w in named.items() if f in written_by_hand}; more = [c for c in inside(have) - inside(whose_.values()) if short(c)]
        if (modules := [open(f).read() for f in written_by_hand if f not in named]) and not any(re.search(rf'\bDeep\.{module(c)}\b', t) for c in more for t in modules): more = []
        theirs = {module(resolve(w[0])) for w in named.values()}
        for c in sorted(more):
            # two functions would have the same file, and this one does not need
            # it: its Core stays in the clause of each caller
            if module(c) in theirs: continue
            theirs.add(module(c)); named['+ ' + c] = [c] + ['partial'] * itself(c) + ['helper']; have.add(c)
    # now it is known which functions have a file, and so which are entered;
    # with these words the files of library/ are chosen again
    endless_words()
    if any(map(takes_endless, named.values())): [named.pop(f) for f in list(named) if f.startswith(f'{kit}/library/')]; from_shelf()
    # put.sh removes the file of a function before it makes it, whatever is
    # there
    mine, modules = {}, {os.path.basename(f) for f in how if f not in named}
    for w in named.values():
        n = resolve(w[0]); m = f'{module_by(n, w)}.antt'
        if m in modules: sys.exit(f'STOP: {n} would have the file {m}, which is a module by hand: give that module another name')
        if mine.setdefault(m, n) != n: sys.exit(f'STOP: {mine[m]} and {n} would both have the file {m}: ' + ('both are of the library, and there is no form for a program that needs a file for each' if {mine[m], n} <= set(T.linked['library']) else 'give one of the program another name'))
    at = {n: i for i, n in enumerate(order())}
    for f in sorted(named, key=lambda f: at.get(resolve(named[f][0]), -1)): print(f.split(' ')[0], resolve(named[f][0]), *named[f][1:])
    sys.exit()

if name == 'module': print(module_by(resolve(how[0]), how[1:])); sys.exit()
name = resolve(name); turns = 'turns' in how; rounds = 'rounds' in how; outcomes = rounds or 'partial' in how; T.chars = 'chars' in how
if known(name): sys.exit(f'{src}/{module(name)}.antt exists already: move it away to get a new one')
# if a function is printed again without `partial`, its mark is removed
if ('partial' in how) != (name in T.partial):
    T.partial = [n for n in T.partial if n != name] + [name] * ('partial' in how); open(f'{base}/partial', 'w').write(''.join(n + '\n' for n in T.partial))
if hand and (p_ := plain(name)).endswith('_') and re.search(rf'(?m)^{re.escape(p_[:-1])}(_size|_ok|-solves|_type)? [^\n]*=', open(hand).read()):
    sys.exit(f'STOP: {hand}: `{p_[:-1]}` is a word of AnTT or of the kit, so the printed file calls the function `{p_}`: write `{p_}` for it in each name, as `{p_} x = ..`, `{p_}-is`, `{p_}_size`, `{p_}_ok`, `{p_}-solves`')
def by_hand(l, f):
    """The type of a loop or of the function, with the changes of codes in the
    hand file.
    """
    m = re.search(rf'(?m)^ *{re.escape(l)}_type = (.*)', open(hand).read()) if hand else None
    return T.read_fun(m[1], f) if m else f

def endless_by_itself(l, f, never):
    """The type of a loop or of the function. If its result is an infinite list
    by its Core (`never` of codes.py), the type says so, unless the hand file
    gives a type.
    """
    if not open_ or not never or f[1][0] != 'list' or hand and re.search(rf'(?m)^ *{re.escape(l)}_type = ', open(hand).read()): return f
    return f[0], T.endless_at(f[1])
try: sig, env = T.signature(name); sig = endless_by_itself(plain(name), by_hand(plain(name), sig), name not in T.linked['library'] and T.never(name))
except Refused as e: sys.exit(f'refused: {name}: {e}')
through = [m for m in calls[name] if m != name and reaches(m, name)]
if through: sys.exit(f'refused: {name} calls itself through {", ".join(through)}: for that, use `solved` of Family.antt by hand')

UNFOLD = ('unfolding program place same same_defs same_alts same_op same_int is_name supply begin on run fn enter\' meet take read give\' apply\' compute\' calculate\' '
          'calculate_int\' calculate_whole\' choose\' append\' close\' look\' find move move_fun move_any fits_int meet_any known_all take_any take_all loops loops_defs loops_alts passed passed_defs passed_alts at_place')
poly, own, w = bool(env), bool(T.own), plain(name)
A, S = ('(OwnAs Vars)', '(own_shape Vars)') if poly and own else ('As', '(λ _. none)') if poly else ('As', 'shape')
P = f'program names {A} {S} ' + ('(OwnRs Vars program names VarRs) (own_laws Vars program names VarRs)' if poly and own else 'Rs (λ _ _ is. absurd cc)' if poly else 'Rs laws')
Q = P.split(' (own_laws')[0].split(' (λ _ _')[0].removesuffix(' laws')
V = 'Vars' if poly and own else 'As'
notes, o = [], []

def args(f, pre='x'):
    return [f'{pre}{i + 1}' for i in range(len(f[0]))]

def tup(xs, end):
    for x in reversed(xs): end = f'({x}, {end})'
    return end

def result(f):
    """the type of the result of a plain function"""
    return T.el_fun(f, V, 'Outcome ' if outcomes else '')

def block(w, f, ind, first=None, turn=False, size='?size'):
    """The plain function, size, ok and F of a function or a loop. `first`: `ok`
    is about this number of arguments only; `turn`: written as one turn of a
    loop.
    """
    xs = args(f)
    ok = [f'{ind}abbrev pub {w}_ok : Args {w}_type → Bool', f'{ind}{w}_ok {tup(xs, "_")} = true', '']
    if first is not None:
        ok = [f'{ind}-- `ok` of the first {first} arguments: the program calls {w} with only these and passes on the function that this gives',
              f'{ind}abbrev pub {w}_early_ok : Args (early {first} {w}_type) → Bool', f'{ind}{w}_early_ok {tup(xs[:first], "_")} = true', '',
              f'{ind}abbrev pub {w}_ok : Args {w}_type → Bool', f'{ind}{w}_ok xs = {w}_early_ok (first_args {first} {w}_type xs)', '']
    if turn == 'grows': turn, size, after = False, None, [f'{ind}abbrev pub {w}_after : ℕ → Fn {A} {w}_type', f'{ind}{w}_after = after-rounds {w}_type {w}_limit {w}_ok {w}_F', '']
    else: after = []
    F = (limit(w, f, ind) if after else []) + [f'{ind}abbrev pub {w}_F : Fn {A} {w}_type', f'{ind}{" ".join([w + "_F"] + xs)} = ' + (' '.join([w] + xs) if outcomes and turn is not True else f'gives ({" ".join([w] + xs)})'), '']
    if turn == 'rounds':
        return [f'{ind}-- WRITE: what at most that many rounds give, the clause with one round less instead of G; how many rounds are allowed for these arguments',
                f'{ind}unfoldable pub {w}_upto : ℕ → {result(f)}', f'{ind}{" ".join([w + "_upto", "zero"] + xs)} = throws', f'{ind}{" ".join([w + "_upto", "(suc n)"] + xs)} = ?upto', '',
                f'{ind}abbrev pub {w}_rounds : Args {w}_type → ℕ', f'{ind}{w}_rounds {tup(xs, "_")} = ?rounds', '',
                f'{ind}unfoldable pub {w} : {result(f)}', f'{ind}{" ".join([w] + xs)} = {w}_upto ({w}_rounds {tup(xs, "tt")}) {" ".join(xs)}', '',
                f'{ind}abbrev pub {w}_ok : Args {w}_type → Bool', f'{ind}{w}_ok _ = true', ''] + F
    if turn:
        S = f'Args {w}_type'; R = T.el(f[1], V)
        return [f'{ind}-- WRITE: one turn of the loop: `done r` where it ends, `again (x, (y, tt))` where it goes round, `then_ (x, (y, tt)) λ r. ..` where it',
                f'{ind}-- goes round and does something with the result r; what it gives if it is cut off, any value; how many turns are enough; `ok`',
                f'{ind}unfoldable pub {w}_turn : {S} → Turn ({S}) {R}', f'{ind}{w}_turn {tup(xs, "_")} = ?turn', '',
                f'{ind}unfoldable pub {w}_stop : {S} → {R}', f'{ind}{w}_stop {tup(xs, "_")} = ?stop', '',
                f'{ind}abbrev pub {w}_limit : {S} → ℕ', f'{ind}{w}_limit {tup(xs, "_")} = ?limit', '',
                f'{ind}unfoldable pub {w} : {T.el_fun(f, V, "")}', f'{ind}{" ".join([w] + xs)} = loop {w}_turn {w}_stop ({w}_limit {tup(xs, "tt")}) {tup(xs, "tt")}', '',
                f'{ind}abbrev pub {w}_size : {S} → ℕ', f'{ind}{w}_size xs = left {w}_turn ({w}_limit xs) xs', ''] + ok + F
    return [f'{ind}-- WRITE: the plain function and a number that gets smaller with each call of itself; `ok`: for which arguments it is good',
            f'{ind}{"abbrev" if "open" in how else "unfoldable"} pub {w} : {result(f)}', f'{ind}{" ".join([w] + xs)} = ?{w}', '',
            *([f'{ind}abbrev pub {w}_size : Args {w}_type → ℕ', f'{ind}{w}_size {tup(xs, "_")} = {size}', ''] if size else []),
            ] + ([f'{ind}-- WRITE: how many elements of an infinite list are used', f'{ind}abbrev pub {w}_rounds : Args {w}_type → ℕ', f'{ind}{w}_rounds {tup(xs, "_")} = ?rounds', ''] if within else []) + ok + F + after

within = 'within' in how
def limit(w, f, ind=''):
    """What a given number of rounds says about the result of a function."""
    r = f'(rel {T.show(f[1][2][0])})'
    return [f'{ind}abbrev pub {w}_limit : Limit-of {T.show(f[1])}', f'{ind}{w}_limit = record {{ cuts = open-cut; start = cut-start; fewer = cut-cut; below = cut-below program {r}; all = cut-all program {r} }}', '']
def body_within(w, ind): return [f'{ind}abbrev {w}_body : Fn {A} {w}_type → Fn {A} {w}_type', f'{ind}{w}_body G = at-rounds {w}_type {w}_rounds (λ n. {w}_round n G)', '']
def grows(f): return f[1][:2] == ('own', OPEN) and 'sized' not in how

def clause(w, f, ind, body):
    xs = args(f)
    if within:
        return [f'{ind}{w}-is : (n : ℕ) (G : Fn {A} {w}_type)' + ''.join(f' ({x} : {T.el(c, V, True)})' for x, c in zip(xs, f[0])) + f' → {w}_round n {" ".join(["G"] + xs)} ≡ ?clause',
                f'{ind}{UNFOLD}', f'{ind}{" ".join([w + "-is", "n", "G"] + xs)} = refl', '']
    return [f'{ind}{w}-is : (G : Fn {A} {w}_type)' + ''.join(f' ({x} : {T.el(c, V, True)})' for x, c in zip(xs, f[0])) + f' → {body} {" ".join(["G"] + xs)} ≡ ?clause',
            f'{ind}{UNFOLD}', f'{ind}{" ".join([w + "-is", "G"] + xs)} = refl', '']

def solves(w, f, ind, body, fine, turn=False):
    ok = f'(λ xs. fine {w}_type xs && {w}_ok xs)' if fine else f'{w}_ok'
    if turn == 'rounds':
        xs, S = args(f), f'Args {w}_type'
        return [f'{ind}{w}-same : (xs : {S}) → call {w}_type {w}_F xs ≡ call {w}_type ({w}_upto ({w}_rounds xs)) xs', f'{ind}unfolding {w}', f'{ind}{w}-same {tup(xs, "_")} = refl', '',
                f'{ind}{w}-none : (xs : {S}) → call {w}_type ({w}_upto zero) xs ≡ throws', f'{ind}unfolding {w}_upto', f'{ind}{w}-none {tup(xs, "_")} = refl', '',
                f'{ind}-- WRITE: where n rounds stand for the calls, the clause is one round more; `good` has the bounds of the arguments',
                f'{ind}{w}-more : (n : ℕ) (xs : {S}) → fine {w}_type xs ≡ true → call {w}_type ({body} ({w}_upto n)) xs ≡ call {w}_type ({w}_upto (suc n)) xs',
                f'{ind}unfolding {w}_upto on', f'{ind}{w}-more n {tup(xs, "u")} good = {" ".join([w + "-is", f"({w}_upto n)"] + xs)} ∙ ?more', '']
    if turn == 'grows':
        xs = args(f)
        return [f'{ind}-- WRITE: where n rounds of {w} stand for the calls, `{w}_after n`, the clause is so many rounds of it, more than n; mostly `refl` for each constructor',
                f'{ind}{w}-more : More-than {w}_type {w}_limit {w}_ok (λ _. {body}) {w}_F', f'{ind}unfolding {w} on open-cut open-seen open-behind open-silence',
                f'{ind}{w}-more n {tup(xs, "_")} good = (suc n, omega, {" ".join([w + "-is", f"({w}_after n)"] + xs)} ∙ ?more)', '']
    if turn:
        xs, S = args(f), f'Args {w}_type'; good = ok[1:-1].replace('λ xs. ', '') if fine else f'{w}_ok xs'
        return [f'{ind}-- WRITE: the turns are enough (`along-path`, `ends-by`); the arguments of the next turn are good again; the clause is the turn:',
                f'{ind}-- mostly `grind`, with what the turn calls in the `unfolding` line',
                f'{ind}{w}-enough : (xs : {S}) → ({good}) ≡ true → ends {w}_turn ({w}_limit xs) xs ≡ true', f'{ind}{w}-enough {tup(xs, "u")} good = ?enough', '',
                f'{ind}{w}-keeps : (xs ys : {S}) → ({good}) ≡ true → goes ({w}_turn xs) ≡ some ys → ({good.replace("xs", "ys")}) ≡ true',
                f'{ind}unfolding {w}_turn goes', f'{ind}{w}-keeps {tup(xs, "u")} ys good is = ?keeps', '',
                f'{ind}{w}-turned : (G : Fn {A} {w}_type) (xs : {S}) → ({good}) ≡ true → call {w}_type ({body} G) xs ≡ turned (call {w}_type G) ({w}_turn xs)',
                f'{ind}unfolding {w}_turn turned on', f'{ind}{w}-turned G {tup(xs, "u")} good = {" ".join([w + "-is", "G"] + xs)} ∙ ?turned', '',
                f'{ind}{w}-solves : Solves {w}_type {w}_size {ok} {body} {w}_F', f'{ind}unfolding {w}',
                f'{ind}{w}-solves = turns-solve {w}_type {w}_turn {w}_stop {w}_limit {ok} {body} {w}_F (λ xs. refl) {w}-enough {w}-keeps {w}-turned', '']
    return [f'{ind}-- WRITE: where G is {w}_F on smaller arguments (`calls`), the clause is {w}_F' + ("; `good` has the bounds of the arguments too" if fine else ''),
            f'{ind}{w}-solves : Solves {w}_type {w}_size {ok} {body} {w}_F', f'{ind}unfolding {w} on',
            f'{ind}{w}-solves G {tup(args(f), "_")} calls good = {" ".join([w + "-is"] + [f"({w}_rounds {tup(args(f), 'tt')})"] * within + ["G"] + args(f))} ∙ ?solves', '']

def kind_of(a): return 'later' if throwing else 'sure'

def table(w, loops, rec, cuts=False):
    """The table and the proof that it is right. `loops` are the loops with an
    entry; `rec`: the function itself is unknown in it; `cuts`: infinite
    lists are cut after n elements.
    """
    tops, right = 'no_tops', 'no_tops-right'
    for c in callees:
        y = plain(c); n = early(c)
        e = (f'{y}_at {y}_at_F', f'{y}-right' if len(at_types[c]) == 1 else f'{y}-at') if c in at_types else (f'{y}_type (if_ {y}_type {y}_ok {y}_F)', f'{y}-right') if n is None else \
            (f'(early {n} {y}_type) (if_ (early {n} {y}_type) {y}_early_ok (early_giving {n} {y}_type {y}))', f'{y}-early')
        # its result is cut
        if cuts and type_of(c)[1][:2] == ('own', OPEN) and n is None:
            t, g = e[0].split(' ', 1); e = (f'{t} (cut-result {t} (open-cut n) {g})', f'(cut-result-right n {t} {t}_limit _ _ {e[1]})')
        tops = f'(with_top {c} {e[0]} {tops})'; right = f'(with_top-right {c} {e[0]} _ {e[1]} {right})'
    if rec: tops, right = f'(with_top {name} {w}_type G {tops})', f'(with_top-right {name} {w}_type G _ of_G {right})'
    recs, right2 = 'no_loops', 'no_loops-right'
    for l in loops:
        e = f'{l}_text {l}_free {l}_type {l}_entry'; recs = f'(with_loop {e} {recs})'; right2 = f'(with_loop-right {e} _ {l}-given {right2})'
    ps, right3 = 'no_args', 'no_args-right'
    for a in funs:
        e = f'{a}_text {a}_free (to ({kind_of(a)} {a}_type)) {a}_entry'; ps = f'(with_arg {e} {ps})'; right3 = f'(with_arg-right {e} _ {a}-given {right3})'
    return tops, right, recs + ' ' + ps, right2 + ' ' + right3

def early(c):
    """How many arguments the entry of a callee takes, by its file."""
    n = T.early(c)
    return n if n is not None and f'{plain(c)}-early :' in open(f'{src}/{module(c)}.antt').read() else None

def type_of(c, i=0):
    """The type of a callee, at the I-th of the types at which it is used. With
    the word `endless` its codes are those in its file, where a list may be
    infinite.
    """
    f = T.signature(c)[0]
    if open_: f = T.read_fun(' '.join(re.search(rf'(?m)^(?:abbrev pub )?{re.escape(plain(c))}_type =((?:.|\n )*)$', open(f'{src}/{module(c)}.antt').read())[1].split()), f)
    return ([T.put(a, at_types[c][i]) for a in f[0]], T.put(f[1], at_types[c][i])) if c in at_types else f

# from the hand file: the names of the loops, and for each loop the names of its
# free variables with their types, in its order
sections = {}
for m in re.finditer(r'(?m)^mod (\S+)((?:.|\n )*?) where$', open(hand).read() if hand else ''):
    sections[m[1]] = [(x, ' '.join(t.split())) for g in re.split(r'(?<=\)) (?=\([^\s()]+(?: [^\s()]+)* : )', m[2].strip()) if g for xs, _, t in [g[1:-1].partition(' : ')] for x in xs.split()]
by_loop = [x for x in sections if hand and re.search(rf'(?m)^  {re.escape(x)}(?:_(?:size|turn) |-more )', open(hand).read())]

def words_of(default, vs):
    """The names in the section of a loop for its free variables: by name,
    otherwise in order where the types agree. The result is `vs` in the order
    of the section.
    """
    typed = [v for v in vs if v[0] == 'typed']; want = list(sections.get(default, [])); got = {}
    same = lambda v, t: t == '_' or re.sub(r'[()]', '', T.el(v[3], V, True)) == re.sub(r'[()]', '', t)
    for v in typed:
        for x in [x for x in want if x[0] == v[2] and same(v, x[1])][:1]: got[v] = x; want.remove(x)
    for v in typed:
        if v not in got:
            for x in [x for x in want if same(v, x[1])][:1]: got[v] = x; want.remove(x); notes.append(f'what is free in {default}: {v[2]} of the program is {x[0]} in the hand file')
    if want: sys.exit(f'STOP: {hand}: nothing that is free in {default} fits ' + ', '.join(f'{x} : {t}' for x, t in want) + '; there is: ' + ', '.join(f'{v[2]} : {T.el(v[3], V, True)}' for v in typed))
    order = [x[0] for x in sections.get(default, [])]
    typed = sorted((('typed', v[1], got[v][0], v[3]) if v in got else v for v in typed), key=lambda v: order.index(v[2]) if v[2] in order else 99)
    return [v if v[0] == 'named' else typed.pop(0) for v in vs]

def frees(free, mark):
    """The free variables of a loop or a lambda: ('named', place, global) for a
    dictionary, ('typed', place, word, code).
    """
    # `passed` checks whether this function is printed with `partial`
    vs = []; T.now = name
    for x in free:
        if x[0] == 'dict':
            how, it = T.free_dictionary(name, x[2], env)
            vs.append(('named', int(x[1]), it) if how == 'named' else ('typed', int(x[1]), 'stack' if how == 'silent' else lower(word(x[2][1].split(':')[-1])) + '_dict', it))
        elif x[0] == 'named': vs.append(('named', int(x[1]), T.linked['raw'][mark + ' ' + x[2][1:]]))
        else: vs.append(('typed', int(x[1]), lower(word(x[2])), T.passed(T.code(x[3], env))))
    return sorted(vs, key=lambda v: -v[1])

def scope(vs, f, w):
    """The names of the free variables, with their types, the environment and
    the proof that it is one.
    """
    names, used = {}, set(args(f)) | {'G', 'calls', 'good', w} | (set(OPEN_NAMES) if open_ else set())
    for v in vs:
        if v[0] == 'typed':
            x = v[2]
            while x in used: x += "'"
            used.add(x); names[v[1]] = x
    typed = [v for v in vs if v[0] == 'typed']
    ps = ''.join(f' ({names[v[1]]} : {T.el(v[3], V, True)})' for v in typed); us = ''.join(' ' + names[v[1]] for v in typed)
    top = max([v[1] for v in vs] + [-1]); places = {v[1]: v for v in vs}
    envs, sees = "∅'", []
    for p in range(top, -1, -1):
        v = places.get(p)
        envs += " ▹' " + ("broken'" if not v else f"delayed' ∅' (top {v[2]})" if v[0] == 'named' else f'known {T.show(v[3])} {names[p]}')
    for p in range(top + 1):
        v = places.get(p)
        sees.append('tt' if not v else f'(is{p}.0, is{p}.1, is{p}.2, tt)' if v[0] == 'named' else f'of_{names[p]}')
    listed = ''.join(f'typed {v[1]} {T.show(v[3])} ∷ ' if v[0] == 'typed' else f'named {v[1]} {v[2]} ∷ ' for v in vs) + '[]'
    given = 'λ ' + ' '.join(f'{names[v[1]]} of_{names[v[1]]}' if v[0] == 'typed' else f'is{v[1]}' for v in vs) + '. ' if vs else ''
    return names, typed, ps, us, envs, tup(sees, 'tt'), listed, given

if (odd := [f'{k}={v}' for k, v in version.items() if k not in map(called, core)]): sys.exit(f'STOP: {" ".join(odd)}: the program has no function of this name')
callees, at_types = [], {}
def uses_of(c):
    """The types at which the Core of the function uses `c`, including the Core
    of functions that are entered on the way to it: a set of tuples, in the
    form of `used_at`.
    """
    out, done, todo = set(), set(), [(name, tuple(('var', i) for i in range(len(env))))]
    while todo:
        n, at = todo.pop()
        if (n, at) in done: continue
        done.add((n, at))
        for m in calls[n]:
            if m not in T.sigs or n not in T.sigs or m == name: continue
            ats = T.used_at(n, m, at) if at is not None else {None}
            if m == c: out |= ats
            elif m not in callees: todo += [(m, x) for x in ats if not (known(m) and T.signature(m)[1])]
    return out

def has_entry(n):
    """Whether a callee has a file with an entry that can be put into a table."""
    try: return n != name and known(n) and f'{plain(n)}_F' in open(f'{src}/{module(n)}.antt').read() and bool(T.signature(n))
    except Refused: return False
run_ = []
def inferred(c, open_=False):
    """Like `uses_of`, by a run of the Core on arguments of known types
    (infer.py), for types that GHC's output does not determine.
    """
    if not run_:
        run_.append(Infer(T, name, T.as_lists(sig), lambda n: not has_entry(n)))
        if run_[0].why: notes.append(f'the types could not be inferred: {run_[0].why}')
    # a type that is not determined is `unit`
    if open_: return set() if run_[0].why else {tuple(map(T.total, ts)) for ts in run_[0].at(c, True)}
    # a function that stands for a type variable has a value at each argument,
    # like an argument
    return set() if run_[0].why else set() if None in run_[0].at(c) else {tuple(map(T.total, ts)) for ts in run_[0].at(c)}

def reach(n, same=True):
    """`same`: `n` has the same type variables as the function"""
    for c in calls[n]:
        if c == name or c in callees or c in seen: continue
        seen.add(c)
        if known(c):
            try:
                if f'{plain(c)}_F' not in open(f'{src}/{module(c)}.antt').read(): notes.append(f'{c} has a file of another form, tree/{module(c)}.antt: its entry has to be written by hand, see proofs/total/total.antt'); continue
                if T.signature(c)[1] and not (same and T.same_variables(n, c)):
                    ats = uses_of(c)
                    if None in ats or not ats: ats = inferred(c) or (lambda g: set() if None in g else g)(T.used_by_method(name, c)) or inferred(c, True)
                    if None in ats or not ats: notes.append(f'{c} gets no entry: the types at which it is used here are not known, as when it is called by a method without a file'); continue
                    at_types[c] = sorted({tuple(map(T.total, ts)) for ts in ats}, key=str)
            except Refused: continue
            callees.append(c)
        else:
            if reaches(c, c) or T.loops.get(c): notes.append(f'{c} has a loop and no file: its text will be in the clause, or the run ends at a limit')
            reach(c, same and c in T.sigs and n in T.sigs and T.same_variables(n, c))
instances = {n for n in core if n in T.linked['library'] and known(n) and T.dictionary_of(n) and not T.signature(n)[0][0] and n in reached(name)}
if instances: ONLY_METHODS |= in_the_way(T, name, instances, lambda n: not has_entry(n))
seen = set(); reach(name)
if any(isinstance(x[2], tuple) for x in ([] if not run_ or run_[0].why else [(0, 0, i) for _, i in run_[0].passes])): UNFOLD += ' behind_lambdas'
# two entries for one name
if any(len(x) > 1 for x in at_types.values()): UNFOLD += ' chosen all_agree some_value agrees same_ty'
def itself():
    """Whether the function calls itself, directly or through an instance, as
    `==` on lists selects itself from the dictionary that it is in.
    """
    done, todo = set(), [name]
    while todo:
        for c in calls[todo.pop()]:
            if c == name: return True
            if c not in done and '`$' in c and c not in callees: done.add(c); todo.append(c)
    return False
rec = itself()

# ---- the lambdas and the names that are passed on

funs, seen_texts, texts_of, met = [], [], [], []
# a method of a class such as `Num` may throw: its plain function returns an
# outcome, and the field of the instance for it has the same type
throwing = '`$' in name and T.dictionary_of(name) and head_of(T.sigs[name])[1][1].split(':')[-1] in LATER
def funs_of(owner, at, e, f, vs, linked):
    """Prints the entry of a function that is passed on: E, the one at the place
    AT in the Core of OWNER, with its type and its free variables.
    """
    global o
    met.append(at)
    if f'-arg{len(met)}' in how: return
    a = f'{w}_arg{len(funs) + 1}'; names, typed, ps, us, envs, sees, listed, given = scope(vs, f, a)
    tops, right, recs, right2 = table(a, [], False); ind = '  ' if typed else ''; xs = args(f)
    o += [f'-- ---- a function that is passed on: {" ".join(re.sub(r"[{][-].*?[-][}]", "", linked).split())[:150]}', '',
          f'abbrev pub {a}_text : Expr Name', f'{a}_text = ' + (f'at_place (passed (program {owner})) {at}' if isinstance(at, int) else f'behind_lambdas {at[1]} (at_place (passed (program {owner})) {at[0]})') + f'', '', f'abbrev pub {a}_type : Fun', f'{a}_type = {T.show_fun(f)}', '',
          f'abbrev pub {a}_free : List Free', f'{a}_free = {listed}', '', f'abbrev {a}_table : Table', f'{a}_table = table_of {tops} {recs}', '',
          f'{a}_table-right : Right {a}_table', f'{a}_table-right = table_of-right _ _ _ {right} {right2}', '']
    if typed: o += [f'mod _{ps} where']
    if throwing:
        o += [f"{ind}abbrev {a}_env : Env'", f'{ind}{a}_env = {envs}', '', f'{ind}-- the plain function: put in where the clause has no `unfinished`; where it is `throws`, the theorem says nothing',
              f'{ind}abbrev pub {a} : Fn {A} {a}_type', f'{ind}{" ".join([a] + xs)} = ?plain', '',
              f'{ind}{a}-is : ' + ' '.join(f'({x} : {T.el(c, V, True)})' for x, c in zip(xs, f[0])) + f" → made {a}_table (delayed' {a}_env {a}_text) {a}_type {' '.join(xs)} ≡ ?clause",
              f'{ind}{UNFOLD}', f'{ind}{" ".join([a + "-is"] + xs)} = refl', '',
              f"{ind}{a}-same : (xs : Args {a}_type) → fine {a}_type xs ≡ true → call {a}_type (made {a}_table (delayed' {a}_env {a}_text) {a}_type) xs ≡ call {a}_type {a} xs",
              f'{ind}{a}-same {tup(xs, "u")} in_ = {" ".join([a + "-is"] + xs)}', '',
              f'abbrev pub {a}_entry : Fn {A} (arrows {a}_free (to (later {a}_type)))', f'{a}_entry = {"λ" + us + ". " if typed else ""}gives ({a}{us})', '',
              f'{a}-given : (env : Env Name) → Given {a}_free (to (later {a}_type)) {a}_entry (look env) (of (delayed env {a}_text))',
              f'{a}-given env = {given}partial-arg-is {a}_table {a}_table-right ({a}_env{us}) {a}_text {a}_type ({a}{us}) ({a}-same{us}) env {sees}', '']
        funs.append(a); texts_of.append(e); return
    o += [f"{ind}abbrev {a}_env : Env'", f'{ind}{a}_env = {envs}', '',
          f'{ind}-- the plain function: put in where the clause is one; `ok`: a condition on what is free, WRITE it if the clause has a `throws`',
          f'{ind}{"abbrev" if "open" in how else "unfoldable"} pub {a} : {T.el_fun(f, V, "")}', f'{ind}{" ".join([a] + xs)} = ?plain', '', f'{ind}abbrev pub {a}_ok : Bool', f'{ind}{a}_ok = true', '',
          f'{ind}{a}-is : ' + ' '.join(f'({x} : {T.el(c, V, True)})' for x, c in zip(xs, f[0])) + f" → made {a}_table (delayed' {a}_env {a}_text) {a}_type {' '.join(xs)} ≡ ?clause",
          f'{ind}{UNFOLD}', f'{ind}{" ".join([a + "-is"] + xs)} = refl', '',
          f"{ind}{a}-same : {a}_ok ≡ true → (xs : Args {a}_type) → fine {a}_type xs ≡ true",
          f"{ind}    → call {a}_type (made {a}_table (delayed' {a}_env {a}_text) {a}_type) xs ≡ call {a}_type (giving {a}_type {a}) xs",
          f'{ind}unfolding {a}', f'{ind}{a}-same good {tup(xs, "u")} in_ = {" ".join([a + "-is"] + xs)}', '',
          f'abbrev pub {a}_entry : Fn {A} (arrows {a}_free (to (sure {a}_type)))', f'{a}_entry = {"λ" + us + ". " if typed else ""}cond ({a}_ok{us}) (gives ({a}{us})) throws', '',
          f'{a}-given : (env : Env Name) → Given {a}_free (to (sure {a}_type)) {a}_entry (look env) (of (delayed env {a}_text))',
          f'{a}-given env = {given}arg-is {a}_table {a}_table-right ({a}_env{us}) {a}_text {a}_type ({a}{us}) ({a}_ok{us}) ({a}-same{us}) env {sees}', '']
    funs.append(a); texts_of.append(e)
listed_ = [x for x in passed(core_of(core[name]))]
def given_by_run(n, at):
    """The type of a function that is passed on, and its free variables, from
    the run of infer.py. Such a function stands for a type variable, like
    the accumulator of `foldl'` in its `foldr`, or its definition was seen
    in the run: so it has a value at each argument, whatever is printed with
    `partial`.
    """
    inferred(name)
    for m, i, f, vs in [] if run_[0].why else run_[0].functions():
        if (m, i) == (n, at): return tuple(map(as_arg, (f[0], (f[1],)))), sorted((v if v[0] == 'named' else ('typed', v[1], lower(word(v[2])), T.total(v[3])) for v in vs), key=lambda v: -v[1])
def as_arg(cs): return [T.total(c) for c in cs]
def served(head, n):
    """Whether a callee that is passed on with N arguments needs no separate
    entry: its file has one for this number, or `$` applies it to the others,
    as when it is never called with so few in the Core of the program.
    """
    if head[0] != 'top' or head[1] not in callees: return False
    # The entry of a callee with type variables is for all its arguments, such
    # as that of `++` in `map ("a" ++) xs`: with fewer it needs one here, whose
    # proof computes the plain function of the callee. If that is still a hole,
    # as in the loop, it cannot be computed: there is no entry, and the clause
    # has `unfinished`.
    if head[1] in at_types and n < len(T.signature(head[1])[0][0]) and f'= ?{plain(head[1])}\n' not in open(f'{src}/{module(head[1])}.antt').read(): return False
    # the first half of this condition: of 14 trees, `lists`, `handed` and
    # `strict` among them, none needs it, and no test fails without it
    return early(head[1]) is not None and n >= early(head[1]) or 0 < n < len(T.signature(head[1])[0][0]) and ((k := T.early(head[1])) is None or n < k)
# those of the function, and then those of the functions that are entered, as
# `foldMap` for lists passes `mappend . f` to `foldr`: only the run determines
# their types
todo_ = [(name, *x) for x in T.args.get(name, [])]
if any(at_types) or callees:
    inferred(name)
    more_ = [(n, None, at, None, None) for n, at, _, _ in ([] if run_[0].why else run_[0].functions()) if n != name or isinstance(at, tuple)]
    # an entry can use those before it; the methods of an instance are passed
    # on, and the class's default definition of one, such as `$dmshowList`,
    # passes on a function in turn
    todo_ = more_ + todo_ if '`$' in name and T.dictionary_of(name) else todo_ + more_
def inner_first(xs):
    r"""Puts a function that another one passes on to a callee with an entry,
    such as the order in `foldr (insertBy (\a b -> ..)) []`, before that one,
    whose table then has its entry. All others stay in the order of the Core,
    since a hand file may use their numbers.
    """
    core = [T.args_core(x[1], x[4]) if x[1] is not None else functools.reduce(lambda e, _: e[1], range(0 if isinstance(x[2], int) else x[2][1]), passed(core_of(core_[x[0]]))[x[2] if isinstance(x[2], int) else x[2][0]]) for x in xs]
    def in_(e, f): return isinstance(e, list) and (e == f or any(in_(x, f) for x in e))
    def has(e, f): return isinstance(e, list) and (e[:1] == ['app'] and (h := spine(e)[0])[0] == 'top' and h[1] in callees and in_(e[2], f) or any(has(x, f) for x in e))
    out = []
    def go(i):
        if i in out: return
        for j in range(len(xs)):
            if core[j] != core[i] and core[i] and core[j] and has(core[i], core[j]): go(j)
        out.append(i)
    for i in range(len(xs)): go(i)
    return [xs[i] for i in out]
core_ = core; todo_ = inner_first(todo_)
# If a callee takes functions that may have no value, a function that no callee
# needs with a value at each argument needs no entry: the run goes into it.
unwanted = {(name, i) for i in range(len(listed_))} - set(run_[0].passes) if run_ and not run_[0].why and any(c in T.partial for c in callees) else set()
for owner, text, t, free, mark in todo_:
    if text is None:
        e, at = passed(core_of(core[owner]))[t if isinstance(t, int) else t[0]], t; linked = 'in ' + owner; head, n = spine(e)
        for _ in range(0 if isinstance(at, int) else at[1]): e = e[1]
        head, n = spine(e)
        if e in seen_texts or served(head, n) or not n and head[0] == 'top' and head[1] in callees: continue
        seen_texts.append(e); (xs_, (r_,)), vs_ = given_by_run(owner, at); f = (xs_, r_)
        funs_of(owner, at, e, f, vs_, linked); continue
    linked = re.sub(r'(?<![^\s(])`([^\s()]+)', lambda m: '(top ' + T.linked['raw'].get(mark + ' ' + m[1], '?') + ')', text)
    e = core_of(linked) if text != 'refused' else None
    if e not in listed_: notes.append(f'a function that is passed on has no form: {text[:60]}'); continue
    head, n = spine(e); at = listed_.index(e)
    if (name, at) in unwanted or head[0] == 'con' or at in seen_texts or served(head, n): continue
    seen_texts.append(at)
    if f'(top {name})' in linked: notes.append(f'a function that is passed on calls {name}: it gets no entry; a callee with a file that takes it has to be printed with `partial` (then its F has outcomes), else the clause will have `unfinished`'); continue
    try: f, vs_ = T.fun(t, env), frees(free, mark)
    except Refused as x:
        if not (got := given_by_run(name, at)): notes.append(f'a function that is passed on gets no entry: {x}'); continue
        f, vs_ = (got[0][0], got[0][1][0]), got[1]
    funs_of(name, at, e, f, vs_, linked)

# ---- the loops, inner ones first
made, infos = {}, T.loops.get(name, [])
def word_for(i):
    occ = infos[i][1]; l = lower(word(occ)).rstrip('_'); same = [k for k in range(len(infos)) if infos[k][1] == occ and k not in T.once.get(name, ())]
    return f'{w}_{l}' + (str(same.index(i) + 1) if len(same) > 1 else '')
loop_word = {i: word_for(i) for i in range(len(infos)) if i not in T.once.get(name, ())}
# a loop whose name in the program differs from that in the hand file
if by_loop:
    unknown, free_ = [x for x in by_loop if x not in loop_word.values()], [i for i in loop_word if loop_word[i] not in by_loop]
    if len(unknown) != len(free_) and unknown: sys.exit(f'STOP: {hand}: no loop for {", ".join(unknown)}; loops without a handwritten file: {", ".join(loop_word[i] for i in free_) or "none"}')
    for x, i in zip(unknown, free_): notes.append(f'the loop {infos[i][1]} of the program is {x} in the hand file'); loop_word[i] = x
def inner(i): return [j for j in range(i + 1, len(infos)) if all(int(infos[k][4]) > int(infos[i][4]) for k in range(i + 1, j + 1))]
for i in reversed(range(len(infos))):
    _, occ, t, free, depth, mark = infos[i]
    # it does not call itself, so it is entered: mostly the definition that GHC
    # puts around a loop that it generalises
    if i in T.once.get(name, ()): continue
    try:
        f = T.fun(t, env)
        l = loop_word[i]; f = endless_by_itself(l, by_hand(l, f), T.never_loop(name, i))
        if not f[0] and not grows(f): raise Refused('it is not a function')
        vs = words_of(l, frees(free, mark))
    except Refused as e: notes.append(f'the loop {occ} gets no entry: {e}'); continue
    names, typed, ps, us, envs, sees, listed, given = scope(vs, f, w)
    lt = [made[j] for j in inner(i) if j in made]
    tops, right, recs, right2 = table(w, lt, False, within); how_ = 'rounds' if rounds else 'grows' if grows(f) else turns; N, n_ = (' : ℕ → Table', ' n') if within else (' : Table', '')
    if rec and f'(top {name})' in core[name]: pass
    ind = '  ' if typed else ''; ins = [v for v in typed if T.bounded(v[3])]; ind2 = ind + '  ' if ins else ind
    o += [f'-- ---- the loop {occ}' + (f'; free in it: {", ".join(names[v[1]] for v in typed)}' if typed else ''), '',
          f'abbrev pub {l}_text : Expr Name', f'{l}_text = at_place (loops (program {name})) {i}', '', f'abbrev pub {l}_type : Fun', f'{l}_type = {T.show_fun(f)}', '',
          f'abbrev pub {l}_free : List Free', f'{l}_free = {listed}', '',
          f'abbrev {l}_table{N}', f'{l}_table{n_} = table_of {tops} {recs}', '',
          f'{l}_table-right : ' + (f'(n : ℕ) → Right ({l}_table n)' if within else f'Right {l}_table'), f'{l}_table-right{n_} = table_of-right _ _ _ {right} {right2}', '']
    if typed: o += [f'mod _{ps} where']
    o += [f"{ind}abbrev {l}_env : Env'", f'{ind}{l}_env = {envs}', '']
    body = [f'{ind}abbrev {l}_body : Fn {A} {l}_type → Fn {A} {l}_type', f'{ind}{l}_body = turn {l}_table {l}_env {l}_text {l}_type', '']
    if within: body = [f'{ind}abbrev {l}_round : ℕ → Fn {A} {l}_type → Fn {A} {l}_type', f'{ind}{l}_round n = turn ({l}_table n) {l}_env {l}_text {l}_type', '']
    o += ([] if within else body) + block(l, f, ind, None, how_) + (body + body_within(l, ind) if within else []) + clause(l, f, ind, f'{l}_body')
    if ins: o += [f'{ind}-- the bounds of what is free: `fits` of each, as `fine` has them of the arguments', ind + 'mod _' + ''.join(f' ({names[v[1]]}-in : fits {T.show(v[3])} {names[v[1]]} ≡ true)' for v in ins) + ' where']
    o += solves(l, f, ind2, f'{l}_body', 'unbounded' not in how or within, how_)
    binder = 'λ' + us + '. ' if typed else ''
    o += [f'abbrev pub {l}_entry : Fn {A} (arrows {l}_free {l}_type)', f'{l}_entry = {binder}if_ {l}_type ({l}_ok{us}) ({l}_F{us})', '',
          f'{l}-given : (env : Env Name) → Given {l}_free {l}_type {l}_entry (look env) (tied env {l}_text)',
          f'{l}-given env = {given}'
          + f'{"loop-solved" if "unbounded" in how else "loop-fine"} {l}_table {l}_table-right ({l}_env{us}) {l}_text {l}_type ({l}_size{us}) ({l}_ok{us}) ({l}_F{us})',
          f'    ({l}-solves{us}{"".join(f" (fits-of {T.show(v[3])} {names[v[1]]} _ of_{names[v[1]]})" for v in ins)}) env {sees}', '']
    us3 = us + ''.join(f' (fits-of {T.show(v[3])} {names[v[1]]} _ of_{names[v[1]]})' for v in ins)
    if how_ == 'grows' or within:
        given_ = f'{l}_table {l}_table-right ({l}_env{us}) {l}_text {l}_type'; assert o[-3].startswith(f'{l}-given env')
        o[-3:] = [f'{l}-given env = {given}' + (f'loop-grows {given_} ({l}_limit{us}) ({l}_ok{us}) ({l}_F{us})' if how_ == 'grows' else f'loop-within {given_} ({l}_rounds{us}) ({l}_size{us}) ({l}_ok{us}) ({l}_F{us})'),
                  f'    ({l}-{"more" if how_ == "grows" else "solves"}{us3}) env {sees}', '']
    if rounds:
        us2 = us + ''.join(f' (fits-of {T.show(v[3])} {names[v[1]]} _ of_{names[v[1]]})' for v in ins); assert o[-3].startswith(f'{l}-given env')
        o[-3:] = [f'{l}-given env = {given}loop-rounds {l}_table {l}_table-right ({l}_env{us}) {l}_text {l}_type ({l}_upto{us}) ({l}_rounds{us}) ({l}_F{us})',
                  f'    ({l}-same{us2}) ({l}-none{us2}) ({l}-more{us2}) env {sees}', '']
    if rec: notes.append(f'if the loop {occ} calls {name}, that call is run without an entry; the skeleton has no form for it')
    made[i] = l

# `unbounded`: `good` has no bounds of the arguments, here and in the loops
# above, for a function that calculates with none of them; its theorem does not
# change
fine = T.bounded(('list', *sig[0])) and 'unbounded' not in how
# the second type of a callee uses the names of its file with a 2 added, such as
# `foldr2`
def nth(i): return str(i + 1) if i else ''
def entry_at(c):
    """For a callee with type variables, its type and its value at the types
    at which it is used here; what is proved of it at all types becomes, by
    computing, the same at these.
    """
    y, n, out = plain(c), len(at_types[c]), [f'-- {c} at the types at which it is used here']
    for i, at in enumerate(at_types[c]):
        f = type_of(c, i); xs = args(f); z = f'{y}_at' + (str(i + 1) if n > 1 else '')
        out += [f'abbrev {z} : Fun', f'{z} = {T.show_fun(f)}', '',
                f'abbrev {z}_F : Fn {A} {z}', f'{" ".join([z + "_F"] + xs)} = cond ({y}_ok{nth(i)} {tup(xs, "tt")}) ({" ".join([f"{y}_F{nth(i)}"] + xs)}) throws', '']
    if n == 1: return out
    a, v, r = f'(later {y}_at{n})', f'{y}_at{n}_F', f'(last_type {c} {y}_at{n} {y}_at{n}_F {y}-right{nth(n - 1)})'
    for i in range(n - 1, 0, -1):
        r = f'(one_type_more {c} {y}_at{i} {a} {y}_at{i}_F {v} {y}-right{nth(i - 1)} {r})'; a, v = f'(choice (later {y}_at{i}) {a})', f'({y}_at{i}_F, {v})'
    return out + [f'-- the run takes the first of these whose type fits the arguments', f'abbrev {y}_at : Fun', f'{y}_at = to {a}', '', f'abbrev {y}_at_F : Fn {A} {y}_at', f'{y}_at_F = gives {v}', '',
                  f'{y}-at : Computes {c} {y}_at {y}_at_F', f'{y}-at = {r[1:-1]}', '']
if within and (two := [c for c in callees if len(at_types.get(c, [])) > 1 and grows(type_of(c))]): sys.exit(f'STOP: {name}: `within` has no form for a callee that gives an infinite list at two types: {two[0]}; move one of the uses into a separate function')
o = [l for c in at_types for l in entry_at(c)] + [l for c in callees if within and grows(f := type_of(c)) for l in limit(plain(c) + ('_at' if c in at_types else '_type'), f)] + o
def module_at(c, i=0):
    """The parameters of the module of a callee: what its type variables stand
    for, and their relations.
    """
    if c not in at_types: return '' if not T.signature(c)[1] else ' Vars VarRs' if own else ' As Rs'
    V_, R_ = 'no_vars', 'no_rels'
    for x in reversed(at_types[c][i]): V_ = f'(with_var {T.el(x, V)} {V_})'; R_ = f'(with_rel (rel {T.show(x)}) {R_})'
    return f' {V_} {R_}'
tops, right, recs, right2 = table(w, [made[i] for i in sorted(made)], rec, within); how_ = rec and ('rounds' if rounds else 'grows' if grows(sig) else turns)
# With outcomes the entry is for all arguments, since `early_giving` makes a
# function that has values. The same holds if a handwritten `ok` is about all
# of them, as for a method that is named in its instance without arguments and
# called with all.
first_ = None if outcomes or hand and re.search(rf'(?m)^{re.escape(w)}_ok ', open(hand).read()) else T.early(name)
o += [f'-- ---- the function', '', f'abbrev pub {w}_type : Fun', f'{w}_type = {T.show_fun(sig)}', ''] + block(w, sig, '', first_, how_, '?size' if rec else '0')
N, n_, all_ = ('ℕ → ', ' n', '(n : ℕ) ') if within else ('', '', '')
o += [f'abbrev {w}_table : {N}Fn {A} {w}_type → Table', f'{w}_table{n_} G = table_of {tops} {recs}', '',
      f'{w}_table-right : {all_}(G : Fn {A} {w}_type) → Computes {name} {w}_type G → Right ({w}_table{n_} G)', f'{w}_table-right{n_} G of_G = table_of-right _ _ _ {right} {right2}', '',
      f'abbrev {w}_{"round" if within else "body"} : {N}Fn {A} {w}_type → Fn {A} {w}_type', f"{w}_{'round' if within else 'body'}{n_} G = made ({w}_table{n_} G) (delayed' ∅' (program {name})) {w}_type", ''] + (body_within(w, '') if within else [])
def by_fields():
    """The names of the fields of an instance without arguments: clause.py uses
    them if the clause is too long to print.
    """
    e, xs = core_of(core[name]), []
    while e[0] == 'app': xs.insert(0, e[2]); e = e[1]
    xs = [f'{w}_arg{texts_of.index(x) + 1}' if x in texts_of else plain(x[1]) if x[0] == 'top' and x[1] in callees else None for x in xs]
    return [f'-- the fields of {w}: ({", ".join(xs)})', ''] if e[0] == 'con' and len(xs) > 1 and None not in xs else []
o += (by_fields() if re.search(r'`\$f[A-Z]', name) and not sig[0] else []) + clause(w, sig, '', f'{w}_body') + solves(w, sig, '', f'{w}_body', fine or within, how_)
o += [f'-- the Core of {name} on the trusted machine computes {w}, where `ok` holds', f'pub {w}-right : Computes {name} {w}_type (if_ {w}_type {w}_ok {w}_F)',
      f'{w}-right = name-rounds {name} {w}_type {w}_table {w}_upto {w}_rounds {w}_F {w}-same {w}_table-right {w}-none {w}-more' if rounds and rec else
      f'{w}-right = name-grows {name} {w}_type {w}_limit {w}_ok {w}_table {w}_F {w}_table-right {w}-more' if how_ == 'grows' else
      f'{w}-right = name-within {name} {w}_type {w}_rounds {w}_size {w}_ok {w}_table {w}_F {w}_table-right {w}-solves' if within else
      f'{w}-right = {"name-fine" if fine else "name-solved"} {name} {w}_type {w}_size {w}_ok {w}_table {w}_F {w}_table-right {w}-solves']

if not outcomes:
    xs = args(sig); known_ = "".join(f" ({x} : {T.el(c, V, True)}) ({x}_thunk : Thunk Name) → (rel {T.show(c)}).is {x} (of {x}_thunk) →" for x, c in zip(xs, sig[0]))
    run = f'of (delayed ∅ (program {name}))'
    for x in xs: run = f'with ({run}) {x}_thunk'
    o += ['', '-- the same at given arguments, `of t` being the machine on the thunk t: where each argument evaluates to its value, the Core evaluates to that of the plain function',
          f'pub {w}-machine :{known_} {w}_ok {tup(xs, "tt")} ≡ true → (rel {T.show(sig[1])}).is ({" ".join([w] + xs)}) ({run})',
          f'{w}-machine {" ".join(f"{x} {x}_thunk {x}_is" for x in xs)} good = opened {w}_type _ _ {w}-right {" ".join(f"{x} {x}_thunk {x}_is" for x in xs)} _ (ap (λ b. cond b (gives ({" ".join([w] + xs)})) throws) good)']

if first_ is not None:
    n = first_
    o += ['', f'-- of its first {n} arguments, where `ok` holds, {w} makes a plain function of the others: the entry in the tables of its callers',
          f'pub {w}-early : Computes {name} (early {n} {w}_type) (if_ (early {n} {w}_type) {w}_early_ok (early_giving {n} {w}_type {w}))',
          f'{w}-early = early-is {n} {w}_type {w} {w}_early_ok _ {w}-right']

M = module(name)
head = [f'-- {name}: printed by skeleton.py. The parts under WRITE are for you, and each `?` is a hole; the rest is the same for each function.']
head += [f'mod {M} (Vars : ℕ → Type 0) (VarRs : (i : ℕ) → Rel program (Vars i)) where' if poly and own else f'mod {M} (As : ℕ → Type 0) (Rs : (i : ℕ) → Rel program (As i)) where' if poly else f'mod {M} where']
own_names = [n for g in dict.fromkeys(T.recursive.values()) for n in Rec(T, g).names()] + [f'{T.label(x)}_ty' for x in T.own] + [T.data_name(x) for x in {x[1]: 0 for x in T.own} if not T.is_class(x) and x != OPEN] + [T.con_name(x, c[0]) for x in {x[1]: 0 for x in T.own} if not T.is_class(x) and x != OPEN for c in T.data[x][1:]]
own_names = [x for x in own_names if x not in sum(T.places().values(), [])]
uses = [*T.places().items(), (f'Deep.Bounded {P}', ['fine', 'fits', 'fits-of', 'fits_with', 'level', 'level_at', 'fits_all']), ('Deep.Core', ['Expr', 'top']), (f'Deep.EqLink {P}', ['made', 'name-solved', 'loop-solved', 'turn']),
        (f'Deep.Equation {A}', ['Args', 'Solves', 'call', 'if_'])] + [(f'Deep.{module(c)}' + module_at(c), [plain(c) + s for s in ('', '_type', '_ok', '_F', '-right') + (('_early_ok', '-early') if early(c) is not None else ())]) for c in callees]
uses += [(f'Deep.{module(c)}' + module_at(c, i), [f'{plain(c)}{x} as {plain(c)}{x}{nth(i)}' for x in ('', '_ok', '_F', '-right')]) for c in at_types for i in range(1, len(at_types[c]))]
with_bits = re.search(r'op (band|bor|bxor|power) |word\d\d', open(f'{src}/Program.antt').read() + '\n'.join(o))
uses += [('Deep.Bits', ['word_of-wrap', 'word_of-same', 'word_of-twice', 'power-test']), ('native.Bits', ['bit_and-two-pow-sub-one', 'mul-two-pow-bit_or', 'bit_or-lt-two-pow', 'bit_xor-lt-two-pow', 'bit_and-le_right', 'bit_and-le_left'])] if with_bits else []
uses += [('Deep.Cases', ['either', 'parts', 'decide', 'count-down']), ('Deep.Chars', ['is_digit', 'digit-test']), ('Deep.Lefts', ['foldl', 'from-left']), ('Deep.Int64', ['fits_int', 'word_of', 'wrap_int', 'wrap_int-fits', 'wrap_int-same', 'floor_quot', 'floor_rem']), ('Deep.Kit', ['behind_lambdas', 'at_place', 'loops', 'loops_alts', 'loops_defs', 'passed', 'passed_alts', 'passed_defs']),
         (f'Deep.Family {Q}', ['opened']), ('Deep.Machine', ['Env', 'Thunk', 'delayed', 'find', 'look', '∅']), ('Deep.Mono', [] if poly else ['As', 'Rs', 'laws', 'names', 'shape']), ('Deep.Named', ['names'] if poly else []), ('Deep.Rules program', ['no_rels', 'with_rel']),
         ('Deep.Outcome', ['Outcome', 'gives', 'on', 'throws', 'unfinished']), ('Deep.Own', own_names + (['OwnAs', 'OwnRs', 'own_laws', 'own_shape'] if poly else [])),
         ('Deep.Program', ['Name', 'place', 'program', *sorted(core)]), (f'Deep.Related {Q}', ['Given', 'Right', 'rel', 'rel_fun', 'tied']), ('Deep.Rules', ['Rel']), ('Deep.Rules program', ['of', 'with']),
         (f'Deep.Sure {P}', 'arg-is partial-arg-is early early-is early_giving first_args giving sure'.split()), ('Deep.Loops As', ['turned', 'turns-solve'] if turns else []),
         ('Deep.Turns', 'Turn done again then_ loop left ends goes short to_next along-path short-next short-by ends-by loop-keeps loop-gives After after-cond'.split() if turns else []),
         (f'Deep.Run names {A} {S}', "Env' Free Table append' apply' agrees all_agree arrows begin broken' calculate' calculate_int' calculate_whole' choose' chosen close' compute' delayed' enter' fn give' is_name "
          "known known_all look' meet meet_any named read run some_value supply take take_all take_any typed ∅' ◌▹'◌".split()),
         (f'Deep.Tables {P}', 'last_type one_type_more no_args no_args-right with_arg with_arg-right no_loops no_loops-right no_tops no_tops-right table_of table_of-right with_loop with_loop-right with_top with_top-right'.split()),
         ('Deep.Texts', 'same same_alts same_defs same_int same_op'.split()), (f'Deep.Top {P}', ['Computes', 'loop-fine', 'name-fine']), (f'Deep.Rounds {P}', ['name-rounds', 'loop-rounds'] if rounds else []),
         (f'Deep.Grows {P}', ['Limit-of', 'More-than', 'after-rounds', 'cut-result', 'cut-result-right', 'at-rounds', 'name-grows', 'loop-grows', 'name-within', 'loop-within'] if open_ else []), ('Deep.Endless', ['cut-below', 'cut-all'] if open_ else []),
         ('Deep.Types', 'El Fn Fun any bool both box byte char int later list maybe move move_any move_fun nat no_vars pure to unit whole with_var word16 word32 word64 choice same_ty ◌⇒◌'.split()),
         ('Prim.Native.Nat', 'suc zero ℕ ◌%◌ ◌*◌ ◌+◌ ◌-◌ ◌/◌ ◌<◌ ◌≤◌ ◌^◌'.split()),
         ('RattleIntegers.Integer', 'eqb_ℤ leb_ℤ ltb_ℤ magnitude modulo negsuc pos positive_part ℤ ◌%ℤ◌ ◌*ℤ◌ ◌+ℤ◌ ◌-ℤ◌ ◌/ℤ◌'.split()),
         ('RattleIntegers.Proofs.Integer', ['integers']), ('native.Bool', ['eqb', 'leb', 'ltb']), ('native.List', ['length']), ('std.Bool', ['Bool', 'cond', 'false', 'true', 'not', '◌&&◌', '◌||◌']), ('std.List', ['List', '[]', '◌++◌', '◌∷◌']),
         ('std.Option', ['Option', 'none', 'some']), ('std.Path', ['ap', 'refl', '◌∙◌', '◌≡◌'])]
# names that the program uses too are not imported from there
if open_: uses.append(('Deep.Open', [x for x in OPEN_NAMES if x not in own_names and x != w and x not in map(plain, callees)]))
# after the names that are used in its parameters: a name is in scope from its
# `use` line on
uses.sort(key=lambda u: ' (with_var ' in u[0])
# all names that proofs usually need are imported, whether the skeleton uses
# them or not; AnTT only prints a note for those that are not used
text = imports(head, uses, o + ['-- keep'] )
lines = text.split('\n'); have = {l.split(' use ')[0]: i for i, l in enumerate(lines) if ' use ' in l}
for m, xs in uses:
    k = f'from {m}'
    if m.startswith(('Deep.Tables', 'Deep.Related')) or any(' as ' in x for x in xs) or m in ('Deep.Cases', 'Deep.Chars', 'Deep.Lefts', 'Deep.Bits', 'native.Bits', 'Deep.Turns', 'Deep.Types', 'Deep.Int64', 'Prim.Native.Nat', 'RattleIntegers.Integer', 'native.Bool', 'native.List', 'Deep.Open', 'std.Bool', 'std.List', 'std.Option', 'std.Path', 'Deep.Outcome') or (m == 'Deep.Own' and xs and own) or (m, xs) in T.places().items() or (k.startswith('from Deep.Bounded') and (any(re.search(r'\bfine\b', l) for l in o) or hand and 'fits_with' in open(hand).read())) or m == 'RattleIntegers.Proofs.Integer':
        if m in T.places() and k in have: xs = xs + [x for x in lines[have[k]].split(' use ')[1].split(', ') if x not in xs]
        l = f'{k} use {", ".join(x for x in xs if x != w)}'
        if not xs: continue
        if k in have: lines[have[k]] = l
        else: at = max(have.values()); lines.insert(at + 1, l); have[k] = at + 1
open(f'{src}/{M}.antt', 'w').write('\n'.join(lines).replace('-- keep\n', '').rstrip('\n') + '\n')
library_file(base)
if not hand and re.search(r'`\$f', name) and name not in T.linked['library'] and T.dictionary_of(name): notes.append(f'the instance {name} of the program has no spec: its text is made from the Core, so a wrong method of it is also in the theorems that name {w}; to state it, write `-- by hand: {name} open`')
for x in notes: print('note:', x)
print(f'{src}/{M}.antt', flush=True)
if hand: sys.exit()
code = subprocess.call([sys.executable, f'{kit}/clause.py', base, M])
# take.sh compares with it
shutil.copy(f'{src}/{M}.antt', f'{base}/out/{M}.first')
sys.exit(code)
