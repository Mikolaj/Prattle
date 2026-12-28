#!/usr/bin/env python3
"""Manages the original texts of the examples: the files that list.tsv names,
those that they import or include from their repository, and what Liquid
Haskell has for libraries.

usage: python3 -I originals.py check | take CLONES

  check        compares originals/ and the clones in CLONES with the hashes
               in originals.tsv; exit status 1 if a file differs or is
               missing
  take CLONES  writes originals/ and originals.tsv again from clones at the
               commits of sources.tsv, one folder for each repository

Each file is as its author wrote it, byte for byte. The license of its
repository is beside it, and also the license of a part that has a different
one. LICENSES/ of the kit has these licenses too, each under the name of its
folder, and THIRD-PARTY.md says whose they are; `check` compares them.

A repository that states no license is not copied: originals.tsv has only the
hashes of its files, and `make.sh fetch` gets them. sources.tsv says for each
repository where it is from, at which commit, under which license, and whose
it is.
"""
import hashlib, os, shutil, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here); os.environ.setdefault('MADE', f'{here}/../made')
import gather
sources = {l.split('\t')[0]: l.split('\t') for l in open(f'{here}/sources.tsv').read().split('\n')[1:] if l}
digest = lambda f: hashlib.sha256(open(f, 'rb').read()).hexdigest()

def needed(root):
    "(repository, path) of all files"
    out = set(); rows = dict.fromkeys(tuple(l.split('\t')[2:4]) for l in open(f'{here}/list.tsv').read().split('\n')[1:] if l)
    for repo, path in rows:
        mods = gather.closure(repo, path); where = os.path.relpath(gather.places(repo, path)[1][0], f'{root}/{repo}')
        for _, f in mods + gather.assumptions(mods):
            if f.startswith(root + '/') and '/joined/' not in f: out.add(tuple(f[len(root) + 1:].split('/', 1)))
        out |= {(repo, path)} | {(repo, os.path.normpath(p)) for p in gather.pieces(repo, path)}
        for d in ('include', 'cbits'):
            for r, _, fs in os.walk(f'{root}/{repo}/{where}/{d}'): out |= {(repo, os.path.relpath(f'{r}/{f}', f'{root}/{repo}')) for f in fs}
    out |= {(r, 'LICENSE') for r in sources if sources[r][4] != 'none stated'} | {(r, f'{d}/LICENSE') for r, p in out for d in [p.rsplit('/', k)[0] for k in range(1, p.count('/') + 1)] if os.path.exists(f'{root}/{r}/{d}/LICENSE')}
    tracked = {r: set(subprocess.run(['git', '-C', f'{root}/{r}', 'ls-files'], capture_output=True, text=True, check=True).stdout.split('\n')) for r in sources}
    return sorted((r, p) for r, p in out if p in tracked[r])

def wrong():
    """what differs from originals.tsv, and each license that is missing from
    LICENSES/ or has another text there
    """
    out = []; there = set(os.listdir(f'{here}/../LICENSES'))
    for l in open(f'{here}/originals.tsv').read().split('\n')[1:]:
        if not l: continue
        repo, path, h = l.split('\t'); d = gather.folder(repo)
        if not d: continue  # not fetched: its examples have no verdict
        if not os.path.exists(f'{d}/{path}') or digest(f'{d}/{path}') != h: out.append(f'{repo}/{path} is not the file that originals.tsv names')
        if path.split('/')[-1] == 'LICENSE' and (t := os.path.basename(os.path.dirname(f'{repo}/{path}')).split('-0.')[0] + '.txt') and (t not in there or digest(f'{here}/../LICENSES/{t}') != h): out.append(f'LICENSES/{t} is not the license of {repo}/{path}')
    tracked = {f'{repo}/{path}' for repo, path, _ in (l.split('\t') for l in open(f'{here}/originals.tsv').read().split('\n')[1:] if l)}
    return out + [f'{f} is not in originals.tsv' for r, _, fs in os.walk(f'{here}/originals') for x in fs for f in [os.path.relpath(f'{r}/{x}', f'{here}/originals')] if f not in tracked]

if __name__ != '__main__': pass
elif sys.argv[1:2] == ['take']:
    root = gather.ORIGINALS = gather.CLONES = os.path.abspath(sys.argv[2]); shutil.rmtree(f'{here}/originals', ignore_errors=True); rows = []
    for repo, path in needed(root):
        rows.append(f'{repo}\t{path}\t{digest(f"{root}/{repo}/{path}")}'); to = f'{here}/originals/{repo}/{path}'
        if sources[repo][4] != 'none stated': os.makedirs(os.path.dirname(to), exist_ok=True); shutil.copyfile(f'{root}/{repo}/{path}', to)
    open(f'{here}/originals.tsv', 'w').write('repository\tfile\tsha256\n' + '\n'.join(rows) + '\n'); print(f'{len(rows)} files')
else: bad = wrong(); print('\n'.join(bad), end='\n' * bool(bad)); sys.exit(bool(bad))
