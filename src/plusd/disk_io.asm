;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128)
; Disk layer: MGT +D driver, the part in main memory
;
; The same entries and the same table as the TR-DOS driver (src/disk_io.asm); only
; the sector reads differ.  They go to the +D part of the driver (src/plusd/drv.asm,
; in the RAM of the +D), which reads the monoblock file "Prince" with the direct WD1772
; driver: PDREAD below pages the +D in and out around each call.
;
; The table holds the blocks' places as the TR-DOS disk has them (sector, track of the
; disk map with base 0: boot.asm fixes it up as on TR-DOS), and the +D part reads the
; map from the file, byte-exact: a block stored as is needs no sector buffer.
;
; Memory: as the TR-DOS driver, #5D68..#60FF.
;==============================================================================

        ORG     DISKIO

        JP      PDD_READ        ; DSK_READ
        JP      PDD_INIT        ; DSK_INIT
        JP      PDD_READX       ; DSK_READX
        DEFB    0               ; SND_DEV (snd.inc)

PD_READ EQU     #20AA           ; in the +D RAM (src/plusd/drv.asm)

        INCLUDE "dzx0_standard.asm"

PDD_ENT LD      IX,0
        RET

; The kernel (TIMEOFF) writes two zero bytes to #5DFF/#5E00 (see src/disk_io.asm):
; the driver's scratch bytes go there.
        ASSERT  $ <= #5DFC
        ORG     #5DFC
DSK_SAVE DEFS   8

; A block that goes to the screen is prepared in DSK_SCRBUF (as in src/disk_io.asm).
PDD_READ
        LD      A,H
        SUB     #40
        CP      #1B
        JR      NC,PDD_LOAD
        PUSH    HL              ; screen address
        PUSH    DE              ; block number
        LD      HL,DSK_SCRBUF
        CALL    PDD_LOAD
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

PDD_LOAD
        PUSH    IX
        PUSH    HL              ; destination
        EX      DE,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        LD      DE,DSK_TABLE
        ADD     HL,DE
PDD_LDX LD      (PDD_ENT+2),HL
        POP     HL
        CALL    PDD_ENT         ; IX -> table entry
        LD      A,(IX+3)
        OR      A
        JP      Z,PDD_RAW

; ---- packed block: read to the end of its place, unpacked there
        LD      (PDD_DST+1),HL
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
        CALL    PDREAD
        POP     HL
        LD      E,(IX+6)
        LD      D,0
        ADD     HL,DE           ; skip the padding: start of the ZX0 stream
PDD_DST LD      DE,0
        CALL    dzx0_standard   ; -> DE = end of the unpacked block
        LD      HL,DSK_SAVE
        LD      C,(IX+3)
        LD      B,0
        LDIR                    ; put the overlapped bytes back
        POP     IX
        RET

; DSK_READX: HL = destination, DE -> table entry (same 8 bytes as in DSK_TABLE).
PDD_READX
        PUSH    IX
        PUSH    HL
        EX      DE,HL
        JR      PDD_LDX

PDD_INIT
        LD      HL,(#5C3D)      ; ERR_SP: a BASIC error restarts the machine instead
        XOR     A               ; of dropping into BASIC (as on TR-DOS)
        LD      (HL),A
        INC     HL
        LD      (HL),A
        RET

; HL = address, D = track, E = sector (of the disk map), BC = bytes: read them.
; Interrupts are off while the +D is paged in and ON at return, as after TR-DOS: the
; game counts on it (the third cutscene, after level 7, comes back with them off, and
; the pause that follows the next read is a HALT).
PDREAD  DI
        PUSH    HL
        LD      A,D             ; map sector = track*16 + sector
        LD      L,A
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        LD      A,E
        ADD     A,L
        LD      E,A
        LD      D,H
        POP     HL
PDR_TRY PUSH    HL
        PUSH    DE
        PUSH    BC
        IN      A,(#E7)         ; +D in
        CALL    PD_READ
        OUT     (#E7),A         ; +D out (the flags stay)
        POP     BC
        POP     DE
        POP     HL
        JR      NC,PDR_OK
        LD      A,2             ; an error after the retries of pdio: red border, again
        OUT     (#FE),A
        LD      (PDR_RED+1),A
        JR      PDR_TRY
PDR_OK
PDR_RED LD      A,0             ; read after an error: the border black again
        OR      A
        JR      Z,PDR_END
        XOR     A
        LD      (PDR_RED+1),A
        OUT     (#FE),A
PDR_END EI
        RET

; ---- block stored as is: its exact length in one read
PDD_RAW LD      E,(IX+0)
        LD      D,(IX+1)
        LD      C,(IX+4)
        LD      B,(IX+5)
        CALL    PDREAD
        POP     IX
        RET


DSK_TABLE
        INCLUDE "disk_table.inc"
        ASSERT  $ - DSK_TABLE == DSK_BLOCKS * 8

DSK_BUF EQU     $               ; (not used here: the boot loader is assembled from here)
        ASSERT  DSK_READ == DISKIO && DSK_INIT == DISKIO+3
