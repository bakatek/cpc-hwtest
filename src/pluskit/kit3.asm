; =====================================================================
;  KIT3 - etape 3 du kit 6128+ : extension RAM de 512 Ko servie par la
;  PicoCPC (banques 0-7, &7FC4-&7FFF, vues en #4000). Le programme tourne en
;  RAM interne (#8000). On verifie aussi que les ecritures dans l'extension
;  ne debordent pas dans la RAM interne (pages 0 et 1).
;  rasm kit3.asm -> KIT3.ROM
; =====================================================================
STEP equ 3
NT   equ 4
        include "kitbase.asm"

k_setup:
        ret
; E = 0..31 : banque E/4, page E%4 : &7F,C4+banque*8+page en #4000 ; v_pg = E
s3_sel: ld a,e
        ld (v_pg),a
        and 3
        ld d,a
        ld a,e
        and #1C
        add a,a                  ; banque * 8
        or d
        or #C4
        ld bc,#7F00
        out (c),a
        ret
s3_seed:                         ; D = graine de la page E
        ld a,e
        add a,a
        add a,a
        add a,a
        sub e                    ; 7E
        ld d,a
        ld a,(v_seed)
        add a,d
        add a,#3B
        ld d,a
        ret
s3_base:                         ; RAM interne, pages 0 et 1 (&7FC0)
        ld bc,#7FC0
        out (c),c
        ret

k_pass: ld a,(v_seed)
        add a,13
        ld (v_seed),a
        ; reference en RAM interne : pages 0 (#0100-#3FFF) et 1
        call s3_base
        ld hl,#0100
        ld bc,#3F00
        ld a,(v_seed)
        ld d,a
        call k_fill
        ld hl,#4000
        ld bc,#4000
        ld a,(v_seed)
        add a,#80
        ld d,a
        call k_fill
        ; test 1 : 32 pages ecrites, puis relues
        ld e,0
s3a:    call s3_sel
        call s3_seed
        ld hl,#4000
        ld bc,#4000
        call k_fill
        inc e
        ld a,e
        cp 32
        jr nz,s3a
        ld e,0
s3b:    call s3_sel
        call s3_seed
        ld hl,#4000
        ld bc,#4000
        ld a,1
        push de
        call k_check
        pop de
        inc e
        ld a,e
        cp 32
        jr nz,s3b
        ; test 2 : rafales : LDIR de 4 Ko de la page 0 interne vers chaque page,
        ; puis verification
        ld e,0
s3c:    call s3_sel
        ld hl,#0100
        ld de,#4000
        ld bc,#1000
        ldir
        ld a,(v_pg)
        ld e,a
        ld hl,#0100
        ld ix,#4000
        ld bc,#1000
        ld a,(v_seed)
        ld d,a
s3d:    ld a,h
        add a,a
        add a,h
        add a,l
        add a,d
        cp (ix+0)
        jr z,s3e
        push de
        push hl
        push ix
        pop hl
        ld e,(ix+0)
        ld d,a
        ld a,2
        call k_err
        pop hl
        pop de
s3e:    inc hl
        inc ix
        dec bc
        ld a,b
        or c
        jr nz,s3d
        inc e
        ld a,e
        cp 32
        jr nz,s3c
        ; test 3 : page 1 interne intacte, test 4 : page 0 interne intacte
        call s3_base
        ld a,1
        ld (v_pg),a
        ld hl,#4000
        ld bc,#4000
        ld a,(v_seed)
        add a,#80
        ld d,a
        ld a,3
        call k_check
        xor a
        ld (v_pg),a
        ld hl,#0100
        ld bc,#3F00
        ld a,(v_seed)
        ld d,a
        ld a,4
        jp k_check

k_title: db "PICOCPC - KIT DE TEST 6128+ - ETAPE 3 : EXTENSION RAM 512 KO DE LA PICOCPC",0
k_tests:
        db 3,0,"1  EXTENSION : 32 PAGES ECRITES PUIS RELUES (&7FC4-&7FFF)    &",0
        db 4,0,"2  EXTENSION : RAFALES LDIR DE 4 KO                          &",0
        db 5,0,"3  RAM INTERNE PAGE 1 INTACTE (PAS DE DEBORDEMENT)           &",0
        db 6,0,"4  RAM INTERNE PAGE 0 INTACTE (PAS DE DEBORDEMENT)           &",0
        db 7,0,"5  INTERRUPTIONS (6 PAR TRAME)                               &",0
        db #FF
k_intro:
        db 0,0,"PICOCPC - KIT DE TEST POUR 6128+ - ETAPE 3 SUR 4",0
        db 2,0,"CETTE ETAPE TESTE L'EXTENSION RAM DE 512 KO SERVIE PAR LA PICOCPC,",0
        db 3,0,"ET VERIFIE QU'ELLE N'ABIME PAS LA RAM DU CPC. PAS DE ROM NI DE CARTOUCHE.",0
        db 4,0,"LA PICOCPC CHANGE SON REGLAGE TOUTES LES 2 MINUTES (6 PHASES).",0
        db 6,0,"CE QUE TU AS A FAIRE :",0
        db 7,0," 1. APPUIE SUR UNE TOUCHE : LE TEST DEMARRE.",0
        db 8,0," 2. NE TOUCHE PLUS A RIEN. LAISSE TOURNER JUSQU'AU MESSAGE",0
        db 9,0,"    'TEST TERMINE' EN BAS DE L'ECRAN (ENVIRON 13 MINUTES).",0
        db 10,0," 3. PRENDS UNE PHOTO NETTE DE TOUT L'ECRAN.",0
        db 11,0," 4. ETEINS LE CPC. PASSE A L'ETAPE 4 (VOIR LA NOTICE).",0
        db 13,0,"SI L'ECRAN SE FIGE, DEVIENT ILLISIBLE OU SI LE CPC REDEMARRE :",0
        db 14,0,"PRENDS UNE PHOTO, NOTE L'HEURE, ETEINS, ET PASSE QUAND MEME A L'ETAPE 4.",0
        db 16,0,"LES RESULTATS SONT AUSSI ECRITS SUR LA CARTE SD (DOSSIER PLUSKIT).",0
        db #FF
code_end:
        assert code_end<=FONT
        save "KIT3.ROM",#0000,#4000
