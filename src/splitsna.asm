; =====================================================================
;  SPLITSNA - ecran decoupe par interruptions, pour tester la
;  sauvegarde / restauration d'instantanes (.SNA) - CPC 464/664/6128 - RASM
;
;  L'image (312 lignes) est faite de 3 "trames CRTC" de 13 rangees
;  (R4 = 12) : Z0 lignes 0-103, Z1 104-207, Z2 208-311. Seule Z2 a une
;  VSYNC (R7 = 4, ligne 240) ; Z0 et Z1 ont R7 = 127 (jamais atteint).
;  Comme dans les jeux a ecran decoupe (Alcon...), c'est le gestionnaire
;  d'interruptions qui ecrit les registres, a un rang precis apres la
;  VSYNC (lue sur le PPI au debut du gestionnaire) :
;     rang 0 (VSYNC) : R7 = 127, adresse d'ecran de Z0
;     rang 3         : adresse d'ecran de Z1
;     rang 5         : R7 = 4, adresse d'ecran de Z2
;  Une restauration qui ne remet pas le CRTC en phase avec ces rangs
;  donne des images irregulieres (VSYNC qui n'arrive pas apres exactement
;  6 interruptions), ou plus de VSYNC du tout.
;
;  Affichage : images, images IRREGULIERES (doit rester 0000), images
;  SANS VSYNC (12 interruptions de suite sans VSYNC), interruptions.
;  Bord vert = aucune anomalie, rouge = au moins une.
;
;  BASIC :  MEMORY &7FFF:LOAD"SPLITSNA.BIN",&8000:CALL &8000
; =====================================================================

        org #8000

sp_start:
        di
        ld sp,#9000
        call lib_init
        ld a,#C3                        ; IM 1 : JP sp_int en RAM #0038
        ld (#0038),a                    ; (ROM basse coupee par lib_init)
        ld hl,sp_int
        ld (#0039),hl
        im 1
        call lib_cls
        ld de,#0000
        call lib_locate
        ld hl,sp_m0
        call lib_prt
        ld de,#0200
        call lib_locate
        ld hl,sp_m1
        call lib_prt
        ld de,#0300
        call lib_locate
        ld hl,sp_m2
        call lib_prt
        ld de,#0400
        call lib_locate
        ld hl,sp_m3
        call lib_prt
        ld de,#0500
        call lib_locate
        ld hl,sp_m4
        call lib_prt
        ld de,#0900
        call lib_locate
        ld hl,sp_m5
        call lib_prt
        ld de,#1100
        call lib_locate
        ld hl,sp_m6
        call lib_prt
        ld hl,sp_vars                   ; RAZ des variables
        ld b,sp_vend-sp_vars
sp_z:   ld (hl),0
        inc hl
        djnz sp_z
        ld a,7
        ld (sp_idx),a                   ; pas encore en phase
        ; entree dans le decoupage : debut de la VSYNC (rangee 30 de l'image
        ; standard), puis attente de la fin de cette image (rangee 39 = ligne 0
        ; de la suivante) avant de passer a R4 = 12 (VCC doit rester <= R4)
        ld b,#F5
sp_w1:  in a,(c)
        rra
        jr c,sp_w1
sp_w2:  in a,(c)
        rra
        jr nc,sp_w2
        ld hl,72*64/7                   ; ~72 lignes : fin de l'image standard
sp_w3:  dec hl
        ld a,h
        or l
        jr nz,sp_w3
        ld hl,sp_cz0                    ; Z0 : R4 = 12, R6 = 8, R7 = 127, adresse
        call sp_crtc
        ld hl,150*64/7                  ; ~150 lignes : dans Z1
sp_w4:  dec hl
        ld a,h
        or l
        jr nz,sp_w4
        ld hl,sp_cz2                    ; R7 = 4 : VSYNC dans Z2
        call sp_crtc
        ld bc,#7F9E                     ; mode 2, ROM coupees, compteur d'interruptions a zero
        out (c),c
        ld a,1
        ld (lib_iff),a
        ei

sp_main:
        ld a,(sp_disp)                  ; affichage toutes les 25 images
        or a
        jr z,sp_main
        xor a
        ld (sp_disp),a
        ld de,#0218
        call lib_locate
        ld hl,(sp_frames)
        call lib_hex16
        ld de,#0318
        call lib_locate
        ld hl,(sp_irr)
        call lib_hex16
        ld de,#0418
        call lib_locate
        ld hl,(sp_novs)
        call lib_hex16
        ld de,#0518
        call lib_locate
        ld hl,(sp_ints)
        call lib_hex16
        ld hl,(sp_irr)
        ld de,(sp_novs)
        ld a,h
        or l
        or d
        or e
        ld a,#52                        ; vert
        jr z,sp_bd
        ld a,#4C                        ; rouge
sp_bd:  call lib_border
        jr sp_main

; HL = table (registre, valeur)... terminee par #FF
sp_crtc:
        ld a,(hl)
        cp #FF
        ret z
        ld b,#BC
        out (c),a
        inc hl
        ld a,(hl)
        inc b
        out (c),a
        inc hl
        jr sp_crtc

;---------------------------------------------------------------------
; INTERRUPTION : VSYNC lue en premier (comme Alcon), rang dans l'image
;---------------------------------------------------------------------
sp_int:
        push af
        push bc
        push hl
        ld b,#F5
        in a,(c)
        rra
        ld hl,(sp_ints)
        inc hl
        ld (sp_ints),hl
        jr nc,sp_nov
        ; VSYNC : rang 0 ; l'image precedente doit avoir eu 6 interruptions
        ld a,(sp_idx)
        cp 5
        jr z,sp_reg
        ld a,(sp_armed)                 ; (comptage apres 50 images)
        cp 50
        jr c,sp_reg
        ld hl,(sp_irr)
        inc hl
        ld (sp_irr),hl
sp_reg: xor a
        ld (sp_idx),a
        ld (sp_nvs),a
        ld hl,(sp_frames)
        inc hl
        ld (sp_frames),hl
        ld a,(sp_armed)
        cp 50
        jr nc,sp_ar
        inc a
        ld (sp_armed),a
sp_ar:  ld a,(sp_cnt)
        inc a
        ld (sp_cnt),a
        cp 25
        jr c,sp_r0
        xor a
        ld (sp_cnt),a
        inc a
        ld (sp_disp),a
sp_r0:  push de
        ld hl,sp_cz0r
        call sp_crtc
        pop de
        jr sp_out
sp_nov: ld hl,sp_idx
        inc (hl)
        ld a,(sp_nvs)                   ; interruptions sans VSYNC
        inc a
        ld (sp_nvs),a
        cp 12
        jr nz,sp_n1
        ld a,(sp_armed)
        cp 50
        jr c,sp_n1
        ld hl,(sp_novs)
        inc hl
        ld (sp_novs),hl
        xor a
        ld (sp_nvs),a
sp_n1:  ld a,(sp_idx)
        cp 3
        jr nz,sp_n2
        ld hl,sp_cz1
        call sp_crtc
        jr sp_out
sp_n2:  cp 5
        jr nz,sp_out
        ld hl,sp_cz2
        call sp_crtc
sp_out: pop hl
        pop bc
        pop af
        ei
        ret

; registres CRTC par zone
sp_cz0:  db 4,12, 6,8, 7,127, 12,#30, 13,#00, #FF     ; entree (initialisation)
sp_cz0r: db 7,127, 12,#30, 13,#00, #FF               ; rang 0 : Z0 sans VSYNC, rangees 0-7
sp_cz1:  db 12,#31, 13,#40, #FF                      ; rang 3 : Z1, rangees 8-15
sp_cz2:  db 7,4, 12,#32, 13,#80, #FF                 ; rang 5 : Z2, rangees 16-23, VSYNC

sp_m0:  db "SPLITSNA - ecran decoupe par interruptions (test SNA)",0
sp_m1:  db "Images ...............",0
sp_m2:  db "Images IRREGULIERES ..",0
sp_m3:  db "Images SANS VSYNC ....",0
sp_m4:  db "Interruptions ........",0
sp_m5:  db "Zone 1 (rangees 8-15) : adresse d'ecran posee au rang 3",0
sp_m6:  db "Zone 2 (rangees 16-23) : VSYNC, posee au rang 5",0

sp_vars:
sp_frames: dw 0
sp_irr:    dw 0
sp_novs:   dw 0
sp_ints:   dw 0
sp_idx:    db 0
sp_nvs:    db 0
sp_armed:  db 0
sp_cnt:    db 0
sp_disp:   db 0
sp_vend:

        include "cpclib.asm"
sp_fin:
        assert sp_fin < #8F00
        save "SPLITSNA.BIN",#8000,sp_fin-#8000,AMSDOS
