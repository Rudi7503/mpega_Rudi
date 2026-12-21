/* Scalar oracle for the 68080 long-block IMDCT. The table already
   contains negative coefficients on odd taps. Check both overlap halves. */
#include <stdint.h>
#include <stdio.h>
#include <string.h>

extern uint32_t mp3_imdct36_all_ammx(const int32_t *, const int16_t *,
    const int32_t *, int32_t *, int16_t *, uint32_t, int);
static int32_t input[576], win[36], ov[576], actual[576];
static int16_t coeff[400], ts[576], out[576];
static uint32_t seed = 49;
static int16_t sample(void)
{
    seed = seed * 1664525u + 1013904223u;
    return (int16_t)(seed >> 16);
}

static int32_t mul(int32_t x, int32_t y)
{
    return ((int64_t)x * y) >> 31;
}

int main(void)
{
    uint32_t mask = 0;
    for (int n = 0; n < 48; ++n) {
        for (int i = 0; i < 360; ++i) coeff[i] = sample();
        for (int i = 0; i < 36; ++i) win[i] = (uint16_t)sample() * 32767;
        memset(input, 0, sizeof input);
        memset(out, 0, sizeof out);
        int limit = (n & 1) ? 0 : 32;
        for (int s = 0; s < 32; ++s) {
            int taps = limit ? (1 + (s+n)%3)*6 : 0;
            int shift = 4 + 2*((s+n/2)%3);
            int32_t *x = input + 18*s;
            for (int k = 0; k < taps; ++k)
                x[k] = (sample() >> 3) * (1 << shift);
            if (taps) {
                static const int32_t edge[] = {
                    -262144, 262143, -262145, 262144, 0x7fff0, 0x7fff1,
                    -0x7fff1, -0x7fff2, 0x1ffff0, 0x1ffff1, -0x1ffff1, -0x1ffff2
                };
                if (n < 24) x[0] = 16384 * (1 << shift);
                else {
                    for (int k = 0; k < taps; ++k) x[k] = sample();
                    x[taps-1] = edge[(n-24)/2];
                    if (s & 1) memset(x, 0, (taps-1)*sizeof(*x));
                    uint32_t bits = 0;
                    for (int k = 0; k < taps; ++k)
                        bits |= x[k] < 0 ? ~x[k] : x[k];
                    shift = bits <= 0x7fff0 ? 4 : bits <= 0x1ffff0 ? 6 : 8;
                }
            }
            for (int i = 0; i < 9; ++i) {
                int16_t a = 0, b = 0;
                for (int k = 0; k < taps; ++k) {
                    int h = k*20 + (i == 8 ? 16 : i);
                    int v = x[k] >> shift, sign = (k & 1) ? -1 : 1;
                    a += sign * ((v * coeff[h]) >> 16);
                    b += sign * ((v * coeff[h+(i == 8 ? 1 : 8)]) >> 16);
                }
                int u = a * (1 << (shift-1)), v = b * (1 << (shift-1));
                for (int side = 0; side < 2; ++side) {
                    int j = side ? 17-i : i;
                    int pos = 18*s+j;
                    int val = mul(side ? -u : u, win[j]) + ov[pos];
                    ts[32*j+s] = ((s & j & 1) ? -val : val) >> 4;
                    ov[pos] = mul(v, win[18+j]);
                }
            }
        }
        mask = mp3_imdct36_all_ammx(input, coeff, win, actual, out, mask, limit);
        if (mask != (limit ? UINT32_MAX : 0)) return 10;
        for (int i = 0; i < 576; ++i)
            if (out[i] != ts[i] || actual[i] != ov[i]) {
                printf("FAIL n=%d i=%d ts=%d/%d ov=%ld/%ld\n",n,i,
                    ts[i],out[i],(long)ov[i],(long)actual[i]);
                return 10;
            }
    }
    puts("IMDCT36 48 cases 55296 values diff=0 PASS");
    return 0;
}
