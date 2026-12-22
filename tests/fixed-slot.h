/* Included only by the single-client test library. The only possible
   kernels are the two locally assembled, self-contained DCT32 routines. */
#include "fixed-images.h"
static InternalStream fixed_stream;
static int in_use;
static unsigned char workspace[3616 + 127];
extern void *fixed_entry;

/* Test-only vector at -24. Never change kernels during a decode. */
LONG LIB_Reserved(REG(d0, ULONG selection))
{
    if (in_use || selection > 3) return 0;
    unsigned offset = (selection >> 1) * 64;
    unsigned char *dst = (unsigned char *)((((ULONG)workspace + 63) & ~63UL) + offset);
    const unsigned char *src = selection & 1 ? bank_b : bank_a;
    /* Both images have the same size including trailing zero padding. */
    memcpy(dst, src, sizeof(bank_a));
    for (unsigned i = 0; i < sizeof(bank_a); ++i)
        if (dst[i] != src[i]) return 0;
    CacheClearU();
    fixed_entry = dst;
    return (LONG)dst;
}
