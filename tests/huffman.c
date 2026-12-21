/* Include the decoder so the test uses its actual private lookup tables. */
#include "mp3_huffman.c"

static void put_bits(uint8_t *buf, unsigned *pos, unsigned value, int width)
{
    while (width--) {
        unsigned bit = (*pos)++;
        buf[bit / 8] |= ((value >> width) & 1u) << (7 - (bit & 7));
    }
}

static int check(int t, int index, unsigned offset, unsigned signs)
{
    const MP3HuffTable *table = mp3_get_huffman_table(t);
    const MP3HuffEntry *e = &table->entries[index];
    uint8_t buf[16] = {0};
    unsigned end = offset;
    put_bits(buf, &end, e->code, e->hlen);
    int32_t ref[4] = {e->x, e->y, 0, 0};
    int count = table->is_quad ? 4 : 2;
    for (int i = 0; i < count; ++i) {
        if (table->is_quad) ref[i] = (e->x >> (3-i)) & 1;
        if (ref[i] == 15 && table->linbits) {
            unsigned extra = (1u << table->linbits) - 1;
            put_bits(buf, &end, extra, table->linbits);
            ref[i] += extra;
        }
        if (ref[i]) {
            int sign = (signs >> i) & 1;
            put_bits(buf, &end, sign, 1);
            if (sign) ref[i] = -ref[i];
        }
    }
    int32_t result[6] = {99,99,99,99,99,99};
    int32_t *dst = result + 1, *next = NULL;
    int missing = 0;
    unsigned bits;
    if (table->is_quad)
        bits = mp3_huff_c1_fast_asm(buf, offset, offset, dst, dst,
            count1_prefix[t-32], count1_values, &next);
    else
        bits = mp3_huff_big_fast_asm(buf, offset, offset, dst, dst+2, table->entries,
            g_huff_packed_lut[t], g_huff_sub_start[t], g_huff_sub_end[t],
            table->linbits, &next, &missing);
    return !missing && bits == end && next == dst+count && result[0] == 99 &&
           dst[count] == 99 && !memcmp(ref, dst, count * sizeof(*dst));
}

int main(void)
{
    int tests = 0;
    init_huff_fast_lut();
    for (int t = 1; t <= 33; ++t) {
        const MP3HuffTable *table = mp3_get_huffman_table(t);
        for (int i = 0; i < table->num_entries; ++i) {
            for (int offset = 0; offset < 8; ++offset) {
                for (int mask = 0; mask < (table->is_quad ? 16 : 4); ++mask) {
                    if (!check(t, i, offset, mask)) {
                        printf("FAIL table=%d index=%d offset=%d signs=%d\n", t, i, offset, mask);
                        return 10;
                    }
                    ++tests;
                }
            }
        }
    }
    printf("%d Huffman symbols diff=0 PASS\n", tests);
    return 0;
}
