;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128)
; General Sound: detect the card and upload the sound effects.
; A transient program: the boot loader reads it to #8000 and calls it once,
; while the loading screen is up. On success SND_DEV = 1.
;
; The sample bank (res/sfx) is one byte stream cut into chunks of whole sectors
; (build/obj/gs_bank.inc). Each chunk is read to GSBUF through the disk layer
; and fed to the card.
;
; The GS handshake, detection and upload are the ones proven in the owner's
; International Kickboxing GS edition (classic ROMs 1.04/1.05 are slow to
; answer after a file, hence the long waits).
;==============================================================================

        INCLUDE "disk.inc"
        INCLUDE "snd.inc"

GSBUF   EQU     #C000           ; chunk buffer (free at boot)

        ORG     #8000

        LD      (GBASE),HL      ; HL = first sector of the disk map (see boot.asm)
        LD      HL,GS_CHUNKS    ; relative sector numbers -> sector, track
GFIX    LD      E,(HL)
        INC     HL
        LD      D,(HL)
        DEC     HL
        LD      A,D
        OR      E
        JR      Z,GFIXED        ; end of the list
        PUSH    HL
        LD      HL,(GBASE)
        ADD     HL,DE
        EX      DE,HL
        POP     HL
        LD      A,E
        AND     15
        LD      (HL),A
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
        LD      (HL),A
        LD      DE,7
        ADD     HL,DE
        JR      GFIX
GFIXED  CALL    KSETUP          ; joystick
    IFDEF NO_GS
        RET                     ; a disk without the sample bank (Opus): the joystick only
    ENDIF
        CALL    DETECT
        RET     C               ; no card (or too little RAM): the game stays silent on GS
        CALL    SENDALL
        RET     C
        LD      A,1
        LD      (SND_DEV),A
        RET

; ---- handshake, all with timeouts
; WAITCMD: wait for the command bit to clear, HL = timeout in ~1 ms steps. CF = timed out
WAITCMD IN      A,(GSCOM)
        RRCA
        RET     NC
        LD      B,0
WCD     DJNZ    WCD
        DEC     HL
        LD      A,H
        OR      L
        JR      NZ,WAITCMD
        SCF
        RET
SCL     OUT     (GSCOM),A       ; send a command, wait up to ~30 s
        LD      HL,30000
        JR      WAITCMD
SCT     OUT     (GSCOM),A       ; send a command, wait up to ~0.6 s
        LD      HL,600
        JR      WAITCMD
GDT     LD      HL,600          ; wait for a byte from the card, read it. CF = timed out
GDL     IN      A,(GSCOM)
        RLCA
        JR      C,GDR
        LD      B,0
GDD     DJNZ    GDD
        DEC     HL
        LD      A,H
        OR      L
        JR      NZ,GDL
        SCF
        RET
GDR     IN      A,(GSDAT)
        OR      A
        RET

; DETECT: a card that answers and has GS_NEED bytes of RAM. CF = no.
; Status bits must set and clear twice in a row (tried for up to ~11 s: a card
; may still be testing its RAM after power-on), then #AA and #55 must echo
; through the card's port 3 (command #10).
DETECT  XOR     A
        OUT     (GSCOM),A
        CALL    WAIT10
        LD      B,200
DTW     PUSH    BC
        CALL    BITST
        POP     BC
        JR      Z,DTOK
        DJNZ    DTW
        SCF
        RET
DTOK    CALL    GSCHK
        INC     E               ; E = #FF: the card echoes
        SCF
        RET     NZ
        LD      A,#F3           ; warm restart (no RAM test)
        OUT     (GSCOM),A
        LD      HL,3000
        CALL    WAITCMD
        RET     C
        LD      A,#20           ; total RAM, 3 bytes, low first
        CALL    SCT
        RET     C
        CALL    GDT
        RET     C
        LD      E,A
        CALL    GDT
        RET     C
        LD      D,A
        CALL    GDT
        RET     C               ; A:D:E = total
        CP      GS_NEED >> 16
        JR      NZ,DTC
        LD      A,D
        CP      (GS_NEED >> 8) & 255
        JR      NZ,DTC
        LD      A,E
        CP      GS_NEED & 255
DTC     RET                     ; CF = total < need

BITST   CALL    BITS1           ; Z = data bit set and both bits cleared again, twice
        RET     NZ
BITS1   OUT     (GSDAT),A
        CALL    WAIT10
        IN      A,(GSCOM)
        AND     #80
        CP      #80
        RET     NZ
        XOR     A
        OUT     (GSCOM),A
        CALL    WAIT10
        IN      A,(GSCOM)
        AND     #81
        RET
GSCHK   LD      A,#10           ; E = #FF when the card echoes #AA and #55
        LD      DE,#03FD
        LD      HL,#AA55
        LD      BC,GSDAT
        OUT     (C),D
        OUT     (GSCOM),A
        CALL    WAIT10
        OUT     (C),H
        CALL    WAIT10
        IN      A,(C)
        CP      H
        JR      NZ,GSCN
        INC     E
GSCN    OUT     (C),D
        LD      A,#10
        OUT     (GSCOM),A
        CALL    WAIT10
        OUT     (C),L
        CALL    WAIT10
        IN      A,(C)
        CALL    WAIT10
        CP      L
        RET     NZ
        INC     E
        RET
WAIT10  PUSH    AF              ; ~28 ms
        PUSH    BC
        LD      BC,3750
W10     DEC     BC
        LD      A,B
        OR      C
        JR      NZ,W10
        POP     BC
        POP     AF
        RET

; ---- the sample stream
; REFILL: next chunk of the bank into GSBUF. CF = no more chunks
REFILL  LD      HL,(CHUNKP)
        LD      A,(HL)
        INC     HL
        OR      (HL)
        DEC     HL
        SCF
        RET     Z               ; entry 0,0 = end of the list
        PUSH    HL
        EX      DE,HL
        LD      HL,GSBUF
        CALL    DSK_READX
        POP     HL
        PUSH    HL
        LD      DE,4
        ADD     HL,DE
        LD      E,(HL)
        INC     HL
        LD      D,(HL)
        LD      (BUFN),DE       ; bytes in the buffer
        POP     HL
        LD      DE,8
        ADD     HL,DE
        LD      (CHUNKP),HL
        LD      HL,GSBUF
        LD      (BUFP),HL
        OR      A
        RET

; SENDN: send C:DE bytes (24 bit) of the stream to the card. CF = error
SENDN   LD      A,C
        OR      D
        OR      E
        RET     Z
        LD      HL,(BUFN)
        LD      A,H
        OR      L
        JR      NZ,SNB
        PUSH    BC
        PUSH    DE
        CALL    REFILL
        POP     DE
        POP     BC
        RET     C
        LD      HL,(BUFN)
SNB     LD      A,C             ; chunk = min(BUFN, C:DE)
        OR      A
        JR      NZ,SNK
        LD      A,H
        CP      D
        JR      C,SNK
        JR      NZ,SND
        LD      A,L
        CP      E
        JR      C,SNK
SND     LD      H,D
        LD      L,E
SNK     PUSH    HL
        EX      DE,HL
        OR      A
        SBC     HL,DE           ; (C:)DE -= chunk
        JR      NC,SN0
        DEC     C
SN0     EX      (SP),HL         ; HL = chunk, (SP) = what is left, low 16
        PUSH    BC
        LD      B,H
        LD      C,L
        LD      HL,(BUFN)
        OR      A
        SBC     HL,BC
        LD      (BUFN),HL
        LD      HL,(BUFP)
        LD      D,B
        LD      E,C
        LD      C,GSCOM
SNL     LD      A,(HL)
SNW     IN      B,(C)
        JP      M,SNW           ; data bit: the card has not taken the last byte yet
        OUT     (GSDAT),A
        INC     HL
        DEC     DE
        LD      A,D
        OR      E
        JP      NZ,SNL
        LD      (BUFP),HL
        POP     BC
        POP     DE
        JR      SENDN

; SENDALL: every sample of the bank. CF = error
SENDALL LD      IX,GS_RECS
SAR     LD      A,(IX+0)
        OR      A
        RET     Z
        LD      A,#38           ; load an effect sample (unsigned 8 bit)
        CALL    SCL
        RET     C
        LD      A,#D1           ; open the stream
        CALL    SCT
        RET     C
        LD      E,(IX+2)
        LD      D,(IX+3)
        LD      C,(IX+4)
        CALL    SENDN
        RET     C
SAW     IN      A,(GSCOM)
        RLCA
        JR      C,SAW           ; last byte taken
        LD      A,#D2           ; close the stream
        CALL    SCL
        RET     C
        LD      A,(IX+0)
        OUT     (GSDAT),A
        LD      A,#40           ; note = playback rate
        CALL    SCT
        RET     C
        LD      A,(IX+1)
        OUT     (GSDAT),A
        LD      A,#45           ; priority
        CALL    SCT
        RET     C
        LD      DE,5
        ADD     IX,DE
        JR      SAR

CHUNKP  DEFW    GS_CHUNKS
GBASE   DEFW    0
BUFN    DEFW    0
BUFP    DEFW    0

        INCLUDE "gs_bank.inc"   ; GS_NEED, GS_RECS (note, priority, length), GS_CHUNKS (disk entries)

        ALIGN   256             ; whole sectors: the boot loader sits in the driver's sector buffer
;------------------------------------------------------------------------------
; Kempston joystick: put the resident readers in place, see what is plugged in.
; (Here and not in the boot loader only because this block has the room.)
KSETUP
        LD      HL,KJOYSRC      ; the joystick reader goes over the BASIC line
        LD      DE,KJOY
        LD      BC,KJOYLEN
        LDIR
        EI                      ; Kempston present? Right after an interrupt the port of a machine
        LD      BC,#1000        ; without one does not return screen attributes yet; five low
KTEST   HALT                    ; bits clear 16 frames running = a joystick at rest
        IN      A,(#1F)
        OR      C
        LD      C,A
        DJNZ    KTEST
        LD      (KRAW),A
        AND     #1F
        JR      NZ,KNONE
        INC     A
        LD      (KEMPON),A
; Second button (bit 5 = jump: Next, Evo and other "extended" Kempstons). On a plain
; interface the three upper bits may be anything (a Scorpion returns disk controller
; signals there), so they are trusted only if all three were 0 at rest. Holding K
; while the game starts turns that decision over. Blue border = second button on.
        LD      A,C
        AND     #E0
        LD      B,A             ; 0 = looks like an extended one
        LD      A,#BF
        IN      A,(#FE)
        AND     4               ; K
        JR      NZ,KNOK
        LD      A,B
        SUB     1
        SBC     A,A             ; 0 -> #FF, anything else -> 0
        LD      B,A
KNOK    LD      A,B
        OR      A
        JR      NZ,KNONE
        LD      A,#3F
        LD      (KEXT),A
        LD      A,1
        OUT     (#FE),A
        LD      B,15
KBLUE   HALT
        DJNZ    KBLUE
        XOR     A
        OUT     (#FE),A
KNONE   DI
        RET

; INJOY of the kernel ends here: C = keys read so far, a 0 bit = pressed
; (0 fire, 1 up, 2 down, 3 right, 4 left); the caller's BC is on the stack.
KJOYSRC
        DISP    KJOY
        LD      A,0             ; KEMPON
        OR      A
        JR      Z,KJEND
        IN      A,(#1F)         ; 1 bits = pressed: 0 right, 1 left, 2 down, 3 up, 4 fire, 5 jump
        AND     #1F             ; KEXT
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
        RRA
        JR      NC,$+4
        RES     1,C             ; second button = up
KJEND   LD      A,C
        OR      #E0
        POP     BC
        RET
        ASSERT  $ <= KRAW
        ENT
KJOYLEN EQU     $-KJOYSRC


GSLOAD_END
