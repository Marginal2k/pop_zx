;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128)
; Sound bank: the 128K page that holds the game's music (page 4, at #C000).
;
;   #C000  the author's Sound Tracker player and tunes (res/music.bin)
;   after  SNDTICK - our per-frame entry - and the AY sound effects
;
; The kernel's interrupt routine (MUSIC) pages this bank in and executes the
; three bytes at AMUS. The game keeps "CALL SNDTICK" there (snd.asm, SNDON).
; SNDTICK plays one frame of the current jingle, if any, then one frame of the
; current AY effect on top of it.
;
; An effect is requested by writing its number to SNDREQ (a spare byte in the
; kernel, visible from any page); SFX in snd.asm does that when there is no
; General Sound card. Format of the effects: tools/aybank.py.
;==============================================================================

        INCLUDE "kernel_api.inc"

MUSLEN  EQU     11244           ; the original block (the file is padded to whole sectors)

        ORG     #C000
        INCBIN  "music.bin",0,MUSLEN

SNDTICK LD      HL,(JTUNE)      ; the jingle: its "play one frame" routine, or 0
        LD      A,H
        OR      L
        CALL    NZ,JPHL
        LD      HL,SNDREQ       ; a new effect asked for?
        LD      A,(HL)
        OR      A
        JR      Z,TK1
        LD      (HL),0
        ADD     A,A
        LD      L,A
        LD      H,0
        LD      DE,AYSFX_TAB-2
        ADD     HL,DE
        LD      E,(HL)
        INC     HL
        LD      D,(HL)
        LD      A,D
        OR      E
        JR      Z,TK1           ; this effect has no AY version
        PUSH    DE
        CALL    SFXOFF          ; cut the one that is playing
        POP     HL
        LD      DE,OWNMIX
        LD      BC,4
        LDIR                    ; header: OWNMIX, 0, OWNREG
        LD      (SFXPTR),HL
        XOR     A
        LD      (SFXWAIT),A
TK1     LD      HL,(SFXPTR)
        LD      A,H
        OR      L
        RET     Z               ; no effect
        LD      A,(SFXWAIT)
        OR      A
        JR      Z,TK2
        DEC     A               ; a frame without changes
        LD      (SFXWAIT),A
        JR      TKOUT
TK2     LD      A,(HL)
        INC     HL
        CP      #7F
        JR      NZ,TK3
        LD      HL,0            ; end of the effect
        LD      (SFXPTR),HL
        JR      SFXOFF
TK3     BIT     7,A
        JR      Z,TK4
        AND     #7F             ; this frame and A more: nothing changes
        LD      (SFXWAIT),A
        LD      (SFXPTR),HL
        JR      TKOUT
TK4     LD      C,A             ; bits 0..5: R8..R13 follow; bit 6: a mask for R0..R7 follows
        XOR     A
        BIT     6,C
        JR      Z,TK5
        LD      A,(HL)
        INC     HL
TK5     LD      DE,SFXREG
        CALL    TKM8            ; R0..R7
        LD      A,C
        AND     #3F
        CALL    TKM8            ; R8..R13
        LD      (SFXPTR),HL

; Write the effect's registers to the chip - all of them, every frame: the jingle
; player has just written its own.
TKOUT   LD      HL,SFXREG
        LD      DE,(OWNREG)     ; bit n = register n belongs to the effect
        XOR     A               ; register number
TKO1    SRL     D
        RR      E
        JR      NC,TKO3
        LD      BC,#FFFD
        OUT     (C),A
        CP      7
        JR      NZ,TKO2
        PUSH    AF              ; mixer: leave the bits of the channels that are not ours
        IN      A,(C)
        LD      B,A
        LD      A,(OWNMIX)
        CPL
        AND     B
        LD      B,A
        LD      A,(OWNMIX)
        AND     (HL)
        OR      B
        LD      B,#BF
        OUT     (C),A
        POP     AF
        JR      TKO3
TKO2    LD      B,#BF
        PUSH    AF
        LD      A,(HL)
        OUT     (C),A
        POP     AF
TKO3    INC     HL
        INC     A
        CP      14
        JR      NZ,TKO1
        RET

; A = mask, bit 0 first; (HL) = values of the set bits; DE -> 8 shadow registers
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

; Silence the channels of the effect
SFXOFF  LD      A,(OWNREG+1)    ; bits 0..2 = R8..R10
        LD      E,A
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

JPHL    JP      (HL)

JTUNE   DEFW    0               ; jingle "play" routine (set by IMUSIC in the game), 0 = none
SFXPTR  DEFW    0               ; next frame of the effect, 0 = none
SFXWAIT DEFB    0
OWNMIX  DEFB    0               ; header of the effect: mixer bits it owns,
        DEFB    0
OWNREG  DEFW    0               ; registers it owns
SFXREG  DEFS    16,0            ; the effect's registers

        INCLUDE "ay_sfx.inc"    ; AYSFX_TAB and the effects (build.py, tools/aybank.py)

SNDBANK_END
        ASSERT  $ <= #FFF8      ; room for the ZX0 overlap when the block is unpacked in place
