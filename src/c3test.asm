; =====================================================================
;  C3TEST - configuration RAM C3 : ecritures par #4000 vers la page 3
;  CPC 464 / 664 + extension (PicoCPC...), ou 6128 - RASM - avec cpclib.asm
;
;  En C3 (OUT &7F00,&C3), la page de base 3 (ecran, #C000) apparait aussi
;  en #4000. Sur un 6128 c'est le PAL de la carte mere qui le fait
;  (C3 NATIF) ; sur un 464 / 664, c'est l'extension (C3 EMULE : la PicoCPC
;  sert les lectures et envoie les ecritures dans la DRAM de la page 3 par
;  sa broche GPIO33). Le test demande au depart lequel des deux on teste.
;
;  Origine (11/2026) : demo phX sur 464 + PicoCPC, des points jaunes
;  parasites sur le clown. Quelques ecritures C3 sur des milliers etaient
;  perdues : GPIO33 passait a 0 trop tard dans le cycle (delai reglable
;  du firmware). MAPTEST ne le voyait pas : il n'ecrit que 384 octets,
;  par LD et PUSH. Ici, 6 Ko (les 9 dernieres lignes de l'ecran, ou les
;  ecritures perdues se VOIENT), avec toutes les formes d'ecriture :
;
;   0 LD (HL),A       ecriture isolee, motif selon l'adresse
;   1 LDIR            rafale, une ecriture toutes les 21 T
;   2 LDI deroules    rafale, une ecriture toutes les 16 T
;   3 PUSH deroules   deux ecritures rapprochees
;   4 LD (IX+d),A     cycle d'ecriture apres un long M1 + lecture de d
;   5 INC (HL)        lecture puis ecriture du meme octet (lecture C3)
;   6 OUT C3 + LD     chaque octet : OUT &C3, ecriture, OUT &C0 (ecriture
;                     juste apres le changement de configuration)
;   7 OUT C3 + PUSH   meme chose avec un PUSH
;   8 C0 ecr -> C3 lect : ecrit par #C000 en C0, relu par #4000 en C3
;   9 C3 ecr -> C3 lect : apres le test 2, relu par #4000 sans quitter C3
;   A Fuite page 1    les ecritures C3 ne doivent pas toucher la RAM de
;                     base page 1 (#4000 en C0)
;
;  Chaque test (sauf 8) : en C0, la zone recoit l'inverse de la valeur
;  attendue et la page 1 un motif de reference ; en C3, ecriture par
;  #4500... ; retour en C0 : relecture par #C500... et de la page 1.
;  16 tours par passe, valeur differente a chaque tour.
;
;  BASIC :  MEMORY &7FFF:LOAD"C3TEST.BIN",&8000:CALL &8000
; =====================================================================

NR      equ 11                  ; lignes du tableau
SZ      equ 6                   ; erreurs (2), adresse (2), attendu, lu
ROUNDS  equ 16
REF     equ #3C                 ; motif de reference de la page 1
BUF     equ #A000               ; source des LDIR / LDI (page 2)
; zone testee : dans chacun des 8 blocs de 2 Ko de l'ecran, les octets
; #500-#7FF (lignes de texte 16 a 24 et les 48 octets caches), vus en
; #C500... en C0 et en #4500... en C3
ZC0     equ #C5
ZC3     equ #45

        org #8000

c3_start:
        di
        ld sp,#C000
        call lib_init
        call lib_cls
        ld de,#0000
        call lib_locate
        ld hl,c3_m0
        call lib_prt
        ; --- C3 agit-il ? #4500 en C0 = #11, #C500 = #22, puis lu en C3
        call c3_c0
        ld a,#11
        ld (#4500),a
        ld a,#22
        ld (#C500),a
        call c3_c3
        ld a,(#4500)
        call c3_c0
        cp #22
        ld a,0
        jr z,c3_d1
        inc a
c3_d1:  ld (c3_noc3),a
        ; --- question : machine
        ld de,#0100
        call lib_locate
        ld hl,c3_mq
        call lib_prt
        ld e,30                 ; ~14 s sans touche : non precise
c3_q1:  ld a,7                  ; ligne 7, bit 0 : touche 4
        call c3_kb
        ld hl,c3_mem
        bit 0,a
        jr z,c3_q2
        ld a,6                  ; ligne 6, bit 0 : touche 6
        call c3_kb
        ld hl,c3_mnat
        bit 0,a
        jr z,c3_q2
        push de
        ld h,1
        call lib_wait
        pop de
        dec e
        jr nz,c3_q1
        ld hl,c3_mnp
c3_q2:  push hl
        ld de,#0100
        call lib_locate
        ld hl,c3_blank
        call lib_prt
        ld de,#0100
        call lib_locate
        pop hl
        call lib_prt
        ld a,(c3_noc3)
        or a
        jr z,c3_q3
        ld hl,c3_mno
        call lib_prt
c3_q3:  ld de,#0200
        call lib_locate
        ld hl,c3_hdr
        call lib_prt
        ld hl,c3_nm0            ; noms, lignes 3 a 13
        ld d,3
c3_n1:  push de
        push hl
        ld e,0
        call lib_locate
        pop hl
        call lib_prt
        inc hl
        pop de
        inc d
        ld a,d
        cp 3+NR
        jr nz,c3_n1
        ld hl,c3_tab            ; RAZ des compteurs
        ld b,NR*SZ
c3_z1:  ld (hl),0
        inc hl
        djnz c3_z1
        ld hl,0
        ld (c3_pass),hl

;----------------------------------------------------------------------
; BOUCLE PRINCIPALE
;----------------------------------------------------------------------
c3_loop:
        ld b,ROUNDS
c3_r1:  push bc
        ld a,(c3_key)
        add a,#25
        ld (c3_key),a
        call c3_round
        pop bc
        djnz c3_r1
        ld hl,(c3_pass)
        inc hl
        ld (c3_pass),hl
        call c3_show
        jp c3_loop

c3_round:
        ; 0 : LD (HL),A
        call c3_preppat
        ld iy,c3_wpat
        call c3_w45
        ld ix,c3_tab+0*SZ
        call c3_postpat
        ; 1 : LDIR
        call c3_preppat
        ld iy,c3_wldir
        call c3_w45
        ld ix,c3_tab+1*SZ
        call c3_postpat
        ; 2 : LDI, puis 9 : relecture en C3
        call c3_preppat
        ld iy,c3_wldi
        call c3_w45
        xor a
        ld (c3_cmode),a
        ld ix,c3_tab+9*SZ
        ld a,ZC3
        ld iy,c3_ck
        call c3_iter
        ld ix,c3_tab+2*SZ
        call c3_postpat
        ; 3 : PUSH
        call c3_prepcst
        call c3_wpush
        ld a,2
        ld ix,c3_tab+3*SZ
        call c3_post
        ; 4 : LD (IX+d),A
        call c3_prepcst
        ld iy,c3_wix
        call c3_w45
        ld ix,c3_tab+4*SZ
        call c3_postcst
        ; 5 : INC (HL) (zone = cle - 1)
        ld a,(c3_key)
        dec a
        call c3_prep
        ld iy,c3_winc
        call c3_w45
        ld ix,c3_tab+5*SZ
        call c3_postcst
        ; 6 : OUT C3 + LD (HL),A + OUT C0
        call c3_prepcst
        call c3_c0
        ld iy,c3_woutld
        call c3_w45
        ld ix,c3_tab+6*SZ
        call c3_postcst
        ; 7 : OUT C3 + PUSH + OUT C0
        call c3_prepcst
        call c3_c0
        call c3_wopush
        ld a,2
        ld ix,c3_tab+7*SZ
        call c3_post
        ; 8 : C0 ecriture par #C500 -> C3 lecture par #4500
        call c3_c0
        ld a,(c3_key)
        ld (c3_fval),a
        ld a,ZC0
        ld iy,c3_fpat
        call c3_iter
        call c3_c3
        xor a
        ld (c3_cmode),a
        ld ix,c3_tab+8*SZ
        ld a,ZC3
        ld iy,c3_ck
        call c3_iter
        jp c3_c0

c3_w45: ld a,ZC3                ; ecriture IY sur la zone vue en #4500
        jp c3_iter

;----------------------------------------------------------------------
; preparation (C0) : zone #C500... = valeur de depart, page 1 = REF,
; puis passage en C3
;----------------------------------------------------------------------
c3_preppat:                     ; zone = motif de (cle xor #FF)
        call c3_c0
        ld a,(c3_key)
        cpl
        ld (c3_fval),a
        ld a,ZC0
        ld iy,c3_fpat
        call c3_iter
        jr c3_pref
c3_prepcst:                     ; zone = cle xor #FF
        ld a,(c3_key)
        cpl
c3_prep:                        ; zone = A
        push af
        call c3_c0
        pop af
        ld (c3_fval),a
        ld a,ZC0
        ld iy,c3_fcst
        call c3_iter
c3_pref:
        ld a,REF
        ld (c3_fval),a
        ld a,ZC3                ; en C0 : page de base 1
        ld iy,c3_fcst
        call c3_iter
        jp c3_c3

;----------------------------------------------------------------------
; verification (C0) : zone #C500... dans la ligne IX, page 1 dans la ligne A
;----------------------------------------------------------------------
c3_postpat:
        xor a
        jr c3_post
c3_postcst:
        ld a,1
c3_post:                        ; A = mode : 0 motif, 1 cle, 2 mot de PUSH
        ld (c3_cmode),a
        call c3_c0
        ld a,(c3_key)
        ld (c3_cval),a
        ld a,ZC0
        ld iy,c3_ck
        call c3_iter
        ld a,1
        ld (c3_cmode),a
        ld a,REF
        ld (c3_cval),a
        ld ix,c3_tab+10*SZ
        ld a,ZC3
        ld iy,c3_ck
        jp c3_iter

;----------------------------------------------------------------------
; c3_iter : appelle IY pour chacune des 24 pages de 256 octets de la zone
; (8 blocs x 3), A = poids fort de la 1re (#C5 ou #45). La routine recoit
; H = page, L = 0 ; elle peut detruire A, BC, DE, HL (pas IX, IY).
;----------------------------------------------------------------------
c3_iter:
        ld b,8
c3_it1: push bc
        ld h,a
        ld c,3
c3_it2: push hl
        push bc
        ld l,0
        call c3_jp
        pop bc
        pop hl
        inc h
        dec c
        jr nz,c3_it2
        ld a,h
        add a,5
        pop bc
        djnz c3_it1
        ret
c3_jp:  jp (iy)

; --- remplissages (valeur ou cle : c3_fval)
c3_fcst:
        ld a,(c3_fval)
c3_fc1: ld (hl),a
        inc l
        jr nz,c3_fc1
        ret
c3_fpat:                        ; motif : L xor (H and #3F) xor fval
        ld a,(c3_fval)
        call c3_pkey
c3_fp1: ld a,l
        xor e
        ld (hl),a
        inc l
        jr nz,c3_fp1
        ret
c3_pkey:                        ; E = (H and #3F) xor A (meme valeur en #45 et #C5)
        ld e,a
        ld a,h
        and #3F
        xor e
        ld e,a
        ret

; --- ecritures en C3 (cle : c3_key)
c3_wpat:                        ; 0 : LD (HL),A
        ld a,(c3_key)
        call c3_pkey
c3_wp1: ld a,l
        xor e
        ld (hl),a
        inc l
        jr nz,c3_wp1
        ret

c3_mkbuf:                       ; BUF = motif de la page H (cle)
        ld a,(c3_key)
        call c3_pkey
        push hl
        ld hl,BUF
c3_mb1: ld a,l
        xor e
        ld (hl),a
        inc l
        jr nz,c3_mb1
        pop hl
        ret

c3_wldir:                       ; 1 : LDIR
        call c3_mkbuf
        ex de,hl
        ld hl,BUF
        ld bc,256
        ldir
        ret

c3_wldi:                        ; 2 : LDI deroules
        call c3_mkbuf
        ex de,hl
        ld hl,BUF
        ld a,16
c3_wl1: ldi
        ldi
        ldi
        ldi
        ldi
        ldi
        ldi
        ldi
        ldi
        ldi
        ldi
        ldi
        ldi
        ldi
        ldi
        ldi
        dec a
        jr nz,c3_wl1
        ret

c3_wix:                         ; 4 : LD (IX+d),A
        push ix
        push hl
        pop ix
        ld a,(c3_key)
        ld b,32
        ld de,8
c3_wx1: ld (ix+0),a
        ld (ix+1),a
        ld (ix+2),a
        ld (ix+3),a
        ld (ix+4),a
        ld (ix+5),a
        ld (ix+6),a
        ld (ix+7),a
        add ix,de
        djnz c3_wx1
        pop ix
        ret

c3_winc:                        ; 5 : INC (HL)
        inc (hl)
        inc l
        jr nz,c3_winc
        ret

c3_woutld:                      ; 6 : OUT C3, LD (HL),A, OUT C0
        ld a,(c3_key)
        ld b,#7F
c3_wo1: ld c,#C3
        out (c),c
        ld (hl),a
        ld c,#C0
        out (c),c
        inc l
        jr nz,c3_wo1
        ret

; 3 : PUSH deroules, mot (cle xor #5A, cle) : octet pair = cle
c3_wpush:
        ld (c3_sp),sp
        ld a,(c3_key)
        ld e,a
        xor #5A
        ld d,a
        ld hl,256*(ZC3+3)       ; haut du bloc 0 (#4800)
        ld c,8
c3_pu1: ld sp,hl
        ld b,12                 ; 12 x 32 PUSH = 768 octets
c3_pu2: push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        push de
        djnz c3_pu2
        ld a,h
        add a,8
        ld h,a
        dec c
        jr nz,c3_pu1
        ld sp,(c3_sp)
        ret

; 7 : pour chaque mot : OUT C3, PUSH, OUT C0 (pile hors service : rien
; d'autre ne touche SP pendant la boucle)
c3_wopush:
        ld (c3_sp),sp
        ld a,(c3_key)
        ld e,a
        xor #5A
        ld d,a
        ld hl,256*(ZC3+3)
c3_op1: ld (c3_top),hl
        ld a,h
        sub 3
        ld (c3_opc+1),a         ; fin du bloc : HL = #x500
        ld b,#7F
c3_op2: ld sp,hl
        ld c,#C3
        out (c),c
        push de
        ld c,#C0
        out (c),c
        dec hl
        dec hl
        ld a,l
        or a
        jr nz,c3_op2
        ld a,h
c3_opc: cp 0
        jr nz,c3_op2
        ld hl,(c3_top)
        ld a,h
        add a,8
        ld h,a
        cp ZC3+3+64
        jr nz,c3_op1
        ld sp,(c3_sp)
        ret

;----------------------------------------------------------------------
; verification de la page H (c3_cmode : 0 motif de c3_key, 1 c3_cval,
; 2 mot de PUSH), erreurs dans la ligne IX
;----------------------------------------------------------------------
c3_ck:  ld a,(c3_cmode)
        or a
        jr z,c3_ckp
        dec a
        jr z,c3_ckc
        ld a,(c3_key)           ; mot : pair = cle, impair = cle xor #5A
        ld e,a
        xor #5A
        ld d,a
c3_ckw: ld c,e
        bit 0,l
        jr z,c3_ckw1
        ld c,d
c3_ckw1:
        ld a,(hl)
        cp c
        call nz,c3_err
        inc l
        jr nz,c3_ckw
        ret
c3_ckp: ld a,(c3_key)
        call c3_pkey
c3_ckp1:
        ld a,l
        xor e
        ld c,a
        ld a,(hl)
        cp c
        call nz,c3_err
        inc l
        jr nz,c3_ckp1
        ret
c3_ckc: ld a,(c3_cval)
        ld c,a
c3_ckc1:
        ld a,(hl)
        cp c
        call nz,c3_err
        inc l
        jr nz,c3_ckc1
        ret

; erreur : compteur + derniere adresse, attendu, lu (preserve HL, BC, DE)
c3_err: push hl
        ld (ix+5),a
        ld (ix+4),c
        ld (ix+2),l
        ld (ix+3),h
        ld l,(ix+0)
        ld h,(ix+1)
        inc hl
        ld a,h                  ; sature a #FFFF
        or l
        jr z,c3_e1
        ld (ix+0),l
        ld (ix+1),h
c3_e1:  pop hl
        ret

c3_c0:  ld bc,#7FC0
        out (c),c
        ret
c3_c3:  ld bc,#7FC3
        out (c),c
        ret

; clavier sans le firmware : A = ligne (0-9) -> A = 8 touches (0 = appuyee)
c3_kb:  ld d,a
        ld bc,#F40E             ; registre 14 de l'AY (port clavier)
        out (c),c
        ld bc,#F6C0
        out (c),c
        ld bc,#F600
        out (c),c
        ld bc,#F792             ; port A du PPI en entree
        out (c),c
        ld a,d
        or #40
        ld b,#F6
        out (c),a
        ld b,#F4
        in a,(c)
        ld bc,#F782
        out (c),c
        ld bc,#F600
        out (c),c
        ret

;----------------------------------------------------------------------
; affichage du tableau, bord vert (tout a 0) ou rouge
;----------------------------------------------------------------------
c3_show:
        ld de,#0000+60
        call lib_locate
        ld hl,c3_mp
        call lib_prt
        ld hl,(c3_pass)
        call lib_hex16
        ld ix,c3_tab
        ld d,3
        xor a
        ld (c3_bad),a          ; <> 0 : au moins une erreur (lib_locate detruit BC)
c3_s1:  push de
        ld e,40
        call lib_locate
        ld l,(ix+0)
        ld h,(ix+1)
        ld a,h
        or l
        ld b,a
        ld a,(c3_bad)
        or b
        ld (c3_bad),a
        call lib_hex16
        ld a,' '
        call lib_putc
        ld a,' '
        call lib_putc
        ld l,(ix+2)
        ld h,(ix+3)
        call lib_hex16
        ld a,' '
        call lib_putc
        ld a,(ix+4)
        call lib_hex8
        ld a,' '
        call lib_putc
        ld a,(ix+5)
        call lib_hex8
        ld de,SZ
        add ix,de
        pop de
        inc d
        ld a,d
        cp 3+NR
        jr nz,c3_s1
        ld a,(c3_bad)
        or a
        ld a,#52                ; vert
        jr z,c3_s2
        ld a,#4C                ; rouge
c3_s2:  jp lib_border

;----------------------------------------------------------------------
c3_m0:  db "C3TEST - ecritures C3 par #4000 vers la page 3",0
c3_mq:  db "Machine ? [4] 464/664 + extension (C3 emule)   [6] 6128 (C3 natif)",0
c3_blank: db "                                                                     ",0
c3_mem: db "Teste : C3 EMULE par l'extension (464/664)",0
c3_mnat: db "Teste : C3 NATIF du 6128 (carte mere)",0
c3_mnp: db "Teste : machine non precisee",0
c3_mno: db " - C3 SANS EFFET",0
c3_mp:  db "PASSE ",0
c3_hdr: db "TEST (ecriture en C3, relue en C0)      ERR   ADR  ATT LU",0
c3_nm0: db "0 LD (HL),A",0
        db "1 LDIR",0
        db "2 LDI deroules",0
        db "3 PUSH deroules",0
        db "4 LD (IX+d),A",0
        db "5 INC (HL) (lecture + ecriture C3)",0
        db "6 OUT C3 + LD (HL),A + OUT C0",0
        db "7 OUT C3 + PUSH + OUT C0",0
        db "8 C0 ecr #C500 -> C3 lect #4500",0
        db "9 C3 ecr -> C3 lect #4500 (LDI)",0
        db "A Fuite vers la RAM base page 1",0

c3_key:   db 0
c3_fval:  db 0
c3_cval:  db 0
c3_cmode: db 0
c3_noc3:  db 0
c3_bad:  db 0
c3_pass:  dw 0
c3_sp:    dw 0
c3_top:   dw 0
c3_tab:   ds NR*SZ

        include "cpclib.asm"

c3_fin:
        assert c3_fin < BUF
        save "C3TEST.BIN",#8000,c3_fin-#8000,AMSDOS
