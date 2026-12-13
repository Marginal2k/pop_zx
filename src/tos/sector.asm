; ============================================================================
;  sector.asm - raw sectors, station memory, running code in the station
;  Needs tosio.asm.  All entries: call with DI.
;
;  Addressing: D = logical track (40-track disks: 0-39; 80-track DS disks:
;  0-159 = cylinder*2 + side), E = physical sector 0-15, C = drive 0-3.
;  TOS files are stored with a sector skew of 7: the n-th 256 bytes of a
;  track belong to physical sector (7*n) AND 15.
; ============================================================================

; read one sector.  in: C=drive D=track E=sector HL=dest
;                   out: A=error (Z=ok), CF=communication failure
;                   HL = next free address, DE/BC preserved
tos_readsec:
                push bc
                push de
                push hl
                call tos_setcde
                ld a,TOS_READSEC
                call tos_command
                pop hl
                jr c,.x
                jr nz,.x
                inc h
                cp a                    ; inc h spoiled Z
.x:             pop de
                pop bc
                ret

; write one sector.  in: C=drive D=track E=sector HL=src
tos_writesec:
                push bc
                push de
                push hl
                call tos_setcde
                pop hl
                push hl
                ld b,0
                call tos_putdata
                jr c,.x
                ld a,TOS_WRITESEC
                call tos_command
.x:             pop hl
                jr c,.y
                jr nz,.y
                inc h
                cp a
.y:             pop de
                pop bc
                ret

tos_setcde:     ld a,c
                ld (tos_bc),a
                ld (tos_de),de
                ret

; physical sector of logical sector A (0-15): 7*A AND 15
tos_skew:       push bc
                ld b,a
                add a,a
                add a,a
                add a,a
                sub b
                and 15
                pop bc
                ret

; read B sectors in TOS file order starting at track D, LOGICAL sector E
;   in: C=drive D=track E=logical sector 0-15  B=count (1-255)  HL=dest
;   out: A=error, CF; DE = next position, HL = next address
tos_readsectors:
.next:          push de
                ld a,e
                call tos_skew
                ld e,a
                call tos_readsec
                pop de
                ret c
                ret nz
                inc e
                bit 4,e
                jr z,.same
                ld e,0
                inc d
.same:          djnz .next
                xor a
                ret

; write B sectors in TOS file order, same registers
tos_writesectors:
.next:          push de
                ld a,e
                call tos_skew
                ld e,a
                call tos_writesec
                pop de
                ret c
                ret nz
                inc e
                bit 4,e
                jr z,.same
                ld e,0
                inc d
.same:          djnz .next
                xor a
                ret

; ----------------------------------------------------------------------------
;  Station memory. 4000h-FFFFh of the station is free.
; ----------------------------------------------------------------------------
TOSST_LDIR      EQU #1879               ; "LDIR : RET" inside station TOS A.2/A.4/Q.2
tos_st_ldir:    DEFW TOSST_LDIR         ; (#187C on A.1; turbo_install sets it)
TOSST_BUF       EQU #3E22               ; station's data buffer

; which TOS is in the station, and set up tos_upload for it
;   out: A = 0 ok / TS_UNSUPPORTED, CF = no link
;        H = version byte (#10 A.1, #11 A.2, #13 A.4, #21 Q.2; letter = (H AND
;        #F0)+#31, digit = (H AND #0F)+#31, as the interface ROM prints it)
;        DE = address of TOS's "current drive" variable
TS_UNSUPPORTED  EQU #7F                 ; (our own code) unknown TOS version
tos_version:    ld a,TOS_VERSION
                ld hl,0
                call tos_command
                ret c
                ret nz
                ld a,(tos_hl+1)
                ld h,a
                ld bc,TOSST_LDIR
                ld de,#2585
                cp #11
                jr z,.known
                cp #13
                jr z,.known
                cp #21
                jr z,.known
                cp #10
                jr z,.a1
                ld a,TS_UNSUPPORTED
                or a
                ret
.a1:            ld bc,#187C
                ld de,#2584
.known:         ld (tos_st_ldir),bc
                xor a
                ret

; copy Spectrum -> station (tos_version first, unless the TOS is known to be
; A.2, A.4 or Q.2):  HL = source, DE = station address, BC = length
tos_upload:
.next:          ld a,b
                or c
                ret z
                push bc
                ld a,b                  ; chunk = min(BC,256)
                or a
                jr z,.short
                ld bc,256
.short:         push de
                push hl
                push bc
                ld b,c
                call tos_putdata
                pop bc
                pop hl
                pop de                  ; station address (putdata trashes DE)
                push de
                push hl
                jr c,.fail
                ld (tos_bc),bc
                ld (tos_de),de
                ld hl,TOSST_BUF
                ld (tos_hl),hl
                ld hl,(tos_st_ldir)
                ld (tos_iy),hl
                push bc
                ld a,TOS_RUN
                call tos_command
                pop bc
                jr c,.fail
                pop hl
                pop de
                add hl,bc
                ex de,hl
                add hl,bc
                ex de,hl
                ex (sp),hl              ; remaining length
                or a
                sbc hl,bc
                ld b,h
                ld c,l
                pop hl
                jr .next
.fail:          pop hl
                pop de
                pop bc
                scf
                ret

; copy station -> Spectrum:  HL = station address, DE = destination, BC = length
tos_download:
.next:          ld a,b
                or c
                ret z
                ld a,b
                or a
                jr z,.short
                xor a                   ; 256
                jr .go
.short:         ld a,c
.go:            push bc
                push af
                push hl
                push de
                ld (tos_de),hl
                ld (tos_a),a            ; sent as A
                ex de,hl
                ld a,TOS_READMEM
                call tos_command
                pop de
                pop hl
                jr c,.fail
                pop af
                ld c,a
                ld b,0
                or a
                jr nz,.len
                inc b
.len:           add hl,bc
                ex de,hl
                add hl,bc
                ex de,hl
                ex (sp),hl
                or a
                sbc hl,bc
                ld b,h
                ld c,l
                pop hl
                jr .next
.fail:          pop af
                pop bc
                scf
                ret

; run code in the station:  HL = station address; (tos_a),(tos_bc),(tos_de)
; are passed in A, BC, DE.  Station registers come back in the same fields.
tos_run:
                ld (tos_iy),hl
                ld a,(tos_a)
                push af
                ld a,TOS_RUN
                ld (tos_cmd),a
                pop af
                ld (tos_a),a
                call tos_putcom
                ret c
                jp tos_result
