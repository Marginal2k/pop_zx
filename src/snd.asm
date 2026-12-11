;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128)
; Sound effects: the part that lives in a program (see snd.inc).
;==============================================================================

; SFX: play effect A (SFX_xxx). Keeps BC DE HL IX IY; AF is lost.
; Nothing happens when no sound device was found at boot.
SFX     PUSH    BC
        LD      B,A
        LD      A,(SND_DEV)
        OR      A
        LD      A,B
        POP     BC
        RET     Z
        OUT     (GSDAT),A       ; General Sound: sample handle, then "play effect"
        LD      A,#39
        OUT     (GSCOM),A
        PUSH    BC
        LD      B,0
SFXW    IN      A,(GSCOM)       ; wait until the card has taken the command (a few ms at most)
        RRCA
        JR      NC,SFXX
        DJNZ    SFXW
SFXX    POP     BC
        RET

; Floor button pressed (called from the kernel through SNDV_BTN_DN)
SFXBTN  LD      A,SFX_BUTTON_PRESSED
        JR      SFX

; Prince's sprite A is about to be drawn: footsteps on the frames where a foot lands.
; Keeps everything.
SFXSPR  PUSH    AF
        PUSH    HL
        LD      HL,LASTSPR
        CP      (HL)
        LD      (HL),A
        JR      Z,SFXSX         ; the same frame drawn again
        CP      9               ; run cycle 8..15: feet land on 9 and 13
        JR      Z,SFXST
        CP      13
        JR      NZ,SFXSX
SFXST   LD      A,SFX_FOOTSTEP
        CALL    SFX
SFXSX   POP     HL
        POP     AF
        RET
LASTSPR DEFB    #FF

; A gate on screen moves: (HL) = its counter (below 46 it rises, from 165 it comes down).
; A tick every 8 counts. Keeps everything but AF.
SFXGATE LD      A,(HL)
        AND     7
        RET     NZ
        LD      A,(HL)
        CP      165
        LD      A,SFX_GATE_OPENING
        JR      C,SFX
        LD      A,SFX_GATE_CLOSING
        JR      SFX

; One-instruction effects with AF kept, for places where A or the flags are live
SFXSLAM PUSH    AF              ; gate has come down
        LD      A,SFX_GATE_STOP
        JR      SFXK
SFXLOOS PUSH    AF              ; loose floor starts to shake
        LD      A,SFX_LOOSE_SHAKE_1
        JR      SFXK
SFXDOOR PUSH    AF              ; level exit starts to open
        LD      A,SFX_LEVELDOOR_SLIDING
        JR      SFXK
SFXKHUR PUSH    AF              ; prince hit
        LD      A,SFX_KID_HURT
        JR      SFXK
SFXGHUR PUSH    AF              ; guard hit
        LD      A,SFX_GUARD_HURT
        JR      SFXK
SFXBUMP PUSH    AF              ; ran into a wall
        LD      A,SFX_BUMPED
        JR      SFXK
SFXCLSH PUSH    AF              ; blade against blade
        LD      A,SFX_SWORD_VS_SWORD
SFXK    CALL    SFX
        POP     AF
        RET
