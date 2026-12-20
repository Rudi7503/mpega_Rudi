/* Host test. Include the implementation to exercise the exact inline helpers. */
#include <stdio.h>
#include "mp2_decode.c"

int main(void)
{
    unsigned long count = 0;
    int64_t peak = 0;
    mp2_init_triplets();
    for (int q = 1; q <= 17; ++q) {
        int levels = mp2_nlevels[q];
        int grouped = mp2_grouped[q];
        for (int code = 0; code < (1 << mp2_bits[q]); ++code) {
            int raw = code;
            for (int j = 0; j < (grouped ? 3 : 1); ++j) {
                int value = grouped && j < 2 ? raw % levels : raw;
                raw /= levels;
                int centered = grouped ? group_table[q][code][j] : code - (levels >> 1);
                for (int i = 0; i < 64; ++i) {
                    uint32_t scale = ((uint64_t)mp2_sf_q16[i] * mp2_inv_n_q30[q]) >> 16;
                    int64_t product = (int64_t)centered * scale;
                    int64_t magnitude = product < 0 ? -product : product;
                    if (magnitude > peak) peak = magnitude;
                    if (magnitude > INT32_MAX || scale > INT32_MAX) return 1;
                    int64_t old = ((int64_t)(2*value+1-levels) * scale) >> 14;
                    if (old != mp2_dequant(centered,scale)) return 2;
                    ++count;
                }
            }
        }
    }
    uint8_t input[65];
    for (int i = 0; i < 65; ++i) input[i] = (uint8_t)(i*149+57);
    for (int len = 0; len <= 65; ++len) {
        for (int step = 1; step <= 16; ++step) {
            MP2BitReader br;
            mp2_br_init(&br,input,len);
            int bit = 0;
            for (int i = 0; i < 96; ++i) {
                int n = 1 + ((i*step+step-1) & 15);
                unsigned expected = 0;
                for (int j = 0; j < n; ++j, ++bit) {
                    expected <<= 1;
                    if (bit < len*8) expected |= (input[bit/8] >> (7-bit%8)) & 1;
                }
                if (mp2_br_read(&br,n) != expected || br.ptr > br.end) return 3;
            }
        }
    }
    printf("MP2 products=%lu peak=%lld reads=%d diff=0 PASS\n",
           count,(long long)peak,66*16*96);
    return 0;
}
