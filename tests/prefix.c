/* Enumerate the complete lookup domain, including unused suffix bits.
   The oracle searches codewords directly and consumes one sign at a time. */
#include <stdio.h>
#include "mp3_huffman.c"

int main(void)
{
    unsigned pairs = 0, escapes = 0, misses = 0, quads = 0;
    init_huff_fast_lut();
    for (int t = 0; t < 34; ++t) {
        const MP3HuffTable *table = mp3_get_huffman_table(t);
        unsigned width = t < 32 ? 9 : 10;
        for (unsigned p = 0; p < (1u << width); ++p) {
            const MP3HuffEntry *e = NULL;
            for (int k = 0; k < table->num_entries; ++k) {
                const MP3HuffEntry *v = table->entries + k;
                if (v->hlen && v->hlen <= width && p >> (width-v->hlen) == v->code) {
                    e = v;
                    break;
                }
            }
            if (t >= 32) {
                unsigned entry = count1_prefix[t-32][p];
                if (!e || entry / 16 >= 81) return 1;
                unsigned used = e->hlen;
                for (int j = 0; j < 4; ++j) {
                    int value = 0;
                    if (e->x & (8 >> j)) {
                        if (++used > width) return 2;
                        value = (p >> (width-used)) & 1 ? -1 : 1;
                    }
                    if (count1_values[entry / 16][j] != value) return 3;
                }
                if (used != (entry & 15)) return 4;
                ++quads;
                continue;
            }
            unsigned entry = (uint16_t)g_huff_packed_lut[t][p];
            if (!e) {
                if (entry != 65535) return 5;
                ++misses;
            } else if (!(entry & 15)) {
                if (entry != (unsigned)(e->hlen*4096 + e->x*256 + e->y*16)) return 6;
                ++escapes;
            } else {
                unsigned used = e->hlen;
                int xy[] = {e->x, e->y};
                for (int j = 0; j < 2; ++j) {
                    if (!xy[j]) continue;
                    if ((xy[j] == 15 && table->linbits) || ++used > width) return 7;
                    if ((p >> (width-used)) & 1) xy[j] = -xy[j];
                }
                if (used != (entry & 15) || xy[0] != (int8_t)(entry >> 8)
                        || xy[1] != ((int8_t)entry >> 4)) return 8;
                ++pairs;
            }
        }
    }
    printf("signed=%u fallback=%u subtable_or_empty=%u count1=%u diff=0 PASS\n",
           pairs, escapes, misses, quads);
    return 0;
}
