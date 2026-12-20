/* Stereo playback through the public library, with bounded duration. */
#define main compare_main
#include "compare.c"
#undef main
#include "mp3_def.h"

static int16_t stereo[2 * MPEGA_PCM_SIZE];

int main(int argc, char **argv)
{
    if (argc != 3) return 10;
    int limit = atoi(argv[2]);
    libs[0] = OpenLibrary((STRPTR)"RAM:mpega.library", 2);
    if (!libs[0]) {
        puts("Cannot open RAM:mpega.library");
        return 10;
    }
    MPEGA_STREAM *s = open_stream(0, argv[1]);
    int frames = 0;
    if (s) printf("%s %d channels at %d Hz\n",libs[0]->lib_IdString,s->dec_channels,s->frequency);
    if (s && s->dec_channels == 2 && s->frequency == 44100 &&
        arne_audio_init(44100, 2) == 0) {
        unsigned long start = ticks();
        while (frames < limit && decode(0,s) == 1152) {
            for (int i = 0; i < 1152; ++i) {
                stereo[2*i] = data[0][0][i+1];
                stereo[2*i+1] = data[0][1][i+1];
            }
            arne_audio_play_frame(stereo,1152);
            ++frames;
        }
        arne_audio_close();
        printf("Arne layer=%d frames=%d ticks=%lu\n", s->layer, frames,
               (unsigned long)ticks() - start);
    } else puts("Stream or Arne initialization failed");
    if (s) close_stream(0,s);
    CloseLibrary(libs[0]);
    return frames == limit && frames > 0 ? 0 : 10;
}
