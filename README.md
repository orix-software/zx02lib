# zx02lib

Library for Orix (Oric Atmos + Twilighte board, Telestrat) : decompress a zx02 file
into another file, from C or assembly.

Based on the zx02 6502 decompressor (DMSC, MIT license) : https://github.com/dmsc/zx02
and on the Orix port in the zx02 project (`zx02_uncompress_256_buffer_fp_to_fp`) :
https://github.com/orix-software/zx02

## Compress the file (on the PC)

Only the last 256 decompressed bytes are kept in memory, so the max offset must be 256 :

```bash
zx02 -m 256 file file.zx2
```

A file compressed without `-m 256` returns `ZX02_ERR_OFFSET` as soon as it uses an offset
greater than 256.

## C

```c
#include <zx02lib.h>

unsigned char ret;

ret = zx02_decompress_file("/home/file.zx2", "/home/file");
```

Link with `zx02lib.lib` : `cl65 -ttelestrat -I zx02lib/src/include prog.c zx02lib.lib`.

| Return            | Value | Meaning                                           |
| ----------------- | ----- | ------------------------------------------------- |
| `ZX02_OK`         | 0     | File decompressed                                 |
| `ZX02_ERR_OPEN`   | 1     | Can not open the compressed file                  |
| `ZX02_ERR_CREATE` | 2     | Can not create the output file                    |
| `ZX02_ERR_READ`   | 3     | Compressed file truncated                         |
| `ZX02_ERR_WRITE`  | 4     | Write error (disk full ?)                         |
| `ZX02_ERR_OFFSET` | 5     | Offset greater than 256 : compress with `-m 256`  |
| `ZX02_ERR_MEMORY` | 6     | Not enough memory                                 |

The output file is replaced if it exists. On error, it may be incomplete.

## Assembly

```asm
.include "zx02lib.inc"

    lda     #<src_name
    sta     zx02_src
    lda     #>src_name
    sta     zx02_src+1
    lda     #<dst_name
    sta     zx02_dst
    lda     #>dst_name
    sta     zx02_dst+1
    jsr     zx02_unpack         ; A = result, Z=1 if ZX02_OK
```

## Limits

- Max offset 256 (see above).
- Opens 2 files at the same time : the caller must not have another file open
  (the kernel allows 2 files per process).
- Kernel 2024.1 : only one call per program. `XCLOSE` does not free the second file, so the next
  calls return `ZX02_ERR_CREATE`. Fixed in the kernel sources in November 2025 (after the 2025-07
  alpha) : no limit with this fix.
- Since the version 2027.1, no `DATA` and no `BSS` : it can be linked in a ROM. 512 bytes (input buffer
  and output window) are allocated with `XMALLOC` during the call, and the variables are in the zero
  page of cc65 (`sreg`, `regsave`, `ptr1` to `ptr4`, `tmp1` to `tmp4` are modified).

## How it works

- Same decoding as the 6502 decompressor of DMSC, but the bytes come from a file and go to a file.
- The compressed file is read by blocks of 256 bytes.
- The output buffer (256 bytes) is also the window for the back references : it is written
  to the file each time it is full, and not cleared, then the last bytes are written at the end.
- On error, the stack pointer saved at the entry is restored, the files are closed and the
  error code is returned.

## Build

```bash
bpm build                     # zx02lib.lib, build/usr/share/zx02lib/<version>/zx02lib.lib
test/dzx02test/build.sh       # test binary : dzx02t file.zx2 file.out
```

## Tests

```bash
bpm build
bash test/dzx02test/build.sh                     # test/dzx02test/build/dzx02t
bash test/make_data.sh                           # test/data : .zx2 files and the expected .bin
bash test/run_oricutron.sh <oricutron folder>    # runs the tests in Oricutron and checks them
```

`run_oricutron.sh` starts Oricutron in the background, waits for the end of the tests
(`ZX02T/DONE`, 120 s max), stops it and checks the decompressed files and the return codes.
The exit code is 1 if a test failed. `test/sdcard.sh` does the work on the sdcard
(`prepare`, `wait`, `check`) : `/etc/autoboot` is saved and restored, the test files are removed.

- The CH376 emulation opens the names given by the kernel, in upper case : on Linux the files
  of the sdcard are in upper case.
- A command line is limited to 37 chars : the tests use short names and run from `/ZX02T`.

The GitHub action runs these tests after `bpm build`, in Oricutron with the ROMs of
https://github.com/orix-software/docker-unit-test.

`test/tools/enc_zx02.py` is a small greedy zx02 encoder (to make test files with a given
window), `test/tools/ref_dzx02.py` a reference decoder in Python, with the same logic as the
library. `test/ref/treal.zx2` is the output of the real zx02 compressor.
