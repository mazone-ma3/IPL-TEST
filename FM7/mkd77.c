#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>

#define NUM_TRACKS        80      /* 40 cylinders * 2 sides */
#define SECTORS_PER_TRACK 16
#define SECTOR_SIZE       256
#define SEC_HEADER_SIZE   16
#define DISK_HEADER_SIZE  0x2B0
#define TRACK_BYTES       (SECTORS_PER_TRACK * (SEC_HEADER_SIZE + SECTOR_SIZE))
#define TOTAL_DISK_SIZE   (DISK_HEADER_SIZE + NUM_TRACKS * TRACK_BYTES)
#define MAX_PAYLOAD_SIZE  (NUM_TRACKS * SECTORS_PER_TRACK * SECTOR_SIZE)

/* リトルエンディアン書き込み用ヘルパー */
static void write_le16(uint8_t *buf, uint16_t val) {
    buf[0] = (uint8_t)(val & 0xFF);
    buf[1] = (uint8_t)((val >> 8) & 0xFF);
}

static void write_le32(uint8_t *buf, uint32_t val) {
    buf[0] = (uint8_t)(val & 0xFF);
    buf[1] = (uint8_t)((val >> 8) & 0xFF);
    buf[2] = (uint8_t)((val >> 16) & 0xFF);
    buf[3] = (uint8_t)((val >> 24) & 0xFF);
}

static size_t load_file(const char *path, uint8_t *dest, size_t max_len) {
    FILE *fp = fopen(path, "rb");
    if (!fp) {
        perror(path);
        exit(EXIT_FAILURE);
    }
    size_t n = fread(dest, 1, max_len, fp);
    fclose(fp);
    return n;
}

int main(int argc, char *argv[]) {
    if (argc != 4) {
        fprintf(stderr, "Usage: %s <boot.bin> <main.bin> <out.d77>\n", argv[0]);
        return EXIT_FAILURE;
    }

    uint8_t *payload = calloc(1, MAX_PAYLOAD_SIZE);
    if (!payload) {
        perror("calloc");
        return EXIT_FAILURE;
    }

    /* Sector 1 (offset 0) に boot.bin, Sector 2 (offset 256) 以降に main.bin を配置 */
    load_file(argv[1], payload, SECTOR_SIZE);
    load_file(argv[2], payload + SECTOR_SIZE, MAX_PAYLOAD_SIZE - SECTOR_SIZE);

    /* D77 ディスクヘッダ (0x2B0 bytes) の構築 */
    uint8_t disk_header[DISK_HEADER_SIZE];
    memset(disk_header, 0, sizeof(disk_header));
    memcpy(disk_header, "CUSTOM_BOOT", 11);
    disk_header[0x1A] = 0x00; /* 0x00 = ライトプロテクトなし */
    disk_header[0x1B] = 0x00; /* 0x00 = 2D */
    write_le32(&disk_header[0x1C], TOTAL_DISK_SIZE);

    for (uint32_t t = 0; t < NUM_TRACKS; t++) {
        write_le32(&disk_header[0x20 + t * 4], DISK_HEADER_SIZE + t * TRACK_BYTES);
    }

    FILE *out = fopen(argv[3], "wb");
    if (!out) {
        perror(argv[3]);
        free(payload);
        return EXIT_FAILURE;
    }

    fwrite(disk_header, 1, DISK_HEADER_SIZE, out);

    /* 全トラック・全セクタの書き出し */
    size_t payload_offset = 0;
    for (uint8_t t = 0; t < NUM_TRACKS; t++) {
        uint8_t c = t / 2;
        uint8_t h = t % 2;

        for (uint8_t r = 1; r <= SECTORS_PER_TRACK; r++) {
            uint8_t sec_header[SEC_HEADER_SIZE];
            memset(sec_header, 0, sizeof(sec_header));
            sec_header[0] = c;    /* C: シリンダ番号 */
            sec_header[1] = h;    /* H: サイド番号 */
            sec_header[2] = r;    /* R: セクタ番号 (1..16) */
            sec_header[3] = 0x01; /* N: セクタ長コード (1 = 256 bytes) */
            write_le16(&sec_header[0x04], SECTORS_PER_TRACK);
            write_le16(&sec_header[0x0E], SECTOR_SIZE);

            fwrite(sec_header, 1, SEC_HEADER_SIZE, out);
            fwrite(payload + payload_offset, 1, SECTOR_SIZE, out);
            payload_offset += SECTOR_SIZE;
        }
    }

    fclose(out);
    free(payload);
    printf("Created %s (%u bytes)\n", argv[3], TOTAL_DISK_SIZE);
    return EXIT_SUCCESS;
}
