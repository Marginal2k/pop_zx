;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128, MGT +D)
; The +D part of the disk driver: it lives in the 8K RAM of the +D ($2000-$3FFF).
;
; The boot stub (src/plusd/stub.asm, in the variables of the BASIC monoblock) copies
; this image to $2000 over the DOS (G+DOS or Uni-DOS: neither is needed afterwards) and
; jumps to PD_BOOT.  From then on the game reaches it only through the main-memory
; driver (src/plusd/disk_io.asm): DI / IN A,(#E7) / CALL PD_READ / OUT (#E7),A.
;
;   PD_BOOT  find the monoblock in the directory (drive 1, then 2), read the
;            main-memory driver + loader to DISKIO and start it (BOOT, with the +D out)
;   PD_READ  HL = address, DE = sector of the map (256-byte units, as on the TR-DOS
;            disk: 0 = the driver + loader), BC = bytes.  Carry: an error (after the
;            retries of pdio)
;
; The monoblock "Prince" is the TR-DOS disk map as it is, after the BASIC part of the
; file: map sector n is at byte 9 + BASIC length + n*256 of the file.  MGT sectors hold
; 510 bytes of the file each; if the file lies in one run of sectors (the usual case:
; it is checked against the sector map of its directory entry), a file sector is
; computed, else the chain is walked (copied by a file copier to a fragmented disk).
;
; The first $A7 bytes are laid out for both DOS ROMs, in case an IM 1 interrupt pages
; the +D in while this image is there (the game runs in IM 2 and the driver with the
; interrupts off, so it should not happen): G+DOS calls $2098 and $208C (RET) and stops
; at $200B bit 0 = 1; Uni-DOS calls through the pointers at $2010, $207C and $2096 only
; when they are not 0 and reads $200B (bit 7: no printer hook).
;
; At boot the system checksum ($2080..$39FE against $39FF) is made wrong: the ROM does
; not take the driver for a DOS, and RUN after the reset button loads the DOS, "auto"
; and the game again.
;
; Defines from tools/build_mgt.py: LOADER_LEN (the main-memory block), BOOT (its entry).
;==============================================================================

        INCLUDE "../disk.inc"

        DEFINE PD_IF 1                  ; +D only (the game needs a 128K: no DISCiPLE)
        DEFINE PD_WRITE 0
        DEFINE PD_FILES 1
        DEFINE PD_BUF $3600             ; directory / sector buffer (uncontended).  Not above
                                        ;  $3C00: the +D ROM checks the DOS flag at $3DE4 on
                                        ;  every IM 1 interrupt (KEY-SCAN, $028E) and clears
                                        ;  all its RAM when the flag is not $44 ("loaded"),
                                        ;  and the game runs in IM 1 at times (the intro)

PD_BOOT         EQU $20A7
PD_READ         EQU $20AA
STACK_TOP       EQU PD_BUF              ; the driver's own stack: the game's is at #61A7, in
                                        ;  contended memory, where the ULA can slow stack
                                        ;  work enough to lose FDC bytes
TAIL            EQU #5D30               ; OUT (#E7),A / JP BOOT, in main memory (the BASIC
                                        ;  area: free once the monoblock runs)
TPS             EQU 80                  ; tracks a side (800K disk)

        ORG $2000
drv_start:
        db $00                          ; $2000 RBCC
        db 80+128, 80+128               ; $2001,2 TRAKS1/2: 80 tracks, 2 sides
        db 12                           ; $2003 STPRAT
        db 1                            ; $2004 NSTAT (Uni-DOS writes here)
        db 80, 0, 12, 0, 0, 1           ; $2005..$200A printer
        db $81                          ; $200B G+DOS: bit 0 = 1, its KEY-SCAN stops here;
                                        ;       Uni-DOS: bit 7 = 1, no printer hook ($2096)
        dw 0, 0, 0                      ; $200C, $200E, $2010 hooks (Uni-DOS EVERY_INT: $2010)
        ds $2080-$, 0                   ; ($207C: a Uni-DOS hook, 0)
        ds $2095-$, $C9                 ; ROM entry points (G+DOS calls $2080..$20A4): RET
        db $C9, 0, 0                    ; $2095 RET; $2096 = 0: the Uni-DOS printer hook
        ds $20A7-$, $C9

        ASSERT $ == PD_BOOT
        jp boot
        ASSERT $ == PD_READ
        ld (caller_sp),sp               ; on the driver's stack; the caller's SP back after,
        ld sp,STACK_TOP                 ;  with the carry of read (IX kept: the main-memory
        push ix                         ;  driver holds its table entry there)
        call read
        pop ix
        ld sp,(caller_sp)
        ret
caller_sp:  dw 0

; ---------------------------------------------------------------- boot
; From the stub: +D paged in, interrupts off.
boot:   ld sp,STACK_TOP
        ld hl,$39FF                     ; "no DOS here" (see the top)
        inc (hl)
        ld a,1
.drive: ld (pd_drive),a
        ld hl,self_name
        call pd_find                    ; IX -> the directory entry, D, E = first sector
        jr nc,.found
        ld a,(pd_drive)
        xor 3
        cp 2
        jr z,.drive                     ; not on drive 1: drive 2
.fail:  ld a,2                          ; red border: the monoblock cannot be read
        out ($FE),a
        jr $
.found: ld (first),de
        ld (cur),de
        ld hl,0
        ld (cur_n),hl
        push ix                         ; the BASIC part (with its variables) from the header
        pop hl                          ;  in the entry (+212); the map begins after it and
        ld bc,212                       ;  the 9 header bytes
        add hl,bc
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld bc,9
        add hl,bc
        ld (base),hl
        push ix
        pop hl
        ld bc,15
        add hl,bc
        ld de,fmap
        ld bc,195
        ldir                            ; the sector map: PD_BUF is the sector buffer later
        ld de,(first)
        call index                      ; is the file one run of sectors from the first?
        ld (first_n),hl
        ld b,(ix+11)                    ; its number of sectors (high byte first)
        ld c,(ix+12)
        ld a,1
        ld (contig),a
.bit:   ld a,b
        or c
        jr z,.load
        push hl
        push bc
        ld a,l                          ; bit HL of the sector map (+15 in the entry)
        and 7
        ld b,a
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        push ix
        pop de
        add hl,de
        ld de,15
        add hl,de
        ld a,(hl)
        inc b
.rot:   dec b
        jr z,.got
        rrca
        jr .rot
.got:   pop bc
        pop hl
        rrca
        jr nc,.broken
        inc hl
        dec bc
        jr .bit
.broken:
        xor a
        ld (contig),a
.load:  ld hl,DISKIO                    ; the main-memory driver + loader: map sector 0
        ld de,0
        ld bc,LOADER_LEN
        call read
        jp c,.fail
        ld hl,TAIL
        ld (hl),$D3                     ; OUT (#E7),A
        inc hl
        ld (hl),$E7
        inc hl
        ld (hl),$C3                     ; JP BOOT
        inc hl
        ld (hl),low BOOT
        inc hl
        ld (hl),high BOOT
        jp TAIL

; ---------------------------------------------------------------- read
; HL = address, DE = map sector, BC = bytes.  Carry: error.
read:   ld (dest),hl
        ld (left),bc
        ld hl,(base)                    ; byte base + DE*256 -> C:H:L
        ld a,h
        add a,e
        ld h,a
        ld a,d
        adc a,0
        ld c,a
        call div510                     ; HL = file sector, DE = offset in it
        push de
        call seek
        pop hl
        ld (pd_ofs),hl
        ld hl,(dest)
        ld bc,(left)
        jp pd_read

; C:H:L / 510 -> HL, remainder DE
div510: ld de,0
        ld b,24
.l:     add hl,hl
        rl c
        rl e
        rl d
        ld a,e
        sub 510 & 255
        ld a,d
        sbc a,510 >> 8
        jr c,.n
        ld d,a
        ld a,e
        sub 510 & 255
        ld e,a
        inc l
.n:     djnz .l
        ret

; The stream of pdio to file sector HL (0 = the first).
;  - one run of sectors: computed;
;  - else the file's sectors are taken in the order of its sector map (as G+DOS
;    allocates them: a copy to a used disk lies so, in gaps), checked against the link
;    of the sector before (one sector read);
;  - else the chain is walked.
seek:   ld a,(contig)
        or a
        jr z,.map
        ld de,(first_n)
        add hl,de
        call track_sector
        ld (pd_pos),de
        ret
.map:   ld a,h
        or l
        jr z,.walk                      ; (sector 0: the walk gives it at once)
        ld (want),hl
        call nth                        ; DE = the sector by the map
        ld (pd_pos),de
        ld hl,(want)
        dec hl
        call nth                        ; and the one before it: its link must be DE
        ld hl,0
        ld (pd_c1),hl
        ld (pd_c2),hl
        call pd_sect
        ld hl,(want)
        jr c,.walk
        ld a,(pd_lraw)
        ld d,a
        ld a,(pd_lraw+1)
        ld e,a
        ld bc,(pd_pos)
        ld a,b
        cp d
        jr nz,.walk
        ld a,c
        cp e
        ret z                           ; the map is right
.walk:  ld de,(cur_n)                   ; backwards: from the first sector again
        or a
        sbc hl,de
        jr nc,.fwd
        add hl,de
        ld de,(first)
        ld (cur),de
        ld de,0
        ld (cur_n),de
.fwd:   ld b,h                          ; BC = links to follow
        ld c,l
.next:  ld de,(cur)
        ld a,b
        or c
        jr z,.at
        push bc
        ld hl,0                         ; the whole sector to nowhere but its link
        ld (pd_c1),hl
        ld (pd_c2),hl
        call pd_sect
        pop bc
        jr c,.next                      ; (pdio has retried already: once more)
        ld a,(pd_lraw)
        ld d,a
        ld a,(pd_lraw+1)
        ld e,a
        ld (cur),de
        ld hl,(cur_n)
        inc hl
        ld (cur_n),hl
        dec bc
        jr .next
.at:    ld (pd_pos),de
        ret

; HL = n -> D = track, E = sector of the n-th sector of the file in map order
nth:    ld ix,fmap
        ld bc,0                         ; BC = the sector index (allocation order)
.byte:  ld a,(ix+0)
        inc ix
        ld e,8
.bit:   rrca
        jr nc,.no
        push af
        ld a,h
        or l
        jr z,.got
        dec hl
        pop af
.no:    inc bc
        dec e
        jr nz,.bit
        jr .byte
.got:   pop af
        ld h,b
        ld l,c
        jp track_sector

; Sector numbers in the order G+DOS allocates them: side 0 from track 4, then side 1.
; D = track (+128 = side 1), E = sector (1..10) -> HL
index:  ld a,d
        sub 4
        bit 7,d
        jr z,.s0
        ld a,d
        and $7F
        add a,TPS-4
.s0:    ld l,a
        ld h,0
        add hl,hl
        ld b,h
        ld c,l
        add hl,hl
        add hl,hl
        add hl,bc                       ; *10
        ld a,e
        dec a
        add a,l
        ld l,a
        ret nc
        inc h
        ret

; HL -> D = track, E = sector
track_sector:
        ld b,4
        ld de,(TPS-4)*10
        or a
        sbc hl,de
        jr c,.s0
        ld b,128
        jr .t
.s0:    add hl,de
.t:     ld de,10
.l:     or a
        sbc hl,de
        jr c,.d
        inc b
        jr .l
.d:     add hl,de
        ld d,b
        ld e,l
        inc e
        ret

self_name:  db "Prince    "
first:      dw 0                        ; the file's first sector (E sector, D track)
first_n:    dw 0                        ; its index (index)
contig:     db 0                        ; 1: one run of sectors
cur:        dw 0                        ; the chain walk: a sector and its number in the file
cur_n:      dw 0
base:       dw 0                        ; the map's byte offset in the file
dest:       dw 0
want:       dw 0
fmap:       ds 195                      ; the file's sector map (directory entry +15)
left:       dw 0

        INCLUDE "pdio.asm"
drv_end:
        ASSERT drv_end <= STACK_TOP-64
