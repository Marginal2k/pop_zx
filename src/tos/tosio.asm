; ============================================================================
;  tosio.asm - TOS / FDD 3000 protocol straight over port #EF
; ----------------------------------------------------------------------------
;  Needs neither the interface ROM nor its RAM: works with the Spectrum ROM
;  paged, with any stack and any system variables. Code and data anywhere in
;  #4000-#FFFF.
;
;  Call with interrupts disabled (DI). The station aborts a block if the
;  Spectrum stalls for more than ~2 ms in the middle of it.
;
;  Strobe: the ROMs of different interfaces use bit 4 or bit 7. We drive both
;  (#90) and test both, so the code does not care which one is wired.
;
;  Define TOSIO_NO_SEND_DATA to drop the data-sending entry if unused.
; ============================================================================

TOS_PORT        EQU #EF
TOS_STB         EQU #90                 ; strobe (bit 4 or bit 7)

; ---- station command numbers ----------------------------------------------
TOS_OPEN        EQU 0                   ; A=channel D=mode E=access
TOS_CLOSE       EQU 1                   ; A=channel
TOS_CREATE      EQU 2                   ; data=name, A=1 file only
TOS_ERASE       EQU 4                   ; data=name, A=1 no question
TOS_RENAME      EQU 5                   ; data=old,0,new,0
TOS_CHDIR       EQU 7                   ; data=name, A=0 dir / 1 drive
TOS_CATALOG     EQU 11                  ; conversational
TOS_PUT         EQU 15                  ; B=channel DE=count, data
TOS_GET         EQU 16                  ; B=channel DE=count -> data
TOS_CHANNELS    EQU 18                  ; -> B=free channel
TOS_CHANINFO    EQU 19                  ; A=channel -> data
TOS_ATTR        EQU 20                  ; data=name, A=0 U,1 P,2 V,3 I
TOS_VERSION     EQU 23                  ; -> H
TOS_RUN         EQU 24                  ; IY=address in station, A,BC,DE,HL
TOS_READMEM     EQU 25                  ; A=len DE=station addr -> data
TOS_READSEC     EQU 27                  ; C=drive D=track E=sector -> data
TOS_WRITESEC    EQU 28                  ; data, C=drive D=track E=sector

TOS_REPLY       EQU #80                 ; "command finished"
TOS_ERR_COMM    EQU #FF                 ; our own: no answer from the station

; ---- command / reply block (13 bytes, + 32 bytes of message on errors) ----
        IFDEF TOS_VARS          ; variables at a fixed address (72 bytes),
tos_cmd         EQU TOS_VARS    ; tos_cmdlen must then be set to 13 by hand
tos_af          EQU TOS_VARS+1
tos_f           EQU TOS_VARS+1
tos_a           EQU TOS_VARS+2
tos_bc          EQU TOS_VARS+3
tos_de          EQU TOS_VARS+5
tos_hl          EQU TOS_VARS+7
tos_ix          EQU TOS_VARS+9
tos_iy          EQU TOS_VARS+11
tos_msg         EQU TOS_VARS+13
tos_cmdlen      EQU TOS_VARS+64
tos_blktype     EQU TOS_VARS+65
tos_blklen      EQU TOS_VARS+66
tos_status      EQU TOS_VARS+67
tos_dest        EQU TOS_VARS+68
tos_rxlen       EQU TOS_VARS+70
        ELSE
tos_cmd:        DEFB 0                  ; command number / reply code
tos_af:
tos_f:          DEFB 0
tos_a:          DEFB 0                  ; A / error code
tos_bc:         DEFW 0
tos_de:         DEFW 0
tos_hl:         DEFW 0
tos_ix:         DEFW 0
tos_iy:         DEFW 0
tos_msg:        DEFS 51                 ; error text / conversation extras

tos_cmdlen:     DEFB 13                 ; bytes sent by tos_putcom
tos_blktype:    DEFB 0                  ; block header: type, length
tos_blklen:     DEFB 0
tos_status:     DEFB 0                  ; station's B0 / E0
tos_dest:       DEFW 0                  ; where data blocks go
tos_rxlen:      DEFW 0                  ; length of the last data block
        ENDIF

; ----------------------------------------------------------------------------
; tos_command - send command tos_cmd (registers already in the block), collect
;               the answer
;   in : A = command, HL = buffer for a data block (if the command returns one)
;   out: A = error code (0 = ok, Z set), CF = 1 on communication failure
;   corrupts BC DE HL
; ----------------------------------------------------------------------------
tos_command:
                ld (tos_cmd),a
                ld (tos_dest),hl
                call tos_putcom
                ret c
tos_result:     ; receive data blocks until the reply block arrives
.next:          call tos_getblock
                ret c
                ld a,(tos_blktype)
                cp #C0
                jr nz,.next             ; that was data, the reply follows
                ld a,(tos_a)
                or a                    ; CF=0
                ret

; ----------------------------------------------------------------------------
; tos_putdata - send a data block to the station's buffer
;   in : HL = data, B = length (0 = 256)      out: CF=1 on failure
; ----------------------------------------------------------------------------
        IFNDEF TOSIO_NO_SEND_DATA
tos_putdata:
                ld a,#D0
                jr tos_sendblock
        ENDIF

tos_putcom:
                ld a,(tos_cmdlen)
                ld b,a
                ld hl,tos_cmd
                ld a,#C0

; A = block type, B = length (0=256), HL = data
tos_sendblock:
                ld (tos_blktype),a
                ld a,b
                ld (tos_blklen),a
                ld e,10                 ; retries
.again:         push de
                push hl
                push bc
                ld c,0                  ; checksum
                ld hl,tos_blktype
                ld b,3
                call tos_tx
                ld a,c                  ; checksum of the header
                pop bc                  ; B = length again
                ld c,a
                pop hl
                push hl
                push bc
                jr c,.fail
                call tos_tx
                jr c,.fail
                xor a
                sub c                   ; checksum so the total is 0
                ld hl,tos_status
                ld (hl),a
                ld b,1
                call tos_tx
                jr c,.fail
                ld hl,tos_status
                ld b,1
                call tos_rx
                jr c,.fail
                ld a,(tos_status)
                cp #B0
                jr nz,.fail
                pop bc
                pop hl
                pop de
                or a
                ret
.fail:          pop bc
                pop hl
                pop de
                xor a
                out (TOS_PORT),a
                dec e
                jr nz,.again
                scf
                ret

; ----------------------------------------------------------------------------
; tos_getblock - receive one block. Command blocks land in tos_cmd, data
;                blocks at (tos_dest), which then advances.
;   out: tos_blktype = #C0 / #D0, CF=1 on failure
; ----------------------------------------------------------------------------
tos_getblock:
                ld e,10
.again:         push de
                ; The station may need seconds (motor, seek) before the header.
                ld de,0                 ; ~65536 attempts
.header:        ld c,0
                ld hl,tos_blktype
                ld b,3
                call tos_rx
                jr nc,.got
                dec de
                ld a,d
                or e
                jr nz,.header
                jr .fail
.got:           ld a,(tos_blktype)
                cp #C0
                jr z,.cmd
                cp #D0
                jr nz,.header
                ld hl,(tos_dest)
                jr .body
.cmd:           ld hl,tos_cmd
.body:          push hl
                ld a,(tos_blklen)
                ld b,a
                call tos_rx
                jr c,.failh
                push hl
                ld hl,tos_status
                ld b,1
                call tos_rx             ; checksum byte
                pop hl
                jr c,.failh
                ld a,c
                or a
                jr nz,.badsum
                ld a,#B0
                call tos_txa
                pop de                  ; start of the block
                ld a,(tos_blktype)
                cp #D0
                jr nz,.done
                ld (tos_dest),hl
                or a
                sbc hl,de
                ld (tos_rxlen),hl
.done:          pop de
                or a
                ret
.badsum:        ld a,#E0
                call tos_txa
.failh:         pop hl
.fail:          pop de
                xor a
                out (TOS_PORT),a
                dec e
                jr nz,.again
                scf
                ret

; send the single byte in A (HL preserved)
tos_txa:        push hl
                ld hl,tos_status
                ld (hl),a
                ld b,1
                call tos_tx
                pop hl
                ret

; ----------------------------------------------------------------------------
; tos_tx - send B bytes from HL, adding them into C.  CF=1: timeout
;   ZX -> station, per byte:
;     OUT low            wait station = x1.0xxxx (#40 of #40|STB)
;     OUT low|STB        wait #40|STB
;     OUT high|STB, high wait 0
; ----------------------------------------------------------------------------
tos_tx:
                ld a,(hl)
                ld d,a
                add a,c
                ld c,a
                push bc
                ld a,d
                and #0F
                out (TOS_PORT),a
                ld e,a
                ld a,d
                rrca
                rrca
                rrca
                rrca
                and #0F
                ld d,a
                ld bc,#0000
.w1:            in a,(TOS_PORT)
                and #40|TOS_STB
                cp #40
                jr z,.g1
                djnz .w1
                dec c
                jr nz,.w1               ; 65536 polls
                jr .err
.g1:            ld a,e
                or TOS_STB
                out (TOS_PORT),a
                ld b,0
.w2:            in a,(TOS_PORT)
                and #40|TOS_STB
                bit 6,a
                jr z,.n2
                and TOS_STB
                jr nz,.g2
.n2:            djnz .w2
                jr .err
.g2:            ld a,d
                or TOS_STB
                out (TOS_PORT),a
                ld a,d
                out (TOS_PORT),a
                ld b,0
.w3:            in a,(TOS_PORT)
                and #40|TOS_STB
                jr z,.g3
                djnz .w3
.err:           xor a
                out (TOS_PORT),a
                pop bc
                scf
                ret
.g3:            pop bc
                inc hl
                djnz tos_tx
                or a
                ret

; ----------------------------------------------------------------------------
; tos_rx - receive B bytes to HL, adding them into C.  CF=1: timeout
;   station -> ZX, per byte:
;     OUT #40      wait station STB=1, bit6=0 -> low nibble
;     OUT #40|STB  wait station STB=0, bit6=0 -> high nibble
;     OUT 0
; ----------------------------------------------------------------------------
tos_rx:
                push bc
                ld a,#40
                out (TOS_PORT),a
                ld bc,#0000
.w1:            in a,(TOS_PORT)
                ld e,a
                bit 6,a
                jr nz,.n1
                and TOS_STB
                jr nz,.g1
.n1:            djnz .w1
                jr .err
.g1:            ld a,#40|TOS_STB
                out (TOS_PORT),a
                ld b,0
.w2:            in a,(TOS_PORT)
                ld d,a
                and #40|TOS_STB
                jr z,.g2
                djnz .w2
                jr .err
.g2:            out (TOS_PORT),a        ; A = 0
                ld a,e
                and #0F
                ld e,a
                ld a,d
                rlca
                rlca
                rlca
                rlca
                and #F0
                or e
                ld (hl),a
                pop bc
                add a,c
                ld c,a
                inc hl
                djnz tos_rx
                or a
                ret
.err:           xor a
                out (TOS_PORT),a
                pop bc
                scf
                ret
