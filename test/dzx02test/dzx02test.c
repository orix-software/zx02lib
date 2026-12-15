/* Test of zx02lib : dzx02t file.zx2 file.out [file.ret]
 * file.ret (optional) : the return code is written in it, as a decimal number
 */
#include <stdio.h>
#include <zx02lib.h>

int main(int argc, char *argv[]) {
    unsigned char ret;
    FILE *fp;

    if (argc != 3 && argc != 4) {
        printf("usage: dzx02t file.zx2 file.out [file.ret]\n");
        return 1;
    }

    ret = zx02_decompress_file(argv[1], argv[2]);
    printf("%s -> %s : %d\n", argv[1], argv[2], ret);

    if (argc == 4) {
        /* zx02_decompress_file closed its files : this one can be opened */
        fp = fopen(argv[3], "w");
        if (fp == NULL) {
            printf("can not create %s\n", argv[3]);
            return 1;
        }
        fprintf(fp, "%d", ret);
        fclose(fp);
    }
    return ret;
}
