/* One decoder, one live stream, one PCM buffer and one filterbank address.
   Test-only ABI. Never open the system mpega.library here. */
#define main unused_compare_main
#include "compare.c"
#undef main
#include "fixed-layout.h"
static ULONG stream_addr;

static int run(char *path, int slot, int pair, int variant, int passes, WORD *ref)
{
    enum { frames = 1149, samples = 1152 };
    ULONG entry = LP1(0x18, ULONG, select_bank, ULONG, slot*2+variant, d0, , libs[0]);
    if (!entry || (entry & 63)) return 0;
    for (int pass = -1; pass < passes; ++pass) {
        if (SetSignal(0,0) & SIGBREAKF_CTRL_C) return 0;
        MPEGA_STREAM *s = open_stream(0,path);
        if (!s) return 0;
        if (s->dec_channels != 2 || s->frequency != 44100 || s->handle != (void *)s) {
            close_stream(0,s);
            return 0;
        }
        unsigned long before[8], after[8];
        int n = 0, ok = 1;
        LONG result = 0;
        if (pass < 0) {
            /* Prime the selected kernel, checking both channels and guards. */
            for (; n < frames; ++n) {
                for (int ch = 0; ch < 2; ++ch)
                    data[0][ch][0] = data[0][ch][samples+1] = 12345;
                if (decode(0,s) != samples) { ok=0; break; }
                for (int ch = 0; ch < 2; ++ch) {
                    WORD *p = data[0][ch]+1;
                    WORD *r = ref + (n*2+ch)*samples;
                    if (p[-1] != 12345 || p[samples] != 12345) ok=0;
                    if (pair < 0) memcpy(r,p,2*samples);
                    else if (memcmp(r,p,2*samples)) ok=0;
                }
                if (!ok) break;
            }
            if (ok) result=decode(0,s);
        } else {
            unsigned long start = ticks();
            snapshot(before);
            while ((result=decode(0,s)) == samples && n <= frames) ++n;
            snapshot(after);
            unsigned long elapsed = (unsigned long)ticks()-start;
            printf("run %d %c %d %lu",pair,'A'+variant,pass,elapsed);
            for (int i=0; i<8; ++i) printf(" %lu",after[i]-before[i]);
            printf("\n");
        }
        if (pass < 0)
            printf("warm %d %c %08lx %08lx %08lx %08lx\n",pair,'A'+variant,
                   (unsigned long)entry,(unsigned long)s,
                   (unsigned long)s+offsetof(InternalStream,synth.V_delay),
                   (unsigned long)(data[0][0]+1));
        if ((ULONG)s != stream_addr && stream_addr) ok=0;
        stream_addr = (ULONG)s;
        close_stream(0,s);
        if (!ok || n != frames || result != MPEGA_ERR_EOF) return 0;
    }
    return 1;
}

int main(int argc, char **argv)
{
    if (argc != 4) return 10;
    int slot = atoi(argv[2]), count = atoi(argv[3]);
    if (slot < 0 || slot > 1 || count < 1 || count > 5) return 10;
    ctrl.layer_1_2.stereo.quality = ctrl.layer_3.stereo.quality = 2;
    ctrl.layer_1_2.mono.quality = ctrl.layer_3.mono.quality = 2;
    WORD *ref = AllocVec(1149UL*2*1152*2,0);
    if (!ref) return 10;
    libs[0] = OpenLibrary((STRPTR)"RAM:fixed.library",2);
    int ok = libs[0] && !strcmp((char *)libs[0]->lib_Node.ln_Name,"fixed.library");
    printf("input %s slot %d pairs %d\n",argv[1],slot,count);
    if (ok) ok=run(argv[1],slot,-1,0,0,ref);
    for (int pair=0; ok && pair<count; ++pair)
        for (int turn=0; ok && turn<2; ++turn)
            ok=run(argv[1],slot,pair,turn^(pair&1)^slot,3,ref);
    if (libs[0]) CloseLibrary(libs[0]);
    FreeVec(ref);
    puts(ok ? "frames=1149 diff=0 PASS" : "FAIL");
    return ok ? 0 : 10;
}
