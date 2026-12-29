"""usage: checked/once.py FOLDER..

Replaces files with equal bytes in AnTT's caches by links to one file, to
save disk space. The caches are all folders `cache` and `cache-shown` in the
FOLDERs. Every tree has a separate cache, since two versions of a module
would displace each other in a common one, but most of what AnTT leaves there
for the modules of the kit and of its library is the same in each. make.sh
runs this script at its end over MADE.

AnTT writes a result to a temporary file and renames it, so the other links
keep the old bytes. No other file is touched: a file that a script writes
with `>` would change under all of its names. This script may run beside
other runs: a file that was written since it was read here is left as it is.
"""
import collections, hashlib, os, sys
sizes = collections.defaultdict(lambda: collections.defaultdict(list)); saved = 0
def seen(p): s = os.lstat(p); return s.st_dev, s.st_ino, s.st_size, s.st_mtime_ns
for d, _, fs in (x for top in sys.argv[1:] for x in os.walk(top)):
    if not {'cache', 'cache-shown'} & set(d.split('/')): continue
    for p in (f'{d}/{f}' for f in fs if f.endswith('.oantt')):
        try: x = seen(p); sizes[x[0], x[2]][x].append(p)
        except OSError: pass  # the file has disappeared
for files in sizes.values():
    first = {}
    # the file with the most names first
    for x, ps in sorted(files.items(), key=lambda t: -len(t[1])) if len(files) > 1 else ():
        try: b = hashlib.sha256(open(ps[0], 'rb').read()).digest()
        except OSError: continue
        if first.setdefault(b, (ps[0], x))[1] == x: continue
        saved += x[2]
        for p in ps:
            # in the form of AnTT's temporary names, since AnTT removes such a
            # file if a killed run left it
            new = f'{p}.tmp.{os.getpid()}.0'
            try:
                os.link(first[b][0], new)
                try: os.rename(new, p) if seen(p) == x and seen(new) == first[b][1] else os.remove(new)
                except OSError: os.remove(new)
            except OSError: pass  # such as when a file cannot have another link
print(f'{saved >> 20} MB in the caches of AnTT were duplicates')
