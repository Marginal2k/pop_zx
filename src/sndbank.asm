;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128)
; Sound bank: the 128K page that holds the game's music (page 4, at #C000).
;
;   #C000  the author's Sound Tracker player and tunes (res/music.bin)
;   after  SNDTICK - our per-frame entry - and the AY sound effects
;
; The kernel's interrupt routine (MUSIC) pages this bank in and executes the
; three bytes at AMUS. The game keeps "CALL SNDTICK" there (snd.asm, SNDON).
; SNDTICK plays, in this order, one frame of: the author's jingle, our jingle,
; and up to three effects - one per AY channel (footsteps C, gates A, the rest B),
; each written over what the layers below put on its channel. An effect that
; needs the whole chip silences the other two while it lasts.
;
; Requests come through 5 spare bytes of the kernel, visible from any page:
; SNDREQ+0..3 effect numbers (SFX in snd.asm, when there is no General Sound),
; SNDREQ+4 a jingle number (JINGLE). Format of the data: tools/aybank.py.
;==============================================================================

        INCLUDE "kernel_api.inc"

MUSLEN  EQU     11244           ; the original block (the file is padded to whole sectors)

        ORG     #C000
        INCBIN  "music.bin",0,MUSLEN

SNDTICK LD      HL,(JTUNE)      ; the author's jingle: its "play one frame" routine, or 0
        LD      A,H
        OR      L
        CALL    NZ,JPHL
        LD      HL,SNDREQ+4     ; one of our jingles asked for?
        LD      A,(HL)
        OR      A
        JR      Z,TK0
        LD      (HL),0
        LD      DE,AYJNG_TAB-2
        CALL    TABLE
        LD      IX,SLJ
        CALL    SLSTART
TK0     LD      HL,SNDREQ       ; effects asked for (up to 4 a frame)
        LD      B,4
TKR     LD      A,(HL)
        OR      A
        JR      Z,TKR1
        LD      (HL),0
        PUSH    HL
        PUSH    BC
        CALL    FXSTART
        POP     BC
        POP     HL
TKR1    INC     HL
        DJNZ    TKR
        LD      IX,SLJ          ; one frame of every layer, the jingle first: effects sound over it
        CALL    SLRUN
        LD      IX,SL0
        CALL    SLRUN
        LD      IX,SL1
        CALL    SLRUN
        LD      IX,SL2
; SLRUN: one frame of the layer IX
SLRUN   LD      L,(IX+0)
        LD      H,(IX+1)
        LD      A,H
        OR      L
        RET     Z               ; nothing plays here
        LD      A,(IX+2)
        OR      A
        JR      Z,SR2
        DEC     (IX+2)          ; a frame without changes
        JR      SROUT
SR2     LD      A,(HL)
        INC     HL
        CP      #7F
        JR      Z,SLSTOP        ; end
        BIT     7,A
        JR      Z,SR4
        AND     #7F             ; this frame and A more: nothing changes
        LD      (IX+2),A
        JR      SR6
SR4     LD      C,A             ; bits 0..5: R8..R13 follow; bit 6: a mask for R0..R7 follows
        XOR     A
        BIT     6,C
        JR      Z,SR5
        LD      A,(HL)
        INC     HL
SR5     PUSH    HL              ; (the data pointer)
        PUSH    IX
        POP     HL
        LD      DE,6
        ADD     HL,DE
        EX      DE,HL           ; DE -> the layer's registers
        POP     HL
        CALL    TKM8            ; R0..R7
        LD      A,C
        AND     #3F
        CALL    TKM8            ; R8..R13
SR6     LD      (IX+0),L
        LD      (IX+1),H
; Write the layer's registers to the chip - all of them, every frame: the layers
; below have just written theirs.
SROUT   PUSH    IX
        POP     HL
        LD      DE,6
        ADD     HL,DE
        LD      E,(IX+4)        ; bit n = register n belongs to this layer
        LD      D,(IX+5)
        XOR     A               ; register number
SRO1    SRL     D
        RR      E
        JR      NC,SRO3
        LD      BC,#FFFD
        OUT     (C),A
        CP      7
        JR      NZ,SRO2
        PUSH    AF              ; mixer: leave the bits of the channels that are not ours
        IN      A,(C)
        LD      B,A
        LD      A,(IX+3)
        CPL
        AND     B
        LD      B,A
        LD      A,(IX+3)
        AND     (HL)
        OR      B
        LD      B,#BF
        OUT     (C),A
        POP     AF
        JR      SRO3
SRO2    LD      B,#BF
        PUSH    AF
        LD      A,(HL)
        OUT     (C),A
        POP     AF
SRO3    INC     HL
        INC     A
        CP      14
        JR      NZ,SRO1
        RET

; SLSTOP: end what plays in the layer IX and silence its channels
SLSTOP  LD      A,(IX+0)
        OR      (IX+1)
        RET     Z
        XOR     A
        LD      (IX+0),A
        LD      (IX+1),A
        LD      E,(IX+5)        ; bits 0..2 = R8..R10
        LD      A,8
        LD      D,0
SO1     RR      E
        JR      NC,SO2
        LD      BC,#FFFD
        OUT     (C),A
        LD      B,#BF
        OUT     (C),D
SO2     INC     A
        CP      11
        JR      NZ,SO1
        RET

; SLSTART: HL -> effect (header + frames); start it in the layer IX
SLSTART PUSH    HL
        CALL    SLSTOP
        POP     HL
        LD      A,(HL)
        LD      (IX+3),A        ; mixer bits it owns
        INC     HL
        INC     HL
        LD      A,(HL)
        LD      (IX+4),A        ; registers it owns
        INC     HL
        LD      A,(HL)
        LD      (IX+5),A
        INC     HL
        LD      (IX+0),L
        LD      (IX+1),H
        LD      (IX+2),0
        RET

; FXSTART: start effect A. One-channel effects go to the layer of their channel;
; an effect that takes the whole chip stops the other two and uses layer 0.
FXSTART LD      DE,AYSFX_TAB-2
        CALL    TABLE
        RET     Z               ; this effect has no AY version
        INC     HL
        LD      A,(HL)          ; 0..2 = channel, 3 = whole chip
        DEC     HL
        LD      IX,SL0
        CP      3
        JR      NZ,FX1
        PUSH    HL
        LD      IX,SL1
        CALL    SLSTOP
        LD      IX,SL2
        CALL    SLSTOP
        POP     HL
        LD      IX,SL0
        JR      SLSTART
FX1     OR      A
        JR      Z,SLSTART
        LD      IX,SL1
        DEC     A
        JR      Z,SLSTART
        LD      IX,SL2
        JR      SLSTART

; TABLE: A = number (1..), DE = table - 2  ->  HL = entry, Z if it is 0
TABLE   ADD     A,A
        LD      L,A
        LD      H,0
        ADD     HL,DE
        LD      A,(HL)
        INC     HL
        LD      H,(HL)
        LD      L,A
        OR      H
        RET

; A = mask, bit 0 first; (HL) = values of the set bits; DE -> 8 registers
TKM8    LD      B,8
TKM1    RRA
        JR      NC,TKM2
        PUSH    AF
        LD      A,(HL)
        LD      (DE),A
        INC     HL
        POP     AF
TKM2    INC     DE
        DJNZ    TKM1
        RET

JPHL    JP      (HL)

JTUNE   DEFW    0               ; the author's jingle "play" routine (IMUSIC in the game), 0 = none
; A layer: +0 next frame (0 = idle), +2 frames to wait, +3 mixer bits owned,
;          +4 registers owned (word), +6 its 14 registers (+2 spare)
SLJ     DEFS    22,0            ; our jingle
SL0     DEFS    22,0            ; effects on channel A, or one that takes the whole chip
SL1     DEFS    22,0            ; effects on channel B
SL2     DEFS    22,0            ; effects on channel C

        INCLUDE "ay_sfx.inc"    ; AYSFX_TAB and the effects (build.py, tools/aybank.py)

SNDBANK_END
        ASSERT  $ <= #FFF8      ; room for the ZX0 overlap when the block is unpacked in place
