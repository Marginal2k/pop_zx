;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128, TR-DOS)
; Game engine, part 1 (original PR1..PR13 merged)
;
; Converted from the original TASM 3 sources to sjasmplus.
; Copy protection removed, disk positions are symbols from disk.inc.
;==============================================================================
; Build with -DLVL=n (1..13). Level specific code is under IF LVL.
        ORG     #A000+6144
BUF     DEFS    300
BUF1    DEFS    300
ROOM    DEFS    300
ROTT    DEFS    256

        ORG     29300

        JP      PRGGO
        JP      SFXBTN          ; SNDV_BTN_DN: floor button pressed (called by the kernel)
        RET                     ; SNDV_BTN_UP: floor button released
        DEFS    2,0
PRGGO   DI
    IF LVL < 2
STAX    LD      A,19
        CALL    SETPAGE
        LD      HL,#C000
        LD      DE,D_PRINCE2
        LD      BC,N_PRINCE2*256+5
        CALL    DSK_READ
        LD      HL,57458
        LD      DE,D_HIGH
        LD      BC,N_HIGH*256+5
        CALL    DSK_READ
        LD      HL,58608
        LD      DE,D_STEELMIR
        LD      BC,N_STEELMIR*256+5
        CALL    DSK_READ
        LD      HL,61200
        LD      DE,D_LONGGATE
        LD      BC,N_LONGGATE*256+5
        CALL    DSK_READ
        LD      A,20
        CALL    SETPAGE
        LD      HL,#C000
        LD      DE,D_MUSIC
        LD      BC,N_MUSIC*256+5
        CALL    DSK_READ
        EI
        CALL    TIMEON
    ENDIF
    IF LVL == 2 || LVL == 5 || LVL == 6 || LVL == 8 || LVL == 9 || LVL == 11
STAX    EI
        CALL    TIMEON
    ENDIF
    IF LVL == 3
STAX    LD      A,19
        CALL    SETPAGE
        LD      HL,#C000
        LD      DE,D_PRINCE2A
        LD      BC,N_PRINCE2A*256+5
        CALL    DSK_READ
        LD      HL,61200
        LD      DE,D_LONGGATA
        LD      BC,N_LONGGATA*256+5
        CALL    DSK_READ
        EI
        CALL    TIMEON
    ENDIF
    IF LVL == 4
STAX    LD      A,16
        CALL    SETPAGE
        LD      HL,55296
        LD      DE,D_TILESA
        LD      BC,N_TILESA*256+5
        CALL    DSK_READ
        LD      A,19
        CALL    SETPAGE
        LD      HL,#C000
        LD      DE,D_PRINCE2
        LD      BC,N_PRINCE2*256+5
        CALL    DSK_READ
        LD      HL,61200
        LD      DE,D_LONGGATE
        LD      BC,N_LONGGATE*256+5
        CALL    DSK_READ
        EI
        CALL    TIMEON
    ENDIF
    IF LVL == 7
STAX    LD      A,16
        CALL    SETPAGE
        LD      HL,55296
        LD      DE,D_TILES
        LD      BC,N_TILES*256+5
        CALL    DSK_READ
        EI
        CALL    TIMEON
    ENDIF
    IF LVL == 10
STAX    LD      A,16
        CALL    SETPAGE
        EI
        LD      HL,55296
        LD      DE,D_TILESA
        LD      BC,N_TILESA*256+5
        CALL    DSK_READ
        CALL    TIMEON
    ENDIF
    IF LVL == 12
STAX    LD      A,19
        CALL    SETPAGE
        LD      HL,#C000
        LD      DE,D_PRINCE2B
        LD      BC,N_PRINCE2B*256+5
        CALL    DSK_READ
        LD      HL,57458
        LD      DE,D_HIGH
        LD      BC,N_HIGH*256+5
        CALL    DSK_READ
        LD      HL,58608
        LD      DE,D_STEELMIR
        LD      BC,N_STEELMIR*256+5
        CALL    DSK_READ
        LD      HL,61200
        LD      DE,D_LONGGATB
        LD      BC,N_LONGGATB*256+5
        CALL    DSK_READ
        EI
BEGIN   CALL    TIMEON
    ENDIF
    IF LVL > 12
STAX    LD      A,19
        CALL    SETPAGE
        LD      HL,#C000
        LD      DE,D_PRINCE2C
        LD      BC,N_PRINCE2C*256+5
        CALL    DSK_READ
        LD      A,16
        CALL    SETPAGE
        EI
        CALL    TIMEON
    ENDIF
        LD      A,23
        CALL    SETPAGE
        LD      HL,#C000
        LD      DE,#C001
        LD      (HL),L
        LD      BC,#1AFF
        LDIR
        LD      HL,LEVEL1
        LD      DE,#C000
        LD      BC,2000
        LDIR
        LD      A,16
        CALL    SETPAGE
        LD      HL,#C000
        LD      DE,#C001
        LD      (HL),0
        LD      BC,6144
        LDIR
        LD      A,LENGHT+1
        LD      (AHEI+1),A
        LD      HL,LENGHT+10
        LD      (AHEI1+1),HL
        LD      A,(ALLIV)
        LD      (BEGLIV1),A
        LD      HL,GATES
        LD      (AGATES),HL
    IF LVL < 2
        LD      HL,#B4A9
        LD      (PST1+1),HL
    ENDIF
    IF LVL == 12
        LD      HL,#A6A7
        LD      (PST1+1),HL
    ENDIF
START   LD      HL,#5B00
        LD      A,#FF
        LD      B,0
MALP    LD      (HL),A
        INC     HL
        DJNZ    MALP
    IF LVL > 6
        CALL    DELFLIP
    ENDIF
        CALL    CLS
        LD      (IY+55),0
        LD      (IY+71),0
        LD      (IY+118),0
    IF LVL <= 9
        LD      A,2
    ENDIF
        CALL    5633
        LD      HL,#5800+(32*22)
        LD      A,#42
        LD      B,8
GRID    LD      (HL),A
        INC     HL
        DJNZ    GRID
        LD      B,16
        LD      A,7
GRID1   LD      (HL),A
        INC     HL
        DJNZ    GRID1
        LD      A,#06
        LD      B,8
GRID2   LD      (HL),A
        INC     HL
        DJNZ    GRID2
        CALL    FROT
        CALL    INIT
        LD      (STACK),SP
        LD      A,16
        CALL    SETPAGE
        LD      HL,NLEV
        LD      DE,#B60B
        CALL    MESS
        XOR     A
        LD      (23673),A
        LD      (23672),A
        CALL    PLACE
        CALL    MAKEDE
        XOR     A
        LD      (FLAG),A
WAIT    LD      B,0
        CALL    PUTMAN
        XOR     A
        LD      (KIND),A
        LD      A,(FFLAG)
        AND     A
        JR      NZ,NOREADY
        LD      A,(TOKEN)
        AND     A
        JR      NZ,NOREADY
        BIT     0,(IY+55)
        JR      Z,NOREADY
        LD      A,(WNDS)
        AND     A
        JP      Z,NOREADY
        LD      A,(LEV1)
        LD      C,A
        LD      A,(LEV)
        CP      C
        JR      NZ,NOREADY
        CALL    TCLEAR
        JR      C,NOREADY
        BIT     1,(IY+71)
        JP      Z,GOREADY
NOREADY CALL    INJOY
        CP      #FF
        JR      Z,WAIT
        BIT     0,A
        JP      Z,FIRE
        LD      HL,FLAG
        RES     2,(HL)
        BIT     2,A
        JP      Z,GODOWN
        BIT     1,A
        JP      Z,GOJUMP1
        BIT     4,A
        JR      NZ,NLEFT
        LD      A,(DIR)
        AND     A
        JP      Z,RUNN
        JP      ROTATION
NLEFT   BIT     3,A
        JR      NZ,NRIG
        LD      A,(DIR)
        AND     A
        JP      Z,ROTATION
        JP      RUNN
NRIG    JR      WAIT

STACK   DEFW    0
;KIND 0-Stand,1-Run,2-Jump1,3-Jump2
;4-Battle 5-Dead,6-Care,7-ToUp
FLAG    DEFB    0
BEGLIV  DEFB    0
BEGLIV1 DEFB    0
FFLAG   DEFB    0
CFLAG   DEFB    0
MCOUNT  DEFB    0
ROTATION
        LD      IX,ROT
        LD      B,4
        CALL    LOOP
        LD      A,(DIR)
        CPL
        LD      (DIR),A
        LD      IX,STOP+8
        LD      B,5
        CALL    LOOP
        JP      WAIT

RUNN    LD      IX,RUN
        LD      A,1
        LD      (KIND),A
        LD      B,4
M1      PUSH    BC
        CALL    LP
        POP     BC
        CALL    INJOY
        CALL    TJUMP
        JP      C,GOJUMP
        DJNZ    M1
        LD      B,4
CONT    CALL    LOOP
CONT2   CALL    INJOY
        CALL    TBACK
        JR      C,GOBACK
        CP      #FF
        JR      NZ,NSTAND
STAND   LD      IX,STOP
        LD      B,9
        XOR     A
        LD      (KIND),A
        CALL    LOOP
        JP      WAIT
NSTAND  BIT     1,A
        JP      Z,GOJUMP2
        LD      IX,RUN+16
        LD      B,4
        CALL    LOOP
CONT1   CALL    INJOY
        CALL    TBACK
        JR      C,GOBACK
        CP      #FF
        JR      Z,STAND
        BIT     1,A
        JP      Z,GOJUMP2
        LD      IX,RUN+24
        LD      B,4
        JR      CONT

GOBACK  LD      IX,BACK
        LD      B,13
        CALL    LOOP
        LD      A,(DIR)
        CPL
        LD      (DIR),A
        LD      B,3
        CALL    LOOP
        JR      CONT1

GOJUMP  LD      IX,JUMP
        LD      A,2
        LD      (KIND),A
        LD      B,1
        CALL    MVE
        LD      HL,FLAG
        SET     0,(HL)
        LD      B,8
        CALL    LOOP
        LD      B,2
        CALL    MVE
        LD      B,2
        LD      C,200
LONG    PUSH    BC
        LD      B,C
        CALL    PUTLONG
        LD      A,(POS)
        LD      B,A
        CALL    DECB
        CALL    DECB
        LD      A,B
        LD      (POS),A
        POP     BC
        INC     C
        DJNZ    LONG
        LD      B,1
        CALL    MVE
        LD      C,2
        LD      A,(POS)
        LD      B,A
LLOOP   CALL    DECB
        DEC     C
        JR      NZ,LLOOP
        LD      A,B
        LD      (POS),A
        LD      B,202
        CALL    PUTLONG
        LD      B,2
        CALL    MVE
        LD      HL,FLAG
        RES     0,(HL)
        LD      B,8
        CALL    LOOP
        JP      WAIT

GODOWN  XOR     A
        LD      (HEI),A
        CALL    TDOWN
        JP      C,GODOWN1
GODOWN2 LD      B,1
        LD      IX,DOWN
        CALL    LOOP
        LD      A,(HEI)
        AND     A
        JR      Z,NOBEAT
        LD      A,(LIVES)
        DEC     A
        LD      (LIVES),A
        AND     A
        JP      Z,GODIE
        LD      A,7
        OUT     (#FE),A
        HALT
        XOR     A
        OUT     (#FE),A
        LD      A,(HEI)
        CP      2
        JP      NC,GODIE
        CALL    PUTKLIV
NOBEAT  LD      B,1
        LD      A,1
        LD      (KIND),A
        CALL    LOOP
        LD      A,(HEI)
        AND     A
        JR      Z,DWAIT
        XOR     A
        LD      (HEI),A
        LD      C,50
BLOOP   LD      B,53
        PUSH    BC
        CALL    PUTMAN
        POP     BC
        DEC     C
        JR      NZ,BLOOP
DWAIT   LD      B,53
        CALL    PUTMAN
        CALL    INJOY
        BIT     2,A
        JP      NZ,GOUP
        CALL    TFORW
        JR      NC,DWAIT
        LD      IX,UP
        LD      B,3
        CALL    LOOP
        LD      B,1
        CALL    MVE
        LD      A,(POS)
        LD      B,A
        CALL    DECB
        CALL    DECB
        LD      A,B
        LD      (POS),A
        CALL    TSTSCR
        LD      IX,DOWN+2
        LD      B,1
        CALL    LOOP
TAG     LD      B,53
        CALL    PUTMAN
        CALL    INJOY
        CALL    TFORW
        JR      C,TAG
        JR      DWAIT
GOUP    LD      IX,UP
        LD      B,11
        CALL    LOOP
        JP      WAIT

FIRE    CALL    TDRINK
        JP      C,GODRINK
        CALL    TDRINKG
        JP      C,GODRINK1
        CALL    TFORW
        JR      C,GOCARE
    IF LVL < 2
        CALL    TSWORD
        JP      C,GOSWORD
        CALL    INJOY
    ENDIF
    IF LVL != 1 && LVL != 12
NTSW    CALL    INJOY
    ENDIF
    IF LVL == 12
        CALL    INJOY
    ENDIF
        BIT     0,A
        JP      NZ,WAIT
        LD      B,0
        CALL    PUTMAN
        CALL    INJOY
        JP      FIRE

GOCARE  LD      A,6
        LD      (KIND),A
        CALL    HOW
        CP      3
        JR      NC,GOCARE1
        CP      2
        JR      Z,GOCARE2
        CP      1
        JR      Z,GOCARE3
        LD      IX,CARE4
        LD      HL,FLAG
        BIT     2,(HL)
        JR      NZ,GOCARE1
        LD      B,9
        CALL    LOOP
        LD      B,1
        CALL    MVE1
        LD      B,2
        CALL    LOOP
        LD      HL,FLAG
        SET     2,(HL)
        JR      WWW
GOCARE1 LD      IX,CARE
        LD      B,12
        CALL    LOOP
WWW     LD      B,0
        XOR     A
        LD      (KIND),A
        CALL    PUTMAN
        CALL    INJOY
        CALL    TFORW
        JR      C,WWW
        JP      WAIT
GOCARE2 LD      IX,CARE2
        LD      B,8
        CALL    LOOP
        LD      A,(POS)
        LD      B,A
        CALL    DECB
        CALL    DECB
        LD      A,B
        LD      (POS),A
        JR      WWW
GOCARE3 LD      IX,CARE3
        LD      B,7
        CALL    LOOP
        CALL    DECPOS
        JR      WWW
GOJUMP1 LD      IX,JUMP1
        CALL    TFORW
        JP      C,GOJUMP
        PUSH    DE
        CALL    TEXIT
        POP     DE
        JP      NC,GOEXIT
        LD      B,4
        CALL    LOOP
        CALL    INJOY
        CALL    TFORW
        JP      C,GOJUMP
        CALL    TTOP
        JP      C,TOTOP
        LD      B,7
        CALL    LOOP
        LD      HL,FLAG
        SET     0,(HL)
        PUSH    DE
        LD      C,8
        CALL    DECDE
        LD      B,0
        CALL    PUTHIGH
        LD      B,1
        LD      C,8
        CALL    DECDE
        CALL    PUTHIGH
        LD      A,(LEV)
        DEC     A
        LD      (LEV),A
        LD      A,(POS)
        LD      B,A
        CALL    DECB
        CALL    RETRIEV
        RES     7,A
        PUSH    AF
        LD      A,(LEV)
        INC     A
        LD      (LEV),A
        POP     AF
        CP      "$"
        JR      Z,LONGJ
        CP      " "
        JR      NZ,NOLONG
LONGJ   LD      C,5
        CALL    DECDE
        LD      B,1
        CALL    PUTHIGH
        LD      C,2
        CALL    DECDE
        LD      B,1
        CALL    PUTHIGH
        LD      B,1
        CALL    PUTHIGH
        LD      C,2
        CALL    INCDE
        LD      B,1
        CALL    PUTHIGH
        LD      C,5
        CALL    INCDE
        LD      B,2
        CALL    PUTHIGH
        JR      NOTST
NOLONG  CP      ":"
        JR      NZ,NJF
        LD      A,(POS)
        LD      B,A
        CALL    DECB
        LD      A,B
        ADD     A,3
        SRL     A
        SRL     A
        LD      C,A
        LD      A,(LEV)
        LD      B,A
        CALL    MAKEFALL+3
NJF     LD      A,(LEV)
        LD      B,A
        CALL    TSTFAL
NOTST   POP     DE
        LD      HL,FLAG
        RES     0,(HL)
        CALL    DECPOS
        LD      B,4
        CALL    LOOP
        JP      WAIT

GOJUMP2 LD      IX,JUMP2
        LD      A,3
        LD      (KIND),A
        LD      B,3
        CALL    LOOP
        CALL    ADJ
        LD      B,1
        CALL    LOOP
        CALL    ADJ
        LD      B,2
        CALL    LOOP
        LD      HL,FLAG
        SET     0,(HL)
        LD      C,3
        LD      A,(POS)
        LD      B,A
LLOOP2  CALL    DECB
        DEC     C
        JR      NZ,LLOOP2
        LD      A,B
        LD      (POS),A
        LD      B,203
        CALL    PUTLONG
        LD      B,2
        CALL    MVE
        LD      C,2
        LD      A,(POS)
        LD      B,A
LLOOP3  CALL    DECB
        DEC     C
        JR      NZ,LLOOP3
        LD      A,B
        LD      (POS),A
        LD      B,204
        CALL    PUTLONG
        LD      C,2
        LD      A,(POS)
        LD      B,A
LLOOP4  CALL    DECB
        DEC     C
        JR      NZ,LLOOP4
        LD      A,B
        LD      (POS),A
        LD      B,2
        CALL    MVE
        LD      B,2
        CALL    LOOP
        LD      HL,FLAG
        RES     0,(HL)
        LD      B,2
        CALL    LOOP
        JP      CONT2
HEI     DEFB    0
GOFALL  LD      IX,FALLC
        XOR     A
        LD      (HEI),A
        LD      B,1
        CALL    MVE
        LD      HL,FLAG
        SET     0,(HL)
        LD      A,(LEV)
        INC     A
        LD      (LEV),A
        LD      C,3
        CALL    FALL1
        LD      C,6
        CALL    FALL1
        LD      C,10
        CALL    FALL1
        LD      A,(KIND)
        CP      1
        JR      Z,NPR
        AND     A
        JR      Z,NPR
        CP      6
        JR      Z,NPR
        CP      4
        JR      Z,NPR
        CALL    DECPOS
        LD      B,1
        CALL    MVE
NPR     LD      C,14
        CALL    FALL1
        CALL    SCRUD
        CALL    TSTZ
        JP      NC,NEXFAL
NOFALL  LD      HL,FLAG
        RES     0,(HL)
        CALL    INCPOS
        JP      VIS3
    IF LVL != 7
NEXFAL  LD      C,19
    ELSE
NEXFAL  LD      A,CURLEV
        CP      7
        JR      NZ,NEXFAL1
        LD      A,(MFLAG)
        AND     A
        JR      Z,NEXFAL1
        LD      A,(SCREEN)
        CP      1
        JR      Z,DOFLY
NEXFAL1 LD      C,19
    ENDIF
        CALL    FALL1
        CALL    DECPOS
FAG     CALL    TSTZ
        JR      C,NOFALL
        LD      A,16
        CALL    SETPAGE
        CALL    MAKEDE
        LD      A,(POS)
        LD      B,A
        CALL    RETRIEV
        RES     7,A
        CP      " "
        JR      Z,FALLN
ENDFAL  CALL    SFXLAND
        LD      HL,FLAG
        RES     0,(HL)
        LD      A,(LEV)
        INC     A
        LD      B,A
        PUSH    DE
        CALL    TSTFAL
        POP     DE
        JP      GODOWN2
FALLN   LD      A,(LEV)
        INC     A
        LD      (LEV),A
        LD      A,(HEI)
        INC     A
        LD      (HEI),A
        CP      2
        CALL    Z,SFXFALL
        LD      IX,FALLC+8
        LD      C,15
        CALL    FALL1
        LD      C,25
        CALL    FALL1
        CALL    SCRUD
        JR      FAG
FALL1   CALL    INCDE
        LD      B,1
        CALL    LOOP
        RET
    IF LVL == 7 || LVL == 13
DOFLY   CALL    JFLOAT
        XOR     A
        LD      (MFLAG),A
        LD      A,0
        LD      (LEV),A
        CALL    MAKEDE
        LD      B,52
DOFLY1  PUSH    BC
        LD      C,2
        LD      IX,FALLC+8
        CALL    FALL1
        POP     BC
        DJNZ    DOFLY1
        LD      A,2
        LD      (LEV),A
        CALL    MAKEDE
        JP      ENDFAL
    ENDIF
GOBLOCK LD      IX,BLOCK
        CALL    MAKEDE
        LD      HL,FLAG
        SET     0,(HL)
        LD      B,2
        CALL    LOOP
        LD      HL,FLAG
        RES     0,(HL)
        JP      WAIT

TOTOP   CALL    SFXGRAB
        LD      HL,FLAG
        SET     0,(HL)
        SET     2,(HL)
        LD      B,7
        CALL    LOOP
        LD      C,8
        CALL    DECDE
        LD      B,0
        CALL    PUTHIGH
        LD      B,1
        LD      C,8
        CALL    DECDE
        CALL    PUTHIGH
        LD      B,4
        CALL    PUTHIGH
        LD      A,(LEV)
        DEC     A
        LD      (LEV),A
        CALL    DECPOS
        LD      HL,FLAG
        RES     0,(HL)
        LD      B,5
        PUSH    DE
        CALL    PUTHIGH
        POP     DE
        LD      A,(POS)
        LD      B,A
        CALL    RETRIEV
        RES     7,A
        CP      "a"
        JR      C,VIS2
        LD      C,1
        CALL    INCDE
        CALL    INCPOS
VIS1    LD      B,5
        PUSH    DE
        LD      HL,FLAG
        SET     3,(HL)
        CALL    PUTHIGH
        LD      HL,FLAG
        RES     3,(HL)
        POP     DE
        LD      A,7
        LD      (KIND),A
VIS2    CALL    INJOY
        BIT     1,A
        JR      Z,TOUP
        PUSH    AF
        CALL    INCPOS
        POP     AF
        BIT     0,A
        JR      Z,VIS1
        CALL    DECPOS
        LD      HL,FLAG
        RES     2,(HL)
        JP      FALN1
TOUP    LD      IX,TOP
        LD      A,7
        LD      (KIND),A
        LD      B,1
        CALL    LOOP
        LD      C,3
        CALL    DECDE
        LD      B,1
        CALL    LOOP
        LD      C,6
        CALL    DECDE
        LD      B,1
        CALL    LOOP
        LD      C,6
        CALL    DECDE
        LD      B,1
        CALL    LOOP
        LD      C,2
        CALL    DECDE
        LD      B,5
        CALL    LOOP
        CALL    SCRUD
        CALL    MAKEDE
        LD      B,8
        CALL    LOOP
        LD      HL,FLAG
        RES     0,(HL)
        RES     2,(HL)
        JP      WAIT

GODOWN1 LD      IX,DOWN1
        LD      HL,FLAG
        SET     2,(HL)
        LD      B,2
        CALL    LOOP
        LD      B,1
        CALL    MVE1
        LD      C,24
        CALL    INCDE
        LD      B,5
        CALL    LOOP
        LD      B,1
        CALL    MVE1
        LD      C,8
        CALL    INCDE
        LD      B,1
        CALL    LOOP
        LD      C,10
        CALL    INCDE
        LD      B,1
        CALL    LOOP
        CALL    INCPOS
        CALL    MAKEDE
        LD      B,1
        CALL    MVE1
        LD      C,40
        CALL    INCDE
        LD      A,(LEV)
        INC     A
        LD      (LEV),A
        CALL    SCRUD
VIS3    CALL    MAKEDE
        LD      C,14
        CALL    DECDE
        LD      B,1
        CALL    MVE1
VIS     LD      B,5
        LD      A,(LEV)
        DEC     A
        LD      (LEV),A
        LD      HL,FLAG
        SET     3,(HL)
        CALL    PUTHIGH
        LD      HL,FLAG
        RES     3,(HL)
        LD      A,(LEV)
        INC     A
        LD      (LEV),A
        CALL    INJOY
        BIT     0,A
        JR      NZ,FALN
        PUSH    AF
        CALL    INCPOS
        POP     AF
        BIT     1,A
        JR      NZ,VIS
        CALL    DECPOS
        LD      IX,TOP+8
        LD      A,(LEV)
        DEC     A
        LD      (LEV),A
        CALL    SCRUD
        CALL    MAKEDE
        LD      C,40
        CALL    INCDE
        LD      B,2
        CALL    MVE1
        JP      TOUP
FALN1   LD      A,(LEV)
        INC     A
        LD      (LEV),A
        CALL    SCRUD
FALN    LD      C,5
        CALL    INCDE
        LD      HL,FLAG
        RES     0,(HL)
        RES     2,(HL)
        LD      B,1
        CALL    MVE
        LD      B,3
        CALL    PUTHIGH
        CALL    MAKEDE
        LD      B,1
        CALL    MVE1
        LD      IX,JUMP1+22
        LD      B,4
        CALL    LOOP
        JP      WAIT
GODRINK1
    IF LVL <= 6 || LVL == 13
        LD      A,(ALLIV)
    ENDIF
    IF LVL == 7
        LD      A,CURLEV
        CP      7
        JR      NZ,NOFLY
        LD      A,(SCREEN)
        CP      1
        JR      NZ,NOFLY
        LD      A,(SCREEN+1)
        CP      1
        JR      Z,GODRINK
NOFLY   LD      A,(ALLIV)
    ENDIF
    IF LVL > 7 && LVL != 9 && LVL != 13
NOFLIP  LD      A,(ALLIV)
    ENDIF
    IF LVL == 9
        LD      A,(SCREEN)
        CP      1
        JR      Z,GODRINK
        LD      A,(SCREEN+1)
        CP      1
        JR      Z,GODRINK
NOFLIP  LD      A,(ALLIV)
    ENDIF
        INC     A
        LD      (ALLIV),A
        LD      (LIVES),A
        SET     4,(IY+55)
GODRINK CALL    SFXPOT
        LD      B,3
        LD      IX,DRIN
        CALL    LOOP
        LD      HL,DRINK+12
        LD      (ADRINK),HL
        CALL    REST
        CALL    PUTDRINK
        CALL    PUTDRINKG
        CALL    SAVE
        LD      B,22
        CALL    LOOP
        PUSH    DE
        LD      HL,(ADRINK+2)
        LD      D,H
        LD      E,L
        DEC     DE
        DEC     DE
        DEC     DE
        DEC     DE
KDLP    LD      A,(HL)
        CP      #FF
        JR      Z,ENDKD
        LD      BC,4
        LDIR
        JR      KDLP
ENDKD   LD      BC,4
        LDIR
        POP     DE
    IF LVL <= 6 || LVL == 13
        LD      A,(ALLIV)
    ENDIF
    IF LVL == 7
        LD      A,CURLEV
        CP      7
        JR      NZ,NOFLY1
        LD      A,(SCREEN)
        CP      1
        JR      NZ,NOFLY1
        LD      A,(SCREEN+1)
        CP      1
        JR      Z,GOFLY
NOFLY1  LD      A,(ALLIV)
    ENDIF
    IF LVL > 7 && LVL != 9 && LVL != 13
NOFLIP1 LD      A,(ALLIV)
    ENDIF
    IF LVL == 9
        JR      NZ,NOFLIP1
        LD      A,(SCREEN)
        CP      1
        JR      Z,DOFLIP
        CP      3
        JR      Z,NOFLIP1
        LD      A,(SCREEN+1)
        CP      1
        JR      Z,DOFLIP
NOFLIP1 LD      A,(ALLIV)
    ENDIF
        LD      B,A
        LD      A,(LIVES)
        CP      B
        JP      Z,P_W
        INC     A
        LD      (LIVES),A
        SET     4,(IY+55)
P_W     CALL    PUTKLIV
        BIT     4,(IY+55)
        JP      Z,WAIT
                                ; (the author's big-potion tune was started here; SFXPOT plays the chosen one)
        RES     4,(IY+55)
        JP      WAIT
    IF LVL < 7
GOSWORD LD      B,4
        LD      IX,TAKES
        XOR     A
        LD      (TOKEN),A
        CALL    LOOP
        CALL    REST
        CALL    DELSWORD
        CALL    SAVE
        LD      B,1
        CALL    LOOP
        LD      HL,50678+6      ; taking the sword: the author's tune
        LD      A,50
        CALL    IMUSIC
        CALL    FLSH
        LD      B,8
        CALL    LOOP
        LD      B,2
        CALL    MVE1
        LD      B,5
        CALL    LOOP
        JP      WAIT

    ENDIF
    IF LVL == 7 || LVL == 13
GOFLY   LD      A,#FF
        LD      (MFLAG),A
        JP      WAIT
DOFLIP  LD      A,(FLIP3)
        AND     A
        JR      NZ,DOFLIP1
        LD      HL,#57E0
        LD      (FLIP1+1),HL
        LD      HL,DEC_DE1
        LD      (FLIP2+1),HL
        LD      A,#CD
        LD      (FLIP3),A
        LD      HL,FLIPATR
        LD      (FLIP3+1),HL
        CALL    FLIPATR
        JP      WAIT
DOFLIP1 CALL    DELFLIP
        CALL    FLIPATR
        JP      WAIT
DELFLIP LD      HL,#4000
        LD      (FLIP1+1),HL
        LD      HL,INC_DE1
        LD      (FLIP2+1),HL
        XOR     A
        LD      (FLIP3),A
        LD      (FLIP3+1),A
        LD      (FLIP3+2),A
        RET
GOSWORD LD      B,4
        LD      IX,TAKES
        XOR     A
        LD      (TOKEN),A
        CALL    LOOP
        CALL    REST
        CALL    DELSWORD
        CALL    SAVE
        LD      B,1
        CALL    LOOP
        LD      HL,50678+6      ; taking the sword: the author's tune
        LD      A,50
        CALL    IMUSIC
        CALL    FLSH
        LD      B,8
        CALL    LOOP
        LD      B,2
        CALL    MVE1
        LD      B,5
        CALL    LOOP
        JP      WAIT

    ENDIF
    IF LVL == 8
DELFLIP LD      HL,#4000
        LD      (FLIP1+1),HL
        LD      HL,INC_DE1
        LD      (FLIP2+1),HL
        XOR     A
        LD      (FLIP3),A
        LD      (FLIP3+1),A
        LD      (FLIP3+2),A
        RET

    ENDIF
    IF LVL == 9
GOFLY   LD      A,#FF
        LD      (MFLAG),A
        JP      WAIT
DOFLIP  LD      A,(FLIP3)
        AND     A
        JR      NZ,DOFLIP1
        LD      HL,#57E0
        LD      (FLIP1+1),HL
        LD      HL,DEC_DE1
        LD      (FLIP2+1),HL
        LD      A,#CD
        LD      (FLIP3),A
        LD      HL,FLIPATR
        LD      (FLIP3+1),HL
        CALL    FLIPATR
        JP      WAIT
DOFLIP1 CALL    DELFLIP
        CALL    FLIPATR
        JP      WAIT
DELFLIP LD      HL,#4000
        LD      (FLIP1+1),HL
        LD      HL,INC_DE1
        LD      (FLIP2+1),HL
        XOR     A
        LD      (FLIP3),A
        LD      (FLIP3+1),A
        LD      (FLIP3+2),A
        LD      HL,#5800+(32*22)
        LD      A,#42
        LD      B,8
GRID_   LD      (HL),A
        INC     HL
        DJNZ    GRID_
        LD      B,16
        LD      A,7
GRID1_  LD      (HL),A
        INC     HL
        DJNZ    GRID1_
        LD      A,#06
        LD      B,8
GRID2_  LD      (HL),A
        INC     HL
        DJNZ    GRID2_
        RET

    ENDIF
    IF LVL > 9 && LVL < 12
GOFLY   LD      A,#FF
        LD      (MFLAG),A
        JP      WAIT
DELFLIP LD      HL,#4000
        LD      (FLIP1+1),HL
        LD      HL,INC_DE1
        LD      (FLIP2+1),HL
        XOR     A
        LD      (FLIP3),A
        LD      (FLIP3+1),A
        LD      (FLIP3+2),A
        RET
    ENDIF
    IF LVL == 12
GOFLY   LD      A,#FF
        LD      (MFLAG),A
        JP      WAIT

    ENDIF
GOREADY CALL    SFXDRAW
        LD      IX,READY
        LD      A,4
        LD      (KIND),A
        LD      B,4
        CALL    LOOP
BATTLE  LD      A,(WNDS)
        AND     A
        JR      Z,ENDB
        LD      A,(LEV)
        LD      B,A
        LD      A,(LEV1)
        CP      B
        JR      NZ,ENDB
        BIT     0,(IY+55)
        JR      Z,ENDB
        LD      B,148
        CALL    PUTMAN
        CALL    INJOY
        CP      #FF
        JR      Z,BATTLE
        BIT     0,A
        JP      Z,GOKICK
        BIT     2,A
        JR      Z,ENDB
        BIT     1,A
        JR      Z,GOPAR
        CALL    TFORW
        JR      C,GSTEPF
        CALL    TBACK
        JR      C,GSTEPB
        JR      BATTLE
GOPAR   LD      IX,PAR
        LD      HL,(AMOVE)
        LD      A,(HL)
        CP      166
        JP      Z,RPAR
        CP      167
        JP      Z,RPAR
        CP      250
        JP      Z,RPAR1
        LD      B,2
        CALL    LOOP
        JR      BATTLE
ENDB    LD      IX,TAKES+12
        LD      B,5
        LD      A,8
        LD      (KIND),A
        CALL    LOOP
        XOR     A
        LD      (KIND),A
        CALL    MAKEDE
        INC     IX
        INC     IX
        INC     IX
        INC     IX
        LD      B,4
        CALL    LOOP
        CALL    DECPOS
        SET     1,(IY+71)
        JP      WAIT
GSTEPF  LD      IX,STEPF
        LD      B,2
        CALL    LOOP
        JP      BATTLE
GSTEPB  LD      IX,STEPB
        LD      B,1
        CALL    LOOP
        LD      B,1
        CALL    MVE1
        LD      B,1
        CALL    LOOP
        JP      BATTLE
GOKICK  CALL    SFXSWNG
        LD      IX,KICK
        SET     5,(IY+55)
        LD      B,2
        CALL    LOOP
        LD      B,2
        CALL    MVE
        LD      C,4
        CALL    INCDE
        RES     5,(IY+55)
        SET     6,(IY+55)
        LD      B,205
        CALL    PUTLONG
        BIT     4,(IY+55)
        JR      NZ,NOWOUN
        CALL    DIFFR
        CP      7
        JR      NC,NOWOUN
        SET     2,(IY+55)
NOWOUN  RES     4,(IY+55)
        LD      B,1
        CALL    MVE
        LD      B,206
        CALL    PUTLONG
        LD      B,207
        CALL    PUTLONG
        RES     6,(IY+55)
        LD      B,3
        CALL    MVE1
        LD      C,4
        CALL    DECDE
        LD      B,2
        CALL    LOOP
        JP      BATTLE
RPAR    LD      B,1
        CALL    LOOP
RPAR1   SET     3,(IY+55)
        LD      IX,PAR+2
        LD      B,1
        CALL    LOOP
        LD      B,1
        CALL    MVE1
        LD      B,152
        CALL    PUTMAN
        JP      BATTLE
GOEXIT  CALL    JLVEND
        LD      A,B
        INC     A
        LD      (POS),A
        XOR     A
        LD      (DIR),A
        CALL    MAKEDE
        LD      C,5
        CALL    DECDE
        LD      IX,EXIT
        LD      B,6
        CALL    LOOP
        LD      B,1
        CALL    MVE1
        LD      B,1
        CALL    LOOP
        LD      C,15
        CALL    DECDE
        LD      B,5
        CALL    LOOP
        LD      DE,0
        LD      B,50            ; (IM 1 was here; it is now after the level-end jingle, see SNDOFF below)
WEXIT   PUSH    BC
        LD      B,1
        CALL    PUTMAN
        POP     BC
        DJNZ    WEXIT
        CALL    SFXDCLS
        CALL    JWAIT           ; let the level-end jingle finish (any key skips)
        CALL    SNDOFF          ; the next program may put something else into the sound bank
        IM      1
    IF LVL < 12
REXIT   LD      A,CURLEV
    ENDIF
    IF LVL == 12
REXIT   CALL    CLS1
    ENDIF
    IF LVL <= 12
        IM      1
    ENDIF
    IF LVL < 12
        INC     A
        LD      C,0
        RRCA
        RL      C
        RRCA
        RL      C
        RRCA
        RL      C
        RRCA
        RL      C
        LD      A,#41
        ADD     A,C
        LD      HL,PWORD
        LD      (HL),A
        INC     HL
        LD      A,(MIN)
        AND     #F
        PUSH    AF
        ADD     A,#41
        LD      (HL),A
        INC     HL
        POP     AF
        ADD     A,C
        LD      C,A
        LD      A,(SEC)
        RRCA
        RRCA
        RRCA
        RRCA
        AND     #F
        PUSH    AF
        ADD     A,#41
        LD      (HL),A
        INC     HL
        POP     AF
        ADD     A,C
        LD      C,A
        LD      A,(SEC)
        AND     #F
        PUSH    AF
        ADD     A,#41
        LD      (HL),A
        INC     HL
        POP     AF
        ADD     A,C
        LD      C,A
        LD      A,(MIN)
        RRCA
        RRCA
        RRCA
        RRCA
        AND     #F
        PUSH    AF
        ADD     A,#41
        LD      (HL),A
        INC     HL
        POP     AF
        ADD     A,C
        LD      C,A
        LD      A,(ALLIV)
        LD      B,0
        RRCA
        RL      B
        RRCA
        RL      B
        RRCA
        RL      B
        RRCA
        RL      B
        LD      A,#41
        ADD     A,B
        LD      (HL),A
        INC     HL
        LD      A,B
        ADD     A,C
        AND     #0F
        ADD     A,#41
        LD      (HL),A
        CALL    CLS
    ENDIF
    IF LVL > 12
REXIT   IM      1
    ENDIF
    IF LVL != 12
        CALL    CLS1
    ENDIF
    IF LVL > 12
        LD      HL,#4000
        LD      DE,D_LOADING26
        LD      BC,N_LOADING26*256+5
        CALL    DSK_READ
    ENDIF
    IF LVL > 10 && LVL != 12
        LD      A,16
        CALL    SETPAGE
    ENDIF
    IF LVL == 1 || LVL == 3 || LVL == 5 || LVL == 7 || LVL == 8 || LVL == 11
        LD      HL,39000
    ENDIF
    IF LVL == 1 || LVL == 5 || LVL == 11
        LD      DE,D_CUT1
        LD      BC,N_CUT1*256+5
    ENDIF
    IF LVL == 3
        LD      DE,D_CUT2
        LD      BC,N_CUT2*256+5
    ENDIF
    IF LVL == 7
        LD      DE,D_CUT3
        LD      BC,N_CUT3*256+5
    ENDIF
    IF LVL == 8
        LD      DE,D_CUT4
        LD      BC,N_CUT4*256+5
    ENDIF
    IF LVL == 1 || LVL == 3 || LVL == 5 || LVL == 7 || LVL == 8 || LVL == 11
        CALL    DSK_READ
        CALL    39000
        EI                      ; the third cutscene comes back with interrupts off
    ENDIF
    IF LVL < 12
        LD      HL,#4000
        LD      DE,D_LOADING
        LD      BC,N_LOADING*256+5
    ENDIF
    IF LVL == 12
        LD      HL,#4000
        LD      DE,D_LOADING26
        LD      BC,N_LOADING26*256+5
    ENDIF
    IF LVL <= 12
        CALL    DSK_READ
    ENDIF
    IF LVL < 12
        LD      HL,PWORD
        LD      DE,#B60C
        CALL    MESS1
    ENDIF
    IF LVL == 1 || LVL == 4
        LD      B,150
    ENDIF
    IF LVL == 2 || LVL == 6 || LVL == 9
        LD      B,50
    ENDIF
    IF LVL > 4 && LVL != 6 && LVL < 9
        LD      B,100
    ENDIF
    IF LVL != 3 && LVL < 10
        CALL    DELAY
    ENDIF
    IF LVL > 10 && LVL != 12
        LD      HL,55296
    ENDIF
    IF LVL == 11
        LD      DE,D_TILES
        LD      BC,N_TILES*256+5
    ENDIF
    IF LVL == 12
        LD      A,19
        CALL    SETPAGE
        LD      HL,61200
        LD      DE,D_LONGGATE
        LD      BC,N_LONGGATE*256+5
    ENDIF
    IF LVL > 12
        LD      DE,D_TILESA
        LD      BC,N_TILESA*256+5
    ENDIF
    IF LVL > 10
        CALL    DSK_READ
    ENDIF
        LD      HL,29300
    IF LVL == 3
        LD      DE,D_LEVEL4
    ENDIF
    IF LVL == 4
        LD      DE,D_LEVEL5
    ENDIF
    IF LVL > 2 && LVL < 5
        LD      BC,N_LEVELPRG*256+5
    ENDIF
        PUSH    HL
    IF LVL < 2
        LD      DE,D_LEVEL2
    ENDIF
    IF LVL == 2
        LD      DE,D_LEVEL3
    ENDIF
    IF LVL == 5
        LD      DE,D_LEVEL6
    ENDIF
    IF LVL == 6
        LD      DE,D_LEVEL7
    ENDIF
    IF LVL == 7
        LD      DE,D_LEVEL8
    ENDIF
    IF LVL == 8
        LD      DE,D_LEVEL9
    ENDIF
    IF LVL == 9
        LD      DE,D_LEVEL10
    ENDIF
    IF LVL == 10
        LD      DE,D_LEVEL11
    ENDIF
    IF LVL == 11
        LD      DE,D_LEVEL12
    ENDIF
    IF LVL == 12
        LD      DE,D_LEVEL13
    ENDIF
    IF (LVL < 3 || LVL > 4) && LVL != 13
        LD      BC,N_LEVELPRG*256+5
    ENDIF
    IF LVL > 12
        LD      DE,D_ENDING
        LD      BC,N_ENDING*256+5
    ENDIF
        JP      DSK_READ
    IF LVL > 3 && LVL != 6 && LVL < 8

    ENDIF
    IF LVL < 12
PWORD   DEFB    "       ",0
    ENDIF
    IF LVL == 7 || LVL == 10
LOADIN  DEFB    "loading C"
    ENDIF
    IF LVL != 1 && LVL != 3 && LVL != 5 && (LVL < 11 || LVL > 12)

    ENDIF
PRET    LD      HL,TIME
        INC     (HL)
        LD      A,(MCOUNT)
        AND     A
        JR      Z,NOMUS
        DEC     A
        LD      (MCOUNT),A
        AND     A
        JR      NZ,NOMUS
        LD      A,(PAGE)
        PUSH    AF
        LD      A,20
        CALL    SETPAGE
        CALL    49152
        LD      HL,0
        LD      (JTUNE),HL      ; the jingle is over
        POP     AF
        CALL    SETPAGE
NOMUS   LD      A,(LIVES)
        CP      1
        JR      NZ,NFLASH1
        LD      A,(TIME)
        BIT     0,A
        JR      Z,PUTE2
        XOR     A
        LD      (LIVES),A
        CALL    PUTKLIV
        LD      A,1
        LD      (LIVES),A
        JR      NFLASH1
PUTE2   CALL    PUTKLIV
NFLASH1 LD      A,#30
        LD      (STFLAG),A
        PUSH    IX
        CALL    STPUT
        POP     IX
        LD      A,#38
        LD      (STFLAG),A
    IF LVL == 4
        CALL    DOMIR
    ENDIF
    IF LVL == 8
        CALL    MOUSE
    ENDIF
        LD      HL,#A000
FLIP1   LD      DE,#4000;#57E0
        LD      A,16
        CALL    SETPAGE
        LD      B,186
PRLP    LD      C,40
        PUSH    DE
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        LDI
        POP     DE
FLIP2   CALL    INC_DE1
        DJNZ    PRLP
        LD      B,DEL
        CALL    DELAY
        POP     BC
        POP     DE
        LD      HL,SCR-1
AGA     INC     HL
        LD      A,(HL)
        INC     HL
        AND     A
        JR      Z,CHECK
        DEC     A
        CP      B
        JR      NZ,AGA
        LD      A,(DIR)
        AND     A
        JR      Z,SB
        LD      A,(POS)
        LD      (PPOS),A
        ADD     A,(HL)
        JR      AD
SB      LD      A,(POS)
        SUB     (HL)
AD      LD      (POS),A
CHECK   CALL    TSTBLK
        CALL    TSTWOUN
    IF LVL == 4
        LD      A,(SCREEN)
        CP      #0A
        JR      NZ,NMIRT
        LD      A,(SCREEN+1)
        AND     A
        JR      NZ,NMIRT
        LD      A,(EOPEN)
        CP      46
        JR      NZ,NMIRT
        LD      A,(LEV)
        AND     A
        JR      NZ,NMIRT
        LD      A,(POS)
        CP      15
        JR      NC,NMIRT
        BIT     0,(IY+55)
        JR      NZ,NMIRT
        LD      A,(KIND)
        CP      3
        JR      NZ,NMM
        LD      A,(CURSPR)
        CP      96
        JR      Z,MKMN
        CP      95
        JP      Z,MKMN
NMM     LD      A,15
        LD      (POS),A
        JP      GBLOCK
MKMN    CALL    SFXMIRR
        CALL    MAKEMAN
    ENDIF
NMIRT   LD      A,(LIVES)
        AND     A
        JR      Z,NPRO
        LD      A,(STPOS)
        CP      #FF
        JR      Z,NPRO
        INC     A
        LD      B,A
        LD      A,(KIND)
        AND     A
        JR      NZ,NOK0
        CALL    TST0
        JR      NPRO
NOK0    CP      6
        JR      NZ,NOK6
        CALL    TST0
        JR      NPRO
NOK6    CP      5
        JR      NC,NOK13
        CALL    TST0
        CALL    TST1
        CALL    TST2
        CALL    TST3
        JR      NPRO
NOK13
NPRO    PUSH    DE
        CALL    PAUSE
        POP     DE
        LD      A,(POS)
        PUSH    BC
        LD      B,A
        CALL    RETRIEV
        RES     7,A
        LD      (SAV),A
        CP      "a"
        JP      C,NOPEN1
        LD      HL,FLAG
        BIT     0,(HL)
        JP      NZ,NOPEN1
        BIT     1,(IY+118)
        JP      NZ,NOPEN2
        LD      A,(PRESS1)
        LD      B,A
        LD      A,(SAV)
        SUB     "a"
        CP      B
        JR      Z,NOPEN1
        SET     1,(IY+118)
        CALL    REST
        CALL    COUNT
        LD      (FOPEN),BC
        LD      HL,FL
        LD      (ITEM),HL
        CALL    PUTITM
        CALL    SAVE
    IF LVL == 5
        LD      BC,(SCREEN)
        LD      A,B
        AND     A
        JR      NZ,NOPEN2
        LD      A,C
        CP      8
        JR      NZ,NOPEN2
        LD      A,(LEV)
        CP      1
        JR      NZ,NOPEN2
        LD      A,(MFLAG)
        AND     A
        CALL    Z,MMAN
    ENDIF
NOPEN2  LD      A,(SAV)
        SUB     "a"
        LD      (PRESS),A
        LD      C,A
        LD      B,0
        SLA     C
        SLA     C
        PUSH    DE
        LD      HL,GATES
        ADD     HL,BC
        CALL    FILLD
        LD      C,(HL)
        INC     HL
        LD      B,(HL)
        LD      A,B
        CP      #FE
        JR      Z,OPEX
        CALL    MAKEOPEN
        POP     DE
        LD      A,(SAV)
        JP      NKOL
OPEX    LD      A,(EOPEN)
        AND     A
        JR      NZ,NOPX1
        LD      A,1
        LD      (EOPEN),A
NOPX1   POP     DE
        LD      A,(SAV)
        JR      NSPA
NOPEN1  BIT     1,(IY+118)
        JR      Z,NOPEN
        PUSH    DE
        RES     1,(IY+118)
        CALL    REST
        LD      BC,(FOPEN)
        LD      HL,FL
        LD      (ITEM),HL
        SET     0,(IY+71)
        CALL    PUTITM
        RES     0,(IY+71)
        CALL    SAVE
        LD      A,#FF
        LD      (PRESS),A
        POP     DE
NOPEN   LD      A,(SAV)
        LD      HL,FLAG
        BIT     0,(HL)
        JP      NZ,NKOL
        CP      ":"
        JR      NZ,NFF
        CALL    MAKEFALL
        LD      A,":"
        JP      NKOL
NFF     CP      " "
        JR      NZ,NSPA
        LD      A,(KIND)
        CP      1
        JR      NZ,DOF
ADF     LD      A,(POS)
        LD      B,A
        CALL    INCB
        CALL    RETRIEV
        RES     7,A
        CP      " "
        JR      NZ,DOF
        LD      A,B
        LD      (POS),A
        JR      ADF
DOF     CALL    MAKEDE
        LD      SP,(STACK)
        JP      GOFALL
NSPA    CP      "!"
        JR      NZ,NKOL
        LD      A,(KIND)
        AND     A
        JR      Z,NKOL
        CP      6
        JR      Z,NKOL
        CALL    MAKEDE
        XOR     A
        LD      (LIVES),A
        CALL    PUTKLIV
        CALL    SFXSPKD
        LD      SP,(STACK)
        JP      GODEAD1
NKOL    LD      HL,FLAG
        BIT     2,(HL)
        JR      NZ,ARET1
        CP      "$"
        JR      Z,NARET
        CP      "@"
        JR      NZ,ARET
NARET   LD      A,(POS)
        LD      B,A
FAR     CALL    INCB
        CALL    RETRIEV
        RES     7,A
        CP      "@"
        JR      Z,FAR
        CP      "$"
        JR      Z,FAR
        CALL    INCB
        LD      A,B
        LD      (POS),A
        LD      A,(POS)
        LD      B,A
        CALL    RETRIEV
        RES     7,A
        CP      " "
        JR      Z,ARET1
        CALL    TSTSCR
GBLOCK  LD      SP,(STACK)
        CALL    SFXBUMP
        JP      GOBLOCK
ARET    LD      A,(POS)
        LD      B,A
        CALL    DECB
        CALL    RETRIEV
        RES     7,A
        CP      "$"
        JR      Z,FAR
        CP      "@"
        JR      Z,FAR
ARET1   CALL    TSTSCR
    IF LVL != 11
        POP     BC
    ELSE
PS2     POP     BC
    ENDIF
        RET
SCR     DEFB    6,1,9,2,10,2,13,2,14,2,16,3,17,1,18,2,59,1
        DEFB    70,3,48,2,91,3,93,4,98,3,97,3,39,3
        DEFB    27,2,147,2,151,1,152,255,0

MENEMY  BIT     0,(IY+55)
        RET     Z
        PUSH    BC
        PUSH    DE
        PUSH    HL
        LD      A,(WNDS)
        CP      1
        JR      NZ,NFLASH
        LD      A,(TIME)
        BIT     0,A
        JR      Z,PUTE1
        XOR     A
        LD      (WNDS),A
        CALL    PUTELIV
        LD      A,1
        LD      (WNDS),A
        JR      NFLASH
PUTE1   CALL    PUTELIV
NFLASH  LD      A,(WNDS)
        AND     A
        JR      Z,NROT
        LD      A,(POS1)
        LD      C,A
        LD      A,(POS)
        SUB     C
        BIT     7,A
        LD      A,#FF
        JR      NZ,D1OK
        XOR     A
D1OK    LD      (DIR1),A
NROT    LD      A,(KIND)
        CP      4
        CALL    Z,TROT
        LD      DE,(EADR)
        BIT     7,(IY+71)
        JR      Z,NEFALL1
        CALL    EFALL1
        JP      MERET-3
NEFALL1 BIT     2,(IY+55)
        JP      NZ,EWOUN
        BIT     3,(IY+55)
        JP      NZ,EBLKED
        BIT     1,(IY+55)
        JP      Z,THINK
        LD      HL,(AMOVE)
DO      LD      B,(HL)
        INC     B
        DEC     B
        JR      NZ,NDO
        RES     1,(IY+55)
        JP      THINK
NDO     INC     HL
        PUSH    HL
        LD      A,B
        CP      7
        JR      NZ,NRD
        LD      A,#FF
        LD      (DIR1),A
        LD      A,B
NRD     CP      119
        JR      NZ,NDR
        PUSH    AF
        PUSH    BC
        PUSH    DE
        LD      HL,DRINK+12
        LD      (ADRINK),HL
        CALL    PUTDRINKG
        LD      HL,(ADRINK+2)
        LD      D,H
        LD      E,L
        DEC     DE
        DEC     DE
        DEC     DE
        DEC     DE
KDLP1   LD      A,(HL)
        CP      #FF
        JR      Z,ENDKD1
        LD      BC,4
        LDIR
        JR      KDLP1
ENDKD1  LD      BC,4
        LDIR
        POP     DE
        POP     BC
        POP     AF
NDR     CP      250
        JR      C,NLNG
        SUB     242
        PUSH    DE
        LD      B,A
        PUSH    BC
        LD      C,4
        CALL    INCDE
        LD      B,3
        CALL    MVE11
        POP     BC
        CALL    PUTELNG
        POP     DE
        JR      AFPT
NLNG    DEC     B
        CALL    ENTST
        CALL    PUTEN
AFPT    POP     HL
        LD      A,(HL)
        INC     HL
        LD      (AMOVE),HL
        BIT     7,A
        JR      Z,INP
        NEG
        LD      HL,DECB1
        LD      (MELP+1),HL
        JR      DEP
INP     LD      HL,INCB1
        LD      (MELP+1),HL
DEP     LD      C,A
        INC     C
        DEC     C
        JP      Z,MERET
        LD      A,(POS1)
        LD      B,A
MELP    CALL    INCB1
        DEC     C
        JR      NZ,MELP
        LD      A,B
        LD      (POS1),A
        CALL    MAKEDE1
        JP      MERET
    IF LVL <= 4 || LVL == 11
THINK
    ENDIF
    IF LVL == 5
THINK   JP      MIR6
    ENDIF
    IF LVL > 5 && LVL != 11
THINK   LD      A,CURLEV
        CP      6
        JP      Z,MIR6
    ENDIF
AMIR6   LD      A,(WNDS)
        AND     A
        JR      NZ,NDEAD
    IF LVL == 12
        LD      A,CURLEV
        CP      12
        JR      NZ,NFIGHT
        LD      A,(LEV)
        AND     A
        JR      NZ,NFIGHT
        LD      A,(POS)
        CP      28
        JP      C,EFIGHT
    ENDIF
    IF LVL > 9
NFIGHT  LD      A,CURLEV
        CP      3
        JR      NZ,NSCULL
    ENDIF
    IF LVL == 3 || LVL >= 10
        LD      A,(EOPEN)
        CP      36
        JR      C,NSCULL
        LD      A,(LEV)
        LD      B,A
        LD      A,(LEV1)
        CP      B
        JR      NZ,NSCULL
        LD      A,255
        LD      (WNDS),A
        CALL    REST_
        JP      ERISE
    ENDIF
    IF LVL != 1 && LVL != 5
NSCULL  LD      A,CURLEV
    ENDIF
    IF LVL != 1 && LVL != 5 && LVL != 11
        CP      3
        JR      NZ,NDS
        LD      A,(DPF)
        AND     A
        JP      NZ,MERET
        LD      A,(LEV1)
        CALL    DELMASK
        LD      C,5
        CALL    INCDE
    ENDIF
NDS     LD      A,#FF
        LD      (DPF),A
        LD      B,181
        JP      MRT
DPF     DEFB    0
NDEAD   LD      A,(LEV)
        LD      C,A
        LD      A,(LEV1)
        CP      C
        JP      NZ,NOR
    IF LVL < 8
        CALL    TCLEAR
        JR      NC,EOMOVE
    ENDIF
    IF LVL > 7 && LVL < 10
        CALL    TCLEAR
        JR      NC,EOMOVE
        LD      A,CURLEV
        CP      13
        JR      NZ,NOMOVE
    ENDIF
    IF LVL > 9 && LVL != 12
NFRIEND CALL    TCLEAR
        JR      NC,EOMOVE
        LD      A,CURLEV
        CP      13
        JR      NZ,NOMOVE
    ENDIF
    IF LVL == 12
        LD      A,CURLEV
        CP      12
        JR      NZ,NFRIEND
        LD      A,(FFLAG)
        AND     A
        JR      Z,NOCOPY
        LD      B,0
        JP      MRT
NOCOPY  LD      A,(KIND)
        CP      8
        JP      Z,EFRIEND
NFRIEND CALL    TCLEAR
        JR      NC,EOMOVE
        LD      A,CURLEV
        CP      13
        JR      NZ,NOMOVE
    ENDIF
        JP      NOR
EOMOVE  LD      A,(KIND)
        CP      5
        JP      Z,NOR
        CP      7
        JP      Z,NOMOVE
        CP      4
        JR      Z,THINK1
        CALL    DIFFR
        CP      7
        JP      C,EKICK
        LD      A,(KIND)
        AND     A
        JR      Z,TOMAN
NOMOVE  LD      B,160
        JR      MRT
THINK1  CALL    DIFFR
        CP      7
        JR      C,THINK2
        CP      9
        JR      NC,TOMAN
        LD      A,(POS1)
        CP      2
        JR      C,TOMAN
        CP      31
        JR      NC,TOMAN
        CALL    RANDOM
        LD      A,H
        CP      PTOMAN
        JR      C,NOMOVE
TOMAN   SET     1,(IY+55)
        LD      HL,TMAN
        JP      DO
NOR     LD      B,159
MRT     CALL    ENTST
        CALL    PUTEN
MERET   LD      (EADR),DE
        POP     HL
        POP     DE
        POP     BC
        RET
THINK2  BIT     6,(IY+55)
        JR      Z,CTHINK
        CALL    RANDOM
        LD      A,H
        CP      PBLK
        JR      C,EBLK
        JR      NOMOVE
CTHINK  CALL    RANDOM
        LD      A,H
        CP      PKICK
        JR      C,NOMOVE
EKICK   SET     1,(IY+55)
        LD      HL,TKICK
        JP      DO
EBLK    SET     1,(IY+55)
        SET     4,(IY+55)
        LD      HL,TBLK
        JP      DO
EWOUN   CALL    SFXGHUR
        SET     1,(IY+55)
        RES     2,(IY+55)
    IF LVL <= 9
        LD      HL,59135+6
    ENDIF
    IF LVL > 9 && LVL != 12
NGIVE   LD      HL,59135+6
    ENDIF
    IF LVL == 12
        LD      A,CURLEV
        CP      12
        JR      NZ,NGIVE
        LD      A,#FF
        LD      (MFLAG),A
        JR      NDECE
NGIVE   LD      HL,59135+6
    ENDIF
        LD      A,10
        CALL    IMUSIC
        LD      A,(WNDS)
        CP      #FF
        JR      Z,NDECE
        DEC     A
        LD      (WNDS),A
        CALL    PUTELIV
        LD      A,(WNDS)
        AND     A
        JR      Z,EDEAD
NDECE   LD      HL,TWOUN
        JP      DO
EBLKED  CALL    SFXCLSH
        SET     1,(IY+55)
        RES     3,(IY+55)
        LD      HL,TBLKED
        JP      DO
EDEAD   SET     1,(IY+55)
    IF LVL == 13
        LD      A,J_VICTORY_JAFFAR
        CALL    JINGLE
    ELSE
        LD      HL,52274+6
        LD      A,50
        CALL    IMUSIC
    ENDIF
        LD      HL,TDEAD
    IF LVL > 12
        LD      A,CURLEV
        CP      13
        JP      NZ,DO
        LD      A,1
        LD      (EOPEN),A
    ENDIF
        JP      DO
ERISE   CALL    SFXSKEL
        SET     1,(IY+55)
        CALL    MAKEDE1
        LD      HL,TRISE
        JP      DO
EFIGHT  LD      A,3
        LD      (POS1),A
        XOR     A
        LD      (LEV1),A
        LD      A,3
        LD      (WNDS),A
        CALL    PUTELIV
        CALL    MAKEDE1
        SET     1,(IY+55)
        LD      HL,TFIGHT
        JP      DO
EFRIEND SET     1,(IY+55)
        LD      HL,TFRIEND
        LD      A,#FF
        LD      (FFLAG),A
        JP      DO
EFALL   POP     DE
        POP     BC
    IF LVL == 4
        LD      A,(EOPEN)
        CP      46
        RET     Z
    ENDIF
FALLO   SET     7,(IY+71)
        LD      A,#FF
        LD      (NUMFAL),A
EFALL1  LD      A,(NUMFAL)
        INC     A
        LD      (NUMFAL),A
        AND     A
        JP      Z,STEP0
        CP      1
        JP      Z,STEP1
        CP      2
        JP      Z,STEP2
        CP      3
        JR      Z,STEP3
STEP4   LD      A,(LEV1)
        INC     A
        CP      3
        JP      Z,OUTFAL
        LD      (LEV1),A
        CALL    MAKEDE1
        LD      A,(POS1)
        LD      B,A
        CALL    DECB
        CALL    DECB
        LD      A,B
        ADD     A,3
        SRL     A
        SRL     A
        LD      C,A
        LD      A,(LEV1)
        INC     A
        LD      B,A
        PUSH    DE
        LD      DE,(SCREEN)
        CALL    RETR
        POP     DE
        CP      " "
        JP      Z,EPFAL
        RES     7,(IY+71)
        RES     1,(IY+55)
        POP     HL
        LD      A,(NUMFAL)
        CP      5
        JP      C,NOR
        XOR     A
        LD      (WNDS),A
        JP      NDS
STEP3   LD      C,15
        JR      INCFAL
STEP2   LD      C,10
        JR      INCFAL
STEP1   LD      C,5
        JP      INCFAL
STEP0   LD      A,(POS1)
        LD      B,A
        CALL    DECB
        LD      A,B
        LD      (POS1),A
        CALL    MAKEDE1
        LD      C,5
INCFAL  CALL    INCDE
EPFAL   LD      B,172
        RET
NUMFAL  DEFB    0
OUTFAL  LD      DE,(SCREEN)
        INC     D
        LD      A,(POS1)
        LD      B,A
        CALL    DECB
        CALL    DECB
        LD      A,B
        ADD     A,3
        SRL     A
        SRL     A
        LD      C,A
        LD      B,1
TFAGA   CALL    RETR
        CP      " "
        JR      NZ,FALEND
        INC     B
        LD      A,B
        CP      4
        JR      NZ,TFAGA
        LD      B,1
        INC     D
        JR      TFAGA
FALEND  RES     0,(IY+55)
        RES     7,(IY+71)
        LD      HL,(AENEMY)
        DEC     HL
        DEC     HL
        LD      (HL),E
        INC     HL
        LD      (HL),D
        INC     HL
        INC     HL
        DEC     B
        LD      A,B
        LD      (HL),A
        LD      (LEV1),A
        INC     HL
        XOR     A
        LD      (HL),A
    IF LVL == 3
        LD      A,15
        LD      (POS1),A
    ENDIF
NCOR    LD      B,#FF
        RET
; IY+55 - bit0:there is an enemy; bit1:enemy moves
;         bit2:enemy wounded bit3:kid blocks bit7:enemy falls
;         bit4:enemy blocks bit5:kid kicks bit6:kid wounds
    IF LVL > 4 && LVL != 11
MIR6    LD      A,(SCREEN)
        AND     A
        JP      NZ,AMIR6
        LD      A,(MFLAG)
        AND     A
        JP      NZ,NMMIR1
        LD      A,(POS)
        CP      23
        JR      NC,NMMIR
        LD      HL,CLSE
        LD      (ACLSE),HL
        SET     1,(IY+55)
        LD      HL,TCARE
        LD      A,#FF
        LD      (MFLAG),A
        JP      DO
NMMIR   LD      B,0
        JP      MRT
NMMIR1  LD      HL,(ACLSE)
        LD      A,100
        LD      (OPEN+4),A
        LD      A,(HL)
        AND     A
        JR      Z,NMMIR
        INC     HL
        LD      (ACLSE),HL
        PUSH    DE
        LD      D,A
        LD      BC,#0203
        CALL    PUTGATE
        LD      BC,#0203
        LD      DE,0
        LD      A,"#"
        CALL    PUTMAP2
        POP     DE
        JR      NMMIR
    ENDIF
ACLSE   DEFW    CLSE
CLSE    DEFB    30,15,1,0
    IF LVL == 12
DELFLIP LD      HL,#4000
        LD      (FLIP1+1),HL
        LD      HL,INC_DE1
        LD      (FLIP2+1),HL
        XOR     A
        LD      (FLIP3),A
        LD      (FLIP3+1),A
        LD      (FLIP3+2),A
        RET
    ENDIF
        INCLUDE "kernel_api.inc"
        INCLUDE "disk.inc"
        INCLUDE "snd.inc"
        INCLUDE "sfx_ids.inc"
        INCLUDE "snd_bank.inc"
        INCLUDE "game_part.asm"
        INCLUDE "snd.asm"
    IF LVL < 2
        INCLUDE "levels/level01.asm"
    ENDIF
    IF LVL == 2
        INCLUDE "levels/level02.asm"
    ENDIF
    IF LVL == 3
        INCLUDE "levels/level03.asm"
    ENDIF
    IF LVL == 4
        INCLUDE "levels/level04.asm"
    ENDIF
    IF LVL == 5
        INCLUDE "levels/level05.asm"
    ENDIF
    IF LVL == 6
        INCLUDE "levels/level06.asm"
    ENDIF
    IF LVL == 7
        INCLUDE "levels/level07.asm"
    ENDIF
    IF LVL == 8
        INCLUDE "levels/level08.asm"
    ENDIF
    IF LVL == 9
        INCLUDE "levels/level09.asm"
    ENDIF
    IF LVL == 10
        INCLUDE "levels/level10.asm"
    ENDIF
    IF LVL == 11
        INCLUDE "levels/level11.asm"
    ENDIF
    IF LVL == 12
        INCLUDE "levels/level12.asm"
    ENDIF
    IF LVL > 12
        INCLUDE "levels/level13.asm"
    ENDIF
; Torch flame: 9 frames of 16 bytes (8x16 pixels). The kernel (PUTFIR) reads them
; from 39450, i.e. from inside every program block.
FIREGFX EQU     39450
        ORG     FIREGFX
        INCBIN  "fire.bin",0,9*16
        ORG     29300
