/* Run both RAM libraries through the public MPEGA vectors. */
#include <proto/exec.h>
#include <proto/dos.h>
#include <libraries/mpega.h>
#include <inline/macros.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static struct Library *libs[2];
static MPEGA_CTRL ctrl;
static WORD data[2][2][MPEGA_PCM_SIZE + 2];
extern void snapshot(unsigned long counters[8]);

static MPEGA_STREAM *open_stream(int id, char *path)
{
    return LP2(0x1e, MPEGA_STREAM *, open_stream, char *, path, a0,
               MPEGA_CTRL *, &ctrl, a1, , libs[id]);
}

static void close_stream(int id, MPEGA_STREAM *stream)
{
    LP1NR(0x24, close_stream, MPEGA_STREAM *, stream, a0, , libs[id]);
}

static LONG decode(int id, MPEGA_STREAM *stream)
{
    WORD *channels[] = {data[id][0]+1, data[id][1]+1};
    return LP2(0x2a, LONG, decode, MPEGA_STREAM *, stream, a0,
               WORD **, channels, a1, , libs[id]);
}

static long ticks(void)
{
    struct DateStamp now;
    DateStamp(&now);
    return now.ds_Days * 4320000UL + now.ds_Minute * 3000UL + now.ds_Tick;
}

static int compare(char *path, int expected, FILE *out)
{
    MPEGA_STREAM *a = open_stream(0, path);
    MPEGA_STREAM *b = open_stream(1, path);
    int ok = 0;
#ifdef ROUNDING_TEST
    unsigned long changed = 0;
#endif
    if (!a || !b || a->dec_channels != b->dec_channels) goto done;
    printf("%s layer=%d rate=%d channels=%d\n",path,a->layer,a->frequency,a->dec_channels);
    for (int f = 0; f <= expected; ++f) {
        memset(data[0], 0x55, sizeof(data[0]));
        memset(data[1], 0xaa, sizeof(data[1]));
        LONG n = decode(0,a);
        LONG m = decode(1,b);
        if (f == expected && n == MPEGA_ERR_EOF && m == n) {
#ifdef ROUNDING_TEST
            printf("frames=%d changed=%lu EOF OK\n", f, changed);
#else
            printf("frames=%d diff=0 PASS\n", f);
#endif
            ok = 1;
            break;
        }
        if (n != MPEGA_PCM_SIZE || m != n || f == expected) {
            printf("frame=%d A=%d B=%d\n",f,n,m);
            break;
        }
        for (int ch = 0; ch < a->dec_channels; ++ch) {
            WORD *left = data[0][ch]+1, *right = data[1][ch]+1;
            if (left[-1] != 0x5555 || left[n] != 0x5555 ||
                right[-1] != (WORD)0xaaaa || right[n] != (WORD)0xaaaa) goto done;
#ifdef ROUNDING_TEST
            /* Two rounding rules intentionally differ. Save A then B
               for each channel and frame for external FFmpeg comparison. */
            for (int i = 0; i < n; ++i) changed += left[i] != right[i];
            if (out && fwrite(left,sizeof(WORD),n,out) != n) goto done;
#else
            for (int i = 0; i < n; ++i) {
                if (left[i] != right[i]) {
                    printf("frame=%d ch=%d sample=%d A=%d B=%d\n",f,ch,i,left[i],right[i]);
                    goto done;
                }
            }
#endif
            if (out && fwrite(right,sizeof(WORD),n,out) != n) goto done;
        }
    }
done:
    if (a) close_stream(0,a);
    if (b) close_stream(1,b);
    return ok;
}

static int benchmark(char *path, int expected, int pairs)
{
    for (int pair = 0; pair < pairs; ++pair) {
        for (int turn = 0; turn < 2; ++turn) {
            int id = (pair & 1) ^ turn;
            for (int pass = 0; pass < 3; ++pass) {
                /* Check Ctrl-C outside the timed interval. Bound the number
                   of decodes even if a damaged stream never reports EOF. */
                if (SetSignal(0, 0) & SIGBREAKF_CTRL_C) return 0;
                MPEGA_STREAM *s = open_stream(id,path);
                if (!s) return 0;
                unsigned long before[8], after[8];
                unsigned long begin = ticks();
                snapshot(before);
                LONG n;
                int count = 0;
                while ((n = decode(id,s)) == MPEGA_PCM_SIZE && count <= expected) ++count;
                snapshot(after);
                unsigned long elapsed = (unsigned long)ticks() - begin;
                close_stream(id,s);
                if (n != MPEGA_ERR_EOF || count != expected) return 0;
                printf("ticks %d %c %d %lu\n",pair,'A'+id,pass,elapsed);
                printf("perf");
                for (int i = 0; i < 8; ++i) printf(" %lu",after[i] - before[i]);
                printf("\n");
            }
        }
    }
    return 1;
}

int main(int argc, char **argv)
{
    if (argc < 5) {
        puts("compare file frames force_mono pairs [planar_pcm]");
        return 10;
    }
    int expected = atoi(argv[2]);
    ctrl.layer_1_2.force_mono = ctrl.layer_3.force_mono = atoi(argv[3]);
    ctrl.layer_1_2.stereo.quality = ctrl.layer_1_2.mono.quality = 2;
    ctrl.layer_3.stereo.quality = ctrl.layer_3.mono.quality = 2;
#ifndef REVERSE_OPEN
    libs[0] = OpenLibrary((STRPTR)"RAM:audbase.library",2);
#endif
#ifdef RELEASE_TEST
    libs[1] = OpenLibrary((STRPTR)"RAM:mpega.library",2);
#else
    libs[1] = OpenLibrary((STRPTR)"RAM:audfast.library",2);
#endif
#ifdef REVERSE_OPEN
    libs[0] = OpenLibrary((STRPTR)"RAM:audbase.library",2);
#endif
    FILE *out = argc > 5 ? fopen(argv[5],"wb") : NULL;
    int ok = expected > 0 && libs[0] && libs[1] && libs[0] != libs[1] &&
             (argc <= 5 || out) && compare(argv[1],expected,out);
    if (out && fclose(out)) ok = 0;
    if (ok) ok = benchmark(argv[1],expected,atoi(argv[4]));
    for (int i = 0; i < 2; ++i) if (libs[i]) CloseLibrary(libs[i]);
    if (!ok) puts("FAIL");
    return ok ? 0 : 10;
}
