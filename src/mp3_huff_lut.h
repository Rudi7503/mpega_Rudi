#ifndef MP3_HUFF_LUT_H
#define MP3_HUFF_LUT_H

#include <stdint.h>

/* The assembly lookup uses the same prefix width. A packed entry uses
   four length bits, four x bits and four y bits. Only 0xffff is a miss. */
enum { HUFF_BITS = 9, HUFF_SIZE = 1 << HUFF_BITS };
static int16_t g_huff_lut[34][HUFF_SIZE];
static int16_t g_huff_packed_lut[34][HUFF_SIZE];
static uint16_t g_huff_sub_start[34][HUFF_SIZE], g_huff_sub_end[34][HUFF_SIZE];
static int g_huff_lut_ready = 0;

static void init_huff_fast_lut(void)
{
    if (g_huff_lut_ready) return;
    for (int t = 0; t < 34; t++) {
        const MP3HuffTable *tbl = mp3_get_huffman_table(t);
        for (int i = 0; i < HUFF_SIZE; i++) {
            g_huff_lut[t][i] = -1;
            g_huff_packed_lut[t][i] = -1;
            g_huff_sub_start[t][i] = 0xFFFF;
            g_huff_sub_end[t][i] = 0;
        }
        if (!tbl || !tbl->entries) continue;
        for (int idx = 0; idx < (int)tbl->num_entries; idx++) {
            int hlen = tbl->entries[idx].hlen;
            uint32_t code = tbl->entries[idx].code;
            if (hlen == 0) continue;
            if (hlen <= HUFF_BITS) {
                int sh = HUFF_BITS - hlen;
                int base = (int)(code << sh);
                int cnt = 1 << sh;
                int16_t packed = (int16_t)((hlen << 12) | ((tbl->entries[idx].x & 15) << 8) | ((tbl->entries[idx].y & 15) << 4));
                for (int c = 0; c < cnt; c++) {
                    g_huff_lut[t][base + c] = (int16_t)idx;
                    g_huff_packed_lut[t][base + c] = packed;
                }
            } else {
                int p = (int)(code >> (hlen - HUFF_BITS));
                if ((uint16_t)idx < g_huff_sub_start[t][p]) {
                    g_huff_sub_start[t][p] = (uint16_t)idx;
                }
                if ((uint16_t)(idx + 1) > g_huff_sub_end[t][p]) {
                    g_huff_sub_end[t][p] = (uint16_t)(idx + 1);
                }
            }
        }
    }
    g_huff_lut_ready = 1;
}

static inline uint32_t load_be32_at(const uint8_t *buf, uint32_t bit_off, uint32_t end_bit)
{
    uint32_t byte_off = bit_off >> 3;
    uint32_t end_byte = (end_bit + 7) >> 3;
    uint32_t val = 0;

    if (byte_off + 4 <= end_byte) {
        val = ((uint32_t)buf[byte_off] << 24) |
              ((uint32_t)buf[byte_off + 1] << 16) |
              ((uint32_t)buf[byte_off + 2] << 8) |
              (uint32_t)buf[byte_off + 3];
    } else {
        for (int i = 0; i < 4; i++) {
            val <<= 8;
            if (byte_off + i < end_byte) {
                val |= buf[byte_off + i];
            }
        }
    }

    return val << (bit_off & 7);
}

#endif /* MP3_HUFF_LUT_H */