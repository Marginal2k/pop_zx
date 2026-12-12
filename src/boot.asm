;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128, TR-DOS)
; Boot loader. Replaces the original protected loader (PROT): no decryption,
; no raw-track check. The stub in the BASIC line reads this block (disk driver +
; loader) from the sectors right after the BASIC part to DISKIO and jumps to BOOT.
;==============================================================================

        INCLUDE "disk.inc"
        INCLUDE "disk_io.asm"   ; resident driver; the loader sits in its sector buffer

; The disk is a "monoblock": everything lies in one run of sectors that starts with
; the BASIC part, and the tables hold sector numbers counted from the sector after
; it. The BASIC stub passes where that is (DE = track/sector it took from #5CF4),
; so the game still works after the file is copied to another place on a disk.
BOOT    DI
        LD      A,E             ; base as a sector index: track*16 + sector
        LD      L,D
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     A,L
        LD      L,A
        LD      (BASEIDX),HL
        LD      HL,DSK_TABLE    ; relative sector numbers -> sector, track
        LD      B,DSK_BLOCKS
FIXT    LD      E,(HL)
        INC     HL
        LD      D,(HL)
        DEC     HL
        PUSH    HL
        LD      HL,(BASEIDX)
        ADD     HL,DE
        EX      DE,HL
        POP     HL
        LD      A,E
        AND     15
        LD      (HL),A          ; sector
        INC     HL
        LD      A,E
        SRL     D
        RRA
        SRL     D
        RRA
        SRL     D
        RRA
        SRL     D
        RRA
        LD      (HL),A          ; track
        LD      DE,7
        ADD     HL,DE
        DJNZ    FIXT
        XOR     A
        OUT     (#FE),A
        LD      HL,#4000        ; clear the screen
        LD      DE,#4001
        LD      BC,#1AFF
        LD      (HL),L
        LDIR
        LD      A,7
        LD      (#5C8D),A       ; ATTR P / ATTR T
        LD      (#5C8E),A
        LD      SP,#61A7
        CALL    DSK_INIT
        LD      HL,#4000        ; loading screen
        LD      DE,D_LOADING26
        LD      BC,N_LOADING26*256+5
        CALL    DSK_READ
        LD      HL,#8000        ; General Sound: detect, upload the effects
        LD      DE,D_GSLOAD
        LD      BC,N_GSLOAD*256+5
        CALL    DSK_READ
        LD      HL,(BASEIDX)    ; it has a table of its own to fix
        CALL    #8000
        LD      HL,32000        ; intro: loaded to 26000, entry 32000
        PUSH    HL
        LD      HL,26000
        LD      DE,D_INTRO
        LD      BC,N_INTRO*256+5
        JP      DSK_READ
BASEIDX DEFW    0
BOOT_END
        ASSERT  BOOT_END <= DSK_BUF + 256
