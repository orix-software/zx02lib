#ifndef ZX02LIB_H
#define ZX02LIB_H

/*
 * zx02lib : decompress a zx02 file into another file on Orix
 *
 * Link with zx02lib.lib.
 *
 * Only the last 256 decompressed bytes are kept in memory : the file must be
 * compressed with a max offset of 256 (zx02 -m 256 file file.zx2).
 */

/* Return codes of zx02_decompress_file() */
#define ZX02_OK          0  /* File decompressed */
#define ZX02_ERR_OPEN    1  /* Can not open the compressed file */
#define ZX02_ERR_CREATE  2  /* Can not create the output file */
#define ZX02_ERR_READ    3  /* Compressed file truncated */
#define ZX02_ERR_WRITE   4  /* Write error (disk full ?) */
#define ZX02_ERR_OFFSET  5  /* Offset > 256 : compress with zx02 -m 256 */
#define ZX02_ERR_MEMORY  6  /* Out of memory */

/*
 * Decompress the zx02 file 'src' into the file 'dst'.
 *
 * src : path of the compressed file
 * dst : path of the file to create. Replaced if it exists.
 *
 * Returns ZX02_OK or an error code (see above). On error, 'dst' may be
 * incomplete.
 *
 * Opens 2 files : the caller must not have another file open
 * (the kernel allows 2 files per process).
 */
unsigned char __fastcall__ zx02_decompress_file(const char *src, const char *dst);

#endif
