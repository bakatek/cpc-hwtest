; =====================================================================
;  OPLPLAY - carte son Willy (OPL3 : OPL3LPT / S2P, ou PicoCPC [OPL])
;  RASM
;
;  Ports de la carte Willy :
;    &FEBC : choix d'un registre du banc 0     &FEBE : choix d'un registre du banc 1
;    &FEBD : donnee                            lecture de &FEBC : etat de la puce
;
;  1. Detection par les timers de la puce (methode habituelle) : timers
;     arretes, indicateurs remis a zero, etat lu (attendu &00) ; timer 1
;     lance (80 us), attente, etat lu (attendu &C0 : IRQ + fin du timer 1).
;     Une OPL3LPT est en ecriture seule : la detection echoue mais la
;     musique joue quand meme.
;  2. Musique originale en boucle (mkoplsong.py -> oplsong.inc), une ecriture
;     de registre au moment ou un vrai programme la ferait, au rythme du
;     VSYNC (50 Hz) : melodie, accords, basse, et un echo a droite sur le
;     banc 1 (mode OPL3, sortie stereo).
;
;  BASIC :  MEMORY &7FFF:LOAD"OPLPLAY.BIN",&8000:CALL &8000
;  Arret : reset du CPC.
; =====================================================================

        org #8000

op_start:
        di
        ld sp,#8000
        call lib_init
        call lib_silence
        call lib_cls
        ld de,#0000
        call lib_locate
        ld hl,op_m0
        call lib_prt
        ld de,#0200
        call lib_locate
        ld hl,op_m1
        call lib_prt

        ; --- detection par les timers ---
        ld de,#0460             ; timers masques et arretes
        call op_wr0
        ld de,#0480             ; indicateurs remis a zero
        call op_wr0
        call op_st
        ld (op_s1),a
        ld de,#02FF             ; timer 1 : 1 pas (80 us)
        call op_wr0
        ld de,#0421             ; timer 1 lance, timer 2 masque
        call op_wr0
        ld b,0                  ; ~0,8 ms
op_d1:  djnz op_d1
        call op_st
        ld (op_s2),a
        ld de,#0460
        call op_wr0
        ld de,#0480
        call op_wr0
        ld a,(op_s1)
        and #E0
        jr nz,op_absent
        ld a,(op_s2)
        and #E0
        cp #C0
        jr nz,op_absent
        ld hl,op_m2
        jr op_det
op_absent:
        ld hl,op_m3
op_det: call lib_prt
        ld hl,op_m4
        call lib_prt
        ld a,(op_s1)
        call lib_hex8
        ld a,' '
        call lib_putc
        ld a,(op_s2)
        call lib_hex8
        ld a,')'
        call lib_putc

        ld de,#0400
        call lib_locate
        ld hl,op_m5
        call lib_prt

        ; --- musique ---
        ld hl,oplsong
op_next:
        ld a,(hl)
        inc hl
        or a
        jr z,op_loop
        bit 7,a
        jr nz,op_wait
        ld e,a                  ; nombre d'ecritures
op_w1:  ld bc,#FEBC
        ld a,(hl)               ; banc
        inc hl
        or a
        jr z,op_w2
        ld c,#BE
op_w2:  ld a,(hl)               ; registre
        inc hl
        out (c),a
        ld c,#BD
        ld a,(hl)               ; valeur
        inc hl
        out (c),a
        dec e
        jr nz,op_w1
        jr op_next
op_wait:
        and #7F
        ld e,a
op_w3:  call op_vsync
        dec e
        jr nz,op_w3
        jr op_next
op_loop:
        push hl
        ld hl,(op_n)
        inc hl
        ld (op_n),hl
        ld de,#0412
        call lib_locate
        call lib_hex16
        pop hl
        ld hl,oplsong_loop
        jr op_next

; D = registre, E = valeur, banc 0 (detruit A, BC)
op_wr0: ld bc,#FEBC
        out (c),d
        ld c,#BD
        out (c),e
        ret
; A = etat de la puce
op_st:  ld bc,#FEBC
        in a,(c)
        ret
; attend le debut du prochain VSYNC (PPI port B, bit 0)
op_vsync:
        ld b,#F5
op_v1:  in a,(c)
        rra
        jr c,op_v1
op_v2:  in a,(c)
        rra
        jr nc,op_v2
        ret

op_m0:  db "OPLPLAY - carte son Willy (OPL3) en &FEBC-&FEBE",0
op_m1:  db "Detection (timers de la puce) : ",0
op_m2:  db "OK",0
op_m3:  db "ECHEC",0
op_m4:  db "   (etat ",0
op_m5:  db "Musique : boucles 0000   (reset pour arreter)",0
op_s1:  db 0
op_s2:  db 0
op_n:   dw 0

        include "oplsong.inc"
        include "cpclib.asm"
op_fin:

        save "OPLPLAY.BIN",#8000,op_fin-#8000,AMSDOS
