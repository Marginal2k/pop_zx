; ============================================================================
;  turbo.asm - fast loader: installer and the part that runs in the station
; ----------------------------------------------------------------------------
;  Needs tosio.asm, sector.asm and turbo_core.asm. After turbo_install this
;  whole file may be overwritten; turbo_core + tosio stay.  Call with DI.
;
;  turbo_install   HL = 11-byte file name ("GAME    BIN"), C = drive
;                  (#FF = the drive TOS is using now)
;                  uploads the station part and finds the file.
;                  out: A = 0 ok, BC = file size in 256-byte sectors
;
;  Works with station TOS A.1, A.2, A.4 and Q.2 (it calls routines inside TOS);
;  any other version: A = TS_UNSUPPORTED.
; ============================================================================

turbo_install:
                push bc
                ld de,ts_name_zx
                ld bc,11
                ldir
                call tos_version
                pop bc
                ret c
                ret nz
                ld (ts_curdrv),de
                ; where this TOS keeps the disk format: byte 0Eh of sector 0
                ; (A.4: byte 9 of sector 9, its boot sector is different)
                ld a,h
                ld hl,#0E00
                cp #13
                jr nz,.fmt
                ld hl,#0909
.fmt:           ld (ts_fmtpos),hl      ; L = physical sector, H = byte in it
                push bc
                ld hl,ts_image
                ld de,TS_ORG
                ld bc,ts_image_len
                call tos_upload
                pop bc
                ret c
                ld a,c
                ld (tos_a),a            ; A = drive for ts_init
                ld hl,(ts_curdrv)
                ld (tos_hl),hl
                ld hl,(ts_fmtpos)
                ld (tos_de),hl
                ld hl,TS_ORG
                call tos_run
                ret c
                or a
                ret nz
                ld bc,(tos_bc)
                ret
ts_curdrv:      DEFW 0
ts_fmtpos:      DEFW 0

ts_name_zx      EQU ts_image+(ts_name-TS_ORG)

; ============================================================================
;  Station part (runs in the FDD 3000, TOS A.2)
; ============================================================================
TS_LIST         EQU #8E00               ; block numbers of the file (512)
TS_TRACK        EQU #9000               ; one track, in logical sector order

TOS_A2_READSEC  EQU #0BD9               ; C=drive D=track E=phys HL=buf, Z=ok
TOS_A2_WRITESEC EQU #0BF5               ; same registers, writes
TOS_A2_BUF      EQU #3E22               ; TOS's data buffer (putdata fills it)
TOS_A2_SEEK     EQU #1C0B               ; C=drive D=track: select, seek, side
TOS_A2_LOGDRV   EQU #06B0               ; log in the current drive, Z=ok
ST_PORT         EQU #2F                 ; latch to/from the Spectrum

ts_image:
                DISP TS_ORG
                jp ts_init              ; +0
                jp ts_stream            ; +3
                jp ts_write             ; +6
        IFDEF TWODISK
                jp ts_swap              ; +9: another disk (B = 7th char of the name)
        ENDIF

ts_name:        DEFB "           "      ; patched by the Spectrum
ts_dirno:       DEFB 0                  ; subdirectory number, 0 = root
ts_drive:       DEFB 0
ts_spb:         DEFB 0                  ; sectors per allocation block: 4 / 16
ts_total:       DEFW 0                  ; file length in sectors
ts_cached:      DEFB #FF                ; track held in TS_TRACK
ts_cdp:         DEFW 0                  ; where TOS keeps the current drive
ts_fmt:         DEFW 0                  ; sector and byte of the format flag

; A = drive, HL = address of TOS's current drive, DE = where the disk format is
; (E = sector, D = byte). out: A = 0 ok / error, BC = sectors
ts_init:        ld (ts_cdp),hl
                ld (ts_fmt),de
                cp #FF
                jr nz,.drive
                ld a,(hl)
.drive:         ld (ts_drive),a
                ld a,#FF
                ld (ts_cached),a
                ld a,(hl)
                push af
                ld a,(ts_drive)
                ld (hl),a
                call TOS_A2_LOGDRV
                pop bc
                push af
                ld hl,(ts_cdp)
                ld (hl),b
                pop af
                ret nz
                ; disk format: zero = 40 tracks SS, else 80 tracks DS
                ld a,(ts_fmt)
                ld e,a
                ld d,0
                ld hl,TS_TRACK
                ld a,(ts_drive)
                ld c,a
                call TOS_A2_READSEC
                ret nz
                ld a,(ts_fmt+1)
                ld l,a
                ld h,high TS_TRACK
                ld a,(hl)
                or a
                ld a,4
                jr z,.spb
                ld a,16
.spb:           ld (ts_spb),a
                ld a,4                  ; the directory is the whole track 4
                call ts_gettrack
                ret nz
                ; collect the blocks of all extents, extent 0 first
                ld hl,TS_LIST
                ld (ts_listptr),hl
                xor a
                ld (ts_extent),a
.extent:        ld ix,TS_TRACK
                ld b,128
                ld c,0                  ; found flag
.entry:         ld a,(ts_dirno)
                cp (ix+0)
                jr nz,.skip
                ld a,(ts_extent)
                cp (ix+12)
                jr nz,.skip
                push ix
                pop hl
                inc hl
                ld de,ts_name
                push bc
                ld b,11
.cmp:           ld a,(de)
                xor (hl)
                and #7F                 ; attribute bits live in bit 7
                jr nz,.diff
                inc hl
                inc de
                djnz .cmp
.diff:          pop bc
                jr nz,.skip
                inc c
                push bc
                push ix
                pop hl
                ld de,16
                add hl,de
                ld de,(ts_listptr)
                ld b,16
.blk:           ld a,(hl)
                inc hl
                or a
                jr z,.noblk
                ld (de),a
                inc de
.noblk:         djnz .blk
                ld (ts_listptr),de
                pop bc
.skip:          ld de,32
                add ix,de
                djnz .entry
                ld a,(ts_extent)
                inc a
                ld (ts_extent),a
                cp 32
                jr c,.extent
                ld hl,(ts_listptr)
                ld de,TS_LIST
                or a
                sbc hl,de               ; number of blocks
                ld a,#22                ; TOS: file not found
                jr z,.fail
                add hl,hl
                add hl,hl               ; *4
                ld a,(ts_spb)
                cp 4
                jr z,.sized
                add hl,hl
                add hl,hl               ; *16
.sized:         ld (ts_total),hl
                ld b,h
                ld c,l
                xor a
                ret
.fail:          or a
                ret

ts_listptr:     DEFW 0
ts_extent:      DEFB 0

; read track A into TS_TRACK (stored in logical order). out: Z ok
; Starts with whatever sector is coming under the head, so a track costs one
; revolution instead of one and a half on average.
ts_gettrack:    ld hl,ts_cached
                cp (hl)
                ret z
                ld (hl),#FF
                ld d,a
                call ts_nextid          ; E = first sector to read
                ld b,16
.sec:           ld a,e                  ; logical = 7*phys AND 15
                add a,a
                add a,a
                add a,a
                sub e
                and 15
                add a,TS_TRACK/256
                ld h,a
                ld l,0
                push bc
                push de
                ld a,(ts_drive)
                ld c,a
                call TOS_A2_READSEC
                pop de
                pop bc
                ret nz
                ld a,e
                inc a
                and 15
                ld e,a
                djnz .sec
                ld a,d
                ld (ts_cached),a
                xor a
                ret

; D = track. out: E = the sector after the next ID field (0 if none is found)
ts_nextid:      ld a,(ts_drive)
                ld c,a
                push de
                call TOS_A2_SEEK
                pop de
                ld e,0
                ret nz
                di                      ; poll: TOS's INTRQ handler stays out
                ld a,#C0                ; Read Address
                out (#C0),a
                ld hl,ts_id
                ld b,6
                ld ix,0
.wait:          in a,(ST_PORT)
                rla
                jr c,.byte              ; DRQ
                dec ix
                ld a,ixh
                or ixl
                jr nz,.wait
                ld a,#D0                ; abort the hung command
                out (#C0),a
                ret
.byte:          in a,(#C3)
                ld (hl),a
                inc hl
                djnz .wait
.busy:          in a,(#C0)              ; also acknowledges INTRQ
                rra
                jr c,.busy
                ld a,(ts_id+2)
                inc a
                and 15
                ld e,a
                ret
ts_id:          DEFS 6

; DE = first file sector, BC = count. Sends per sector: status, 256 bytes.
ts_stream:      ld a,b
                or c
                ret z
                push bc
                push de
                call ts_locate          ; A = track, B = sector in it
                jr c,.err
                push bc
                call ts_gettrack
                pop bc
                jr nz,.err
                push bc
                xor a
                call ts_send            ; status: data follows
                pop bc
                ld a,b
                add a,TS_TRACK/256
                ld h,a
                ld l,0
                ld b,0
.byte:          ld a,(hl)
                call ts_send
                inc hl
                djnz .byte
                pop de
                inc de
                pop bc
                dec bc
                jr ts_stream
.err:           or a
                jr nz,.send
                ld a,#49
.send:          pop de
                pop bc
                push af
                call ts_send            ; status: failed
                pop af
                ret

; write the 256 bytes in TOS's data buffer to file sector DE (inside the file
; only). out: A = 0 ok / error code
ts_write:       call ts_locate
                ld c,a                  ; (A = error code if CF)
                ret c
                ld d,c                  ; track
                ld a,b                  ; physical = 7*logical AND 15
                add a,a
                add a,a
                add a,a
                sub b
                and 15
                ld e,a
                ld a,#FF
                ld (ts_cached),a
                ld a,(ts_drive)
                ld c,a
                ld hl,TOS_A2_BUF
                call TOS_A2_WRITESEC
                ld a,0
                ret z
                ld a,#49
                ret

; file sector DE -> A = logical track, B = logical sector in the track
; CF=1: beyond the end of the file, A = #48 (TOS: end of file)
ts_locate:      ld hl,(ts_total)
                scf
                sbc hl,de               ; sector < total ?
                ld a,#48
                ret c
                ; block index = DE / spb, offset = DE mod spb
                ld a,(ts_spb)
                dec a
                and e
                ld c,a                  ; offset in block
                ld a,(ts_spb)
                cp 4
                ld b,2
                jr z,.shift
                ld b,4
.shift:         srl d
                rr e
                djnz .shift
                ld hl,TS_LIST
                add hl,de
                ld l,(hl)
                ld h,0                  ; HL = block number
                ld a,(ts_spb)
                cp 4
                ld b,2
                jr z,.mul
                ld b,4
.mul:           add hl,hl
                djnz .mul               ; first logical sector of the block
                ld a,l
                or c
                ld l,a                  ; HL = logical sector from track 4
                and 15
                push af                 ; sector in the track
                ld b,4
.div:           srl h
                rr l
                djnz .div
                ld a,l
                add a,4                 ; track
                pop bc                  ; B = sector in track
                or a
                ret

; send byte A to the Spectrum (the Spectrum may take any time to answer)
ts_send:        ld e,a
                and #0F
                or #10
                out (ST_PORT),a         ; low nibble, strobe up
.up:            in a,(ST_PORT)
                and #10
                jr z,.up
                ld a,e
                rrca
                rrca
                rrca
                rrca
                and #0F
                out (ST_PORT),a         ; high nibble, strobe down
.down:          in a,(ST_PORT)
                and #10
                jr nz,.down
                ret
        IFDEF TWODISK
; find the file again on the disk now in the drive; its name differs in one character.
; in: A, HL, DE as ts_init, B = the 7th character of the name
; The head is left on track 0: the disk is about to be changed (or was the wrong one). A real drive does
; not care; an emulator that puts the head of a new disk on track 0 then agrees with what TOS believes.
ts_swap:        push af
                ld a,b
                ld (ts_name+6),a
                pop af
                call ts_init
                push af
                ld a,(ts_drive)
                ld c,a
                ld d,0
                call TOS_A2_SEEK
                pop af
                ret
        ENDIF

ts_end:
                ENT
ts_image_len    EQU ts_end-TS_ORG
