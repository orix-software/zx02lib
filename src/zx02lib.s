;----------------------------------------------------------------------
; zx02lib : decompress a zx02 file into another file
;
; Based on the zx02 6502 decompressor (c) 2022 DMSC, MIT license :
;   https://github.com/dmsc/zx02
; and on the Orix port in https://github.com/orix-software/zx02
; (zx02_uncompress_256_buffer_fp_to_fp).
;
; C   : unsigned char __fastcall__ zx02_decompress_file(const char *src, const char *dst);
; Asm : see include/zx02lib.inc (zx02_src, zx02_dst, jsr zx02_unpack)
;
; The decompressed data is never in memory as a whole : only the last
; 256 bytes are kept (outbuf, used as a circular buffer). So the file
; must be compressed with a max offset of 256 :
;   zx02 -m 256 file file.zx2
; A file compressed with larger offsets is rejected (ZX02_ERR_OFFSET).
;
; I/O : the source is read by blocks of 256 bytes (inbuf), the output
; is written each time outbuf is full (256 bytes), then at the end.
; outbuf is not cleared after a write : it stays the window for the
; back references.
;
; No zero page is used : all the variables are in BSS.
;
; The kernel keeps 2 files open per process : both are used here.
;----------------------------------------------------------------------

.include "telestrat.inc"
.include "fcntl.inc"

.include "SDK.mac"

ZX02LIB_INTERNAL = 1
.include "zx02lib.inc"

.import popax

.export _zx02_decompress_file
.export zx02_unpack
.export zx02_src
.export zx02_dst

BUF_SIZE        = 256

;----------------------------------------------------------------------
; Variables
;----------------------------------------------------------------------
.segment "DATA"
zx02_src:       .addr   $0000       ; Ptr to the name of the compressed file
zx02_dst:       .addr   $0000       ; Ptr to the name of the file to create

.segment "BSS"
inbuf:          .res    BUF_SIZE    ; Compressed data, read by blocks
outbuf:         .res    BUF_SIZE    ; Decompressed data and window (circular)
in_fd:          .res    2
out_fd:         .res    2
in_pos:         .res    1           ; Next byte to read in inbuf
in_last:        .res    1           ; Index of the last valid byte in inbuf
in_empty:       .res    1           ; $00 : inbuf has bytes, else read a block first
out_pos:        .res    1           ; Next byte to write in outbuf
read_pos:       .res    1           ; Back reference : next byte to copy in outbuf
pntr:           .res    1           ; Last offset : not(offset - 1), low byte
bitr:           .res    1           ; Bit reservoir
saved_sp:       .res    1           ; Stack pointer at entry, to abort on error
out_open:       .res    1           ; $00 : out_fd closed
nbytes:         .res    2           ; Bytes to write
save_x:         .res    1

.segment "CODE"

;----------------------------------------------------------------------
; unsigned char __fastcall__ zx02_decompress_file(const char *src, const char *dst);
;----------------------------------------------------------------------
.proc _zx02_decompress_file
    sta     zx02_dst
    stx     zx02_dst+1
    jsr     popax
    sta     zx02_src
    stx     zx02_src+1
    jsr     zx02_unpack
    ldx     #$00
    rts
.endproc

;----------------------------------------------------------------------
; In : zx02_src, zx02_dst
; Out: A = ZX02_OK or an error code, Z=1 if ZX02_OK
;----------------------------------------------------------------------
.proc zx02_unpack
    tsx
    stx     saved_sp

    lda     #$00
    sta     out_open
    sta     out_pos
    sta     in_pos
    sta     in_last
    lda     #$01
    sta     in_empty

    ; Open the compressed file
    fopen   (zx02_src), O_RDONLY
    sta     in_fd
    stx     in_fd+1
    cmp     #$FF
    bne     @in_ok
    cpx     #$FF
    bne     @in_ok
    lda     #ZX02_ERR_OPEN
    rts

@in_ok:
    ; Replace the output file if it exists
    fopen   (zx02_dst), O_RDONLY
    cmp     #$FF
    bne     @exists
    cpx     #$FF
    beq     @create
@exists:
    sta     out_fd
    stx     out_fd+1
    fclose  (out_fd)
    unlink  (zx02_dst)

@create:
    fopen   (zx02_dst), O_CREAT|O_WRONLY
    sta     out_fd
    stx     out_fd+1
    cmp     #$FF
    bne     @out_ok
    cpx     #$FF
    bne     @out_ok
    lda     #ZX02_ERR_CREATE
    jmp     abort

@out_ok:
    lda     #$01
    sta     out_open

    ; Init values
    lda     #$80
    sta     bitr
    lda     #$FF                    ; Last offset = 1
    sta     pntr

; Decode literal: copy next N bytes from compressed file
; Elias(length)  byte[1]  byte[2]  ...  byte[N]
decode_literal:
    ldx     #$01
    jsr     get_elias

cop0:
    jsr     get_byte
    jsr     put_byte
    dex
    bne     cop0

    asl     bitr
    bcs     dzx0s_new_offset

    ; Copy from last offset (repeat N bytes from last offset)
    ; Elias(length)
    inx
    jsr     get_elias

dzx0s_copy:
    ; read_pos = out_pos - offset (pntr = not(offset - 1) = -offset)
    clc
    lda     out_pos
    adc     pntr
    sta     read_pos

cop1:
    ldy     read_pos
    inc     read_pos
    lda     outbuf,y
    jsr     put_byte
    dex
    bne     cop1

    asl     bitr
    bcc     decode_literal

; Copy from new offset (repeat N bytes from new offset)
; Elias(MSB(offset))  LSB(offset)  Elias(length-1)
dzx0s_new_offset:
    ; Read elias code for high part of offset
    inx
    jsr     get_elias
    beq     done                    ; Read a 0, signals the end

    ; Decrease and divide by 2 : high part of the offset
    dex
    txa
    lsr
    beq     @offset_ok              ; C is kept
    lda     #ZX02_ERR_OFFSET        ; Offset > 256 : not in the window
    jmp     abort

@offset_ok:
    ; Get low part of offset, a literal 7 bits
    jsr     get_byte

    ; Divide by 2
    ror
    eor     #$FF
    sta     pntr

    ; And get the copy length.
    ; Start elias reading with the bit already in carry:
    ldx     #$01
    jsr     elias_skip1

    inx
    bcc     dzx0s_copy              ; Always (C=0 from get_elias)

done:
    ; Write the last bytes
    lda     out_pos
    beq     @close
    sta     nbytes
    lda     #$00
    sta     nbytes+1
    jsr     write_block

@close:
    lda     #ZX02_OK
    jmp     abort
.endproc

;----------------------------------------------------------------------
; Read an elias-gamma interlaced code.
; In : X = 1 (or the first bits), C = first bit for elias_skip1
; Out: A = X = value (0 means 256), C = 0
;----------------------------------------------------------------------
elias_get:
    ; Read next data bit to result
    asl     bitr
    rol
    tax

get_elias:
    ; Get one bit
    asl     bitr
    bne     elias_skip1

    ; Read new bit from stream
    jsr     get_byte                ; Keeps C=1 (the bit shifted out of bitr)
    rol
    sta     bitr

elias_skip1:
    txa
    bcs     elias_get

    ; Got ending bit, stop reading
    rts

;----------------------------------------------------------------------
; Get the next byte of the compressed file
; Out: A = byte
; Keeps X and C. Modifies Y.
; Aborts with ZX02_ERR_READ at the end of the file.
;----------------------------------------------------------------------
.proc get_byte
    php
    lda     in_empty
    beq     @have

    ; Read the next block
    stx     save_x
    fread   inbuf, BUF_SIZE, 1, in_fd
    ; A/X = bytes read (0..256)
    cpx     #$00
    bne     @full
    cmp     #$00
    bne     @partial
    lda     #ZX02_ERR_READ          ; Truncated file
    jmp     abort

@full:
    lda     #$00                    ; 256 bytes : last index is 255
@partial:
    sec
    sbc     #$01
    sta     in_last
    lda     #$00
    sta     in_pos
    sta     in_empty
    ldx     save_x

@have:
    ldy     in_pos
    cpy     in_last
    bne     @not_last
    inc     in_empty                ; Read a new block next time
@not_last:
    inc     in_pos
    plp
    lda     inbuf,y
    rts
.endproc

;----------------------------------------------------------------------
; Put a byte in the output
; In : A = byte
; Keeps X. Modifies A, Y.
; Writes outbuf when it is full.
;----------------------------------------------------------------------
.proc put_byte
    ldy     out_pos
    sta     outbuf,y
    inc     out_pos
    bne     @end

    ; outbuf is full : write it, it stays the window
    lda     #<BUF_SIZE
    sta     nbytes
    lda     #>BUF_SIZE
    sta     nbytes+1
    jsr     write_block
@end:
    rts
.endproc

;----------------------------------------------------------------------
; Write 'nbytes' bytes of outbuf
; Keeps X.
; Aborts with ZX02_ERR_WRITE if the write is incomplete.
;----------------------------------------------------------------------
.proc write_block
    stx     save_x
    fwrite  outbuf, (nbytes), 1, out_fd
    cmp     nbytes
    bne     @error
    cpx     nbytes+1
    bne     @error
    ldx     save_x
    rts

@error:
    lda     #ZX02_ERR_WRITE
    jmp     abort
.endproc

;----------------------------------------------------------------------
; Close the files and return to the caller of zx02_unpack
; In : A = result
; Out: A = result, Z=1 if ZX02_OK
;----------------------------------------------------------------------
.proc abort
    ldx     saved_sp
    txs
    pha
    lda     out_open
    beq     @close_in
    fclose  (out_fd)
@close_in:
    fclose  (in_fd)
    pla
    rts
.endproc
