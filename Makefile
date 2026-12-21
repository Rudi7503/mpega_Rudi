# Makefile for MP3 Decoder & Testbench (Apollo 68080 / Vampire V4)
CC = /home/papa/Vampire_V4/ApolloCrossDev/Compilers/GCC-6.50-Dev/bin/m68k-amigaos-gcc
AS = /home/papa/Vampire_V4/ApolloCrossDev/Compilers/GCC-6.50-Dev/bin/vasmm68k_mot
CFLAGS = -O2 -m68020 -m68881 -ffast-math -fomit-frame-pointer -noixemul -Isrc
ASFLAGS = -Fhunk -m68080 -opt-speed
LDFLAGS = -lm

SRCS = src/mp3_reader.c src/mp3_huffman.c src/mp3_huffman_dequant.c src/mp3_huff_t1_10.c src/mp3_huff_t11_20.c src/mp3_huff_t21_33.c src/mp3_pow43.c src/mp3_pow43_q12.c src/mp3_synth.c src/audio_arne.c src/mp3_testbench.c
ASMS = src/mp3_synth_ammx.s src/mp3_imdct_mac.s src/mp3_imdct_ammx.s src/mp3_dct32_mac.s src/mp3_dct32_ammx.s src/mp3_huffman_asm.s src/mp3_dequant_asm.s
OBJS = $(SRCS:.c=.o) $(ASMS:.s=.o)
TARGET = mp3_testbench

all: $(TARGET)

$(TARGET): $(OBJS)
	$(CC) $(CFLAGS) -o $@ $(OBJS) $(LDFLAGS)

%.o: %.c src/mp3_def.h src/mp3_huffman_tables.h
	$(CC) $(CFLAGS) -c $< -o $@

%.o: %.s
	$(AS) $(ASFLAGS) -o $@ $<

clean:
	rm -f $(OBJS) $(TARGET) mpega.library src/*.lib.o

LIB_SRCS = src/mp3_reader.c src/mp2_decode.c src/mp3_huffman.c src/mp3_huffman_dequant.c src/mp3_huff_t1_10.c src/mp3_huff_t11_20.c src/mp3_huff_t21_33.c src/mp3_pow43.c src/mp3_pow43_q12.c src/mp3_synth.c
LIB_OBJS = $(LIB_SRCS:.c=.lib.o) $(ASMS:.s=.o) src/mp3_mem_asm.o
LIB_CFLAGS = $(CFLAGS) -nostartfiles -fno-defer-pop -fno-builtin -DMPEGA_LIBRARY_BUILD

%.lib.o: %.c src/mp3_def.h src/mp3_huffman_tables.h
	$(CC) $(LIB_CFLAGS) -c $< -o $@

src/mpega_lib.lib.o: src/mpega_lib.c src/libraries/mpega.h src/mp3_def.h
	$(CC) $(LIB_CFLAGS) -c $< -o $@

mpega.library: src/mpega_lib.lib.o $(LIB_OBJS)
	$(CC) $(LIB_CFLAGS) -o $@ src/mpega_lib.lib.o $(LIB_OBJS)

build/snapshot.o: tests/snapshot.s
	$(AS) $(ASFLAGS) -o $@ $<

build/audimdct: tests/imdct.c src/mp3_imdct_ammx.o
	mkdir -p build
	$(CC) $(CFLAGS) -Wall $^ -o $@

src/mp3_synth.lib.o src/mp3_synth.o: src/mp3_window.h

build/audbank: tests/filterbank.c src/mp3_dct32_ammx.o src/mp3_window.h
	mkdir -p build
	$(CC) $(CFLAGS) -Wall $< src/mp3_dct32_ammx.o -o $@

build/audcompare: tests/compare.c src/libraries/mpega.h build/snapshot.o
	$(CC) $(CFLAGS) -Wall $< build/snapshot.o -o $@

build/audround: tests/compare.c src/libraries/mpega.h build/snapshot.o
	$(CC) $(CFLAGS) -Wall -DRELEASE_TEST -DROUNDING_TEST $< build/snapshot.o -o $@

build/audrelease: tests/compare.c src/libraries/mpega.h build/snapshot.o
	$(CC) $(CFLAGS) -Wall -DRELEASE_TEST $< build/snapshot.o -o $@

build/audreverse: tests/compare.c src/libraries/mpega.h build/snapshot.o
	$(CC) $(CFLAGS) -Wall -DRELEASE_TEST -DREVERSE_OPEN $< build/snapshot.o -o $@

build/audstages: tests/profile.c tests/compare.c src/libraries/mpega.h build/snapshot.o
	$(CC) $(CFLAGS) -Wall $< build/snapshot.o -o $@

build/audmusic: tests/play.c tests/compare.c src/audio_arne.c build/snapshot.o
	$(CC) $(CFLAGS) tests/play.c src/audio_arne.c build/snapshot.o -o $@

build/audtail: tests/tail.c build/fast/src/mp3_dequant_asm.o
	$(CC) $(CFLAGS) -Wall $^ -o $@

src/mp2_decode.lib.o: src/mp2_tables.h

src/mp3_huffman.o src/mp3_huffman.lib.o: src/mp3_huff_lut.h

build/audhuff: tests/huffman.c build/fast/src/mp3_huffman_asm.o build/fast/src/mp3_huff_t1_10.lib.o build/fast/src/mp3_huff_t11_20.lib.o build/fast/src/mp3_huff_t21_33.lib.o
	$(CC) $(CFLAGS) $^ -o $@
