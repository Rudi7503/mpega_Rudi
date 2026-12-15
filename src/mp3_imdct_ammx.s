assembly
; =============================================================================
; Apollo 68080 AMMX MP3 IMDCT and Polyphase Butterfly Stage
; Compatible with vasm (Motorola syntax) / AmigaOS
; =============================================================================

    section code

    xdef   _mp3_imdct_butterfly_ammx

; Function prototype:
; void _mp3_imdct_butterfly_ammx(const int16_t *src, int16_t *dst_even, int16_t *dst_odd, int count);
;
; Register usage:
;   a0 = src (pointer to 16-bit input values)
;   a1 = dst_even (pointer to 16-bit even outputs)
;   a2 = dst_odd  (pointer to 16-bit odd outputs)
;   d0 = count (loop counter for dbra)
;
; AMMX Registers:
;   e8    = Working/coefficient or source register depending on stage
;   e0:e1 = Consecutive even/odd destination register pair for bflyw

_mp3_imdct_butterfly_ammx:
    ; Load arguments from stack (standard 68020+ ABI)
    move.l  4(sp),a0        ; src
    move.l  8(sp),a1        ; dst_even
    move.l  12(sp),a2       ; dst_odd
    move.l  16(sp),d0       ; count

    ; Prepare loop counter for dbra (count - 1)
    subq.l  #1,d0
    bmi.s   .exit           ; Exit immediately if count <= 0

.loop:
    ; Utilize Apollo 68080 folded effective address memory loads (0-cycle overhead)
    ; and the AMMX 'bflyw' instruction.
    ; Syntax: bflyw (a0),e8,e0:e1
    ; This loads from (a0), performs the 16-bit butterfly operation with e8,
    ; and writes the resulting pairs into consecutive registers e0:e1.

    bflyw   (a0)+,e8,e0:e1

    ; Store the results from the AMMX register pair out to memory
    ; Utilizing 64-bit/32-bit AMMX store capabilities as appropriate for 16-bit vectors
    move.w  e0,(a1)+
    move.w  e1,(a2)+

    ; Close loop with 'dbra' for hardware branch folding on the Apollo 68080
    dbra    d0,.loop

.exit:
    rts

    end