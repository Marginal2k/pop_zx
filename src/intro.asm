;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128, TR-DOS)
; Intro (pictures, titles, Pro Tracker music). No source survived for this
; block: it is the binary from the master disk (res/intro.bin, already
; decrypted). Re-assembled here: the disk access (through the disk layer), the
; picture unpacker and everything a translation needs to change.
;
;   26000  Pro Tracker player + module
;   32000  entry
;   #924A  titles font - 256 (8x8, chars 32..127)      gfx/intro_font.png
;   #964A  hourglass, 24x31 with mask                  gfx/intro_hourglass.png
;   #9712  figure that fades in, 24x48 with mask       gfx/intro_figure.png
;   #983E  logo: two lower screen thirds + attributes  gfx/intro_logo.png
;   #AB3E  "a game by", 72x20 with mask                gfx/intro_gameby.png
;   #ACA8  "presents", 80x40 with mask                 gfx/intro_presents.png
;   #B3B0  picture unpacker, the four pictures (ZX0)   gfx/intro_title.png, intro_story1.png,
;                                                      intro_story2.png, intro_palace.png
;          titles text                                 res/intro_titles.txt
;==============================================================================

        INCLUDE "disk.inc"
        INCLUDE "kernel_api.inc"

        ORG     26000
        INCBIN  "intro.bin"

; the master disk had an XOR decryptor here (32000..32020)
        ORG     32000
        JP      32021
        DEFS    32021-$,0

; end of the intro -> attract-mode demo
        ORG     #7E1E
        CALL    INTRO_LOADS
        LD      HL,29300
        PUSH    HL
        LD      DE,D_DEMO
        LD      BC,N_DEMO*256+5
        JP      DSK_READ
        ASSERT  $ == #7E2E

; key pressed -> main menu
        ORG     #7E36
        CALL    INTRO_LOADS
        LD      HL,29300
        PUSH    HL
        LD      DE,D_MENU
        LD      BC,N_MENU*256+5
        JP      DSK_READ
        ASSERT  $ == #7E46

        DEFS    #7E6E-$,0               ; INTRO_LOADS used to be here
        ASSERT  $ == #7E6E

;------------------------------------------------------------------------------
; Titles: 32 characters a line, a zero byte ends the text; room for 128 lines.
; The 14 empty lines that let the text leave the screen are not stored: TADV
; feeds them after the last line.
; (The scroller pages another bank in at #C000, so the text must stay below.)
        ORG     32735
TITLES  INCBIN  "intro_titles.bin"
        ASSERT  $ <= #8FDF              ; too many lines of titles
        DEFS    #8FDF-$,0

;------------------------------------------------------------------------------
; Leaving the intro: Space or the joystick's fire (it was LD A,#7F: IN A,(#FE): RRA)
        ORG     #9003                   ; titles
        CALL    INTROKEY
        DEFS    2,0
        ORG     #914F                   ; titles: next line (it was HL=(#9160)+32: LD (#9160),HL)
        CALL    TADV
        DEFS    7,0
        ORG     #91E6                   ; pictures (interrupt handler)
        CALL    INTROKEY
        DEFS    2,0

;------------------------------------------------------------------------------
; Logo "Prince of Persia": copied over the title picture as it is
        ORG     #983E
        INCBIN  "intro_logo.scr",2048,4864

;------------------------------------------------------------------------------
; Pictures. The master disk had a ready-made screen packer here; now they are
; ZX0 streams, a bitmap and attributes each. As before, the bitmap goes to the
; screen (whose attributes are black at that moment) and the attributes to
; #B000, from where the intro fades them in.
        ORG     #B3B0
PICSHOW JR      PICGO
PICNUM  DEFB    1                       ; #B3B2: the intro puts the picture number here
PICGO   LD      A,(PICNUM)
        DEC     A
        ADD     A,A
        ADD     A,A
        LD      E,A
        LD      D,0
        LD      HL,PICTAB
        ADD     HL,DE
        LD      E,(HL)
        INC     HL
        LD      D,(HL)
        INC     HL
        PUSH    HL
        EX      DE,HL
        LD      DE,#4000
        CALL    dzx0_standard
        POP     HL
        LD      A,(HL)
        INC     HL
        LD      H,(HL)
        LD      L,A
        LD      DE,#B000
        JP      dzx0_standard

PICTAB  DEFW    PIC1B,PIC1A, PIC2B,PIC2A, PIC3B,PIC3A, PIC4B,PIC4A

        INCLUDE "dzx0_standard.asm"


; loading screen, kernel, dungeon tiles
; A key press leaves the intro from inside its interrupt handler, whatever the
; main code was doing: the figure fade (#7E6E) keeps IY busy, and the menu and
; the ROM interrupt both need IY = #5C3A. The original went on with the wrong
; IY and the menu crashed.
INTRO_LOADS
        DI
        LD      IY,#5C3A
        CALL    #7F28
        LD      HL,#4000
        LD      DE,D_LOADING26
        LD      BC,N_LOADING26*256+5
        CALL    DSK_READ
        LD      HL,RANDOM       ; = kernel start (#61A8)
        LD      DE,D_KERNEL
        LD      BC,N_KERNEL*256+5
        CALL    DSK_READ
        LD      HL,#D800
        LD      DE,D_TILES
        LD      BC,N_TILES*256+5
        CALL    DSK_READ
        RET

; "Skip" pressed? -> NC = Space or the joystick's fire
INTROKEY
        LD      A,#7F
        IN      A,(#FE)
        RRA
        RET     NC
        LD      A,(KEMPON)
        OR      A
        SCF
        RET     Z
        IN      A,(#1F)
        AND     #10
        SUB     1
        RET

; Titles, next line: after the last one come TAILN empty lines, then the zero byte
TADV    LD      HL,(#9160)
        LD      DE,32
        ADD     HL,DE
        LD      A,(HL)
        OR      A
        JR      NZ,TADV1
        LD      A,(TAILN)
        DEC     A
        LD      (TAILN),A
        JR      NZ,TADV0
        LD      A,TAILLEN               ; the end; ready for the next time
        LD      (TAILN),A
        LD      HL,TBLANK+32
        JR      TADV1
TADV0   LD      HL,TBLANK
TADV1   LD      (#9160),HL
        RET
TAILLEN EQU     14+1
TAILN   DEFB    TAILLEN
TBLANK  DEFS    32,32
        DEFB    0

PIC1B   INCBIN  "intro_title.bmp.zx0"
PIC1A   INCBIN  "intro_title.atr.zx0"
PIC2B   INCBIN  "intro_story1.bmp.zx0"
PIC2A   INCBIN  "intro_story1.atr.zx0"
PIC3B   INCBIN  "intro_story2.bmp.zx0"
PIC3A   INCBIN  "intro_story2.atr.zx0"
PIC4B   INCBIN  "intro_palace.bmp.zx0"
PIC4A   INCBIN  "intro_palace.atr.zx0"

INTRO_END
        ASSERT  INTRO_END <= 26000+N_INTRO*256     ; the pictures do not fit the block
        DEFS    26000+N_INTRO*256-$,0
