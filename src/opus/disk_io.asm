;==============================================================================
; PRINCE OF PERSIA  (ZX Spectrum 128)
; Disk layer: Opus Discovery driver (180K and 720K disks, 256-byte sectors)
;
; The same interface as the TR-DOS driver (src/disk_io.asm), at the same
; address, so the game does not know which one it runs with:
;
;   DSK_INIT   one-time setup (nothing to do here: boot.asm does it)
;   DSK_READ   HL = destination, DE = block number (D_xxx from disk.inc)
;   DSK_READX  like DSK_READ, DE -> an 8-byte table entry of the caller
;
; Registers are not preserved (IX and IY are). Interrupts are enabled on return,
; as after TR-DOS. The 128K page in #C000 stays selected. A block loaded to the
; screen passes through DSK_SCRBUF. Packed blocks are read into the end of their
; destination and unpacked in place; only up to 8 bytes after a block are saved
; and put back. Nothing is written outside a block.
;
; DSK_TABLE (build/obj/disk_table.inc, tools/opus_disk.py), 8 bytes a block:
;   +0  block (256-byte sector of the disk) where it starts: written by the build
;       counted from the first block after the BASIC part, made absolute by boot
;   +2  number of sectors   +3  0 = stored, else ZX0 delta   +4  length
;   +6  padding in front of the data in the first sector     +7  free
; A stored block with padding (its length is not whole sectors) is read without
; a sector buffer: the first sector goes to the start of the block and its data
; are moved down over the padding, then the rest follows (blocks of 256 bytes
; or more; the build checks).
;
; Sector reads: opio256 (whole sectors, the WD1770 DRQ on the NMI). Its NMI
; handler is copied to OP_HOLE for each read (it must not run in contended
; memory) and the 18 bytes there are put back afterwards. The build checks that
; no block is ever read over the hole.
;
; Memory: DISKIO (#5D68) .. #6100 like the TR-DOS driver (the stack is under the
; kernel, #61A7 down), plus disk_low.asm at #5CCB..#5D3A: on the Opus that is
; the BASIC line of "run", free once it has run (with TR-DOS it holds TR-DOS
; variables, which this game never needs on the Opus).
;==============================================================================

OP_HOLE EQU     #8500           ; 18 bytes in uncontended memory, never a read destination (build checks:
                                ;  above GSLOAD, below the packed level programs as they are read)

; variables at the top of the low part (disk_low.asm), below the joystick reader
RD_TS   EQU     KJOY-35
RD_BUF  EQU     RD_TS+2
RD_N    EQU     RD_TS+4
G_VARS  EQU     RD_TS+5         ; 12 bytes; G_SEL (the boot drive) must survive between calls
OP_SAVE EQU     RD_TS+17        ; 18 bytes

        ORG     DISKIO

        JP      OPS_READ        ; DSK_READ
        JP      OPS_INIT        ; DSK_INIT
        JP      OPS_READX       ; DSK_READX
        DEFB    0               ; SND_DEV (snd.inc): no General Sound on this disk

        INCLUDE "dzx0_standard.asm"

OPS_LOAD
        PUSH    IX
        PUSH    HL              ; destination
        EX      DE,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        LD      DE,DSK_TABLE
        ADD     HL,DE
OPS_LDX PUSH    HL
        POP     IX              ; IX -> table entry
        POP     HL
        LD      E,(IX+0)
        LD      D,(IX+1)
        LD      A,(IX+3)
        OR      A
        JR      NZ,OPS_PK
        JP      OPS_RAW

; The kernel (TIMEOFF) writes two zero bytes to #5DFF/#5E00. Only scratch bytes
; of a single call may live there.
        ASSERT  $ <= #5DFC
        DEFS    #5DFC-$
DSK_SAVE DEFS   8

; ---- packed block, DE = its first block
OPS_PK  LD      (OPS_DST+1),HL
        PUSH    DE
        LD      E,(IX+4)
        LD      D,(IX+5)
        ADD     HL,DE           ; HL = end of the unpacked block
        PUSH    HL
        LD      DE,DSK_SAVE     ; keep the bytes the packed data will overlap
        LD      C,A
        LD      B,0
        LDIR
        POP     HL
        LD      E,A
        LD      D,B
        ADD     HL,DE           ; end + delta = end of the packed data
        LD      A,H
        SUB     (IX+2)
        LD      H,A             ; minus the sectors read = where to read them
        POP     DE
        PUSH    HL
        LD      A,(IX+2)
        CALL    OPS_RD
        POP     HL
        LD      E,(IX+6)
        LD      D,0
        ADD     HL,DE           ; skip the padding: start of the ZX0 stream
OPS_DST LD      DE,0
        CALL    dzx0_standard   ; -> DE = end of the unpacked block
        LD      HL,DSK_SAVE
        LD      C,(IX+3)
        LD      B,0
        LDIR                    ; put the overlapped bytes back
OPS_END POP     IX
        EI
        RET

; ---- block stored as is, DE = its first block
OPS_RAW LD      A,(IX+6)        ; padding in front
        OR      A
        LD      A,(IX+2)
        JR      Z,OPS_LAST      ; none: all sectors in one go
        PUSH    DE
        PUSH    HL
        LD      A,1             ; the first sector to the start of the block,
        CALL    OPS_RD
        POP     DE
        LD      L,(IX+6)
        LD      H,D
        LD      A,E
        ADD     A,L
        LD      L,A
        JR      NC,$+3
        INC     H               ; HL = its data
        XOR     A
        SUB     (IX+6)
        LD      C,A
        LD      B,0             ; 256 - padding
        PUSH    BC
        LDIR                    ; moved down over the padding
        POP     BC
        POP     HL
        INC     HL              ; the next block
        EX      DE,HL           ; HL = memory for it
        LD      A,(IX+2)
        DEC     A
        JR      Z,OPS_END
OPS_LAST
        CALL    OPS_RD
        JR      OPS_END

; ---- RD_N = A sectors from block DE to HL (whole sectors)
OPS_RD  LD      (RD_TS),DE
        LD      (RD_BUF),HL
        LD      (RD_N),A
        JP      op_rd

        DEFINE  OPIO_SAVE
        DEFINE  OPIO_CORE
        INCLUDE "opio256.asm"
        DEFINE  OPIO_IO
        DEFINE  OPIO_NOWR
        INCLUDE "opio256.asm"

DSK_TABLE
        INCLUDE "disk_table.inc"
        ASSERT  $ - DSK_TABLE == DSK_BLOCKS * 8
DSK_END
        ASSERT  DSK_READ == DISKIO && DSK_INIT == DISKIO+3 && SND_DEV == DISKIO+9
        ASSERT  DSK_END <= #6100
