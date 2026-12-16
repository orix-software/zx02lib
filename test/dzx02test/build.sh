#!/bin/bash
# Build the relocatable test binary (needs zx02lib.lib : run 'bpm build' in ../.. first)
set -e
cd "$(dirname "$0")"
ZX02LIB=../..
RELOC=~/.bpm/plugins/orixsdk/2023.3.0/orix-sdk-master/bin/relocbin.py3
mkdir -p build
cl65 -ttelestrat -I $ZX02LIB/src/include --start-addr 0x800 dzx02test.c $ZX02LIB/zx02lib.lib -o build/dzx02test_800
cl65 -ttelestrat -I $ZX02LIB/src/include --start-addr 0x900 dzx02test.c $ZX02LIB/zx02lib.lib -o build/dzx02test_900
# relocbin.py3 (orix-sdk 2023.3.0) truncates the relocation map one byte too short when the last
# address to relocate is at an offset multiple of 8 : the program starts with argc = 0.
# Use a fixed copy (no effect if the bug is already fixed in relocbin.py3)
sed 's|last_diff//8 + (1 if last_diff % 8 else 0)|last_diff//8 + 1|' $RELOC > build/relocbin.py3
python3 build/relocbin.py3 -o build/dzx02t -2 build/dzx02test_800 build/dzx02test_900
rm -f *.o
echo "Built build/dzx02t"
