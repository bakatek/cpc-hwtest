; =====================================================================
;  PCTEST - carte PlayCity (Z80 CTC + 2 YMZ294) : NMI de la voie 1 et son
;  RASM
;
;  Ports : &F880-&F883 voies 0-3 du CTC ; &F884 / &F984 YMZ de droite
;  (donnee / registre), &F888 / &F988 YMZ de gauche ; &F8FF reset.
;  Voie 1 : entree CURSOR du CRTC, sortie sur la NMI du Z80.
;
;  T1  timer, prediviseur 256, constante 32 : une NMI toutes les 32 lignes
;      (64 us x 32), comptee sur 50 trames -> 488 attendues (+/- 6)
;  T2  timer, prediviseur 16, constante 8 : une NMI toutes les 32 us,
;      pendant une courte boucle -> 10 a 100 (a 8 us, le Z80 ne ferait plus
;      que la NMI : acquittement + inc a + retn = 32 cycles de 4 MHz)
;  T3  compteur sur CURSOR : curseur du CRTC sur les 8 lignes du premier
;      caractere, constante 8 -> une NMI par trame, 50 sur 50 trames (+/- 2)
;  T4  INT en IM 2, voie 2 en timer (prediviseur 256, constante 250 : 16 ms)
;      -> 62 sur 50 trames (+/- 2) ; vecteur &14 (base &10 + 2 x voie)
;  T5  INT en IM 2, voies 2 et 3 en compteur 16 bits (250 x 160 cycles de
;      4 MHz : 10 ms) -> 100 sur 50 trames (+/- 2) ; vecteur &16
;  T6  lecture du compte de la voie 2 (IN &F882), timer 256 / 250 : ~250 aussitot,
;      puis ~65 de moins apres 4,2 ms (55 a 75)
;  T7  voie 1 en timer avec depart sur front de CURSOR (bit 3) : rien tant que le
;      curseur est cache, puis 488 NMI sur 50 trames une fois visible (+/- 8)
;  Puis une gamme jouee a droite puis a gauche, en boucle (reset pour arreter).
;
;  BASIC :  MEMORY &7FFF:LOAD"PCTEST.BIN",&8000:CALL &8000
; =====================================================================

        org #8000

pc_start:
        di
        ld sp,#8000
        call lib_init                   ; ROM basse coupee : &0066 est en RAM
        call lib_silence
        call lib_cls
        ld de,#0000
        call lib_locate
        ld hl,pc_m0
        call lib_prt
        im 1
        ld bc,#F8FF                     ; reset de la carte
        out (c),c

        ; --- T1 : timer 256, constante 32, 50 trames ---
        call pc_nmi_cnt                 ; gestionnaire : compteur 16 bits
        call pc_vsync
        ld bc,#F881
        ld a,%00110111                  ; timer, prediviseur 256, constante suit, reset
        out (c),a
        ld a,32
        out (c),a
        ld e,50
pc_t1:  call pc_vsync
        dec e
        jr nz,pc_t1
        ld bc,#F881
        ld a,%00000011                  ; arret
        out (c),a
        ld de,#0200
        ld hl,pc_m1
        ld bc,488-6
        ld ix,488+6
        call pc_report

        ; --- T2 : timer 16, constante 8 (32 us), boucle courte ---
        ld a,#3C                        ; &0066 : inc a / retn
        ld (#0066),a
        ld hl,#45ED
        ld (#0067),hl
        ld bc,#F881
        ld d,%00010111                  ; timer, prediviseur 16, constante suit, reset
        ld e,8
        xor a
        out (c),d
        out (c),e
        ld h,200                        ; ~200 x 4 us hors NMI
pc_t2:  dec h
        jr nz,pc_t2
        ld e,%00000011
        out (c),e                       ; arret
        ld l,a
        ld h,0
        ld (pc_n),hl
        ld de,#0400
        ld hl,pc_m2
        ld bc,10
        ld ix,100
        call pc_report

        ; --- T3 : compteur sur CURSOR, curseur sur le premier caractere ---
        call pc_nmi_cnt
        ld bc,#BC0A                     ; R10 : curseur fixe, lignes 0...
        out (c),c
        ld bc,#BD00
        out (c),c
        ld bc,#BC0B                     ; ... a 7
        out (c),c
        ld bc,#BD07
        out (c),c
        ld bc,#BC0E                     ; R14-R15 : adresse du curseur = debut de l'ecran (&3000)
        out (c),c
        ld bc,#BD30
        out (c),c
        ld bc,#BC0F
        out (c),c
        ld bc,#BD00
        out (c),c
        call pc_vsync
        ld bc,#F881
        ld a,%01010111                  ; compteur, front montant, constante suit, reset
        out (c),a
        ld a,8
        out (c),a
        call pc_vsync
        ld hl,0                         ; on compte a partir d'un debut de trame
        ld (pc_n),hl
        ld e,50
pc_t3:  call pc_vsync
        dec e
        jr nz,pc_t3
        ld bc,#F881
        ld a,%00000011
        out (c),a
        ld bc,#BC0A                     ; curseur cache
        out (c),c
        ld bc,#BD20
        out (c),c
        ld de,#0600
        ld hl,pc_m3
        ld bc,50-2
        ld ix,50+2
        call pc_report

        ; --- T4 / T5 : INT en IM 2 (voies 2 et 3) ---
        ; table des vecteurs en &9000 : remplie de &91 -> tout pointe sur &9191
        ; (pc_ga, interruption du Gate Array : bus a &FF), sauf &9014 (voie 2)
        ; et &9016 (voie 3) -> pc_int
        ld hl,#9000
        ld de,#9001
        ld bc,#0100
        ld (hl),#91
        ldir
        ld hl,pc_int
        ld (#9014),hl
        ld (#9016),hl
        ld a,#90
        ld i,a
        ld bc,#F880
        ld a,#10                        ; base des vecteurs (bit 0 = 0) : &10, voie 2 = &14
        out (c),a
        im 2

        ld hl,0                         ; T4 : voie 2, timer 256, constante 250 (16 ms)
        ld (pc_n),hl
        call pc_vsync
        ld bc,#F882
        ld a,%10110111                  ; interruption, timer, prediviseur 256, constante suit
        out (c),a
        ld a,250
        out (c),a
        ei
        ld e,50
pc_t4:  call pc_vsync
        dec e
        jr nz,pc_t4
        di
        ld bc,#F882
        ld a,%00000011
        out (c),a
        ld de,#0800
        ld hl,pc_m6
        ld bc,62-2
        ld ix,63+2
        call pc_report

        ld hl,0                         ; T5 : voies 2 + 3, compteur 16 bits (250 x 160)
        ld (pc_n),hl
        call pc_vsync
        ld bc,#F882
        ld a,%01010111                  ; voie 2 : compteur sur le 4 MHz, sans interruption
        out (c),a
        ld a,250
        out (c),a
        inc c
        ld a,%11010111                  ; voie 3 : compteur des sorties de la voie 2, interruption
        out (c),a
        ld a,160
        out (c),a
        ei
        ld e,50
pc_t5:  call pc_vsync
        dec e
        jr nz,pc_t5
        di
        ld bc,#F882
        ld a,%00000011
        out (c),a
        inc c
        out (c),a
        im 1
        ld de,#0A00
        ld hl,pc_m7
        ld bc,100-2
        ld ix,100+2
        call pc_report

        ; --- T6 : lecture du compte de la voie 2 (timer 256, constante 250) ---
        ld bc,#F882
        ld a,%00110111                  ; timer, prediviseur 256, sans interruption
        out (c),a
        ld a,250
        out (c),a
        in d,(c)                        ; aussitot : ~250
        ld hl,600                       ; 600 x 7 us = 4,2 ms -> ~65 decrements
pc_t6:  dec hl
        ld a,h
        or l
        jr nz,pc_t6
        in e,(c)
        ld a,%00000011
        out (c),a
        ld a,d
        sub e                           ; ecart
        ld l,a
        ld h,0
        ld a,d
        cp 245                          ; premiere lecture hors de 245-250 : echec
        jr c,pc_t6x
        ld (pc_n),hl
        jr pc_t6r
pc_t6x: ld hl,#FFFF
        ld (pc_n),hl
pc_t6r: ld de,#0C00
        ld hl,pc_m8
        ld bc,55
        ld ix,75
        call pc_report

        ; --- T7 : voie 1 en timer, depart sur un front de CURSOR (bit 3) ---
        call pc_nmi_cnt
        ld bc,#BC0A                     ; curseur cache : pas de front
        out (c),c
        ld bc,#BD20
        out (c),c
        ld bc,#F881
        ld a,%00111111                  ; timer, 256, front montant, depart sur front, constante suit
        out (c),a
        ld a,32
        out (c),a
        ld e,10
pc_t7a: call pc_vsync
        dec e
        jr nz,pc_t7a
        ld hl,(pc_n)                    ; doit etre 0 : la voie attend
        ld (pc_n0),hl
        ld bc,#BC0A                     ; curseur visible : le front lance la voie
        out (c),c
        ld bc,#BD00
        out (c),c
        ld bc,#BC0B
        out (c),c
        ld bc,#BD07
        out (c),c
        ld bc,#BC0E
        out (c),c
        ld bc,#BD30
        out (c),c
        ld bc,#BC0F
        out (c),c
        ld bc,#BD00
        out (c),c
        call pc_vsync
        ld hl,0
        ld (pc_n),hl
        ld e,50
pc_t7b: call pc_vsync
        dec e
        jr nz,pc_t7b
        ld bc,#F881
        ld a,%00000011
        out (c),a
        ld bc,#BC0A
        out (c),c
        ld bc,#BD20
        out (c),c
        ld hl,(pc_n0)
        ld a,h
        or l
        jr z,pc_t7r
        ld hl,#FFFF                     ; NMI avant le front : echec
        ld (pc_n),hl
pc_t7r: ld de,#0E00
        ld hl,pc_m9
        ld bc,488-8
        ld ix,488+8
        call pc_report

        ld de,#1000
        call lib_locate
        ld hl,pc_m4
        call lib_prt
        ld de,#1200
        call lib_locate
        ld hl,pc_m5
        call lib_prt

        ; --- son : gamme a droite puis a gauche ---
        ld bc,#F8FF
        out (c),c
pc_song:
        ld hl,#F884                     ; droite
        call pc_scale
        ld hl,#F888                     ; gauche
        call pc_scale
        jr pc_song

; HL = port de donnee (&F884 ou &F888) : huit notes, voie A, 2 MHz
pc_scale:
        ld (pc_dp),hl
        ld a,7
        ld e,%00111110                  ; son A seul
        call pc_ymz
        ld a,8
        ld e,13
        call pc_ymz
        ld ix,pc_notes
pc_sc1: ld a,(ix+0)
        or (ix+1)
        jr z,pc_sc2
        xor a
        ld e,(ix+0)
        call pc_ymz
        ld a,1
        ld e,(ix+1)
        call pc_ymz
        ld e,12
pc_sc3: call pc_vsync
        dec e
        jr nz,pc_sc3
        inc ix
        inc ix
        jr pc_sc1
pc_sc2: ld a,8
        ld e,0
        jp pc_ymz

; A = registre, E = valeur, sur la puce de (pc_dp)
pc_ymz: push af
        ld bc,(pc_dp)
        inc b                           ; &F9xx : choix du registre
        out (c),a
        dec b
        out (c),e
        pop af
        ret

; gestionnaire de NMI : compteur 16 bits (pc_n) remis a 0
pc_nmi_cnt:
        ld a,#C3
        ld (#0066),a
        ld hl,pc_nmi
        ld (#0067),hl
        ld hl,0
        ld (pc_n),hl
        ret
pc_int: push hl                         ; INT de la PlayCity (IM 2)
        ld hl,(pc_n)
        inc hl
        ld (pc_n),hl
        pop hl
        ei
        reti

pc_nmi: push hl
        ld hl,(pc_n)
        inc hl
        ld (pc_n),hl
        pop hl
        retn

; DE = position, HL = libelle ; (pc_n) compare a [BC, IX]
pc_report:
        push ix
        push bc
        call lib_locate
        call lib_prt
        ld hl,(pc_n)
        call lib_hex16
        ld hl,pc_sp
        call lib_prt
        pop bc
        ld hl,(pc_n)
        or a
        sbc hl,bc
        pop bc
        jr c,pc_bad
        ld hl,(pc_n)
        or a
        sbc hl,bc
        jr z,pc_ok
        jr nc,pc_bad
pc_ok:  ld hl,pc_mok
        jp lib_prt
pc_bad: ld hl,pc_mko
        jp lib_prt

; attend le debut du prochain VSYNC (PPI port B, bit 0)
pc_vsync:
        ld b,#F5
pc_v1:  in a,(c)
        rra
        jr c,pc_v1
pc_v2:  in a,(c)
        rra
        jr nc,pc_v2
        ret

pc_m0:  db "PCTEST - PlayCity : NMI de la voie 1 du CTC, son des YMZ294",0
pc_m1:  db "T1 timer 256, constante 32 (488 attendues) : ",0
pc_m2:  db "T2 timer 16, constante 8 (10 a 100)       : ",0
pc_m3:  db "T3 compteur CURSOR, constante 8 (50)      : ",0
pc_m6:  db "T4 INT IM 2 voie 2, timer 256/250 (62)     : ",0
pc_m7:  db "T5 INT IM 2 voies 2+3, compteur 16 bits (100) : ",0
pc_m8:  db "T6 lecture du compte, voie 2 (ecart ~65)   : ",0
pc_m9:  db "T7 depart sur front de CURSOR (0 puis 488) : ",0
pc_m4:  db "Son : gamme a droite puis a gauche, en boucle",0
pc_m5:  db "Fin des tests (reset pour arreter)",0
pc_sp:  db "  ",0
pc_mok: db "OK",0
pc_mko: db "ECHEC",0
pc_dp:  dw #F884
pc_n:   dw 0
pc_n0:  dw 0
; periodes de son a 2 MHz (2 MHz / 16 / f) : do re mi fa sol la si do
pc_notes:
        dw 478,426,379,358,319,284,253,239
        dw 0

        include "cpclib.asm"

        org #9191                       ; interruption du Gate Array en IM 2 (vecteur &FF)
pc_ga:  ei
        reti
pc_fin:

        save "PCTEST.BIN",#8000,pc_fin-#8000,AMSDOS
