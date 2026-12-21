/* MPEG-1 table 0 emits 18 zero pairs. Table 1 then repeats
   01 (x=1,y=0) + sign 1, including lines beyond the old stop at 44. */
#include "mp3_def.h"
#include <string.h>

int main(void)
{
    for (int rate = 0; rate < 3; ++rate)
        for (int type = 1; type <= 3; ++type) {
            uint8_t bits[112] = {0};
            int32_t lines[576];
            GranuleInfo gi = {0};
            gi.sample_rate_idx = rate;
            gi.window_switching_flag = 1;
            gi.block_type = type;
            gi.region0_count = type == 2 ? 8 : 7;
            gi.table_select[1] = 1;
            gi.big_values = 288;
            gi.part2_3_length = 270 * 3;
            for (int i = 0; i < gi.part2_3_length; ++i)
                if (i % 3) bits[i/8] |= 128 >> (i%8);
            BitReader br = {bits, 0, gi.part2_3_length};
            memset(lines, 0x55, sizeof lines);
            if (huffman_decode_granule(&br, &gi, lines) != 576 ||
                br.bit_offset != gi.part2_3_length) return 1;
            for (int i = 0; i < 576; ++i)
                if (lines[i] != (i >= 36 && !(i & 1) ? -1 : 0)) {
                    printf("FAIL rate=%d type=%d line=%d value=%d\n",
                           rate, type, i, (int)lines[i]);
                    return 2;
                }
        }
    puts("switched blocks: 9 cases, 5184 lines diff=0 PASS");
    return 0;
}
