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
        LD      HL,KJOYSRC      ; the joystick reader goes over the BASIC line
        LD      DE,KJOY
        LD      BC,KJOYLEN
        LDIR
        EI                      ; Kempston present? Right after an interrupt the port of a machine
        LD      B,8             ; without one does not return screen attributes yet; five low
KTEST   HALT                    ; bits clear eight frames running = a joystick at rest
        IN      A,(#1F)
        AND     #1F
        JR      NZ,KNONE
        DJNZ    KTEST
        INC     A
        LD      (KEMPON),A
KNONE   DI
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

; INJOY of the kernel ends here: C = keys read so far, a 0 bit = pressed
; (0 fire, 1 up, 2 down, 3 right, 4 left); the caller's BC is on the stack.
KJOYSRC
        DISP    KJOY
        LD      A,0             ; KEMPON
        OR      A
        JR      Z,KJEND
        IN      A,(#1F)         ; 1 bits = pressed: 0 right, 1 left, 2 down, 3 up, 4 fire
        RRA
        JR      NC,$+4
        RES     3,C
        RRA
        JR      NC,$+4
        RES     4,C
        RRA
        JR      NC,$+4
        RES     2,C
        RRA
        JR      NC,$+4
        RES     1,C
        RRA
        JR      NC,$+4
        RES     0,C
KJEND   LD      A,C
        OR      #E0
        POP     BC
        RET
        ASSERT  $ <= DISKIO
        ENT
KJOYLEN EQU     $-KJOYSRC
BOOT_END
        ASSERT  BOOT_END <= DSK_BUF + 256
