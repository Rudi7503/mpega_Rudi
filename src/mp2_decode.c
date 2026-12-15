#include "mp3_def.h"
#include "mp2_tables.h"

typedef struct {
    const uint8_t *ptr;
    const uint8_t *end;
    uint32_t buf;
    int bits;
} MP2BitReader;

static inline void mp2_br_init(MP2BitReader *br, const uint8_t *data, int len) {
    br->ptr  = data;
    br->end  = data + len;
    br->buf  = 0;
    br->bits = 0;
}

static inline uint32_t mp2_br_read(MP2BitReader *br, int n) {
    while (br->bits < n) {
        uint32_t b = (br->ptr < br->end) ? *br->ptr++ : 0U;
        br->buf = (br->buf << 8) | b;
        br->bits += 8;
    }
    br->bits -= n;
    uint32_t val = (br->buf >> br->bits) & ((1U << n) - 1U);
    return val;
}

static int mp2_select_table(const MP3Header *hdr) {
    if (hdr->version != 1) {
        return 4; /* MPEG-2 LSF */
    }
    int bpch = (hdr->channels == 1) ? hdr->bitrate_kbps : (hdr->bitrate_kbps >> 1);
    if (bpch <= 48) {
        return (hdr->sample_rate == 32000) ? 3 : 2;
    }
    if (bpch <= 80) {
        return 0;
    }
    return (hdr->sample_rate == 48000) ? 0 : 1;
}

static inline int32_t mp2_dequant(int s_int, uint32_t scale_q30) {
    return (int32_t)(((int64_t)s_int * (int64_t)scale_q30) >> 14);
}

int mp2_decode_frame(const uint8_t *frame_buf, const MP3Header *hdr,
                     MP3SynthState *synth, int16_t *pcm_l, int16_t *pcm_r, int force_mono) {
    int offset = 4 + (hdr->error_protection == 0 ? 2 : 0);
    if (offset >= hdr->frame_size) return -1;

    MP2BitReader br;
    mp2_br_init(&br, frame_buf + offset, hdr->frame_size - offset);

    int t_idx = mp2_select_table(hdr);
    const MP2AllocTable *tbl = &mp2_alloc_tables[t_idx];
    int sblimit = tbl->sblimit;
    int ch_num = hdr->channels;
    int bound = (hdr->channel_mode == 1) ? ((hdr->mode_extension + 1) * 4) : sblimit;
    if (bound > sblimit) bound = sblimit;

    uint8_t bit_alloc[2][32];
    uint8_t scfsi[2][32];
    uint8_t sf[2][32][3];
    uint32_t scale_q30[2][32][3];

    /* 1. Bit allocation */
    for (int sb = 0; sb < bound; sb++) {
        int nbal = tbl->sb[sb].nbal;
        for (int ch = 0; ch < ch_num; ch++) {
            bit_alloc[ch][sb] = (uint8_t)mp2_br_read(&br, nbal);
        }
    }
    for (int sb = bound; sb < sblimit; sb++) {
        uint8_t ba = (uint8_t)mp2_br_read(&br, tbl->sb[sb].nbal);
        bit_alloc[0][sb] = ba;
        bit_alloc[1][sb] = ba;
    }

    /* 2. Scale factor selection info (SCFSI) */
    for (int sb = 0; sb < sblimit; sb++) {
        for (int ch = 0; ch < ch_num; ch++) {
            if (bit_alloc[ch][sb] != 0) {
                scfsi[ch][sb] = (uint8_t)mp2_br_read(&br, 2);
            }
        }
    }

    /* 3. Scale factors & precomputed scale_q30 per group */
    for (int sb = 0; sb < sblimit; sb++) {
        for (int ch = 0; ch < ch_num; ch++) {
            uint8_t ba = bit_alloc[ch][sb];
            if (ba != 0) {
                uint8_t s0, s1, s2;
                switch (scfsi[ch][sb]) {
                    case 0:
                        s0 = (uint8_t)mp2_br_read(&br, 6);
                        s1 = (uint8_t)mp2_br_read(&br, 6);
                        s2 = (uint8_t)mp2_br_read(&br, 6);
                        break;
                    case 1:
                        s0 = (uint8_t)mp2_br_read(&br, 6);
                        s1 = s0;
                        s2 = (uint8_t)mp2_br_read(&br, 6);
                        break;
                    case 2:
                        s0 = (uint8_t)mp2_br_read(&br, 6);
                        s1 = s0;
                        s2 = s0;
                        break;
                    default: /* 3 */
                        s0 = (uint8_t)mp2_br_read(&br, 6);
                        s1 = (uint8_t)mp2_br_read(&br, 6);
                        s2 = s1;
                        break;
                }
                sf[ch][sb][0] = s0;
                sf[ch][sb][1] = s1;
                sf[ch][sb][2] = s2;

                uint8_t q = tbl->sb[sb].qlist[ba - 1];
                uint32_t inv_n = mp2_inv_n_q30[q];
                scale_q30[ch][sb][0] = (uint32_t)(((uint64_t)mp2_sf_q16[s0] * inv_n) >> 16);
                scale_q30[ch][sb][1] = (uint32_t)(((uint64_t)mp2_sf_q16[s1] * inv_n) >> 16);
                scale_q30[ch][sb][2] = (uint32_t)(((uint64_t)mp2_sf_q16[s2] * inv_n) >> 16);
            }
        }
    }

    /* 4. Unpack & dequantize 36 subband samples per subband (3 groups * 4 triplets) */
    for (int ch = 0; ch < ch_num; ch++) {
        int32_t *p = &synth->mp2_subband[ch][0][0];
        for (int i = 0; i < 36 * 32; i++) p[i] = 0;
    }

    for (int gr = 0; gr < 3; gr++) {
        for (int t = 0; t < 4; t++) {
            int base_t = gr * 12 + t * 3;
            for (int sb = 0; sb < sblimit; sb++) {
                int ch_end = (sb < bound) ? ch_num : 1;
                for (int ch = 0; ch < ch_end; ch++) {
                    uint8_t ba = bit_alloc[ch][sb];
                    if (ba == 0) continue;

                    uint8_t q = tbl->sb[sb].qlist[ba - 1];
                    int nlevels = (int)mp2_nlevels[q];
                    int nbits = (int)mp2_bits[q];
                    int s0, s1, s2;

                    if (mp2_grouped[q]) {
                        uint32_t c = mp2_br_read(&br, nbits);
                        s0 = (int)(c % (uint32_t)nlevels);
                        c /= (uint32_t)nlevels;
                        s1 = (int)(c % (uint32_t)nlevels);
                        s2 = (int)(c / (uint32_t)nlevels);
                    } else {
                        s0 = (int)mp2_br_read(&br, nbits);
                        s1 = (int)mp2_br_read(&br, nbits);
                        s2 = (int)mp2_br_read(&br, nbits);
                    }

                    int d0 = 2 * s0 + 1 - nlevels;
                    int d1 = 2 * s1 + 1 - nlevels;
                    int d2 = 2 * s2 + 1 - nlevels;

                    uint32_t sc0 = scale_q30[ch][sb][gr];
                    synth->mp2_subband[ch][base_t + 0][sb] = mp2_dequant(d0, sc0);
                    synth->mp2_subband[ch][base_t + 1][sb] = mp2_dequant(d1, sc0);
                    synth->mp2_subband[ch][base_t + 2][sb] = mp2_dequant(d2, sc0);

                    if (sb >= bound && ch_num == 2) {
                        uint32_t sc1 = scale_q30[1][sb][gr];
                        synth->mp2_subband[1][base_t + 0][sb] = mp2_dequant(d0, sc1);
                        synth->mp2_subband[1][base_t + 1][sb] = mp2_dequant(d1, sc1);
                        synth->mp2_subband[1][base_t + 2][sb] = mp2_dequant(d2, sc1);
                    }
                }
            }
        }
    }

    /* 5. Synthesis Filterbank: 2 * 18 time steps -> 1152 PCM samples per channel */
    if (force_mono && ch_num == 2) {
        for (int t = 0; t < 36; t++) {
            for (int sb = 0; sb < sblimit; sb++) {
                synth->mp2_subband[0][t][sb] = (synth->mp2_subband[0][t][sb] + synth->mp2_subband[1][t][sb]) >> 1;
            }
        }
        mp3_synth_filterbank_18_ctx(synth, 0, &synth->mp2_subband[0][0],  pcm_l);
        mp3_synth_filterbank_18_ctx(synth, 0, &synth->mp2_subband[0][18], pcm_l + 576);
    } else {
        mp3_synth_filterbank_18_ctx(synth, 0, &synth->mp2_subband[0][0],  pcm_l);
        mp3_synth_filterbank_18_ctx(synth, 0, &synth->mp2_subband[0][18], pcm_l + 576);
        if (ch_num == 2 && pcm_r) {
            mp3_synth_filterbank_18_ctx(synth, 1, &synth->mp2_subband[1][0],  pcm_r);
            mp3_synth_filterbank_18_ctx(synth, 1, &synth->mp2_subband[1][18], pcm_r + 576);
        }
    }

    return 1152;
}
