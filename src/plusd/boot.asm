;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128, MGT +D)
; Boot loader in main memory.  The +D part of the driver (src/plusd/drv.asm) reads this
; block (the main-memory driver + loader) from map sector 0 of the monoblock to DISKIO
; and jumps to BOOT with the +D paged out.  As src/boot.asm, without TR-DOS: the table
; keeps sector numbers of the map (base 0), turned into sector, track as on TR-DOS; the
; +D part finds the map in the file itself.
;==============================================================================

        INCLUDE "disk.inc"
        INCLUDE "plusd/disk_io.asm"

BOOT    DI
        LD      SP,#61A7
        LD      HL,DSK_TABLE    ; map sector numbers -> sector, track (base 0)
        LD      B,DSK_BLOCKS
FIXT    LD      E,(HL)
        INC     HL
        LD      D,(HL)
        DEC     HL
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
        CALL    DSK_INIT
        LD      HL,#4000        ; loading screen
        LD      DE,D_LOADING26
        LD      BC,N_LOADING26*256+5
        CALL    DSK_READ
        LD      HL,#8000        ; General Sound: detect, upload the effects
        LD      DE,D_GSLOAD
        LD      BC,N_GSLOAD*256+5
        CALL    DSK_READ
        LD      HL,0            ; its table: map sector numbers too (base 0)
        CALL    #8000
        LD      HL,32000        ; intro: loaded to 26000, entry 32000
        PUSH    HL
        LD      HL,26000
        LD      DE,D_INTRO
        LD      BC,N_INTRO*256+5
        JP      DSK_READ
BOOT_END
        ASSERT  BOOT_END <= #6100
