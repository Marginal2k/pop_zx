; Sound layer interface.
;
;   SND_DEV   what plays the effects: 0 = nothing, 1 = General Sound.
;             Set once at boot by gsload.asm; lives in the resident disk driver.
;   SFX       (snd.asm, part of every program that makes sound)
;             A = effect number (SFX_xxx, build/obj/sfx_ids.inc). Keeps BC DE HL IX IY.
;
; The kernel has two 3-byte slots the author left at "floor button pressed" and
; "released"; they now call these two vectors, which every program provides
; right after its entry jump (29300).
SND_DEV     EQU DISKIO+9
SNDV_BTN_DN EQU 29303
SNDV_BTN_UP EQU 29306

GSCOM       EQU #BB         ; General Sound: command out / status in (bit 7 data, bit 0 command)
GSDAT       EQU #B3         ; data
