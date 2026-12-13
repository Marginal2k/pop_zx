;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128, Timex FDD 3000 / TOS)
; The part of the disk driver in the RAM of the FDD interface (#2154-#23FF).
; Installed by install.asm, called by the main-memory driver (disk_io.asm) with
; the interface paged in (RST 8 with IY = 0) and interrupts off; returns through
; #0604, which pages the Spectrum ROM back.
;
;   #2154   BC = sector inside the file "START", HL = address, DE = bytes (not 0):
;           read exactly DE bytes.  An error: red border and again.
;==============================================================================
        DEVICE  ZXSPECTRUM48

        DEFINE  TOS_VARS #2000          ; variables of tosio: in the data buffer of the interface
        DEFINE  TURBO_VARS #2048

        IFDEF   TWODISK
TS_ORG_SWAP EQU #8000 + 9               ; station: ts_swap (turbo.asm)
        ORG     #2060
; #2060  another disk: A = "1" / "2". out: Z and NC = the game file of that disk is found
SWAP    CP      "2"
        JR      Z,SW_2
        LD      A," "                   ; disk 1: "PRINCE", disk 2: "PRINCE2"
SW_2    LD      (tos_bc+1),A
        LD      A,#FF                   ; the current drive
        LD      (tos_a),A
        LD      HL,(SW_CDP)
        LD      (tos_hl),HL
        LD      HL,(SW_FMT)
        LD      (tos_de),HL
        LD      HL,TS_ORG_SWAP
        LD      (tos_iy),HL
        LD      A,TOS_RUN
        LD      (tos_cmd),A
        CALL    tos_putcom
        CALL    NC,tos_result
        JR      C,SW_X
        OR      A                       ; TOS error code
SW_X    JP      #0604
SW_CDP  DEFW    0                       ; set by install.asm
SW_FMT  DEFW    0
        ASSERT  $ <= #2154
        DEFS    #2154-$,0
        ENDIF

        ORG     #2154
RES_START
        LD      (turbo_pos),BC
        PUSH    BC
        PUSH    DE
        PUSH    HL
        CALL    turbo_load
        POP     HL
        POP     DE
        POP     BC
        JR      C,RES_ERR
        JR      NZ,RES_ERR
        LD      A,(RES_RED)             ; read after an error: the border black again
        OR      A
        JP      Z,#0604
        XOR     A
        LD      (RES_RED),A
        OUT     (#FE),A
        JP      #0604
RES_ERR LD      A,2
        LD      (RES_RED),A
        OUT     (#FE),A
        JR      RES_START
RES_RED DEFB    0

        INCLUDE "turbo_core.asm"
        INCLUDE "tosio.asm"
RES_END
        ASSERT  RES_END <= #2400
