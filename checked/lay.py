"""usage: lay.py FILE.hs TO [open]

Copies FILE.hs and all modules of the kit that it imports into the folder TO,
so that GHC finds them wherever they are: a module of properties is about a
program in another folder. FILE.hs gets the name of its module, which for a
program is Main.

With `open` it is copied without its export list. GHC removes a binding that
is not exported and is only another name for something; without the list a
program can call all functions. Used by loop/survey.py.

A module beside the one that imports it, or beside FILE.hs, is preferred. In
the other folders of the kit it is looked for only if its name has no dot,
since a name with a dot may be that of a module of GHC's library.
"""
import os, re, sys
kit = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FOLDERS = ['checked/programs', 'trusted', 'checked', 'checked/machine', 'checked/properties', 'checked/properties/harness', 'checked/properties/bite', 'tests/pure', 'loop', 'loop/haskell', 'partners', 'partners/undo']

def imports(text): return re.findall(r'(?m)^import\s+(?:\{-#.*?#-\}\s+)?(?:qualified\s+)?([\w.]+)', text)

def without_exports(text): return re.sub(r'(?ms)^(module\s+[\w.]+)\s*\((?:[^()]|\([^()]*\))*\)\s*where\b', r'\1 where', text, count=1)

def module_of(file):
    m = re.search(r'(?m)^module\s+([\w.]+)', open(file).read()); return m[1] if m else 'Main'

def lay(file, to, open_=False):
    """Copies the modules and returns their names, that of FILE first; a file is
    written only if its text changes.
    """
    beside = os.path.dirname(os.path.abspath(file)); first = module_of(file); todo, done = [(first, beside)], []
    while todo:
        m, d = todo.pop(0)
        if m in done: continue
        path = os.path.abspath(file)[:-3] if not done else f'{d}/{m.replace(".", "/")}'; done.append(m); text = open(f'{path}.hs').read(); out = f'{to}/{m.replace(".", "/")}'; os.makedirs(os.path.dirname(out), exist_ok=True)
        # the types that AnTT already has, and the .hs-boot of a module in an
        # import cycle
        put = [('.hs', without_exports(text) if open_ and m == first else text)] + ([(e, open(path + e).read()) for e in ('.kinds', '.hs-boot') if os.path.exists(path + e)])
        for end, t in put:
            if not os.path.exists(out + end) or open(out + end).read() != t: open(out + end, 'w').write(t)
        for i in imports(text):
            home = next((f for f in [d, beside] + ([f'{kit}/{f}' for f in FOLDERS] if '.' not in i else []) if os.path.exists(f'{f}/{i.replace(".", "/")}.hs')), None)
            if home: todo.append((i, home))
    return done

if __name__ == '__main__': print(*lay(sys.argv[1], sys.argv[2], sys.argv[3:] == ['open']))
