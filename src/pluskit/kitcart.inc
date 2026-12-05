; =====================================================================
;  kitcart.inc - CARTTEST en kit 6128+ (KIT=1) : page d'explication, touche,
;  resultats envoyes a la PicoCPC par le port &FBF8 (voir kitbase.asm).
;  Code dans la page 0 de la cartouche ; variables en #A100, ligne en #A200.
; =====================================================================
kv_lp   equ #A100
kv_nlog equ #A102
kv_stat equ #A103
kv_tot  equ #A104
KLBUF   equ #A200

kc_intro:
        ld hl,kc_txt
kci1:   ld a,(hl)                ; (ligne, colonne, texte, 0)..., #FF
        cp #FF
        jr z,kci2
        ld d,a
        inc hl
        ld e,(hl)
        inc hl
        push hl
        call ct_loc
        pop hl
        call ct_prt
        inc hl
        jr kci1
kci2:   call kc_waitkey
        call ct_cls
        xor a
        ld (kv_nlog),a
        ld hl,0
        ld (kv_tot),hl
        call kc_lb0
        ld hl,kc_mstart
        call kc_lbs
        jp kc_send

kc_pass:
        xor a
        ld (kv_nlog),a
        call kc_lb0
        ld a,'P'
        call kc_lbc
        ld a,' '
        call kc_lbc
        ld hl,(v_pass)
        call kc_lbh16
        ld a,' '
        call kc_lbc
        ld hl,(kv_tot)
        call kc_lbh16
        ld a,' '
        call kc_lbc
        ld hl,(v_frm)
        call kc_lbh16
        ld a,' '
        call kc_lbc
        ld a,(v_last)
        call kc_lbh8
        call kc_send
        ld de,#1500              ; ligne 21 : reglage de la PicoCPC
        call ct_loc
        ld a,(kv_stat)
        cp #F0
        jr z,kcp2
        and #F0
        cp #10
        ret nz
        ld hl,kc_mph
        call ct_prt
        ld a,(kv_stat)
        and #0F
        add a,'1'
        call ct_putc
        ld hl,kc_mph2
        jp ct_prt
kcp2:   ld hl,kc_mend
        jp ct_prt

kc_err: ld hl,(kv_tot)           ; appele par ct_err (registres sauves par lui)
        inc hl
        ld (kv_tot),hl
        ld a,(kv_nlog)
        cp 16
        ret nc
        inc a
        ld (kv_nlog),a
        call kc_lb0
        ld a,'E'
        call kc_lbc
        ld a,' '
        call kc_lbc
        ld a,(v_e_t)
        call kc_lbh8
        ld a,' '
        call kc_lbc
        ld a,(v_e_p)
        call kc_lbh8
        ld a,' '
        call kc_lbc
        ld hl,(v_e_a)
        call kc_lbh16
        ld a,' '
        call kc_lbc
        ld a,(v_e_x)
        call kc_lbh8
        ld a,' '
        call kc_lbc
        ld a,(v_e_r)
        call kc_lbh8
        jp kc_send

kc_lb0: ld hl,KLBUF
        ld (kv_lp),hl
        ret
kc_lbc: push hl
        ld hl,(kv_lp)
        ld (hl),a
        inc hl
        ld (kv_lp),hl
        pop hl
        ret
kc_lbs: ld a,(hl)
        or a
        ret z
        call kc_lbc
        inc hl
        jr kc_lbs
kc_lbh16:
        ld a,h
        call kc_lbh8
        ld a,l
kc_lbh8:
        push af
        rrca
        rrca
        rrca
        rrca
        call kc_lbhn
        pop af
kc_lbhn:
        and #0F
        add a,'0'
        cp '9'+1
        jr c,kcl1
        add a,7
kcl1:   jp kc_lbc
kc_send:
        push hl
        push de
        push bc
        ld a,10
        call kc_lbc
        ld hl,KLBUF
        ld de,(kv_lp)
        ld bc,#FBF8
kcs1:   ld a,(hl)
        out (c),a
        inc hl
        ld a,l
        cp e
        jr nz,kcs1
        ld de,0
kcs2:   in a,(c)
        cp 1
        jr nz,kcs3
        dec de
        ld a,d
        or e
        jr nz,kcs2
        ld a,#FF
kcs3:   ld (kv_stat),a
        pop bc
        pop de
        pop hl
        ret

kc_waitkey:
kcw1:   call kc_anykey
        jr nz,kcw1
kcw2:   call kc_anykey
        jr z,kcw2
kcw3:   call kc_anykey
        jr nz,kcw3
        ret
kc_anykey:
        ld d,0
        ld e,#FF
kca1:   ld bc,#F40E
        out (c),c
        ld bc,#F6C0
        out (c),c
        ld bc,#F600
        out (c),c
        ld bc,#F792
        out (c),c
        ld a,d
        or #40
        ld b,#F6
        out (c),a
        ld b,#F4
        in a,(c)
        and e
        ld e,a
        ld bc,#F782
        out (c),c
        ld bc,#F600
        out (c),c
        inc d
        ld a,d
        cp 10
        jr nz,kca1
        ld a,e
        cp #FF
        ret

kc_mstart: db "START",0
kc_mph:  db "REGLAGE DE LA PICOCPC : PHASE ",0
kc_mph2: db " - LAISSE TOURNER                     ",0
kc_mend: db "TEST TERMINE : TU PEUX ETEINDRE LE CPC",0
kc_txt:
        if NP==8
        db 0,0,"PICOCPC - KIT DE TEST POUR 6128+ - ETAPE 5",0
        db 2,0,"CETTE ETAPE TESTE UNE CARTOUCHE DE 128 KO, TOUTE DANS LA MEMOIRE DE LA PICO.",0
        else
        db 0,0,"PICOCPC - KIT DE TEST POUR 6128+ - ETAPE 4 SUR 4",0
        db 2,0,"CETTE ETAPE TESTE LA CARTOUCHE SERVIE PAR LA PICOCPC (256 KO, COMME UN JEU).",0
        endif
        db 3,0,"LE TEST TOURNE DEPUIS LA CARTOUCHE, INTERRUPTIONS ACTIVES.",0
        db 4,0,"LA PICOCPC CHANGE SON REGLAGE TOUTES LES 2 MINUTES (6 PHASES).",0
        db 6,0,"CE QUE TU AS A FAIRE :",0
        db 7,0," 1. APPUIE SUR UNE TOUCHE : LE TEST DEMARRE.",0
        db 8,0," 2. NE TOUCHE PLUS A RIEN. LAISSE TOURNER JUSQU'AU MESSAGE",0
        db 9,0,"    'TEST TERMINE' EN BAS DE L'ECRAN (ENVIRON 13 MINUTES).",0
        db 10,0," 3. PRENDS UNE PHOTO NETTE DE TOUT L'ECRAN.",0
        db 11,0," 4. ETEINS LE CPC. C'EST FINI : ENVOIE LE DOSSIER PLUSKIT DE LA CARTE SD",0
        db 12,0,"    ET TES PHOTOS (VOIR LA NOTICE).",0
        db 14,0,"SI L'ECRAN SE FIGE, DEVIENT ILLISIBLE OU SI LE CPC REDEMARRE :",0
        db 15,0,"PRENDS UNE PHOTO, NOTE L'HEURE, ET ETEINS.",0
        db 18,0,"APPUIE SUR UNE TOUCHE POUR COMMENCER LE TEST",0
        db #FF
