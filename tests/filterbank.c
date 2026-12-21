/* Scalar oracle for the planar AMMX path. All reductions wrap at 16 bits. */
#include <stdint.h>
#include <stdio.h>

typedef int16_t W;
extern void mp3_filterbank_18_ammx(W *, W *, int *, W *, W *, int, W *);
static W input[576], coeff[384], window[512], ring[1024], pcm[576];
static W actual[1026], out[578];
static uint32_t seed = 41;

static W sample(void)
{
    seed = seed * 1664525u + 1013904223u;
    return (W)(seed >> 16);
}

static void reference(int pos)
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
            W sum = 0;
            for (int i = 0; i < 16; ++i) {
                int idx = (pos + 64*i + 32*(i&1) + j) & 1023;
                int term = (ring[idx] * window[32*i+j]) >> 16;
                sum += (i&2) ? -term : term;
            }
            pcm[32*t+j] = (sum < -512 ? -512 : sum > 511 ? 511 : sum) * 64;
        }
    }
}

int main(void)
{
    actual[0] = actual[1025] = out[0] = out[577] = 12345;
    for (int n = 0; n < 64; ++n) {
        int start = (n%16)*64, pos = start;
        for (int i = 0; i < 1024; ++i) ring[i] = actual[i+1] = sample();
        for (int i = 0; i < 576; ++i) input[i] = sample();
        for (int i = 0; i < 384; ++i) coeff[i] = sample();
        for (int i = 0; i < 512; ++i) window[i] = sample() >> (n/16*4);
        reference(start);
        mp3_filterbank_18_ammx(input,actual+1,&pos,window,out+1,1,coeff);
        if (pos != ((start+896)&1023) || actual[0] != 12345 || actual[1025] != 12345 ||
            out[0] != 12345 || out[577] != 12345) return 10;
        for (int i = 0; i < 1600; ++i) {
            W a = i < 1024 ? ring[i] : pcm[i-1024];
            W b = i < 1024 ? actual[i+1] : out[i-1023];
            if (a != b) {
                printf("FAIL case=%d index=%d ref=%d asm=%d\n",n,i,a,b);
                return 10;
            }
        }
    }
    puts("filterbank cases=64 words=102400 diff=0 PASS");
    return 0;
}
