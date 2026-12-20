;----------------------------------------------------------------------
; zx02lib : decompress a zx02 file into another file on Orix
;
; Assembly usage:
;       lda     #<src_name
;       sta     zx02_src
;       lda     #>src_name
;       sta     zx02_src+1
;       lda     #<dst_name
;       sta     zx02_dst
;       lda     #>dst_name
;       sta     zx02_dst+1
;       jsr     zx02_unpack
;       ; A = ZX02_OK or error code, Z=1 if ZX02_OK
;
; The file must be compressed with a max offset of 256 :
;       zx02 -m 256 file file.zx2
; zx02_unpack opens 2 files : no other file must be open.
;----------------------------------------------------------------------

.ifndef ZX02LIB_INC
ZX02LIB_INC = 1

.ifndef ZX02LIB_INTERNAL
    .import zx02_unpack
.endif

; The library can be in a ROM. It allocates 512 bytes (XMALLOC) and frees them.
; Modify : sreg, regsave, ptr1-4 and tmp1-4 of cc65. c_sp and regbank are kept.
.globalzp ptr1, ptr2                ; cc65
zx02_src        := ptr1
zx02_dst        := ptr2

; Return codes
ZX02_OK          = 0    ; File decompressed
ZX02_ERR_OPEN    = 1    ; Can not open the compressed file
ZX02_ERR_CREATE  = 2    ; Can not create the output file
ZX02_ERR_READ    = 3    ; Compressed file truncated
ZX02_ERR_WRITE   = 4    ; Write error (disk full ?)
ZX02_ERR_OFFSET  = 5    ; Offset > 256 : compress with zx02 -m 256
ZX02_ERR_MEMORY  = 6    ; Out of memory

.endif
