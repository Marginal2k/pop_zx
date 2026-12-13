;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128)
; Disk layer: Timex FDD 3000 (TOS), the part in main memory
;
; The same entries and the same table as the TR-DOS driver (src/disk_io.asm); only
; the sector reads differ.  They go to the part of the driver in the RAM of the FDD
; interface (src/tos/resident.asm), which has the FDD station read the monoblock file
; "START" (a turbo loader of its own runs in the station): TREAD below pages the
; interface in around each call.
;
; The table holds the blocks' places as the TR-DOS disk has them (sector, track of the
; disk map with base 0: boot.asm fixes it up as on TR-DOS), and map sector n is sector
; (TOSBASE)+n of the file.  Blocks stored as is are read byte-exact, no sector buffer.
;
; Memory: as the TR-DOS driver, #5D68..#60FF.
;==============================================================================

        ORG     DISKIO

        JP      TDD_READ        ; DSK_READ
        JP      TDD_INIT        ; DSK_INIT
        JP      TDD_READX       ; DSK_READX
        DEFB    0               ; SND_DEV (snd.inc)

TOSREAD EQU     #2154           ; in the RAM of the interface (src/tos/resident.asm)

        INCLUDE "dzx0_standard.asm"

TDD_ENT LD      IX,0
        RET

    IFDEF TWODISK
SWAP    EQU     #2060           ; in the RAM of the interface (src/tos/resident.asm)

; print "INSERT DISK n" from DE on (ROM font: the 48 ROM is in during the game's loads)
DC_SHOW LD      HL,DC_TEXT
        LD      DE,#5003        ; line 16: under "LOADING DATA...", an empty line between
DC_CH   LD      A,(HL)
        OR      A
        RET     Z
        INC     HL
        PUSH    HL
        LD      L,A
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        LD      BC,#3C00
        ADD     HL,BC
        PUSH    DE
        LD      B,8
DC_LN   LD      A,(HL)
        RRCA                    ; bold, as the game makes its text of the ROM font
        OR      (HL)
        LD      (DE),A
        INC     L
        INC     D
        DJNZ    DC_LN
        POP     DE
        INC     E
        POP     HL
        JR      DC_CH
DC_TEXT DEFB    "INSERT DISK "
DC_NUM  DEFB    "1, PRESS SPACE",0
    ENDIF

; The kernel (TIMEOFF) writes two zero bytes to #5DFF/#5E00 (see src/disk_io.asm):
; the driver's scratch bytes go there.
        ASSERT  $ <= #5DFC
        ORG     #5DFC
DSK_SAVE DEFS   8

; A block that goes to the screen is prepared in DSK_SCRBUF (as in src/disk_io.asm).
TDD_READ
        LD      A,H
        SUB     #40
        CP      #1B
        JR      NC,TDD_LOAD
        PUSH    HL              ; screen address
        PUSH    DE              ; block number
        LD      HL,DSK_SCRBUF
        CALL    TDD_LOAD
        POP     HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        LD      DE,DSK_TABLE+4
        ADD     HL,DE
        LD      C,(HL)
        INC     HL
        LD      B,(HL)          ; BC = length of the picture
        PUSH    BC
        LD      HL,#5800
        LD      DE,#5801
        LD      BC,767
        LD      (HL),L
        LDIR                    ; black on black: nothing is visible
        POP     BC
        POP     DE
        LD      HL,DSK_SCRBUF
        LDIR
        RET

TDD_LOAD
        PUSH    IX
        PUSH    HL              ; destination
        EX      DE,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        LD      DE,DSK_TABLE
        ADD     HL,DE
TDD_LDX LD      (TDD_ENT+2),HL
        POP     HL
        CALL    TDD_ENT         ; IX -> table entry
    IFDEF TWODISK
        CALL    DC_CHECK        ; the block may be on the other disk only
    ENDIF
        LD      A,(IX+3)
        OR      A
        JP      Z,TDD_RAW

; ---- packed block: read to the end of its place, unpacked there
        LD      (TDD_DST+1),HL
        LD      E,(IX+4)
        LD      D,(IX+5)
        ADD     HL,DE           ; HL = end of the unpacked block
        PUSH    HL
        LD      DE,DSK_SAVE     ; keep the bytes the packed data will overlap
        LD      C,A
        LD      B,0
        LDIR
        POP     HL
        LD      E,A
        LD      D,B
        ADD     HL,DE           ; end + delta = end of the packed data
        LD      A,H
        SUB     (IX+2)
        LD      H,A             ; minus the sectors read = where to read them
        PUSH    HL
        LD      E,(IX+0)
        LD      D,(IX+1)
        LD      B,(IX+2)
        LD      C,0             ; BC = sectors * 256
        CALL    TREAD
        POP     HL
        LD      E,(IX+6)
        LD      D,0
        ADD     HL,DE           ; skip the padding: start of the ZX0 stream
TDD_DST LD      DE,0
        CALL    dzx0_standard   ; -> DE = end of the unpacked block
        LD      HL,DSK_SAVE
        LD      C,(IX+3)
        LD      B,0
        LDIR                    ; put the overlapped bytes back
        POP     IX
        RET

; DSK_READX: HL = destination, DE -> table entry (same 8 bytes as in DSK_TABLE).
TDD_READX
        PUSH    IX
        PUSH    HL
        EX      DE,HL
        JR      TDD_LDX

TDD_INIT
        LD      HL,(#5C3D)      ; ERR_SP: a BASIC error restarts the machine instead
        XOR     A               ; of dropping into BASIC (as on TR-DOS)
        LD      (HL),A
        INC     HL
        LD      (HL),A
        RET

; HL = address, D = track, E = sector (of the disk map), BC = bytes: read them.
; Interrupts are off while the interface is paged in and ON at return, as after TR-DOS:
; the game counts on it (the third cutscene, after level 7, comes back with them off,
; and the pause that follows the next read is a HALT).
TREAD   DI
        PUSH    IX              ; (the table entry)
        PUSH    IY
        PUSH    HL              ; address
        PUSH    BC              ; bytes
        LD      A,D             ; map sector = track*16 + sector
        LD      L,A
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        LD      A,E
        ADD     A,L
        LD      L,A
        LD      DE,(TOSBASE)
        ADD     HL,DE
        LD      B,H
        LD      C,L             ; BC = sector of the file
        POP     DE              ; bytes
        POP     HL              ; address
        LD      IY,0            ; RST 8 with IY = 0 pages the interface in
        RST     8
        CALL    TOSREAD         ; returns through #0604: the Spectrum ROM is back
        POP     IY
        POP     IX
        EI
        RET

TOSBASE DEFW    0               ; where the map starts in the file (tools/build_tos.py)

    IFDEF TWODISK
; table byte 7: 0 = the block is on both disks, "1" / "2" = on that disk only; then the
; player is asked for it (HL, IX are kept)
DC_CHECK
        LD      A,(IX+7)
        OR      A
        RET     Z
        PUSH    HL
        LD      HL,DC_DISK
        CP      (HL)
        JR      Z,DC_OUT
        LD      (DC_NUM),A
        DI
        LD      A,(DC_DISK)
        CALL    DC_SWAP         ; open the old disk again: that parks the head on track 0
DC_ASK  LD      A,#47           ; bright white on black in line 16
        CALL    DC_ATTR
        CALL    DC_SHOW
DC_UP   CALL    DC_KEY
        JR      NC,DC_UP        ; Space up first,
DC_DN   CALL    DC_KEY
        JR      C,DC_DN         ; then down
        LD      A,(DC_NUM)
        CALL    DC_SWAP
        JR      C,DC_ASK
        JR      NZ,DC_ASK       ; not that disk
        LD      A,(DC_NUM)
        LD      (DC_DISK),A
        XOR     A
        CALL    DC_ATTR
DC_OUT  POP     HL
        RET
; A = "1" / "2": find the game file of that disk; Z and NC = found
DC_SWAP PUSH    IX
        PUSH    IY
        LD      IY,0            ; RST 8 with IY = 0 pages the interface in
        RST     8
        CALL    SWAP            ; returns through #0604, flags kept
        POP     IY
        POP     IX
        RET
DC_ATTR LD      HL,#5A00
        LD      B,32
DC_AT   LD      (HL),A
        INC     L
        DJNZ    DC_AT
        RET
DC_KEY  LD      A,#7F
        IN      A,(#FE)
        RRA                     ; C = Space is up
        RET
DC_DISK DEFB    "1"
    ENDIF

; ---- block stored as is: its exact length in one read
TDD_RAW LD      E,(IX+0)
        LD      D,(IX+1)
        LD      C,(IX+4)
        LD      B,(IX+5)
        CALL    TREAD
        POP     IX
        RET


DSK_TABLE
        INCLUDE "disk_table.inc"
        ASSERT  $ - DSK_TABLE == DSK_BLOCKS * 8

DSK_BUF EQU     $               ; (not used here: the boot loader is assembled from here)
        ASSERT  DSK_READ == DISKIO && DSK_INIT == DISKIO+3
