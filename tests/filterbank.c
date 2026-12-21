/* Scalar oracle for the planar AMMX path. Wide window sum, no intermediate clipping. */
#include <stdint.h>
#include <stdio.h>
#include "mp3_window.h"

typedef int16_t W;
extern void mp3_filterbank_18_ammx(W *, W *, int *, const W *, W *, int, W *);
static W input[576], coeff[384], ring[1024], pcm[576];
static W storage[1026 + 3] __attribute__((aligned(8))), out[1154];
static uint32_t seed = 41;

static W sample(void)
{
    seed = seed * 1664525u + 1013904223u;
    return (W)(seed >> 16);
}

static void reference(int pos, int stride)
{
    for (int t = 0; t < 18; ++t) {
        W *x = input + 32*t, even[16], v[32], y[32] = {0};
        for (int i = 0; i < 16; ++i) {
            even[i] = x[i] + x[31-i];
            v[16+i] = x[i] - x[31-i];
        }
        for (int i = 0; i < 8; ++i) {
            v[i] = even[i] + even[15-i];
            v[8+i] = even[i] - even[15-i];
        }
        int k = 0;
        for (int i = 0; i < 32; ++i) {
            int width = i < 16 ? 8 : 16;
            int base = i < 8 ? 0 : i < 16 ? 2 : 1;
            for (int j = 0; j < width; ++j)
                y[base+j*(32/width)] += ((v[i] * coeff[k++]) >> 16) * ((i & 1) ? -1 : 1);
        }
        pos = (pos + 960) & 1023;
        W *r = ring + pos;
        for (int j = 0; j < 16; ++j) {
            r[j] = y[16+j];
            r[32-j] = -r[j];
            r[48+j] = y[j];
            r[48-j] = y[j];
        }
        r[16] = 0;
        for (int j = 0; j < 32; ++j) {
            /* Inverse mapping: logical tap -> physical block. */
            static const unsigned slot[16] = {10,11,12,13,14,15,0,1,2,3,4,5,6,7,8,9};
            int32_t sum = 0;
            for (int i = 0; i < 16; ++i) {
                int idx = (pos + 64*i + 32*(i&1) + j) & 1023;
                int term = (ring[idx] * window_ammx[32*slot[i]+j]) >> 16;
                if (i >= 6 && i <= 9) term *= 4;
                sum += (i&2) ? -term : term;
            }
            int value = sum * 16;
            int ceiling = stride == 1 ? 32752 : 32767;
            pcm[32*t+j] = value < -32768 ? -32768 : value > ceiling ? ceiling : value;
        }
    }
}

/* actual[1] begins the ring. Both adjacent guard words must survive. */
static int check_offset(W *actual)
{
    seed = 41;  /* repeat the same vectors at each alignment */
    actual[0] = actual[1025] = 12345;
    for (int n = 0; n < 128; ++n) {
        int stride = 1 + (n / 64);
        for (int i = 0; i < 1154; ++i) out[i] = 12345;
        int start = (n%16)*64, pos = start;
        for (int i = 0; i < 1024; ++i) ring[i] = actual[i+1] = sample();
        for (int i = 0; i < 576; ++i) input[i] = sample();
        for (int i = 0; i < 384; ++i) coeff[i] = sample();
        if (n & 16) {
            for (int i = 0; i < 1024; ++i)
                ring[i] = actual[i+1] = (i & 32) ? INT16_MAX : INT16_MIN;
        }
        if (n & 32) for (int i = 0; i < 576; ++i) input[i] >>= 8;
        reference(start, stride);
        mp3_filterbank_18_ammx(input,actual+1,&pos,window_ammx,out+1,stride,coeff);
        if (pos != ((start+896)&1023) || actual[0] != 12345 || actual[1025] != 12345 ||
            out[0] != 12345 || out[1+576*stride] != 12345) return 10;
        if (stride == 2) for (int i = 2; i <= 1152; i += 2)
            if (out[i] != 12345) return 10;
        for (int i = 0; i < 1600; ++i) {
            W a = i < 1024 ? ring[i] : pcm[i-1024];
            W b = i < 1024 ? actual[i+1] : out[1+(i-1024)*stride];
            if (a != b) {
                printf("FAIL case=%d index=%d ref=%d asm=%d\n",n,i,a,b);
                return 10;
            }
        }
    }
    return 0;
}

int main(void)
{
    for (int offset = 0; offset < 4; ++offset) {
        if (check_offset(storage + offset)) {
            printf("FAIL ring byte offset=%d\n", (int)((uintptr_t)(storage + offset + 1) & 7));
            return 10;
        }
    }
    puts("filterbank cases=512 words=819200 diff=0 PASS");
    return 0;
}
