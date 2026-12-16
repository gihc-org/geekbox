/*
 * crc32_rk_host.c — beregn Rockchips crc32_rk over et filområde.
 *
 * Bruges af repack_rkfw.py til det 4-byte CRC-felt sidst i RKAF-området.
 * Polynomiet er 0x04C10DB7 (ikke standard-CRC32's 0x04C11DB7).
 *
 * Brug: crc32_rk_host <fil> <start> <længde>
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static uint32_t crc_table[256];

static void init_table(void)
{
    for (uint32_t i = 0; i < 256; i++) {
        uint32_t c = i << 24;
        for (int bit = 0; bit < 8; bit++)
            c = (c & 0x80000000u) ? (c << 1) ^ 0x04C10DB7u : (c << 1);
        crc_table[i] = c;
    }
}

int main(int argc, char **argv)
{
    if (argc != 4) {
        fprintf(stderr, "brug: %s <fil> <start> <længde>\n", argv[0]);
        return 2;
    }

    const unsigned long long start = strtoull(argv[2], NULL, 0);
    const unsigned long long length = strtoull(argv[3], NULL, 0);
    FILE *f = fopen(argv[1], "rb");
    if (!f) {
        perror(argv[1]);
        return 3;
    }
    if (fseeko(f, (off_t)start, SEEK_SET) != 0) {
        perror("fseeko");
        fclose(f);
        return 4;
    }

    init_table();
    unsigned char buf[1024 * 1024];
    unsigned long long left = length;
    uint32_t crc = 0;
    while (left > 0) {
        size_t n = left < sizeof(buf) ? (size_t)left : sizeof(buf);
        if (fread(buf, 1, n, f) != n) {
            fprintf(stderr, "uventet EOF\n");
            fclose(f);
            return 5;
        }
        for (size_t i = 0; i < n; i++)
            crc = crc_table[((crc >> 24) ^ buf[i]) & 0xff] ^ (crc << 8);
        left -= n;
    }
    fclose(f);
    printf("%08x\n", crc);
    return 0;
}
