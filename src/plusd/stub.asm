;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128, MGT +D)
; The boot stub, in the variables of the BASIC monoblock "Prince".
;
; "auto" (10 LOAD d1"Prince") loads the monoblock with the DOS of the disk (G+DOS or
; Uni-DOS); its line 0 is RANDOMIZE USR VAL "PEEK 23627+256*PEEK 23628": USR at the start
; of the variables, this code.  A DOS may move the program up (Uni-DOS opens its own
; channels below it), so the code runs from wherever it is: BC = its address (USR), only
; relative jumps until it leaves for the +D RAM.
;
; It blacks the screen out, pages bank 0 and the 48 BASIC ROM, copies the +D part of the
; driver (drv.bin, INCBIN after the code) to the +D RAM at $2000 and jumps to PD_BOOT.
;==============================================================================

PD_BOOT EQU $20A7

    ORG VARS_ORG
Entry:
    LD B,B                              ; $40: when USR returns, BASIC takes it for the high
                                        ; byte of a line number >= $40: the end, "0 OK"
    DI
    LD IX,Image-Entry                   ; IX -> drv.bin (no stack: the stack the driver gets
    ADD IX,BC                           ;  later lies elsewhere, and this block is overwritten)
    XOR A
    OUT ($FE),A
    LD HL,$5800                         ; black attributes
    LD DE,$5801
    LD BC,767
    LD (HL),A
    LDIR
    LD BC,$7FFD                         ; bank 0, 48 BASIC ROM (as TR-DOS starts the game)
    LD A,$10
    OUT (C),A
    LD BC,$00E7                         ; (B = 0: no contended I/O)
    IN A,(C)                            ; the +D in: ROM $0000, RAM $2000
    PUSH IX
    POP HL
    LD DE,$2000
    LD BC,ImageEnd-Image
    LDIR
    JP PD_BOOT
Image:
    INCBIN "drv.bin"
ImageEnd:
