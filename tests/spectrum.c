/* Host probe for the generated, tag-free MPEG-1 Layer III vectors.
   Output per channel: block type, MS flag, Huffman extent, 576 Q18 lines.
   Keep the main data reservoir contiguous across frame boundaries. */
#include "mp3_def.h"
#include <string.h>

static uint8_t input[2000000], reservoir[sizeof input + 8];

int main(void)
{
    size_t size = fread(input, 1, sizeof input, stdin);
    if (!size || size == sizeof input || ferror(stdin)) return 1;
    int len = 0;
    for (int p = 0; p < (int)size; ) {
        MP3Header h;
        MP3SideInfo si = {0};
        BitStream bs;
        if (p + 4 > size || mp3_parse_header(input+p, &h) ||
            h.version != 1 || h.layer != 3 || p + h.frame_size > size) return 2;
        int off = 4 + 2 * !h.error_protection;
        if (off + h.side_info_size > h.frame_size) return 3;
        bs_init(&bs, input+p+off, h.frame_size-off);
        if (mp3_parse_side_info(&bs, &h, &si)) return 4;
        off += h.side_info_size;
        int start = len - si.main_data_begin;
        if (start < 0) return 5;
        memcpy(reservoir+len, input+p+off, h.frame_size-off);
        len += h.frame_size-off;
        p += h.frame_size;
        BitReader br = {reservoir+start, 0, (len-start)*8};
        for (int g = 0; g < 2; ++g) {
            for (int ch = 0; ch < h.channels; ++ch) {
                GranuleInfo *gi = &si.granule[g][ch];
                gi->sample_rate_idx = h.sample_rate_index;
                gi->granule_idx = g;
                memcpy(gi->scfsi_band, si.scfsi[ch], sizeof gi->scfsi_band);
                if (g) memcpy(gi->scalefac_l, si.granule[0][ch].scalefac_l,
                              sizeof gi->scalefac_l);
                int32_t q[576] = {0}, record[579];
                record[0] = gi->block_type;
                record[1] = h.channel_mode == 1 && (h.mode_extension & 2);
                record[2] = huffman_decode_granule(&br, gi, q);
                dequantize_samples_q18(q, record+3, gi, record[2]);
                if (fwrite(record, sizeof record, 1, stdout) != 1) return 6;
            }
        }
    }
    return fflush(stdout) != 0;
}
