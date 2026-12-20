/* Link only to the instrumented build made by profile.py. */
#define main compare_main
#include "compare.c"
#undef main

int main(int argc, char **argv)
{
    if (argc != 2) return 10;
    libs[0] = OpenLibrary((STRPTR)"RAM:audprof.library", 2);
    if (!libs[0]) return 10;
    int ok = 0;
    for (int pass = 0; pass < 2; ++pass) {
        MPEGA_STREAM *s = open_stream(0, argv[1]);
        if (!s) break;
        unsigned long (*totals)[8] = s->handle;
        memset(totals, 0, 7*8*sizeof(unsigned long));
        unsigned long before[8], after[8];
        snapshot(before);
        int n = 0;
        while (decode(0,s) == 1152) ++n;
        snapshot(after);
        if (pass && n > 0) {
            printf("%s %d frames\n",argv[1],n);
            for (int stage = 0; stage <= 7; ++stage) {
                printf("%d",stage);
                for (int k = 0; k < 8; ++k)
                    printf(" %lu",stage == 7 ? after[k]-before[k] : totals[stage][k]);
                printf("\n");
            }
            ok = 1;
        }
        close_stream(0,s);
    }
    CloseLibrary(libs[0]);
    return ok ? 0 : 10;
}
