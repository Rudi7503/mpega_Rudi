/* Compare the sparse path with a full, zero-padded input at every cut.
   Poison the unused tail to detect reads beyond the Huffman output. */
#include "mp3_def.h"
#include <string.h>

int main(void)
{
    GranuleInfo gi = {0};
    gi.window_switching_flag = 1;
    gi.block_type = 2;
    gi.global_gain = 182;
    for (int w = 0; w < 3; ++w) {
        gi.subblock_gain[w] = w;
        for (int b = 0; b < 12; ++b) gi.scalefac_s[b][w] = (b+w)%6;
    }
    for (int rate = 0; rate < 3; ++rate) {
        gi.sample_rate_idx = rate;
        for (int n = 0; n <= 576; ++n) {
            int32_t input[576] = {0}, ref[576], out[576];
            for (int i = 0; i < n; ++i) input[i] = i%31 - 15;
            dequantize_samples_q18(input, ref, &gi, 576);
            for (int i = n; i < 576; ++i) input[i] = 77;
            int end = dequantize_samples_q18(input, out, &gi, n);
            if (end < 0 || end > 576 || (rate == 0 && n == 348 && end != 408)) return 2;
            for (int j = end; j < 576; ++j) if (ref[j]) return 3;
            if (memcmp(ref, out, sizeof out)) {
                printf("FAIL rate=%d cut=%d\n", rate, n);
                return 1;
            }
        }
    }
    puts("short blocks: 1731 cuts diff=0 PASS");
    return 0;
}
