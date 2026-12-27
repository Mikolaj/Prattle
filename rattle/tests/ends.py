# usage: ends.py FAILED PROGRAM GHC SMALL LONG ; tests the proved executable
# PROGRAM at the edges of its shell, and beside it GHC, the prototype as a
# program.
#
# SMALL and LONG are files with inputs. The right answers to them are those that
# GHC gives in a plain run. The promise of `main` is all of the right output and
# the right status, or, if a read or a write failed, the status FAILED and the
# start of the right output. The exit status is 1 if this does not hold in some
# case.
import fcntl, os, resource, subprocess, sys, time
failed, program, ghc = int(sys.argv[1]), *sys.argv[2:4]; small, long = (open(f, 'rb').read() for f in sys.argv[4:6]); bad = 0
def plain(p, i, **more): r = subprocess.run([p], input=i, stdout=subprocess.PIPE, **more); return r.stdout, r.returncode
right = {i: plain(ghc, i) for i in (small, long)}
def judge(who, case, i, got, cut):
    global bad
    (out, status), (want, code) = got, right[i]; good = (out, status) == (want, code) if not cut else status == failed and want.startswith(out)
    bad += not good; print(f'{who}: {case}: {len(i)} bytes in, {len(out)} of {len(want)} out, status {status}: {"as promised" if good else "NOT AS PROMISED"}')
def pieces(p):
    r = subprocess.Popen([p], stdin=subprocess.PIPE, stdout=subprocess.PIPE); n = len(small) // 3 + 1
    for k in range(0, len(small), n): r.stdin.write(small[k:k + n]); r.stdin.flush(); time.sleep(0.02)
    r.stdin.close(); return r.stdout.read(), r.wait()
def part(p):
    r, w = os.pipe(); fcntl.fcntl(w, fcntl.F_SETPIPE_SZ, 4096); fcntl.fcntl(w, fcntl.F_SETFL, os.O_NONBLOCK)
    status = subprocess.run([p], input=long, stdout=w).returncode; os.close(w); return open(r, 'rb').read(), status
def gone(p):
    r, w = os.pipe(); os.close(r); status = subprocess.run([p], input=small, stdout=w).returncode; os.close(w); return b'', status
def folder(p): r = subprocess.run([p], stdin=os.open('/', os.O_RDONLY), stdout=subprocess.PIPE); return r.stdout, r.returncode
for who, p in ('Rattle', program), ('GHC', ghc):
    judge(who, 'input in three pieces', small, pieces(p), False); judge(who, 'a long input', long, plain(p, long), False)
    judge(who, 'output /dev/full', small, (b'', subprocess.run([p], input=small, stdout=open('/dev/full', 'wb')).returncode), True)
    judge(who, 'output to a pipe whose reader is gone', small, gone(p), True); judge(who, 'input from a folder, which cannot be read', small, folder(p), True)
# not for GHC's program, which waits until the pipe has room and reserves a
# terabyte of addresses
judge('Rattle', 'output to a non-blocking pipe with room for 4096 bytes', long, part(program), True)
judge('Rattle', 'the long input with 768 MiB of addresses', long, plain(program, long, preexec_fn=lambda: resource.setrlimit(resource.RLIMIT_AS, (768 << 20,) * 2)), False)
sys.exit(bad != 0)
