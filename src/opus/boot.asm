;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128, Opus Discovery)
; Boot loader. The disk holds one file, "run": a BASIC part
;   10 RANDOMIZE USR VAL "PEEK 23627+256*PEEK 23628"
; whose variables area holds a short stub (tools/opus_disk.py) and this block
; (driver + loader), followed on the disk by all the blocks of the game. The stub
; moves the block to DISKIO and jumps to BOOT.
;
; Where the blocks are: right after the last sector the ROM read for the BASIC
; part (opio256 op_cap / op_base read that from the WD1770). The table holds
; blocks counted from there; BOOT makes them absolute once. So the file may lie
; anywhere on a 180K or a 720K disk.
;==============================================================================

        INCLUDE "disk.inc"
        INCLUDE "snd.inc"
        INCLUDE "disk_io.asm"   ; resident driver

BOOT    DI
        LD      SP,BOOT_SP      ; the game's stack (#61A7 down) is still boot code
        LD      HL,LOWSRC       ; the low part of the driver over the BASIC line
        LD      DE,LOW_ORG
        LD      BC,LOW_END-LOW_ORG
        LDIR
        LD      A,#10           ; 48 BASIC ROM (the Opus pages in over it), bank 0
        LD      (#5B5C),A       ; BANKM
        LD      BC,#7FFD
        OUT     (C),A
        CALL    op_cap          ; first: the WD1770 still points at the BASIC part
        CALL    op_base         ; HL = the block after it
        EX      DE,HL
        LD      HL,DSK_TABLE    ; relative blocks -> absolute
        LD      B,DSK_BLOCKS
FIXT    LD      A,(HL)
        ADD     A,E
        LD      (HL),A
        INC     HL
        LD      A,(HL)
        ADC     A,D
        LD      (HL),A
        LD      A,7
        ADD     A,L
        LD      L,A
        JR      NC,$+3
        INC     H
        DJNZ    FIXT
        LD      HL,(#5C3D)      ; ERR_SP: a BASIC error restarts the machine
        XOR     A               ; instead of dropping into BASIC
        LD      (HL),A
        INC     HL
        LD      (HL),A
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
        DI
        LD      HL,#8000        ; the joystick (no General Sound on this disk: gsload.asm with NO_GS)
        LD      DE,D_GSLOAD
        LD      BC,N_GSLOAD*256+5
        CALL    DSK_READ
        DI
        LD      HL,0
        CALL    #8000
        LD      SP,#61A7        ; the game's stack from here on
        LD      HL,32000        ; intro: loaded to 26000, entry 32000
        PUSH    HL
        LD      HL,26000
        LD      DE,D_INTRO
        LD      BC,N_INTRO*256+5
        JP      DSK_READ

        DEFINE  OPIO_BOOT
        INCLUDE "opio256.asm"

LOWSRC
        DISP    LOW_ORG
        INCLUDE "disk_low.asm"
        ENT
BOOT_END
BOOT_SP EQU     #6400           ; free while booting: the intro is loaded from 26000 (#6590) on
        ASSERT  BOOT_END <= BOOT_SP-64
