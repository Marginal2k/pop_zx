;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128, Opus Discovery)
; The part of the disk driver that lives at #5CCB..#5D3A (see disk_io.asm).
; boot.asm assembles it with DISP and copies it there before anything else.
;==============================================================================

LOW_ORG EQU     #5CCB           ; PROG on the Opus: the BASIC line of "run"

; A block that goes to the screen is prepared in DSK_SCRBUF, the attributes are
; blacked out, then the picture is copied over (as in the TR-DOS driver).
OPS_READ
        LD      A,H
        SUB     #40
        CP      #1B
        JP      NC,OPS_LOAD
        PUSH    HL              ; screen address
        PUSH    DE              ; block number
        LD      HL,DSK_SCRBUF
        CALL    OPS_LOAD
        DI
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
        EI
OPS_INIT
        RET

; DSK_READX: HL = destination, DE -> table entry (same 8 bytes as in DSK_TABLE)
OPS_READX
        PUSH    IX
        PUSH    HL
        EX      DE,HL
        JP      OPS_LDX

LOW_END
        ASSERT  LOW_END <= RD_TS ; then the driver's variables (disk_io.asm), then the joystick reader
