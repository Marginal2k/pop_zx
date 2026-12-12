;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128)
; Sound effects: the part that lives in a program (see snd.inc).
;==============================================================================

; SFX: play effect A (SFX_xxx). Keeps BC DE HL IX IY; AF is lost.
; With a General Sound card the sample is played there, otherwise the AY version
; (sndbank.asm) is asked for.
SFX     PUSH    BC
        LD      B,A
        LD      A,(SND_DEV)
        OR      A
        LD      A,B
        POP     BC
        JR      NZ,SFXGS
        PUSH    HL              ; no card: leave the number for the AY player (sndbank.asm),
        PUSH    BC              ; in the first free of its four request bytes
        LD      HL,SNDREQ
        LD      B,4
SFXQ    INC     (HL)
        DEC     (HL)
        JR      Z,SFXQ1
        INC     HL
        DJNZ    SFXQ
        DEC     HL              ; all taken: the last one gives way
SFXQ1   LD      (HL),A
        POP     BC
        POP     HL
        RET
SFXGS   OUT     (GSDAT),A       ; General Sound: sample handle, then "play effect"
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
        JR      Z,SFXST
        CP      17              ; braking stride
        JR      Z,SFXST
        CP      45              ; landing after a running jump
        JR      Z,SFXST
        CP      68              ; careful step
        JR      NZ,SFXSX
SFXST   XOR     A
        LD      (BUMPED),A
        LD      A,SFX_FOOTSTEP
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
SFXLOO3 PUSH    AF              ; loose floor breaks away
        LD      A,SFX_LOOSE_SHAKE_3
        JR      SFXK
SFXCRSH PUSH    AF              ; fallen floor tile hits the ground
        LD      A,SFX_TILE_CRASHING
        JR      SFXK
SFXFALL PUSH    AF              ; falling too far to survive: the scream
        LD      A,SFX_FALLING
        JR      SFXK
SFXSPKD PUSH    AF              ; impaled on spikes
        LD      A,SFX_SPIKED
        JR      SFXK
SFXCHMD PUSH    AF              ; cut by the blades
        LD      A,SFX_CHOMPED
        JR      SFXK
SFXDRNK PUSH    AF              ; drinks a potion
        LD      A,SFX_DRINK
        JR      SFXK
SFXDRAW PUSH    AF              ; draws the sword
        LD      A,SFX_DRAW_SWORD
        JR      SFXK
SFXSWNG PUSH    AF              ; strikes
        LD      A,SFX_SWORD_MOVING
        JR      SFXK
SFXGRAB PUSH    AF              ; catches a ledge
        LD      A,SFX_GRAB
        JR      SFXK
SFXSKEL PUSH    AF              ; the skeleton comes alive (level 3)
        LD      A,SFX_SKEL_ALIVE
        JR      SFXK
SFXMIRR PUSH    AF              ; through the mirror (level 4)
        LD      A,SFX_JUMP_THROUGH_MIRROR
        JR      SFXK
SFXDCLS PUSH    AF              ; prince has left through the exit: the door shuts
        LD      A,SFX_LEVELDOOR_CLOSING
        JR      SFXK
SFXBUMP PUSH    AF              ; ran into a wall: once, until the prince takes a step again
        LD      A,(BUMPED)      ; (the game retries the move for as long as the key is held)
        OR      A
        JR      NZ,SFXBU1
        INC     A
        LD      (BUMPED),A
        LD      A,SFX_BUMPED
        JR      SFXK
SFXBU1  POP     AF
        RET
BUMPED  DEFB    0
SFXCLSH PUSH    AF              ; blade against blade
        LD      A,SFX_SWORD_VS_SWORD
SFXK    CALL    SFX
        POP     AF
        RET

; Landed after a fall. HEI = floors fallen beyond the first: 0 soft, 1 hard (costs a life), 2+ fatal.
SFXLAND PUSH    AF
        LD      A,(HEI)
        OR      A
        LD      A,SFX_SOFT_LAND
        JR      Z,SFXK
        LD      A,(HEI)
        DEC     A
        LD      A,SFX_MEDIUM_LAND
        JR      Z,SFXK
        LD      A,SFX_FELL_TO_DEATH
        JR      SFXK

; Blades on screen were just drawn: one snap when the kernel reports them shut
; (STPOS is #FF while they are open).
SFXBLAD PUSH    AF
        PUSH    HL
        LD      HL,LASTBL
        LD      A,(STPOS)
        INC     A
        JR      Z,SFXBO
        LD      A,(HL)
        LD      (HL),1
        OR      A
        JR      NZ,SFXBX
        LD      A,SFX_CHOMPER
        CALL    SFX
        JR      SFXBX
SFXBO   LD      (HL),A
SFXBX   POP     HL
        POP     AF
        RET
LASTBL  DEFB    0

; SNDON: let the kernel's interrupt routine call our per-frame entry in the sound bank.
; SNDOFF: stop that (before another program or another bank is loaded). Keep everything.
SNDON   PUSH    AF
        PUSH    HL
        DI
        LD      HL,SNDTICK
        LD      (AMUS+1),HL
        LD      A,#CD
        LD      (AMUS),A
        POP     HL
        POP     AF
        RET
SNDOFF  PUSH    AF
        PUSH    HL
        PUSH    BC
        XOR     A
        LD      (AMUS),A
        LD      H,A
        LD      L,A
        LD      (AMUS+1),HL
        LD      HL,SNDREQ
        LD      B,5
SNDO1   LD      (HL),A
        INC     HL
        DJNZ    SNDO1
        LD      A,8             ; nobody will finish the notes that are sounding: silence the chip
SNDO2   LD      BC,#FFFD
        OUT     (C),A
        LD      B,#BF
        LD      L,0
        OUT     (C),L
        INC     A
        CP      11
        JR      NZ,SNDO2
        POP     BC
        POP     HL
        POP     AF
        RET

; JINGLE: play jingle A (J_xxx) on the AY. Keeps everything but AF.
JINGLE  LD      (SNDREQ+4),A
        RET

; SNDINIT: called when a level (re)starts. The "prince appears" jingle plays only
; the first time, not after every death.
SNDINIT CALL    SNDON
    IF LVL != 13
        LD      A,(JFIRST)
        OR      A
        RET     Z
        XOR     A
        LD      (JFIRST),A
        LD      A,J_START
        JR      JINGLE
JFIRST  DEFB    1
    ELSE
        RET                     ; level 13 is the second half of level 12
    ENDIF

; JWAIT: wait until our jingle has finished (any key cuts the wait short)
JWAIT   PUSH    AF
        PUSH    BC
        PUSH    DE
        PUSH    HL
JWAIT1  HALT
        CALL    INJOY
        CP      #FF
        JR      NZ,JWAIT2
        LD      A,(SNDREQ+4)    ; asked for, not yet started
        OR      A
        JR      NZ,JWAIT1
        LD      A,(PAGE)
        LD      B,A
        LD      A,20
        CALL    SETPAGE
        LD      HL,(JNGPTR)
        LD      A,B
        CALL    SETPAGE
        LD      A,H
        OR      L
        JR      NZ,JWAIT1
JWAIT2  POP     HL
        POP     DE
        POP     BC
        POP     AF
        RET

; A potion is being drunk: the gulp, and the tune of a small or a big potion
; (the game has just set bit 4 of (IY+55) for a big one).
SFXPOT  PUSH    AF
        LD      A,J_SMALL_POTION
        BIT     4,(IY+55)
        JR      Z,SFXPO1
        LD      A,J_BIG_POTION
SFXPO1  CALL    JINGLE
        LD      A,SFX_DRINK
        JP      SFXK

; Jingles on events; all keep AF
JLVEND  PUSH    AF              ; the prince walks into the exit
    IF LVL != 12
        LD      A,J_LEVEL_END
        CALL    JINGLE
    ENDIF
        POP     AF
        RET
JMEET   PUSH    AF              ; an enemy comes into play: on level 13 it is Jaffar (once)
    IF LVL == 13
        LD      A,(JMET)
        OR      A
        JR      NZ,JMEET1
        INC     A
        LD      (JMET),A
        LD      A,J_MEET_JAFFAR
        CALL    JINGLE
    ENDIF
JMEET1  POP     AF
        RET
JMET    DEFB    0
JFLOAT  PUSH    AF              ; the slow fall of level 7
        LD      A,J_WEIGHTLESS
        CALL    JINGLE
        POP     AF
        RET
