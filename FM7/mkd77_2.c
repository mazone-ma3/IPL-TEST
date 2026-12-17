#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>

#define SECTORS_PER_TRACK 16
#define SECTOR_SIZE       256
#define SEC_HEADER_SIZE   16
#define DISK_HEADER_SIZE  0x2B0
#define TRACK_BYTES       (SECTORS_PER_TRACK * (SEC_HEADER_SIZE + SECTOR_SIZE))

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
    if (argc < 4 || argc > 5) {
        fprintf(stderr, "Usage: %s [-2d|-2dd] <boot.bin> <main.bin> <out.d77>\n", argv[0]);
        return EXIT_FAILURE;
    }

    int is_2dd = 1; /* デフォルト 2DD */
    int arg_idx = 1;

    if (argc == 5) {
        if (strcmp(argv[1], "-2d") == 0) {
            is_2dd = 0;
        } else if (strcmp(argv[1], "-2dd") == 0) {
            is_2dd = 1;
        } else {
            fprintf(stderr, "Unknown option: %s\n", argv[1]);
            return EXIT_FAILURE;
        }
        arg_idx = 2;
    }

    const uint32_t num_tracks = is_2dd ? 160 : 80; /* 2DD: 80cyl*2, 2D: 40cyl*2 */
    const uint8_t  media_type = is_2dd ? 0x10 : 0x00; /* 0x10 = 2DD, 0x00 = 2D */
    const uint32_t total_disk_size = DISK_HEADER_SIZE + num_tracks * TRACK_BYTES;
    const size_t   max_payload_size = num_tracks * SECTORS_PER_TRACK * SECTOR_SIZE;

    uint8_t *payload = calloc(1, max_payload_size);
    if (!payload) {
        perror("calloc");
        return EXIT_FAILURE;
    }

    /* Sector 1 に boot.bin, Sector 2 以降に main.bin を配置 */
    load_file(argv[arg_idx], payload, SECTOR_SIZE);
    load_file(argv[arg_idx + 1], payload + SECTOR_SIZE, max_payload_size - SECTOR_SIZE);

    /* D77 ディスクヘッダ (0x2B0 bytes) */
    uint8_t disk_header[DISK_HEADER_SIZE];
    memset(disk_header, 0, sizeof(disk_header));
    memcpy(disk_header, "CUSTOM_BOOT", 11);
    disk_header[0x1A] = 0x00;       /* ライトプロテクトなし */
    disk_header[0x1B] = media_type; /* 0x00 = 2D, 0x10 = 2DD */
    write_le32(&disk_header[0x1C], total_disk_size);

    for (uint32_t t = 0; t < num_tracks; t++) {
        write_le32(&disk_header[0x20 + t * 4], DISK_HEADER_SIZE + t * TRACK_BYTES);
    }

    FILE *out = fopen(argv[arg_idx + 2], "wb");
    if (!out) {
        perror(argv[arg_idx + 2]);
        free(payload);
        return EXIT_FAILURE;
    }

    fwrite(disk_header, 1, DISK_HEADER_SIZE, out);

    /* 全トラック・全セクタ書き出し */
    size_t payload_offset = 0;
    for (uint8_t t = 0; t < num_tracks; t++) {
        uint8_t c = t / 2; /* 2DDの場合 0?79 */
        uint8_t h = t % 2; /* 0 or 1 */

        for (uint8_t r = 1; r <= SECTORS_PER_TRACK; r++) {
            uint8_t sec_header[SEC_HEADER_SIZE];
            memset(sec_header, 0, sizeof(sec_header));
            sec_header[0] = c;    /* C */
            sec_header[1] = h;    /* H */
            sec_header[2] = r;    /* R (1..16) */
            sec_header[3] = 0x01; /* N (1 = 256 bytes) */
            write_le16(&sec_header[0x04], SECTORS_PER_TRACK);
            write_le16(&sec_header[0x0E], SECTOR_SIZE);

            fwrite(sec_header, 1, SEC_HEADER_SIZE, out);
            fwrite(payload + payload_offset, 1, SECTOR_SIZE, out);
            payload_offset += SECTOR_SIZE;
        }
    }

    fclose(out);
    free(payload);
    printf("Created %s [%s] (%u bytes)\n",
           argv[arg_idx + 2], is_2dd ? "2DD" : "2D", total_disk_size);
    return EXIT_SUCCESS;
}
