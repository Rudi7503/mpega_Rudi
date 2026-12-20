/* Run twice against the baseline and candidate. Capture filterbank input. */
#include "mp3_def.h"
#include <stdlib.h>

#ifdef BASELINE
typedef int32_t sample_t;
#else
typedef int16_t sample_t;
#endif

void mp3_synth_filterbank_18_ctx(MP3SynthState *state, int ch,
                                 sample_t block[18][32], int16_t *pcm)
{
    for (int t = 0; t < 18; ++t) {
        for (int sb = 0; sb < 32; ++sb) {
#ifdef BASELINE
            pcm[t*32 + sb] = (int16_t)(block[t][sb] >> 4);
#else
            pcm[t*32 + sb] = block[t][sb];
#endif
        }
    }
}

int main(int argc, char **argv)
{
#ifndef BASELINE
    mp2_init_triplets();
#endif
    static MP3SynthState synth;
    static uint8_t frame[2048];
    static int16_t pcm[2][1152];
    for (int k = 1; k < argc; ++k) {
        FILE *in = fopen(argv[k], "rb");
        if (!in) return 1;
        while (fread(frame, 1, 4, in) == 4) {
            MP3Header hdr;
            if (mp3_parse_header(frame, &hdr) || hdr.layer != 2 ||
                hdr.frame_size < 4 || hdr.frame_size > sizeof(frame)) return 2;
            size_t remaining = hdr.frame_size - 4;
            if (fread(frame + 4, 1, remaining, in) != remaining) return 3;
            for (int mono = 0; mono < hdr.channels; ++mono) {
                if (mp2_decode_frame(frame, &hdr, &synth, pcm[0], pcm[1], mono) != 1152)
                    return 4;
                int channels = mono ? 1 : hdr.channels;
                if (fwrite(pcm, sizeof(pcm[0]), channels, stdout) != channels) return 5;
            }
        }
        fclose(in);
    }
    return fflush(stdout) == 0 ? 0 : 6;
}
