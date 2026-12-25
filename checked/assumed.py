#!/usr/bin/env python3
"""Reads the output of `antt report` on a project that was checked with an empty
cache or without one, for prove.sh. It ends with 1, and names the culprit, if
something is an axiom, has a hole, is refused or was taken on trust, or if
a file of SRC was not checked. AnTT accepts an axiom that the project file
allows; here none is allowed. It prints how much was checked.

usage: checked/assumed.py REPORT.json SRC
"""
import glob, json, os, sys

report, src = sys.argv[1:3]; bad = []
try: d = json.load(open(report))
except ValueError: print('NO REPORT: AnTT ended without one'); sys.exit(1)
trust, modules = d['trust'], {os.path.realpath(m['file']): m for m in d['modules'] if m.get('file')}
if d['verdict'] != 'accepted': bad.append(f'the verdict is {d["verdict"]}')
# `assumed` has the axioms, and the names that have only a type because their
# definition has a hole; `axioms` has the axioms that something checked declares
# or depends on, also those of the libraries
bad += [f'{x} is assumed, not proved' for x in trust['assumed']] + [f'{x} is an axiom' for x in d.get('axioms', []) if x not in trust['assumed']]
bad += [f'{k}: {str(trust[k])[:200]}' for k in ('elaboration_from_cache', 'on_trust_by_module', 'plugins', 'interfaces', 'cached_with_natives', 'native_warnings') if trust.get(k)]
# the results of a native extension are trusted: only that for numbers is
# allowed
if trust['native_extensions'] != ['nat']: bad.append(f'native extensions: {trust["native_extensions"]}')
for f in sorted(glob.glob(f'{src}/**/*.antt', recursive=True)):
    m = modules.get(os.path.realpath(f))
    if m is None or m['verdict'] != 'accepted' or not m['kernel_checked']:
        why = 'not checked, since Lib.antt does not name it' if m is None else m['verdict']; name = os.path.basename(f)
        bad.append(f'{name}: {why}' + ('; NO CASE that AnTT accepts, at which all premises of this theorem hold at once: if there is one, write its values into cases.list' if name.startswith('Case') and name != 'Cases.antt' else ''))
for x in bad: print('ASSUMED OR NOT CHECKED: ' + x)
print(f'{d["sums"]["admitted"]} declaration(s) admitted, {d["sums"]["not_admitted"]} not, in {d["sums"]["modules"]} modules; ' + ('nothing assumed' if not bad else f'{len(bad)} fault(s)'))
sys.exit(1 if bad else 0)
