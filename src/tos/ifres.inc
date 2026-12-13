; addresses of the resident kept in the interface RAM (ifres.asm)
IFRES           EQU #2154
IFRES_LDBYTES   EQU IFRES+0
IFRES_LOAD      EQU IFRES+3
IFRES_POS       EQU IFRES+6
IFRES_CMDLEN    EQU #2040               ; must hold 13 (set when installing)

; page the interface in (registers kept, interrupts left disabled)
        MACRO IF_ON
                push iy
                ld iy,0
                rst 8
                pop iy
        ENDM

; page the Spectrum ROM back in
        MACRO IF_OFF
                call #0604
        ENDM

; 16 bytes to put anywhere in the game's RAM; then patch CALL #0556 (LD-BYTES)
; into a CALL of it. ENTRY = IFRES_LDBYTES or IFRES_LOAD.
        MACRO IFRES_STUB ENTRY
                di
                IF_ON
                call ENTRY
                jp #0604                ; RET into the game, Spectrum ROM paged
        ENDM
