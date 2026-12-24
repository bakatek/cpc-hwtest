; =====================================================================
;  REFTEST - la RAM interne garde-t-elle ses octets quand l'affichage est coupe (R1 = 0) ?
;  CPC 464 / 664 / 6128 + extension 64 Ko (page &C4) - RASM - a assembler avec cpclib.asm
;
;  Sur CPC, aucune minuterie ne rafraichit la RAM dynamique : ce sont les lectures
;  de la video, a chaque ligne, qui le font. Un programme qui met R1 a 0 (ecran
;  coupe pendant un chargement) les arrete. Les octets que le Z80 ne lit pas peuvent
;  alors s'effacer, plus ou moins vite selon les puces.
;
;  Vu le 24/12/2026 : R-Type 128K coupe l'ecran pendant qu'il attend le moteur (1,5 s),
;  et son chargeur plante sur notre 464 : 16 octets de son code ont change. Avec
;  l'ecran laisse allume, aucun ne change ; sans toucher au lecteur, toujours 16.
;
;  Pour chaque duree, #9000-#9FFF est remplie d'un motif varie, puis de son
;  inverse, laissee sans acces, puis relue ; avec l'affichage normal (R1 = 40), puis coupe (R1 = 0).
;
;  LECTURE DES RESULTATS :
;   - R1=40 doit donner 0000 partout : sinon la RAM ou le bus a un defaut
;   - R1=0 : 0000 partout = puces qui tiennent ; sinon le nombre d'octets perdus.
;     C'est une propriete de la machine, pas de l'extension.
;
;  Le programme pourrait s'effacer lui aussi : il attend dans une boucle qui relit
;  la suite immediate de son code, puis se recopie depuis la page &C4 de l'extension.
; =====================================================================
RT_ZONE equ #9000
RT_LG   equ #1000
RT_ND   equ 5                   ; nombre de durees

        org #8000
        di
        ld sp,#8F00
        ld a,(rt_i)             ; toujours 0 au lancement
        jr rt_suite

;---------------------------------------------------------------------
; Attente de E trames, sans toucher a la zone testee, en guettant le VSYNC.
; Un tour = IN A,(C) / RRA / JR = 4 lectures d'instruction, et 6 de plus par
; trame : le compteur R du Z80 garde sa parite et ne rafraichit pas toutes les
; lignes de la RAM. Ne rien ajouter ici sans recompter : une lecture de plus par
; trame et tout est de nouveau rafraichi, le test ne voit plus rien.
; Les 8 octets de rt_sort sont relus a chaque trame (LD HL,(nn) : 1 seule
; lecture d'instruction pour 2 octets) : ils restent donc intacts.
;---------------------------------------------------------------------
rt_att:
        ld b,#F5
rt_a1:
        in a,(c)
        rra
        jr nc,rt_a1
rt_a2:
        in a,(c)
        rra
        jr c,rt_a2
        ld hl,(rt_sort)
        ld hl,(rt_sort+2)
        ld hl,(rt_sort+4)
        ld hl,(rt_sort+6)
        dec e
        jr nz,rt_a1
rt_sort:
        ld bc,#7FC4             ; suite dans la copie de l'extension
        out (c),c
        jp rt_rest-#8000+#4000
rt_attf:

; Execute en &4000-&7FFF, page &C4 : remet le programme en etat
rt_rest:
        ld hl,#4000
        ld de,#8000
        ld bc,rt_fin-#8000
        ldir
        jp rt_retour

;---------------------------------------------------------------------
; Boucle des mesures : rt_i = 0 a 4*RT_ND-1 ; bit 0 : motif, bit 1 : R1 = 0
;---------------------------------------------------------------------
rt_suite:
        ld a,(rt_i)
        cp 4*RT_ND
        jp z,rt_affiche
        rrca                    ; bit 0 -> motif &FF (0) ou &00 (1)
        ccf
        sbc a,a
        ld (rt_motif),a
        ld c,a
        ld hl,RT_ZONE
rt_r1:
        call rt_val
        ld (hl),a
        inc hl
        ld a,h
        cp (RT_ZONE+RT_LG)/256
        jr nz,rt_r1
        ld bc,#7FC4             ; copie du programme, resultats compris, dans l'extension
        out (c),c
        ld hl,#8000
        ld de,#4000
        ld bc,rt_fin-#8000
        ldir
        ld bc,#7FC0
        out (c),c
        ld a,(rt_i)             ; duree
        srl a
        srl a
        add a,a
        ld e,a
        ld d,0
        ld hl,rt_duree
        add hl,de
        ld e,(hl)
        ld a,(rt_i)             ; affichage coupe une fois sur deux
        and 2
        jr z,rt_go
        ld bc,#BC01
        out (c),c
        ld bc,#BD00
        out (c),c
rt_go:
        jp rt_att
rt_retour:
        ld bc,#7FC0
        out (c),c
        ld bc,#BC01
        out (c),c
        ld bc,#BD28
        out (c),c
        ; octets differents du motif : comptes dans DE, bits perdus reunis dans rt_bits
        ld a,(rt_motif)
        ld c,a
        ld hl,RT_ZONE
        ld de,0
rt_c1:
        call rt_val
        xor (hl)
        jr z,rt_c2
        inc de
        ld b,a
        ld a,(rt_i)             ; bits et adresse : seulement pour R1 = 0
        and 2
        jr z,rt_c2
        ld a,(rt_bits)
        or b
        ld (rt_bits),a
        ld (rt_der),hl
rt_c2:
        inc hl
        ld a,h
        cp (RT_ZONE+RT_LG)/256
        jr nz,rt_c1
        ; ajoute au compteur de (duree, R1)
        ld a,(rt_i)
        and #FE
        ld c,a
        ld b,0
        ld hl,rt_tab
        add hl,bc
        ld a,(hl)
        add a,e
        ld (hl),a
        inc hl
        ld a,(hl)
        adc a,d
        ld (hl),a
        ld hl,rt_i
        inc (hl)
        jp rt_suite

;---------------------------------------------------------------------
; Valeur attendue en HL : melange des bits de l'adresse, inverse si C = &FF.
; Motif varie : sur notre 464, &FF ou &00 partout ne montrait aucune perte.
;---------------------------------------------------------------------
rt_val:
        ld a,l
        add a,a
        add a,l
        xor h
        rlca
        rlca
        xor l
        xor c
        ret

;---------------------------------------------------------------------
; Tableau final : une ligne par duree, colonnes R1 = 40 puis R1 = 0
;---------------------------------------------------------------------
rt_affiche:
        call lib_init
        call lib_cls
        ld de,#0000
        call lib_locate
        ld hl,rt_titre
        call lib_prt
        ld de,#0200
        call lib_locate
        ld hl,rt_entete
        call lib_prt
        ld b,0
rt_l1:
        push bc
        ld a,b
        add a,3
        ld d,a
        ld e,0
        call lib_locate
        pop bc
        push bc
        ld a,b
        add a,a
        add a,a
        add a,a                 ; 8 caracteres par nom
        ld e,a
        ld d,0
        ld hl,rt_noms
        add hl,de
        call lib_prt
        pop bc
        push bc
        ld a,b
        add a,a
        add a,a
        ld e,a
        ld d,0
        ld hl,rt_tab
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        push hl
        ex de,hl
        call lib_hex16
        ld hl,rt_esp
        call lib_prt
        pop hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl
        call lib_hex16
        pop bc
        inc b
        ld a,b
        cp RT_ND
        jr nz,rt_l1
        ld de,#0900
        call lib_locate
        ld hl,rt_tb
        call lib_prt
        ld a,(rt_bits)
        call lib_hex8
        ld hl,rt_ta
        call lib_prt
        ld hl,(rt_der)
        call lib_hex16
        ld de,#0B00
        call lib_locate
        ld hl,rt_tf
        call lib_prt
rt_stop:
        jr rt_stop

rt_duree: dw 1,5,25,75,150      ; trames de 20 ms
rt_noms:  db "20 ms  ",0
          db "100 ms ",0
          db "500 ms ",0
          db "1,5 s  ",0
          db "3 s    ",0
rt_titre: db "REFTEST - RAM interne sans rafraichissement video",0
rt_entete: db "Duree  R1=40   R1=0   (octets perdus sur 2 x 4096)",0
rt_esp:   db "   ",0
rt_tb:    db "Bits perdus &",0
rt_ta:    db "  derniere adresse &",0
rt_tf:    db "FINI",0
rt_i:     db 0
rt_motif: db 0
rt_bits:  db 0
rt_der:   dw 0
rt_tab:   ds 4*RT_ND

        include "cpclib.asm"
rt_fin:
        assert rt_fin < #8E00
        save "REFTEST.BIN",#8000,rt_fin-#8000,AMSDOS
