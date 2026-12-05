; =====================================================================
;  KIT2 - etape 2 du kit 6128+ : ROM servies par la PicoCPC.
;  La PicoCPC sert trois ROM d'extension (numeros 4, 5, 6) au contenu
;  connu : octet = 3 x H + L + graine (H, L : adresse #C000-#FEFF ; graine =
;  numero x #35 + #11), et en #FF00 la routine LD A,numero : ADD A,#40 : RET.
;  Le programme tourne en RAM ; il lit ces ROM de quatre facons.
;  rasm kit2.asm -> KIT2.ROM
; =====================================================================
STEP equ 2
NT   equ 4
BUF  equ #4000
        include "kitbase.asm"

k_setup:
        ret
; graine de la ROM n (A) -> D
s2_seed:
        ld d,a
        add a,a
        add a,a
        add a,d                  ; 5n
        ld e,a
        ld a,d
        add a,a
        add a,a
        add a,a
        add a,a
        add a,a                  ; 32n
        add a,e                  ; 37n (#35 = 53 = 37 + 16)
        ld e,a
        ld a,d
        add a,a
        add a,a
        add a,a
        add a,a                  ; 16n
        add a,e                  ; 53n
        add a,#11
        ld d,a
        ret
s2_sel: ld (v_pg),a              ; A = numero : &DFnn, ROM haute ON (mode 2, ROM basse OFF)
        ld bc,#DF00
        out (c),a
        ld bc,#7F86
        out (c),c
        ret
s2_off: ld bc,#7F8E
        out (c),c
        ret

k_pass: ld a,4                   ; test 1 : LD A,(HL) sur chaque ROM
s2a:    push af
        call s2_sel
        ld a,(v_pg)
        call s2_seed
        ld hl,#C000
        ld bc,#3F00
        ld a,1
        call k_check
        pop af
        inc a
        cp 7
        jr nz,s2a
        ; test 2 : rafales LDIR de 4 Ko vers la RAM, puis verification
        ld a,4
s2b:    push af
        call s2_sel
        ld hl,#C000
s2c:    push hl
        ld de,BUF
        ld bc,#1000
        ldir
        pop hl
        push hl
        ld a,(v_pg)
        call s2_seed             ; D = graine
        ld ix,BUF
        ld bc,#1000
s2d:    ld a,h
        add a,a
        add a,h
        add a,l
        add a,d
        cp (ix+0)
        jr z,s2e
        push de
        ld e,(ix+0)
        ld d,a
        ld a,2
        call k_err
        pop de
s2e:    inc hl
        inc ix
        dec bc
        ld a,b
        or c
        jr nz,s2d
        pop hl
        ld a,h
        add a,#10
        ld h,a
        cp #F0
        jr nz,s2c
        pop af
        inc a
        cp 7
        jr nz,s2b
        ; test 3 : commutation rapide : &DF change a chaque lecture (4, 5, 6, 4...)
        ld hl,#C000
        ld a,4
        ld (v_x),a
s2f:    ld a,(v_x)
        ld (v_pg),a
        ld bc,#DF00
        out (c),a
        ld bc,#7F86
        out (c),c
        ld a,(hl)                ; lecture juste apres l'OUT
        ld (v_x+1),a
        ld a,(v_x)
        call s2_seed             ; D = graine
        ld a,h
        add a,a
        add a,h
        add a,l
        add a,d
        ld d,a                   ; attendu
        ld a,(v_x+1)
        cp d
        jr z,s2g
        ld e,a
        ld a,3
        call k_err
s2g:    ld a,(v_x)
        inc a
        cp 7
        jr nz,s2h
        ld a,4
s2h:    ld (v_x),a
        ld bc,7
        add hl,bc
        ld a,h
        cp #FF
        jr c,s2f
        ; test 4 : execution en #FF00 de chaque ROM (cycles M1 servis)
        ld a,4
s2i:    push af
        call s2_sel
        call #FF00
        ld e,a
        ld a,(v_pg)
        add a,#40
        cp e
        jr z,s2j
        ld d,a
        ld hl,#FF00
        ld a,4
        call k_err
s2j:    pop af
        inc a
        cp 7
        jr nz,s2i
        jp s2_off

k_title: db "PICOCPC - KIT DE TEST 6128+ - ETAPE 2 : ROM SERVIES PAR LA PICOCPC",0
k_tests:
        db 3,0,"1  LECTURE LD A,(HL) DES ROM 4, 5 ET 6                      &",0
        db 4,0,"2  RAFALES LDIR DE 4 KO                                      &",0
        db 5,0,"3  CHANGEMENT DE ROM (&DF) A CHAQUE LECTURE                  &",0
        db 6,0,"4  EXECUTION DE CODE DANS LA ROM (#FF00)                     &",0
        db 7,0,"5  INTERRUPTIONS (6 PAR TRAME)                               &",0
        db #FF
k_intro:
        db 0,0,"PICOCPC - KIT DE TEST POUR 6128+ - ETAPE 2 SUR 4",0
        db 2,0,"CETTE ETAPE TESTE LES ROM SERVIES PAR LA PICOCPC (COMME AMSDOS OU",0
        db 3,0,"SA PROPRE ROM). PAS D'EXTENSION RAM, PAS DE CARTOUCHE.",0
        db 4,0,"LA PICOCPC CHANGE SON REGLAGE TOUTES LES 2 MINUTES (6 PHASES).",0
        db 6,0,"CE QUE TU AS A FAIRE :",0
        db 7,0," 1. APPUIE SUR UNE TOUCHE : LE TEST DEMARRE.",0
        db 8,0," 2. NE TOUCHE PLUS A RIEN. LAISSE TOURNER JUSQU'AU MESSAGE",0
        db 9,0,"    'TEST TERMINE' EN BAS DE L'ECRAN (ENVIRON 13 MINUTES).",0
        db 10,0," 3. PRENDS UNE PHOTO NETTE DE TOUT L'ECRAN.",0
        db 11,0," 4. ETEINS LE CPC. PASSE A L'ETAPE 3 (VOIR LA NOTICE).",0
        db 13,0,"SI L'ECRAN SE FIGE, DEVIENT ILLISIBLE OU SI LE CPC REDEMARRE :",0
        db 14,0,"PRENDS UNE PHOTO, NOTE L'HEURE, ETEINS, ET PASSE QUAND MEME A L'ETAPE 3.",0
        db 16,0,"LES RESULTATS SONT AUSSI ECRITS SUR LA CARTE SD (DOSSIER PLUSKIT).",0
        db #FF
code_end:
        assert code_end<=FONT
        save "KIT2.ROM",#0000,#4000
