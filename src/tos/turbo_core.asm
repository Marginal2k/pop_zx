; ============================================================================
;  turbo_core.asm - the part of the turbo loader that stays in the Spectrum
;  Needs tosio.asm. Goes with turbo.asm (the installer).
;
;  turbo_load   HL = destination, DE = length in bytes (1-65535)
;               reads from sector turbo_pos of the file and advances it by
;               the number of sectors used - the analogue of TR-DOS (23796).
;               Exactly DE bytes are written.
;               out: A = 0 ok / error code, CF = no link
;               The unused tail of the last sector is "stored" at address 0,
;               so the Spectrum ROM (not RAM) must be paged there.
;  turbo_pos    DEFW, sector number inside the file
; ============================================================================

TS_ORG          EQU #8000               ; station address of the station part

        IFDEF TURBO_VARS        ; variables outside the code (the resident in the interface RAM)
turbo_pos       EQU TURBO_VARS
turbo_dst       EQU TURBO_VARS+2
turbo_len       EQU TURBO_VARS+4
turbo_status    EQU TURBO_VARS+6
        ELSE
turbo_pos:      DEFW 0
turbo_dst:      DEFW 0
turbo_len:      DEFW 0
turbo_status:   DEFB 0
        ENDIF

turbo_load:
                ld (turbo_dst),hl
                ld (turbo_len),de
                ld a,e
                or a
                ld a,d
                jr z,.whole
                inc a
.whole:         ld c,a                  ; sectors = ceil(DE/256)
                ld b,0
                or a
                jr nz,.count
                inc b                   ; 256 sectors
.count:         ld (tos_bc),bc
                ld hl,(turbo_pos)
                ld (tos_de),hl          ; first sector
                ld hl,TS_ORG+3
                ld (tos_iy),hl
                ld a,TOS_RUN
                ld (tos_cmd),a
                call tos_putcom
                ret c
.sector:        ld hl,turbo_status
                ld b,1
                call turbo_recv
                ld a,(turbo_status)
                or a
                jr nz,.done             ; station gave up: its reply follows
                ld hl,(turbo_len)
                ld a,h
                or a
                jr z,.part
                dec h                   ; a whole sector
                ld (turbo_len),hl
                ld hl,(turbo_dst)
                ld b,0
                call turbo_recv
                ld (turbo_dst),hl
                jr .got
.part:          ld b,l                  ; L bytes wanted ...
                ld a,l
                ld hl,(turbo_dst)
                push af
                call turbo_recv
                pop af
                neg
                ld b,a
                ld hl,0                 ; ... and the rest into ROM
                call turbo_recv
                ld hl,0
                ld (turbo_len),hl
.got:           ld hl,(turbo_pos)
                inc hl
                ld (turbo_pos),hl
                ld hl,(turbo_len)
                ld a,h
                or l
                jr nz,.sector
.done:          call tos_result         ; TOS reports "command finished"
                ret c
                ld a,(turbo_status)
                or a
                ret

; receive B bytes (0 = 256) to HL. No timeouts, interrupts allowed.
;   two edges per byte: station raises the strobe with the low nibble and
;   drops it with the high one; we answer each edge
turbo_recv:
.next:          in a,(TOS_PORT)
                ld e,a
                and TOS_STB
                jr z,.next
                ld a,TOS_STB
                out (TOS_PORT),a
.high:          in a,(TOS_PORT)
                ld d,a
                and TOS_STB
                jr nz,.high
                out (TOS_PORT),a        ; A = 0
                ld (hl),d               ; high nibble
                ld a,e
                rld                     ; (HL) = high:low
                inc hl
                djnz .next
                ret
