#include <stdint.h>
#include <stdio.h>
#include <string.h>

extern void mp3_dequant_long_all_asm(const int32_t *, int32_t *, const int *,
    const int *, const int *, int, int, int, int, const uint32_t *);

static int32_t input[576], actual[578], reference[578];
static int bands[23], scales[23];
static const uint32_t powers[] = {0,4096};

int main(void)
{
    for (int i = 0; i <= 22; ++i) bands[i] = i * 576 / 22;
    for (int i = 0; i < 576; ++i) input[i] = i % 3 - 1;
    for (int end = 0; end <= 576; ++end) {
        memset(actual, 0x55, sizeof(actual));
        memset(reference, 0x55, sizeof(reference));
        /* qexp=72 gives exactly 1.0 in Q18 for |input|=1. */
        for (int i = 0; i < 576; ++i)
            reference[i+1] = i < end ? input[i] * 262144 : 0;
        mp3_dequant_long_all_asm(input, actual+1, bands, scales, scales,
                                 72, 1, 0, end, powers);
        for (int i = 0; i < 578; ++i) {
            if (actual[i] != reference[i]) {
                printf("FAIL end=%d index=%d\n", end, i);
                return 10;
            }
        }
    }
    puts("577 tails including guards diff=0 PASS");
    return 0;
}
