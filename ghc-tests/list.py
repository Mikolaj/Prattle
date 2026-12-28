"""usage: python3 -I list.py SRC > list.tsv ; makes the list again, which is
needed only for another release.

SRC is the folder that `make.sh fetch` fills. The .T files of GHC's testsuite
are read by GHC's test driver, which runs no test here.

The list has a line for each test that runs a program: its folder and name,
and `in` or the reason why it is not in the list. For a test that is in it,
the line also has the file, the flags, the exit status, the files with the
expected stdout and stderr, or -, and a remark. The remark is `ignored` where
GHC's suite does not compare stdout, or else the command that has to run
before the compiler.

GHC here is a release for x86_64 Linux, with all of its libraries.
"""
import ast, collections, glob, os, re, sys
to, sys.stdout = sys.stdout, sys.stderr  # the driver prints messages too
src = sys.argv[1]; sys.path.insert(0, src + '/testsuite/driver')
import testglobals
from testglobals import config, TestOptions
for k, v in dict(os='linux', arch='x86_64', platform='x86_64-unknown-linux', wordsize='64', exeext='', msys=False, cygwin=False, cross=False, have_interp=True, have_process=True, have_ncg=True, have_llvm=False,
    have_vanilla=True, have_dynamic=True, have_profiling=True, have_profiling_dynamic=True, ghc_dynamic=True, ghc_has_smp=True, target_has_smp=True, ghc_with_threaded_rts=True, unregisterised=False,
    compiler_debugged=False, compiler_profiled=False, debug_rts=False, in_tree_compiler=False, have_gdb=False, have_readelf=True, have_fast_bignum=True, ghc_built_by_llvm=False, leading_underscore=False,
    tables_next_to_code=True, supports_dynamic_libs=True, supports_dynamic_hs=True, have_thread_sanitizer=False, libdir='/none', compiler='/none', ghc_pkg='/none', speed=1, top=src + '/testsuite',
    verbose=0, ghc_th_way_flags='').items():
    setattr(config, k, v)
# what the Makefile, or a query to the compiler, would supply
testglobals.TestConfig.__getattr__ = lambda self, k: ''
import testlib
ways = open(src + '/testsuite/config/ghc').read(); ways = ways[:ways.index('def get_compiler_info')]
class Settings(dict):
    def __missing__(self, k):
        # what the Makefile would supply for a compiler that is built here
        if k.startswith('ghc_') or k == 'windows': return ''
        raise KeyError(k)
# the names of the ways, and prof_ways and the like
testglobals.WAYS = Settings(vars(testlib)); exec(ways, {}, testglobals.WAYS)
RUN = {'compile_and_run', 'multimod_compile_and_run', 'multi_compile_and_run', 'warn_and_run'}
tests, unread, kinds = [], [], collections.Counter()

def folder(path, rel):
    text = open(path, errors='replace').read(); calls = {}
    for n in ast.walk(ast.parse(text)):
        if isinstance(n, ast.Call) and getattr(n.func, 'id', '') == 'test':
            for l in range(n.lineno, n.end_lineno + 1): calls[l] = ast.get_source_segment(text, n)
    default = TestOptions(); testglobals.default_testopts = default
    def test(name, setup, func, args):
        kind = getattr(func, '__name__', str(func)); kinds[kind] += 1
        if kind not in RUN: return
        o = TestOptions(); o.__dict__.update({k: (v.copy() if isinstance(v, (list, dict, set)) else v) for k, v in default.__dict__.items()}); why = None; o.testdir_raw = testlib.Path(rel)
        try: testlib.executeSetups(setup, name, o)
        except Exception as e: why = f'{type(e).__name__}: {e}'
        l = sys._getframe(1).f_lineno; tests.append((rel, str(name), kind, list(args), o, calls.get(l, ''), why))
    def set_defaults(f): testlib.executeSetups(f if isinstance(f, list) else [f], '', default)
    space = {k: v for k, v in testglobals.WAYS.items() if not k.startswith('__')}; space.update(test=test, setTestOpts=set_defaults, config=config, default_testopts=default)
    here = os.getcwd(); os.chdir(os.path.dirname(path))
    try: exec(compile(text, path, 'exec'), space)
    except Exception as e: unread.append(f'{rel}: {type(e).__name__}: {e}')
    os.chdir(here)
for top in ('testsuite/tests', 'libraries'):
    for path in sorted(glob.glob(f'{src}/{top}/**/*.T', recursive=True)): folder(os.path.abspath(path), os.path.relpath(os.path.dirname(path), src))

def source(d, name, kind, args):
    for n in ([re.sub(r'\.l?hs$', '', str(args[0]))] if kind.startswith('multi') else []) + [name]:
        for e in ('.hs', '.lhs'):
            if os.path.isfile(f'{src}/{d}/{n}{e}'): return n + e
def expected(d, name, suffix):
    for plat in ('-x86_64-unknown-linux', '-linux', ''):
        for ws in ('-ws-64', ''):
            if os.path.isfile(f'{src}/{d}/{name}.{suffix}{ws}{plat}'): return f'{name}.{suffix}{ws}{plat}'
D = lambda *p: lambda d, b, s, o: any(('/' + x + '/') in d + '/' for x in p)
rules = [
  ('skipped on this machine', lambda d, b, s, o: o.skip),
  ('marked as broken by GHC', lambda d, b, s, o: o.expect == 'fail'),
  ('measures speed or memory', lambda d, b, s, o: '/perf' in d or re.search(r'collect_(stats|compiler|runtime)|stats_', b)),
  ('profiling, coverage, debugging', lambda d, b, s, o: D('profiling', 'hpc', 'debugger', 'info')(d, b, s, o) or 'req_profiling' in b or 'hpc' in b),
  ('the runtime system and its options', lambda d, b, s, o: D('rts', 'gc', 'ghc-heap', 'ghc-compact', 'compact')(d, b, s, o) or '+RTS' in b or 'ghc-heap' in d or 'ghc-compact' in d),
  ('GHC itself: API, plugins, driver, GHCi', lambda d, b, s, o: D('ghc-api', 'plugins', 'driver', 'ghci', 'ghci.debugger', 'ghc-e', 'package', 'cabal', 'bytecode', 'bytecode-object', 'ghci-wrapper')(d, b, s, o) or "package ghc'" in b or re.search(r'-package ghc\b|only_ways\(\[?.?ghci|ghc_plugin', b) or (s and re.search(r'(?m)^import\s+(qualified\s+)?GHC\s*(\(|$)|^import.*GHC\.(Driver|Core|Types\.Name|Plugins|Utils\.Outputable)', s))),
  ('another platform or code generator: JavaScript, wasm, Cmm, LLVM, SIMD', lambda d, b, s, o: D('javascript', 'wasm', 'cmm', 'llvm', 'simd', 'jsffi')(d, b, s, o) or re.search(r"\.cmm|js_arch|only_ways\(\['js|simd", b)),
  ('C code or the C interface', lambda d, b, s, o: D('ffi', 'capi')(d, b, s, o) or re.search(r"\.c['\"]|req_c\b|_c\.c", b) or (s and re.search(r'foreign (export|import\s+(ccall|capi|prim|javascript)\s+(safe\s+|unsafe\s+|interruptible\s+)?"(wrapper|dynamic|&|static \w+\.h))', s))),
  ('source not found', lambda d, b, s, o: s is None)]
full = []
for d, name, kind, args, o, body, why in tests:
    f = source(d, name, kind, args); s = open(f'{src}/{d}/{f}', errors='replace').read() if f else None
    reason = next((label for label, rule in rules if rule(d, body, s, o)), 'in'); full.append([d.removeprefix('testsuite/tests/') + '/' + name, reason])
    if reason == 'in':
        flags = args[0] if kind in ('compile_and_run', 'warn_and_run') else args[1] if kind == 'multimod_compile_and_run' else ' '.join([args[2]] + [x for _, x in args[1]])
        full[-1] += [f, ' '.join(f'{o.extra_hc_opts} {flags}'.split()) or '-', str(o.exit_code), *(expected(d, name, x) or '-' for x in ('stdout', 'stderr')), 'ignored' if o.ignore_stdout else str(o.pre_cmd or '') or '-']
sys.stdout = to; print('# GHC\t9.14.2'); print('# test\tin the list, or why not\tfile\tflags\texit status\tstdout\tstderr\tremark'); [print(*r, sep='\t') for r in sorted(full)]
c = collections.Counter(r[1] for r in full); say = lambda *a: print(*a, file=sys.stderr); say(len(full), 'tests run a program; in the list', c['in']); [say('  ', n, l) for l, n in c.most_common() if l != 'in']
say('files of the driver that could not be read:', len(unread), *unread[:9]); say('setups that could not run:', sum(x[6] is not None for x in tests), sorted({x[6] for x in tests if x[6]})[:8])
say('the others, which run no program, or run it through a Makefile:', sum(n for k, n in kinds.items() if k not in RUN))
