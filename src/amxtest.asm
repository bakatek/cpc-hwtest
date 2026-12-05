; AMXTEST : compte les pas d'une souris AMX sur le port joystick 0 (ligne 9 du clavier),
; comme un logiciel AMX : une lecture du port toutes les ~3,3 ms (300 Hz), interruptions coupees.
; Chaque lecture ou une direction est a 0 compte un pas. 1500 lectures (~5 s).
; Resultats : &8100 X (16 bits signe, + a droite), &8102 Y (+ en haut), &8104 boutons vus
; (bit 5 Fire 1 / gauche, bit 4 Fire 2 / droit, bit 6 Fire 3 / milieu), &8106 lectures faites.
; Utilisation : MEMORY &7FFF:LOAD"AMXTEST.BIN",&8000:CALL &8000 puis PEEK.
        org #8000
start:  di
        ld hl,0
        ld (vx),hl
        ld (vy),hl
        ld (rd),hl
        xor a
        ld (btn),a
        ld hl,1500
loop:   push hl
        call row9                ; A = ligne 9 (0 = appuye)
        cpl                      ; 1 = appuye
        ld e,a
        and #70
        ld hl,btn
        or (hl)
        ld (hl),a
        ld hl,(vy)
        bit 0,e
        jr z,n_up
        inc hl
n_up:   bit 1,e
        jr z,n_dn
        dec hl
n_dn:   ld (vy),hl
        ld hl,(vx)
        bit 2,e
        jr z,n_lf
        dec hl
n_lf:   bit 3,e
        jr z,n_rt
        inc hl
n_rt:   ld (vx),hl
        ld hl,(rd)
        inc hl
        ld (rd),hl
        ld de,480                ; ~3,3 ms avec la lecture
wt:     dec de
        ld a,d
        or e
        jr nz,wt
        pop hl
        dec hl
        ld a,h
        or l
        jr nz,loop
        ei
        ret

row9:   ld bc,#f40e              ; registre 14 du PSG (port A)
        out (c),c
        ld bc,#f6c0              ; PPI C : selection du registre
        out (c),c
        ld bc,#f600
        out (c),c
        ld bc,#f792              ; port A du PPI en entree
        out (c),c
        ld bc,#f649              ; lecture PSG, ligne 9
        out (c),c
        ld b,#f4
        in a,(c)
        ld bc,#f782              ; port A en sortie
        out (c),c
        ld bc,#f600
        out (c),c
        ret

        org #8100
vx:     defw 0
vy:     defw 0
btn:    defb 0,0
rd:     defw 0
        save "AMXTEST.BIN",#8000,#108,AMSDOS
