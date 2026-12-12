; Disk layer interface + list of blocks.
;
; All disk access of the game goes through the resident driver (disk_io.asm):
;   DSK_INIT            - called once by the boot loader
;   DSK_READ            - HL = destination address
;                         DE = block number (D_xxx)
;                         BC is ignored by this driver (the code still loads
;                         N_xxx*256+5 there, as the original did for TR-DOS)
; The driver knows where a block is on the disk, how long it is and whether it
; is ZX0-packed: build.py packs and places the blocks and generates that table
; (build/obj/disk_table.inc), in the order of the D_xxx numbers below.
;
; To add a block: give it the next number here and describe it in build.py.
; To port the game to another disk system: replace disk_io.asm, boot.asm and
; the image writer in build.py; the D_xxx numbers stay.

DISKIO      EQU #5D68       ; driver address: after the BASIC boot, below the stack/kernel
DSK_READ    EQU DISKIO
DSK_INIT    EQU DISKIO+3
DSK_READX   EQU DISKIO+6    ; like DSK_READ, but DE points to an 8-byte table entry of the caller

; Kempston joystick: the tail of the kernel's INJOY. The boot loader puts it where
; the BASIC line was (free once the game runs) and sets KEMPON if a joystick answers.
KJOY        EQU #5D3B
KEMPON      EQU KJOY+1      ; 0 = no joystick
KEXT        EQU KJOY+8      ; mask of the port bits in use: #1F, or #3F with a second button (bit 5 = jump)
KRAW        EQU KJOY+44     ; what port #1F returned at rest when the game started (all samples ORed)
; Scratch memory for pictures on their way to the screen (up to 6912 bytes).
; 39000 is where the cutscenes are loaded; whenever the game loads a screen,
; that area is not in use (program code must end below it).
DSK_SCRBUF  EQU 39000

D_LOADING26 EQU 0   ; loading screen without the last 256 attribute bytes -> #4000
D_LOADING   EQU 1   ; loading screen                 -> #4000
D_INTRO     EQU 2   ; intro (music, titles)          -> 26000, entry 32000
D_KERNEL    EQU 3   ; resident kernel                -> #61A8
D_TILES     EQU 4   ; dungeon tiles + drawing code   -> #D800 (page 0)
D_TILESA    EQU 5   ; palace tiles + drawing code    -> #D800 (page 0)
D_DEMO      EQU 6   ; attract-mode demo level        -> 29300
D_MENU      EQU 7   ; main menu / password entry     -> 29300
D_PRINCE    EQU 8   ; prince sprites, set 1          -> page 6 (#C000)
D_PRINCE1   EQU 9   ; prince sprites, set 2          -> page 1 (#C000)
D_PRINCE2   EQU 10  ; enemy sprites (guard)          -> page 3 (#C000)
D_PRINCE2A  EQU 11  ; enemy sprites, set A
D_PRINCE2B  EQU 12  ; enemy sprites, set B (level 12)
D_PRINCE2C  EQU 13  ; enemy sprites, set C (level 13)
D_HIGH      EQU 14  ; small sprites/digits           -> 57458
D_STEELMIR  EQU 15  ; blades + mirror graphics       -> 58608 (page 3)
D_LONGGATE  EQU 16  ; gates/doors graphics, set 1    -> 61200 (page 3)
D_LONGGATA  EQU 17  ; gates/doors graphics, set 2
D_LONGGATB  EQU 18  ; gates/doors graphics, set 3
D_MUSIC     EQU 19  ; in-game music + player         -> page 4 (#C000)
D_GSLOAD    EQU 20  ; General Sound: detect the card, upload the effects (run once by the boot loader)
D_LEVEL1    EQU 21  ; level 1 program                -> 29300
D_LEVEL2    EQU 22 
D_LEVEL3    EQU 23 
D_LEVEL4    EQU 24 
D_LEVEL5    EQU 25 
D_LEVEL6    EQU 26 
D_LEVEL7    EQU 27 
D_LEVEL8    EQU 28 
D_LEVEL9    EQU 29 
D_LEVEL10   EQU 30 
D_LEVEL11   EQU 31 
D_LEVEL12   EQU 32 
D_LEVEL13   EQU 33  ; level 13 program               -> 29300
D_CUT1      EQU 34  ; cutscene (after levels 1,5,11) -> 39000
D_CUT2      EQU 35  ; cutscene (after level 3)       -> 39000
D_CUT3      EQU 36  ; cutscene (after level 7)       -> 39000
D_CUT4      EQU 37  ; cutscene (after level 8)       -> 39000
D_ENDING    EQU 38  ; ending program                 -> 29300
D_ENDFILE   EQU 39  ; ending sprites                 -> page 3 (#C000)
D_FONT1     EQU 40  ; ending font                    -> 59282
D_OMUSIC    EQU 41  ; ending music                   -> page 4 (#C000)
DSK_BLOCKS  EQU 42

; Original sizes in 256-byte sectors (what the game puts in B; unused by the driver)
N_LOADING26 EQU 26
N_LOADING   EQU 27
N_INTRO     EQU 153
N_KERNEL    EQU 17
N_TILES     EQU 38
N_TILESA    EQU 38
N_DEMO      EQU 46
N_MENU      EQU 46
N_PRINCE    EQU 64
N_PRINCE1   EQU 64
N_PRINCE2   EQU 33
N_PRINCE2A  EQU 33
N_PRINCE2B  EQU 33
N_PRINCE2C  EQU 33
N_HIGH      EQU 5
N_STEELMIR  EQU 10
N_LONGGATE  EQU 17
N_LONGGATA  EQU 17
N_LONGGATB  EQU 17
N_MUSIC     EQU 44
N_GSLOAD    EQU 4
N_LEVEL1    EQU 46
N_LEVEL2    EQU 46
N_LEVEL3    EQU 46
N_LEVEL4    EQU 46
N_LEVEL5    EQU 46
N_LEVEL6    EQU 46
N_LEVEL7    EQU 46
N_LEVEL8    EQU 46
N_LEVEL9    EQU 46
N_LEVEL10   EQU 46
N_LEVEL11   EQU 46
N_LEVEL12   EQU 46
N_LEVEL13   EQU 46
N_CUT1      EQU 30
N_CUT2      EQU 30
N_CUT3      EQU 31
N_CUT4      EQU 31
N_ENDING    EQU 41
N_ENDFILE   EQU 34
N_FONT1     EQU 3
N_OMUSIC    EQU 9
N_LEVELPRG  EQU 46      ; every level program
