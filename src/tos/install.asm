;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128, Timex FDD 3000 / TOS)
; The installer. It runs once, at #8000, from the BASIC part of the file "START"
; (tools/build_tos.py puts a stub in front of it and the main-memory driver +
; loader behind it):
;   1. checks the TOS version of the drive (A.1, A.2, A.4, Q.2);
;   2. uploads the station part of the turbo loader and finds the file "START";
;   3. puts the reading code (resident.asm) into the RAM of the interface;
;   4. copies the driver + loader to DISKIO and starts it.
; Defines from tools/build_tos.py: LOADER_LEN, BOOT (entry of the loader).
;==============================================================================
        DEVICE  ZXSPECTRUM48
        INCLUDE "../disk.inc"
        INCLUDE "ifres.inc"

        ORG     #8000
INSTALL DI
        LD      SP,ISTACK
        CALL    tos_version             ; H = version byte
        JR      C,IFAIL
        JR      NZ,IFAIL
        LD      HL,IFILE
        LD      C,#FF                   ; the current drive
        CALL    turbo_install
        JR      C,IFAIL
        OR      A
        JR      NZ,IFAIL
        DI
        IF_ON
    IFDEF TWODISK
        LD      HL,(ts_curdrv)          ; what SWAP needs to open another disk
        LD      (RES_IMAGE+SW_VARS),HL
        LD      HL,(ts_fmtpos)
        LD      (RES_IMAGE+SW_VARS+2),HL
        LD      HL,RES_IMAGE
        LD      DE,#2060
    ELSE
        LD      HL,RES_IMAGE
        LD      DE,#2154
    ENDIF
        LD      BC,RES_LEN
        LDIR
        LD      A,13
        LD      (#2040),A               ; tos_cmdlen (see tosio.asm, TOS_VARS)
        IF_OFF
        LD      HL,ILOADER
        LD      DE,DISKIO
        LD      BC,LOADER_LEN
        LDIR
        LD      IY,#5C3A
        JP      BOOT                    ; (with interrupts off, as TR-DOS leaves them)

IFAIL   IF_OFF                          ; (does no harm when nothing is paged in)
        LD      IY,#5C3A
        LD      A,2
        CALL    #1601
        LD      HL,IFTEXT
IF1     LD      A,(HL)
        INC     HL
        OR      A
        JR      Z,$
        RST     #10
        JR      IF1
IFTEXT  DEFB    22,10,6,"TOS: CANNOT LOAD GAME",0
    IFDEF TWODISK
IFILE   DEFB    "PRINCE     "
    ELSE
IFILE   DEFB    "START      "
    ENDIF

        INCLUDE "tosio.asm"
        INCLUDE "sector.asm"
        INCLUDE "turbo_core.asm"
        INCLUDE "turbo.asm"

RES_IMAGE INCBIN "tos_resident.bin"
RES_LEN EQU     $ - RES_IMAGE
        DEFS    96
ISTACK
ILOADER                                 ; the driver + loader are appended here
        ASSERT  ILOADER + LOADER_LEN < #C000
