; =====================================================================
;  KITBASE - socle des etapes 1 a 3 du kit de test PicoCPC pour 6128+
;  (RASM). Inclus par kit1.asm, kit2.asm, kit3.asm, qui definissent :
;    STEP        numero de l'etape (1..3)
;    k_title     titre (ligne 0 de l'ecran de test)
;    k_intro     page d'explication : suite de (ligne, colonne, texte, 0),
;                terminee par #FF
;    k_tests     noms des tests (lignes 3.. de l'ecran de test), meme format
;    NT          nombre de tests (compteurs d'erreurs 1..NT)
;    k_setup     preparation (une fois, apres la touche)
;    k_pass      une passe de tous les tests
;
;  Le programme est servi par la PicoCPC comme ROM basse (16 Ko en #0000) :
;  il se recopie en RAM (#8000) et tourne la, ROM coupees, interruptions
;  actives (IM 1, routine en RAM). Pas de firmware du CPC.
;
;  Liaison avec la PicoCPC (port &FBF8, ecritures seulement + lecture d'etat) :
;   - chaque ligne de texte envoyee (terminee par 10) est ecrite par la
;     PicoCPC dans 0:/PLUSKIT/ETAPEn.TXT ;
;   - IN &FBF8 : 1 = occupee, &10+n = phase n du reglage en cours,
;     &F0 = toutes les phases faites (test termine).
;   Lignes envoyees : "START", "P passes erreurs trames", et pour chaque
;   erreur "E test page adresse attendu lu" (hexadecimal).
; =====================================================================

; ---- RAM ----
KCODE    equ #8000               ; programme recopie ici
FONT    equ #B700               ; fonte : FONT + 8 x code (codes #20-#5F)
VARS    equ #BA00
LBUF    equ #BB00               ; ligne a envoyer
SCR     equ #C000

v_pass  equ VARS+#00            ; passes (16 bits)
v_frm   equ VARS+#02            ; trames (16 bits)
v_ipf   equ VARS+#04
v_last  equ VARS+#05            ; interruptions de la derniere trame
v_sync  equ VARS+#06
v_stat  equ VARS+#07            ; dernier etat lu de la PicoCPC
v_curs  equ VARS+#08            ; curseur ecran (16 bits)
v_e_t   equ VARS+#0A            ; derniere erreur : test,
v_e_p   equ VARS+#0B            ; page,
v_e_a   equ VARS+#0C            ; adresse (16 bits),
v_e_x   equ VARS+#0E            ; attendu,
v_e_r   equ VARS+#0F            ; lu
v_pg    equ VARS+#10            ; page en cours (pour les erreurs)
v_test  equ VARS+#11
v_seed  equ VARS+#12            ; graine de la passe
v_lp    equ VARS+#13            ; pointeur dans LBUF (16 bits)
v_tot   equ VARS+#16            ; erreurs au total (16 bits)
v_nlog  equ VARS+#18            ; erreurs envoyees dans cette passe
v_x     equ VARS+#19            ; libre pour les etapes (8 octets)
v_err   equ VARS+#20            ; NT+1 compteurs (16 bits) ; dernier = interruptions
V_LEN   equ #60

; =====================================================================
; ROM basse : amorce (#0000), puis le programme et la fonte a recopier
; =====================================================================
        org #0000
        di
        im 1
        ld sp,#C000
        ld bc,#7F8A              ; mode 2, ROM basse ON, ROM haute OFF
        out (c),c
        ld bc,#7FC0
        out (c),c
        ld hl,rom_code           ; programme -> #8000
        ld de,KCODE
        ld bc,code_end-KCODE
        ldir
        ld hl,rom_font           ; fonte -> #B800
        ld de,FONT+#100
        ld bc,#200
        ldir
        jp k_start

rom_font:
        include "../cartfont.asm"
rom_code:

; =====================================================================
; PROGRAMME (tourne en #8000)
; =====================================================================
        org KCODE,rom_code
k_start:
        ld bc,#7F8E              ; mode 2, ROM basse et haute OFF
        out (c),c
        ld bc,#F782              ; PPI : A sortie, B entree, C sortie
        out (c),c
        ld bc,#F600
        out (c),c
        ld hl,k_crtc
        ld bc,#BC00
ks1:    out (c),c
        ld a,(hl)
        inc b
        out (c),a
        dec b
        inc hl
        inc c
        ld a,c
        cp 16
        jr nz,ks1
        call k_silence
        ld bc,#7F00              ; encre 0 noir, encre 1 blanc
        out (c),c
        ld a,#54
        out (c),a
        ld a,1
        out (c),a
        ld a,#4B
        out (c),a
        ld a,#54                 ; bord noir
        call k_border
        ld hl,VARS
        ld de,VARS+1
        ld bc,V_LEN-1
        ld (hl),0
        ldir
        ld a,#C3                 ; IM 1 : JP k_isr en #0038 (RAM, ROM basse coupee)
        ld (#0038),a
        ld hl,k_isr
        ld (#0039),hl
        ; page d'explication, puis une touche
        call k_cls
        ld hl,k_intro
        call k_table
        ld de,#1800
        call k_loc
        ld hl,k_mkey
        call k_prt
        call k_waitkey
        ; ecran de test
        call k_cls
        ld de,#0000
        call k_loc
        ld hl,k_title
        call k_prt
        ld hl,k_tests
        call k_table
        ld hl,k_fixed
        call k_table
        call k_lb0
        ld hl,k_mstart
        call k_lbs
        call k_send
        call k_setup
        call k_show
        call k_ei
k_loop:
        xor a
        ld (v_nlog),a
        call k_pass
        ld hl,(v_pass)
        inc hl
        ld (v_pass),hl
        call k_show
        call k_lb0               ; "P passes erreurs trames"
        ld a,'P'
        call k_lbc
        ld a,' '
        call k_lbc
        ld hl,(v_pass)
        call k_lbh16
        ld a,' '
        call k_lbc
        ld hl,(v_tot)
        call k_lbh16
        ld a,' '
        call k_lbc
        ld hl,(v_frm)
        call k_lbh16
        call k_send
        call k_phase
        jp k_loop

;---------------------------------------------------------------------
; INTERRUPTION (300 Hz) : 6 par trame attendues (VSYNC : PPI port B bit 0)
;---------------------------------------------------------------------
k_isr:  push af
        push bc
        push hl
        ld hl,v_ipf
        inc (hl)
        ld b,#F5
        in a,(c)
        rra
        jr nc,ki3
        ld a,(v_ipf)
        ld (v_last),a
        cp 6
        jr z,ki1
        ld a,(v_sync)
        or a
        jr z,ki1
        ld hl,(v_err+NT*2)
        inc hl
        ld (v_err+NT*2),hl
        ld hl,(v_tot)
        inc hl
        ld (v_tot),hl
ki1:    ld a,1
        ld (v_sync),a
        xor a
        ld (v_ipf),a
        ld hl,(v_frm)
        inc hl
        ld (v_frm),hl
        ld a,l
        ld (SCR+79),a            ; temoin de vie
ki3:    pop hl
        pop bc
        pop af
        ei
        ret

k_ei:   xor a                    ; la premiere trame est ignoree
        ld (v_sync),a
        ei
        ret

;---------------------------------------------------------------------
; ERREUR : A = test, HL = adresse, D = attendu, E = lu (page = v_pg).
; Compte, memorise, envoie (16 par passe au plus). Preserve BC DE HL.
;---------------------------------------------------------------------
k_err:  push hl
        push de
        push bc
        ld (v_e_t),a
        ld (v_e_a),hl
        ld a,d
        ld (v_e_x),a
        ld a,e
        ld (v_e_r),a
        ld a,(v_pg)
        ld (v_e_p),a
        ld a,(v_e_t)
        dec a
        add a,a
        ld e,a
        ld d,0
        ld hl,v_err              ; compteurs plafonnes a &FFFF
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc de
        ld a,d
        or e
        jr z,ke1
        ld (hl),d
        dec hl
        ld (hl),e
ke1:    ld hl,(v_tot)
        inc hl
        ld a,h
        or l
        jr z,ke1b
        ld (v_tot),hl
ke1b:
        ld a,(v_nlog)
        cp 16
        jr nc,ke2
        inc a
        ld (v_nlog),a
        call k_lb0               ; "E t pp aaaa xx yy"
        ld a,'E'
        call k_lbc
        ld a,' '
        call k_lbc
        ld a,(v_e_t)
        call k_lbh8
        ld a,' '
        call k_lbc
        ld a,(v_e_p)
        call k_lbh8
        ld a,' '
        call k_lbc
        ld hl,(v_e_a)
        call k_lbh16
        ld a,' '
        call k_lbc
        ld a,(v_e_x)
        call k_lbh8
        ld a,' '
        call k_lbc
        ld a,(v_e_r)
        call k_lbh8
        call k_send
ke2:    pop bc
        pop de
        pop hl
        ret

;---------------------------------------------------------------------
; MOTIF : octet = 3 x H + L + D (D = graine) ; HL debut, BC longueur
;---------------------------------------------------------------------
k_fill: ld a,h
        add a,a
        add a,h
        add a,l
        add a,d
        ld (hl),a
        inc hl
        dec bc
        ld a,b
        or c
        jr nz,k_fill
        ret

; verification : A = numero du test (erreurs), HL debut, BC longueur, D graine
k_check:
        ld (v_test),a
kc1:    ld a,h
        add a,a
        add a,h
        add a,l
        add a,d
        cp (hl)
        jr nz,kc3
kc2:    inc hl
        dec bc
        ld a,b
        or c
        jr nz,kc1
        ret
kc3:    push de
        ld e,(hl)
        ld d,a
        ld a,(v_test)
        call k_err
        pop de
        jr kc2

;---------------------------------------------------------------------
; LIAISON avec la PicoCPC
;---------------------------------------------------------------------
k_lb0:  ld hl,LBUF               ; ligne vide
        ld (v_lp),hl
        ret
k_lbc:  push hl                  ; A = caractere
        ld hl,(v_lp)
        ld (hl),a
        inc hl
        ld (v_lp),hl
        pop hl
        ret
k_lbs:  ld a,(hl)                ; HL = texte
        or a
        ret z
        call k_lbc
        inc hl
        jr k_lbs
k_lbh16:
        ld a,h
        call k_lbh8
        ld a,l
k_lbh8: push af
        rrca
        rrca
        rrca
        rrca
        call k_lbhn
        pop af
k_lbhn: and #0F
        add a,'0'
        cp '9'+1
        jr c,kl1
        add a,7
kl1:    jp k_lbc

; envoie LBUF (jusqu'a v_lp) + 10, puis attend que la PicoCPC ait tout lu
k_send: push hl
        push de
        push bc
        ld a,10
        call k_lbc
        ld hl,LBUF
        ld de,(v_lp)
        ld bc,#FBF8
ksn1:   ld a,(hl)
        out (c),a
        inc hl
        ld a,l
        cp e
        jr nz,ksn1
        ld de,0                  ; attente (0,3 s au plus : sans PicoCPC, on continue)
ksn2:   in a,(c)
        cp 1
        jr nz,ksn3
        dec de
        ld a,d
        or e
        jr nz,ksn2
        ld a,#FF
ksn3:   ld (v_stat),a
        pop bc
        pop de
        pop hl
        ret

; reglage en cours de la PicoCPC (ligne 20)
k_phase:
        ld de,#1400
        call k_loc
        ld a,(v_stat)
        cp #F0
        jr z,kp2
        and #F0
        cp #10
        jr nz,kp3
        ld hl,k_mph
        call k_prt
        ld a,(v_stat)
        and #0F
        add a,'1'
        call k_putc
        ld hl,k_mph2
        jp k_prt
kp2:    ld hl,k_mend
        jp k_prt
kp3:    ld hl,k_mnop
        jp k_prt

;---------------------------------------------------------------------
; CLAVIER : attend l'appui puis le relachement d'une touche
;---------------------------------------------------------------------
k_waitkey:
kw1:    call k_anykey            ; touches deja appuyees : attendre
        jr nz,kw1
kw2:    call k_anykey
        jr z,kw2
kw3:    call k_anykey
        jr nz,kw3
        ret
k_anykey:                        ; NZ si une touche est appuyee
        ld d,0
        ld e,#FF
ka1:    ld bc,#F40E              ; registre 14 du PSG
        out (c),c
        ld bc,#F6C0
        out (c),c
        ld bc,#F600
        out (c),c
        ld bc,#F792              ; port A en entree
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
        jr nz,ka1
        ld a,e
        cp #FF
        ret

;---------------------------------------------------------------------
; AFFICHAGE (mode 2, fonte en RAM)
;---------------------------------------------------------------------
k_border:
        ld bc,#7F10
        out (c),c
        out (c),a
        ret
k_cls:  ld hl,SCR
        ld de,SCR+1
        ld bc,#3FFF
        ld (hl),0
        ldir
        ret
k_loc:  ld hl,SCR                ; D = ligne, E = colonne
        ld a,d
        or a
        jr z,klc2
        ld bc,80
klc1:   add hl,bc
        dec a
        jr nz,klc1
klc2:   ld d,0
        add hl,de
        ld (v_curs),hl
        ret
k_prt:  ld a,(hl)
        or a
        ret z
        call k_putc
        inc hl
        jr k_prt
k_table:                         ; (ligne, colonne, texte, 0)..., #FF
        ld a,(hl)
        cp #FF
        ret z
        ld d,a
        inc hl
        ld e,(hl)
        inc hl
        push hl
        call k_loc
        pop hl
        call k_prt
        inc hl
        jr k_table
k_putc: push hl
        push de
        push bc
        cp #60
        jr c,kpc1
        and #DF
kpc1:   ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,FONT
        add hl,de
        ld de,(v_curs)
        ld b,8
kpc2:   ld a,(hl)
        ld (de),a
        inc hl
        ld a,d
        add a,8
        ld d,a
        djnz kpc2
        ld hl,(v_curs)
        inc hl
        ld (v_curs),hl
        pop bc
        pop de
        pop hl
        ret
k_hex16:
        ld a,h
        call k_hex8
        ld a,l
k_hex8: push af
        rrca
        rrca
        rrca
        rrca
        call k_hexn
        pop af
k_hexn: and #0F
        add a,'0'
        cp '9'+1
        jr c,kh1
        add a,7
kh1:    jp k_putc

k_silence:
        ld a,7
        ld c,#3F
        call k_psgw
        ld a,8
        ld c,0
        call k_psgw
        ld a,9
        call k_psgw
        ld a,10
k_psgw: ld b,#F4
        out (c),a
        ld b,#F6
        ld a,#C0
        out (c),a
        xor a
        out (c),a
        ld b,#F4
        out (c),c
        ld b,#F6
        ld a,#80
        out (c),a
        xor a
        out (c),a
        ret

; etat : compteurs, passes, derniere erreur, bord
k_show: ld hl,v_err
        ld d,3
        ld b,NT+1
ksh1:   push bc
        push de
        push hl
        ld e,60
        call k_loc
        pop hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ex de,hl
        call k_hex16
        ex de,hl
        pop de
        inc d
        pop bc
        djnz ksh1
        ld de,#1008
        call k_loc
        ld hl,(v_pass)
        call k_hex16
        ld de,#1017
        call k_loc
        ld hl,(v_frm)
        call k_hex16
        ld de,#1029
        call k_loc
        ld a,(v_last)
        call k_hex8
        ld hl,(v_tot)
        ld a,h
        or l
        ld a,#52                 ; vert
        jr z,ksh2
        ld de,#1218
        call k_loc
        ld a,(v_e_t)
        call k_hex8
        ld de,#1221
        call k_loc
        ld a,(v_e_p)
        call k_hex8
        ld de,#1229
        call k_loc
        ld hl,(v_e_a)
        call k_hex16
        ld de,#1237
        call k_loc
        ld a,(v_e_x)
        call k_hex8
        ld de,#123E
        call k_loc
        ld a,(v_e_r)
        call k_hex8
        ld a,#4C                 ; rouge
ksh2:   jp k_border

k_crtc: db 63,40,46,#8E,38,0,25,30,0,7,0,0,#30,0,0,0

k_fixed:
        db 2,0,"   TEST                                                     ERREURS",0
        db 16,0,"PASSES &       TRAMES &       INT/TRAME &   (DOIT ETRE 06)",0
        db 18,0,"DERNIERE ERREUR : TEST &   PAGE &   ADR &     ATTENDU &   LU &",0
        db 22,0,"BORD VERT = AUCUNE ERREUR  ROUGE = ERREUR  ECRAN FIGE = PLANTAGE (PHOTO)",0
        db 23,0,"LE COIN HAUT DROIT CLIGNOTE TANT QUE LES INTERRUPTIONS TOURNENT",0
        db #FF
k_mkey:  db "APPUIE SUR UNE TOUCHE POUR COMMENCER LE TEST",0
k_mstart: db "START",0
k_mph:   db "REGLAGE DE LA PICOCPC : PHASE ",0
k_mph2:  db " - LAISSE TOURNER                              ",0
k_mend:  db "TEST TERMINE : TU PEUX ETEINDRE LE CPC                        ",0
k_mnop:  db "PICOCPC MUETTE : LAISSE TOURNER 15 MINUTES, PUIS PHOTO        ",0
