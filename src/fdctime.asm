; =====================================================================
;  FDCTIME - chronometrage du lecteur de disquette (uPD765 reel ou emule)
;  tout CPC - RASM - avec cpclib.asm - disquette FDCTIME.DSK
;
;  Le Z80 chronometre lui-meme chaque operation : toutes les attentes se
;  font dans des boucles d'exactement 10 us (le Gate Array cale chaque
;  instruction sur 1 us), sans interruptions. Les durees ne dependent donc
;  que du lecteur, pas d'une horloge de l'emulation. Unite : 10 us
;  (20000 = 200 ms = un tour de disque a 300 tours/min).
;
;  But : comparer un lecteur emule (PicoCPC) a une reference (vrai lecteur,
;  ou AceDL), sur la meme disquette, avec le meme programme. Origine
;  (11/2026) : la musique de la demo phX ralentissait de 8 % pendant un
;  chargement sur 464 + PicoCPC, pas sous AceDL. Le chargeur joue la
;  musique une fois par trame entre deux secteurs : un secteur qui arrive
;  plus tard fait sauter des trames.
;
;   1 READ ID enchaines (12 par piste) : ordre des secteurs sous la tete
;     et intervalle entre deux en-tetes. Pistes 20 (9 x 512), 21 (10 x 512,
;     GAP#3 &4E : la piste deborde), 28 (10 x 512, GAP#3 &32 comme phX).
;   2 Meme secteur 4 fois de suite : attente du 1er octet (~ un tour moins
;     le secteur) et duree de la phase de donnees (512 x 32 us = 1638).
;   3 Secteurs #C2 a #C9 a la suite, avec une pause de 0, 1, 2, 3, 5 ms
;     apres chacun : somme des 8 attentes et nombre de secteurs rates
;     (attente > 50 ms : la tete est passee, un tour de perdu).
;   4 Facon chargeur de demo (phX) : commande, attente de la VSYNC,
;     lecture ; overrun = on recommence. 2 tours de secteurs par piste :
;     duree totale (attentes comptees) et nombre de reprises.
;   5 Seek : duree jusqu'a la fin signalee par SENSE INTERRUPT STATUS
;     (interroge toutes les ~1 ms), puis attente du READ ID suivant.
;
;  Resultats bruts en #9800 (pour une comparaison automatique) : "FT",
;  numero de passe (mot), puis 58 mesures de 4 octets : duree sur 24 bits
;  (poids faible d'abord) et un octet annexe (R, ST1, ratés, reprises).
;
;  BASIC :  RUN"FDCTIME.BIN"   (disquette FDCTIME.DSK dans le lecteur A:)
; =====================================================================

BUF     equ #4000               ; tampon de lecture
FTRES     equ #9800               ; resultats bruts

        org #8000

ft_start:
        di
        ld sp,#C000
        call lib_init
        call lib_cls
        ld hl,ft_stab            ; ecran fixe
ft_st1: ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,d
        cp #FF
        jr z,ft_st2
        push hl
        call lib_locate
        pop hl
        call lib_prt
        inc hl
        jr ft_st1
ft_st2: ld bc,#FB7E              ; un FDC ? (sans FDC le bus relit #FF)
        in a,(c)
        cp #FF
        jr nz,ft_st3
        ld de,#1700
        call lib_locate
        ld hl,ft_mnofdc
        call lib_prt
        ld a,#4C
        call lib_border
ft_hang:
        jr ft_hang
ft_st3: call fd_drain
        ld bc,#FA7E              ; moteur ON
        ld a,1
        out (c),a
        ld h,3                   ; ~1,3 s : mise en vitesse
        call lib_wait
        ld hl,dk_cspec           ; SPECIFY (valeurs d'AMSDOS)
        call fd_cmd
        call fd_recal
        ld hl,"F"+256*"T"
        ld (FTRES),hl

ft_loop:
        ld hl,FTRES+4
        ld (rs_ptr),hl
        ld a,#4E                 ; bord : test en cours
        call lib_border
        ; --- 1 : READ ID
        ld a,20
        call ft_t1
        ld a,21
        call ft_t1
        ld a,28
        call ft_t1
        ; --- 2 : meme secteur x 4
        ld a,20
        call fd_goto
        ld b,4
ft_2a:  push bc
        ld a,#C1
        call ft_rd
        push af
        ld hl,(ft_lat)
        xor a
        ld e,a
        call rs_put
        pop af
        ld e,a                   ; annexe : ST1
        ld hl,(ft_dat)
        xor a
        call rs_put
        pop bc
        djnz ft_2a
        ; --- 3 : secteurs a la suite, pauses
        call ft_t3
        ; --- 4 : facon chargeur de demo
        ld a,20
        ld c,#C9
        call ft_t4
        ld a,21
        ld c,#CA
        call ft_t4
        ld a,28
        ld c,#CA
        call ft_t4
        ; --- 5 : seek
        ld a,20
        call fd_goto
        ld a,21
        call ft_t5
        ld a,39
        call ft_t5
        ld a,20
        call ft_t5
        ; --- fin de passe
        ld hl,(ft_pass)
        inc hl
        ld (ft_pass),hl
        ld (FTRES+2),hl
        call ft_show
        jp ft_loop

;----------------------------------------------------------------------
; boucles chronometrees (BC = #FB7E) : 10 us par tour, DE = tours
;----------------------------------------------------------------------
tw_rqm: ld bc,#FB7E              ; attend RQM ; sortie A = etat
        ld de,0
tw1:    inc de                   ; 2
        in a,(c)                 ; 4
        nop                      ; 1
        jp p,tw1                 ; 3
        ret

tw_vs:  ld de,0                  ; attend le DEBUT d'une VSYNC (PPI port B bit 0)
        ld b,#F5
tv1:    inc de                   ; 2   fin de la VSYNC en cours
        in a,(c)                 ; 4
        rra                      ; 1
        jp c,tv1                 ; 3
tv2:    inc de
        in a,(c)
        rra
        jp nc,tv2
        ld b,#FB
        ret

ft_dly: ld a,d                   ; pause DE x 10 us
        or e
        ret z
fl1:    dec de                   ; 2
        ld a,d                   ; 1
        or e                     ; 1
        nop                      ; 3
        nop
        nop
        jp nz,fl1                ; 3
        ret

;----------------------------------------------------------------------
; READ DATA du secteur A (piste dk_trk, N = 2, un seul secteur)
; ft_rdcmd : envoi de la commande ; ft_rddata : attente du 1er octet
; (ft_lat), phase de donnees (ft_dat), resultat. Sortie A = ST1.
;----------------------------------------------------------------------
ft_rd:  call ft_rdcmd
        jr ft_rddata

ft_rdcmd:
        ld (dk_cbuf+4),a         ; R
        ld (dk_cbuf+6),a         ; EOT = R
        ld a,9
        ld (dk_cv),a
        ld a,#46                 ; READ DATA, MFM
        ld (dk_cbuf),a
        xor a
        ld (dk_cbuf+1),a         ; tete 0, lecteur 0
        ld (dk_cbuf+3),a         ; H
        ld a,(dk_trk)
        ld (dk_cbuf+2),a         ; C
        ld a,2
        ld (dk_cbuf+5),a         ; N
        ld a,#2A
        ld (dk_cbuf+7),a         ; GPL
        ld a,#FF
        ld (dk_cbuf+8),a         ; DTL
        ld hl,dk_cv
        jp fd_cmd

ft_rddata:
        call tw_rqm
        ld (ft_lat),de
        ld hl,BUF
        ld de,0
fd1:    bit 5,a                  ; 2   EXM : octet de donnees ?
        jr z,fde                 ; 2
        inc c                    ; 1
        in a,(c)                 ; 4
        dec c                    ; 1
        ld (hl),a                ; 2
        inc hl                   ; 2
        nop                      ; 3
        nop
        nop
fd2:    inc de                   ; 2   (traitement d'un octet : 20 us)
        in a,(c)                 ; 4
        nop                      ; 1
        jp p,fd2                 ; 3
        jp fd1                   ; 3
fde:    bit 6,a                  ; DIO = 0 : execution pas commencee
        jr z,fd2
        push de                  ; duree = tours + 2 x octets
        ld de,BUF
        or a
        sbc hl,de
        add hl,hl
        pop de
        add hl,de
        ld (ft_dat),hl
        call fd_res
        ld a,(dk_res+1)
        ret

; READ ID : DE = attente du resultat, R dans dk_res+5
ft_rid: ld a,2
        ld (dk_cv),a
        ld a,#4A
        ld (dk_cbuf),a
        xor a
        ld (dk_cbuf+1),a
        ld hl,dk_cv
        call fd_cmd
        ld de,0
        ret c
        call tw_rqm
        push de
        call fd_res
        pop de
        ret

;----------------------------------------------------------------------
; 1 : 12 READ ID enchaines sur la piste A
;----------------------------------------------------------------------
ft_t1:  call fd_goto
        ld b,12
t1a:    push bc
        call ft_rid
        ex de,hl
        ld a,(dk_res+5)
        ld e,a
        xor a
        call rs_put
        pop bc
        djnz t1a
        ret

;----------------------------------------------------------------------
; 3 : #C1 pour se placer, puis #C2-#C9 avec une pause apres chacun
;----------------------------------------------------------------------
ft_t3:  ld a,20
        call fd_goto
        ld hl,ft_dtab
        ld b,5
t3a:    push bc
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        push hl
        ld (ft_dl),de
        call ft_clr
        ld a,#C1
        call ft_rd
        ld de,(ft_dl)
        call ft_dly
        ld a,#C2
t3b:    ld (ft_r),a
        call ft_rd
        ld de,(ft_lat)
        call ft_add
        ld hl,(ft_lat)
        ld de,5000               ; > 50 ms : secteur rate
        or a
        sbc hl,de
        jr c,t3c
        ld hl,ft_rty
        inc (hl)
t3c:    ld de,(ft_dl)
        call ft_dly
        ld a,(ft_r)
        inc a
        cp #CA
        jr nz,t3b
        call ft_puttot
        pop hl
        pop bc
        djnz t3a
        ret

;----------------------------------------------------------------------
; 4 : piste A, secteurs #C1 a C, 2 tours. Commande, VSYNC, lecture ;
; overrun (ST1 bit 4) : on recommence (200 reprises au plus par piste)
;----------------------------------------------------------------------
ft_t4:  push bc
        call fd_goto
        pop bc
        ld a,c
        ld (ft_last),a
        call ft_clr
        ld b,2
t4a:    push bc
        ld a,#C1
t4b:    ld (ft_r),a
t4r:    ld a,(ft_r)
        call ft_rdcmd
        call tw_vs
        call ft_add              ; attente de la VSYNC
        call ft_rddata
        push af
        ld de,(ft_lat)
        call ft_add
        ld de,(ft_dat)
        call ft_add
        pop af
        and #10                  ; OR : overrun
        jr z,t4ok
        ld a,(ft_rty)
        inc a
        ld (ft_rty),a
        cp 200
        jr c,t4r
        pop bc                   ; trop de reprises : piste abandonnee
        jr t4end
t4ok:   ld a,(ft_r)
        ld hl,ft_last
        cp (hl)
        jr z,t4n
        inc a
        jr t4b
t4n:    pop bc
        djnz t4a
t4end:  jp ft_puttot

;----------------------------------------------------------------------
; 5 : SEEK vers la piste A : duree jusqu'a ce que SENSE INTERRUPT STATUS
; signale la fin (ST0 bit 5), interroge toutes les ~1 ms (3 s au plus ;
; D0B ne sert pas : sur un vrai 765 il reste a 1 jusqu'au SENSE), puis
; attente du READ ID suivant. Annexe : nombre d'interrogations.
;----------------------------------------------------------------------
ft_t5:  ld (dk_cbuf+2),a
        ld (dk_trk),a
        ld a,3
        ld (dk_cv),a
        ld a,#0F
        ld (dk_cbuf),a
        xor a
        ld (dk_cbuf+1),a
        ld hl,dk_cv
        call fd_cmd
        ret c
        call ft_clr
t5a:    ld de,100                ; 1 ms
        call ft_dly
        ld de,100
        call ft_add
        ld a,(ft_rty)
        inc a
        ld (ft_rty),a
        ld hl,dk_csense
        call fd_cmd
        jr c,t5b
        call fd_res
        jr c,t5b
        ld a,(dk_nres)
        cp 2
        jr nz,t5c
        ld a,(dk_res)
        and #20                  ; SE : seek termine
        jr nz,t5b
t5c:    ld hl,(ft_tot)
        ld de,300000/10/100*100  ; 3 s
        or a
        sbc hl,de
        jr c,t5a
t5b:    call ft_puttot
        call ft_rid
        ex de,hl
        ld a,(dk_res+5)
        ld e,a
        xor a
        jp rs_put

;----------------------------------------------------------------------
; outils : total 24 bits (ft_tot) et compteur (ft_rty), resultats
;----------------------------------------------------------------------
ft_clr: xor a
        ld (ft_tot),a
        ld (ft_tot+1),a
        ld (ft_tot+2),a
        ld (ft_rty),a
        ret
ft_add: ld hl,(ft_tot)           ; ft_tot += DE
        add hl,de
        ld (ft_tot),hl
        ret nc
        ld hl,ft_tot+2
        inc (hl)
        ret
ft_puttot:                       ; mesure : ft_tot, annexe ft_rty
        ld a,(ft_rty)
        ld e,a
        ld hl,(ft_tot)
        ld a,(ft_tot+2)
; rs_put : mesure (HL = poids faible, A = poids fort, E = annexe)
rs_put: push de
        ld de,(rs_ptr)
        ex de,hl
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        ld (hl),a
        inc hl
        pop de
        ld (hl),e
        inc hl
        ld (rs_ptr),hl
        ret

; erreurs des routines FDC (reprises de DSKTEST) : comptees seulement
dk_err: ld hl,(ft_errs)
        inc hl
        ld (ft_errs),hl
        ret

;----------------------------------------------------------------------
; affichage (lecture des mesures dans l'ordre ou elles ont ete faites)
;----------------------------------------------------------------------
sh_rec: ld hl,(sh_ptr)           ; -> A:HL = duree, C = annexe
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,(hl)
        inc hl
        ld c,(hl)
        inc hl
        ld (sh_ptr),hl
        ex de,hl
        ret

ft_show:
        ld de,#0000+60
        call lib_locate
        ld hl,ft_mp
        call lib_prt
        ld hl,(ft_pass)
        call lib_hex16
        ld de,#0000+42
        call lib_locate
        ld hl,(ft_errs)          ; FDC bloque / seek faux
        call lib_hex16
        ld hl,FTRES+4
        ld (sh_ptr),hl
        ; 1 : lignes 4-5, 6-7, 8-9
        ld a,4
sh1:    ld (sh_row),a
        ld hl,(sh_ptr)
        ld (sh_sav),hl
        ld d,a
        ld e,6
        call lib_locate
        ld b,12
sh1r:   push bc
        call sh_rec
        ld a,c
        call lib_hex8
        ld hl,ft_sp4
        call lib_prt
        pop bc
        djnz sh1r
        ld hl,(sh_sav)
        ld (sh_ptr),hl
        ld a,(sh_row)
        inc a
        ld d,a
        ld e,6
        call lib_locate
        ld b,12
sh1t:   push bc
        call sh_rec
        call pr6
        pop bc
        djnz sh1t
        ld a,(sh_row)
        add a,2
        cp 10
        jr nz,sh1
        ; 2 : ligne 11
        ld de,#0B00+2
        call lib_locate
        ld b,4
sh2:    push bc
        call sh_rec
        call pr6
        ld a,"/"
        call lib_putc
        call sh_rec
        call pr6
        ld a," "
        call lib_putc
        pop bc
        djnz sh2
        ; 3 : ligne 13
        ld de,#0D00+2
        call lib_locate
        ld b,5
sh3:    push bc
        call sh_rec
        call pr7r
        ld a," "
        call lib_putc
        pop bc
        djnz sh3
        ; 4 : lignes 15-17
        ld a,15
sh4:    ld (sh_row),a
        ld d,a
        ld e,14
        call lib_locate
        call sh_rec
        call pr7r
        ld a,(sh_row)
        inc a
        cp 18
        jr nz,sh4
        ; 5 : ligne 19
        ld de,#1300+2
        call lib_locate
        ld b,3
sh5:    push bc
        call sh_rec
        call pr6
        ld a,"/"
        call lib_putc
        call sh_rec
        call pr6
        ld hl,ft_sp4
        call lib_prt
        pop bc
        djnz sh5
        ld a,#52                 ; bord vert : passe finie
        jp lib_border

pr7r:   push bc                  ; duree (7 chiffres), "/", annexe en hexa
        call pr7
        ld a,"/"
        call lib_putc
        pop bc
        ld a,c
        jp lib_hex8

;----------------------------------------------------------------------
; nombre decimal A:HL (24 bits) : pr7 sur 7 caracteres, pr6 sur 6
; (zeros de tete remplaces par des espaces)
;----------------------------------------------------------------------
pr7:    ld de,pd_pow
        ld b,7
        jr pd0
pr6:    ld de,pd_pow+3
        ld b,6
pd0:    ld (pd_v),hl
        ld (pd_v+2),a
        ld a,1
        ld (pd_lead),a
pd1:    push bc
        ld a,(de)                ; puissance de 10 -> pd_p (24 bits)
        ld (pd_p),a
        inc de
        ld a,(de)
        ld (pd_p+1),a
        inc de
        ld a,(de)
        ld (pd_p+2),a
        inc de
        push de
        ld c,0                   ; chiffre
pd2:    ld hl,(pd_v)
        ld de,(pd_p)
        or a
        sbc hl,de
        ld a,(pd_v+2)
        ld de,pd_p+2
        ex de,hl
        sbc a,(hl)
        ex de,hl
        jr c,pd3
        ld (pd_v),hl
        ld (pd_v+2),a
        inc c
        jr pd2
pd3:    ld a,c                   ; chiffre (C ecrase par pop bc)
        pop de
        pop bc
        ld c,a
        or a
        jr nz,pd4
        ld a,b
        dec a                    ; dernier chiffre : toujours affiche
        jr z,pd4
        ld a,(pd_lead)
        or a
        ld a," "
        jr nz,pd5
pd4:    xor a
        ld (pd_lead),a
        ld a,c
        add a,"0"
pd5:    call lib_putc
        djnz pd1
        ret

pd_pow: db #40,#42,#0F           ; 1000000
        db #A0,#86,#01           ; 100000
        db #10,#27,#00           ; 10000
        db #E8,#03,#00           ; 1000
        db 100,0,0
        db 10,0,0
        db 1,0,0

;----------------------------------------------------------------------
; FDC - routines reprises telles quelles de dsktest.asm
;---------------------------------------------------------------------
; FDC - routines de base (BC = #FB7E pendant les echanges)
;---------------------------------------------------------------------
; Envoie la commande HL = (longueur, octets...). CY = 1 si FDC bloque.
fd_cmd: ld a,(hl)
        inc hl
        ld (dk_ccnt),a
fc1:    ld a,(hl)
        inc hl
        call fd_wr
        ret c
        ld a,(dk_ccnt)
        dec a
        ld (dk_ccnt),a
        jr nz,fc1
        ret

fd_wr:                           ; A = octet -> registre de donnees (preserve HL)
        push hl
        ld l,a
        ld bc,#FB7E
        ld de,0
fw1:    in a,(c)
        add a,a                  ; RQM -> CY
        jr nc,fw2
        add a,a                  ; DIO -> CY
        jr c,fw3                 ; le FDC veut envoyer : desynchronise
        inc c
        out (c),l
        dec c
        ex (sp),hl               ; petite attente (mise a jour de l'etat du 765)
        ex (sp),hl
        pop hl
        or a
        ret
fw2:    dec e
        jr nz,fw1
        dec d
        jr nz,fw1
fw3:    pop hl
        jp fd_tout

; Lecture rapide de la phase d'execution (vitesse "chargeur de demo").
; HL = tampon. CY = 1 si le FDC ne repond plus (erreur comptee).
fd_rdfast:
        ld bc,#FB7E
        ld de,0
        ld a,6
        ld (dk_tocnt),a
rf1:    in a,(c)
        jp m,rf2
rfw:    dec e
        jp nz,rf1
        dec d
        jp nz,rf1
        ld a,(dk_tocnt)
        dec a
        ld (dk_tocnt),a
        jp nz,rf1
        jp fd_tout
rf2:    and #20                  ; EXM : encore des donnees ?
        jr z,rfe
        inc c
        in a,(c)
        dec c
        ld (hl),a
        inc hl
        jp rf1
rfe:    in a,(c)                 ; EXM = 0 : resultat seulement si DIO = 1
        and #40                  ; (sinon le 765 n'a pas encore commence)
        ret nz                   ; CY = 0
        jp rfw

; Lecture lente (~60 us entre deux octets) pour provoquer un overrun
fd_rdslow:
        ld bc,#FB7E
        ld de,0
        ld a,6
        ld (dk_tocnt),a
rs1:    in a,(c)
        jp m,rs2
rsw:    dec e
        jp nz,rs1
        dec d
        jp nz,rs1
        ld a,(dk_tocnt)
        dec a
        ld (dk_tocnt),a
        jp nz,rs1
        jp fd_tout
rs2:    and #20                  ; EXM : encore des donnees ?
        jr z,rse
        inc c
        in a,(c)
        dec c
        ld (hl),a
        inc hl
        ld a,15                  ; ~60 us
rs3:    dec a
        jr nz,rs3
        jp rs1
rse:    in a,(c)
        and #40
        ret nz
        jp rsw

; Attend que le FDC passe en phase de resultat (RQM = 1 et DIO = 1)
fd_waitres:
        ld bc,#FB7E
        ld de,0
        ld a,6
        ld (dk_tocnt),a
wr1:    in a,(c)
        and #C0
        cp #C0
        ret z
        dec e
        jr nz,wr1
        dec d
        jr nz,wr1
        ld a,(dk_tocnt)
        dec a
        ld (dk_tocnt),a
        jr nz,wr1
        jp fd_tout

; Lit tous les octets de resultat dans dk_res (dk_nres = nombre)
fd_res: ld bc,#FB7E
        ld hl,dk_res
        xor a
        ld (dk_nres),a
fr1:    ld de,0
fr2:    in a,(c)
        add a,a                  ; RQM
        jr c,fr3
        dec e
        jr nz,fr2
        dec d
        jr nz,fr2
        jp fd_tout
fr3:    add a,a                  ; DIO = 0 : le FDC attend une commande = fin
        ret nc
        inc c
        in a,(c)
        dec c
        ld (hl),a
        inc hl
        ld a,(dk_nres)
        inc a
        ld (dk_nres),a
        cp 8
        ret z
        ex (sp),hl
        ex (sp),hl
        ex (sp),hl
        ex (sp),hl
        jr fr1

; Vide les resultats en attente (au demarrage)
fd_drain:
        ld bc,#FB7E
        ld d,0
dr1:    in a,(c)
        and #C0
        cp #C0
        ret nz
        inc c
        in a,(c)
        dec c
        dec d
        jr nz,dr1
        ret

; FDC bloque : erreur du test en cours, CY = 1
fd_tout:
        ld a,1
        ld (dk_tout),a
        ld hl,#FFFF
        ld de,0
        call dk_err
        call fd_drain
        scf
        ret

; Recalibrage (2 fois au plus si le 765 n'atteint pas la piste 0)
fd_recal:
        ld b,2
rc1:    push bc
        ld hl,dk_crec
        call fd_cmd
        call nc,fd_sense
        pop bc
        jr c,rc2
        ld a,(dk_res)
        and #D0                  ; IC et EC
        cp 0
        jr nz,rc2
        ld a,(dk_res+1)
        or a
        jr nz,rc2
        xor a
        ld (dk_trk),a
        ret
rc2:    djnz rc1
        ld a,#FF
        ld (dk_trk),a
        ld hl,0
        ld de,0
        jp dk_err

; Va sur la piste A si on n'y est pas deja
fd_goto:
        ld hl,dk_trk
        cp (hl)
        ret z
; Seek sur la piste A : PCN = A attendu
fd_seek:
        ld (dk_cbuf+2),a
        ld (dk_trk),a
        ld a,3
        ld (dk_cv),a
        ld a,#0F
        ld (dk_cbuf),a
        xor a
        ld (dk_cbuf+1),a
        ld hl,dk_cv
        call fd_cmd
        jr c,sk1
        call fd_sense
        ret c
        ld a,(dk_res)
        and #E0
        cp #20                   ; seek termine normalement
        jr nz,sk1
        ld a,(dk_res+1)
        ld hl,dk_trk
        cp (hl)
        ret z
sk1:    ld a,#FF
        ld (dk_trk),a
        ld hl,0
        ld de,0
        jp dk_err

; SENSE INTERRUPT STATUS jusqu'a la fin du deplacement (ST0 bit 5)
fd_sense:
        ld a,40                  ; ~40 essais espaces de ~50 ms
        ld (dk_scnt),a
se1:    ld hl,dk_csense
        call fd_cmd
        ret c
        call fd_res
        ret c
        ld a,(dk_nres)
        cp 2
        jr nz,se2
        ld a,(dk_res)
        and #20
        ret nz
se2:    ld de,6000               ; ~40 ms puis nouvel essai
se3:    dec de
        ld a,d
        or e
        jr nz,se3
        ld a,(dk_scnt)
        dec a
        ld (dk_scnt),a
        jr nz,se1
        jp fd_tout


;----------------------------------------------------------------------
dk_cspec:  db 3,#03,#A1,#03      ; SPECIFY (valeurs d'AMSDOS)
dk_crec:   db 2,#07,#00          ; RECALIBRATE lecteur 0
dk_csense: db 1,#08              ; SENSE INTERRUPT STATUS
ft_dtab:   dw 0,100,200,300,500  ; pauses du test 3 (x 10 us)

ft_stab:
        dw #0000
        db "FDCTIME - chronometrage du lecteur    err",0
        dw #0100
        db "Unite : 10 us mesurees par le Z80 (20000 = 200 ms). A comparer a une reference.",0
        dw #0300
        db "1 READ ID enchaines : R sous la tete, puis attente de chaque en-tete",0
        dw #0400
        db "P20 R",0
        dw #0600
        db "P21 R",0
        dw #0800
        db "P28 R",0
        dw #0A00
        db "2 Piste 20, secteur #C1 lu 4 fois : attente du 1er octet / phase de donnees",0
        dw #0C00
        db "3 #C2-#C9 a la suite, pause 0/1/2/3/5 ms : somme des attentes / rates",0
        dw #0E00
        db "4 Facon chargeur de demo (VSYNC entre commande et lecture) : duree / reprises",0
        dw #0F00
        db "  P20 9x512",0
        dw #1000
        db "  P21 10x512",0
        dw #1100
        db "  P28 phX",0
        dw #1200
        db "5 Seek 20>21, 21>39, 39>20 : fin du seek (a 1 ms pres) / READ ID suivant",0
        dw #1500
        db "Mesures brutes en #9800 (4 octets chacune)",0
        dw #FFFF
ft_mnofdc: db "Pas de FDC (le bus relit #FF)",0
ft_mp:  db "PASSE ",0
ft_sp4: db "    ",0

; variables (les routines FDC reprises de DSKTEST utilisent les dk_)
dk_ccnt:  db 0
dk_res:   ds 8
dk_nres:  db 0
dk_trk:   db #FF
dk_tocnt: db 0
dk_scnt:  db 0
dk_tout:  db 0
dk_cv:    db 0
dk_cbuf:  ds 9
ft_pass:  dw 0
ft_errs:  dw 0
ft_lat:   dw 0
ft_dat:   dw 0
ft_dl:    dw 0
ft_tot:   ds 3
ft_rty:   db 0
ft_r:     db 0
ft_last:  db 0
rs_ptr:   dw 0
sh_ptr:   dw 0
sh_sav:   dw 0
sh_row:   db 0
pd_v:     ds 3
pd_p:     ds 3
pd_lead:  db 0

        include "cpclib.asm"

ft_fin:
        assert ft_fin<FTRES
        save "FDCTIME.BIN",#8000,ft_fin-#8000,AMSDOS
