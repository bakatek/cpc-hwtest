; =====================================================================
;  KIT1 - etape 1 du kit 6128+ : la PicoCPC branchee mais MUETTE.
;  Le programme tourne en RAM ; la PicoCPC ne sert plus rien (ni ROM, ni
;  extension, ni cartouche) : elle ecoute seulement le bus. On teste la RAM
;  interne (128 Ko) et les interruptions : une erreur ici vient du CPC ou
;  d'un parasite de la carte sur le bus, pas de ce qu'elle sert.
;  rasm kit1.asm -> KIT1.ROM (16 Ko, ROM basse servie par le firmware KIT1)
; =====================================================================
STEP equ 1
NT   equ 3
        include "kitbase.asm"

; une passe : page 0 (#0100-#3FFF), page 1 (#4000-#7FFF), puis les
; pages 4 a 7 (deuxieme banque de 64 Ko interne, &7FC4-&7FC7 en #4000)
k_setup:
        ret
k_pass: ld a,(v_seed)
        add a,29
        ld (v_seed),a
        ld a,0                   ; test 1 : page 0
        ld (v_pg),a
        ld hl,#0100
        ld bc,#3F00
        ld a,(v_seed)
        ld d,a
        push hl
        push bc
        call k_fill
        pop bc
        pop hl
        ld a,1
        call k_check
        ld a,1                   ; test 1 : page 1
        ld (v_pg),a
        ld hl,#4000
        ld bc,#4000
        ld a,(v_seed)
        add a,17
        ld d,a
        push hl
        push bc
        call k_fill
        pop bc
        pop hl
        ld a,1
        call k_check
        ; test 2 : pages 4-7 ecrites toutes, puis relues toutes
        ld e,0
s1a:    call s1_sel
        ld hl,#4000
        ld bc,#4000
        call s1_seed
        call k_fill
        inc e
        ld a,e
        cp 4
        jr nz,s1a
        ld e,0
s1b:    call s1_sel
        ld hl,#4000
        ld bc,#4000
        call s1_seed
        ld a,2
        push de
        call k_check
        pop de
        inc e
        ld a,e
        cp 4
        jr nz,s1b
        ld bc,#7FC0
        out (c),c
        ; test 3 : la page 1 n'a pas ete touchee par les ecritures en 4-7
        ld a,1
        ld (v_pg),a
        ld hl,#4000
        ld bc,#4000
        ld a,(v_seed)
        add a,17
        ld d,a
        ld a,3
        jp k_check
s1_sel: ld a,e                   ; E = 0..3 : &7FC4+E en #4000, v_pg = 4+E
        add a,4
        ld (v_pg),a
        add a,#C0
        ld bc,#7F00
        out (c),a
        ret
s1_seed:                         ; D = graine de la page E
        ld a,e
        add a,a
        add a,a
        add a,a
        add a,e
        ld d,a
        ld a,(v_seed)
        add a,d
        add a,#55
        ld d,a
        ret

k_title: db "PICOCPC - KIT DE TEST 6128+ - ETAPE 1 : PICOCPC MUETTE (RAM INTERNE)",0
k_tests:
        db 3,0,"1  RAM INTERNE, PAGES 0 ET 1 (#0100-#7FFF)                  &",0
        db 4,0,"2  RAM INTERNE, 2E BANQUE DE 64 KO (PAGES 4-7, &7FC4-&7FC7)   &",0
        db 5,0,"3  PAGE 1 INTACTE APRES LES ECRITURES EN PAGES 4-7           &",0
        db 6,0,"4  INTERRUPTIONS (6 PAR TRAME)                               &",0
        db #FF
k_intro:
        db 0,0,"PICOCPC - KIT DE TEST POUR 6128+ - ETAPE 1 SUR 4",0
        db 2,0,"CETTE ETAPE TESTE LE CPC AVEC LA PICOCPC BRANCHEE, MAIS MUETTE :",0
        db 3,0,"ELLE NE SERT NI ROM, NI EXTENSION, NI CARTOUCHE. ELLE ECOUTE SEULEMENT.",0
        db 5,0,"CE QUE TU AS A FAIRE :",0
        db 6,0," 1. APPUIE SUR UNE TOUCHE : LE TEST DEMARRE.",0
        db 7,0," 2. NE TOUCHE PLUS A RIEN. LAISSE TOURNER JUSQU'AU MESSAGE",0
        db 8,0,"    'TEST TERMINE' EN BAS DE L'ECRAN (ENVIRON 10 MINUTES).",0
        db 9,0," 3. PRENDS UNE PHOTO NETTE DE TOUT L'ECRAN.",0
        db 10,0," 4. ETEINS LE CPC. PASSE A L'ETAPE 2 (VOIR LA NOTICE).",0
        db 12,0,"SI L'ECRAN SE FIGE, DEVIENT ILLISIBLE OU SI LE CPC REDEMARRE :",0
        db 13,0,"PRENDS UNE PHOTO, NOTE L'HEURE, ETEINS, ET PASSE QUAND MEME A L'ETAPE 2.",0
        db 15,0,"LES RESULTATS SONT AUSSI ECRITS SUR LA CARTE SD (DOSSIER PLUSKIT).",0
        db #FF
code_end:
        assert code_end<=FONT
        save "KIT1.ROM",#0000,#4000
