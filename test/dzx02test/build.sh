#!/bin/bash
# Build the relocatable test binary (needs zx02lib.lib : run 'bpm build' in ../.. first)
set -e
cd "$(dirname "$0")"
ZX02LIB=../..
RELOC=~/.bpm/plugins/orixsdk/2023.3.0/orix-sdk-master/bin/relocbin.py3
mkdir -p build
cl65 -ttelestrat -I $ZX02LIB/src/include --start-addr 0x800 dzx02test.c $ZX02LIB/zx02lib.lib -o build/dzx02test_800
cl65 -ttelestrat -I $ZX02LIB/src/include --start-addr 0x900 dzx02test.c $ZX02LIB/zx02lib.lib -o build/dzx02test_900
python3 $RELOC -o build/dzx02t -2 build/dzx02test_800 build/dzx02test_900
rm -f *.o
echo "Built build/dzx02t"
