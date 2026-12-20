;----------------------------------------------------------------------
; zx02lib : C entry point
; unsigned char __fastcall__ zx02_decompress_file(const char *src, const char *dst);
;----------------------------------------------------------------------

.include "zeropage.inc"
.include "zx02lib.inc"

.import popax

.export _zx02_decompress_file

.proc _zx02_decompress_file
    sta     zx02_dst
    stx     zx02_dst+1
    jsr     popax                   ; Does not modify ptr1-4
    sta     zx02_src
    stx     zx02_src+1
    jsr     zx02_unpack
    ldx     #$00
    rts
.endproc
