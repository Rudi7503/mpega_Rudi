/* Host-only check of every code, alignment and truncated ending. */
#include <stdio.h>
#include "mp2_decode.c"
int main(void)
{
    mp2_init_triplets();
    int cases = 0;
    for (unsigned code = 0; code < 512; ++code)
        for (int skip = 0; skip < 16; ++skip)
            for (int size = 0; size <= 4; ++size) {
                unsigned v = code << (23 - skip);
                uint8_t bytes[] = {v >> 24, v >> 16, v >> 8, v};
                MP2BitReader a, b;
                mp2_br_init(&a, bytes, size);
                if (skip) mp2_br_read(&a, skip);
                b = a;
                unsigned idx = mp2_br_read(&a, 9);
                if (size == 4 && idx != code) return 1;
                for (int i = 0; i < 3; ++i)
                    if (group_table[3][idx][i] != (int)mp2_br_read(&b, 3) - 3)
                        return 2;
                if (a.buf != b.buf || a.ptr != b.ptr || a.bits != b.bits) return 3;
                ++cases;
            }
    printf("q3 codes=512 offsets=16 sizes=5 cases=%d diff=0 PASS\n", cases);
    return 0;
}
