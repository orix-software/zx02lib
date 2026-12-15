#!/bin/bash
# Generate the test files in test/data (needs python3)
#   tsmall, t512, trun, treal : must decompress to the .bin file
#   tfar  : offset 800, must return ZX02_ERR_OFFSET (5)
#   ttrunc: truncated, must return ZX02_ERR_READ (3)
set -e
cd "$(dirname "$0")"
mkdir -p data
cd data
python3 - <<'PY'
import random
random.seed(1)
words=[b'ORIX ',b'oric ',b'atmos ',b'zx02 ',b'twilighte ',b'\r\n',b'6502 ',b'telestrat ']
def text(n):
    s=bytearray()
    while len(s)<n: s+=random.choice(words)
    return bytes(s[:n])
open('t512.bin','wb').write(text(512))                # exact multiple of 256
open('trun.bin','wb').write(b'A'+b'Z'*700+text(300))  # long runs : copies of 256 bytes
open('tsmall.bin','wb').write(b'Hello Orix\n')        # < 256 bytes
blk=bytes(random.randrange(256) for _ in range(200))
open('tfar.bin','wb').write(blk+text(600)+blk)        # repeat at distance 800
PY
for f in t512 trun tsmall; do python3 ../tools/enc_zx02.py $f.bin $f.zx2 256; done
python3 ../tools/enc_zx02.py tfar.bin tfar.zx2 1024
head -c 100 t512.zx2 > ttrunc.zx2
# Real zx02 compressor output (zx02.zx2 of the zx02 project), max offset 250
cp ../ref/treal.zx2 treal.zx2
python3 ../tools/ref_dzx02.py treal.zx2 treal.bin
# Check the files with the reference decoder
for f in t512 trun tsmall; do python3 ../tools/ref_dzx02.py $f.zx2 $f.chk >/dev/null; cmp $f.bin $f.chk; rm $f.chk; done
echo "Test files in test/data"
