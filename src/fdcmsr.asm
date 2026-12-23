; =====================================================================
;  FDCMSR - releve du registre d'etat principal (MSR, &FB7E) du uPD765
;  tout CPC avec lecteur - RASM - disquette FDCMSR.DSK
;
;  Pour chaque commande, suite des valeurs vues entre le dernier octet de
;  la commande et la phase de resultat, avec leur duree en passages d'une
;  boucle de 12 us (hexa). But : comparer un lecteur emule (PicoCPC) a une
;  reference (AceDL, vrai lecteur). Origine (12/2026) : Open Tower Defense
;  verifie que l'etat passe par &10, &70, &10 puis &D0 pendant un READ ID.
;
;   I  READ ID, 4 fois de suite          R  READ DATA, 1 secteur (avant et
;   N  READ DATA, secteur absent            apres les donnees)
;   T  SENSE DRIVE STATUS                S  SEEK vers la piste voisine
;   U  READ ID sur piste non formatee    C  etat apres chaque octet de
;   Z  etat apres chaque octet de           commande (READ ID)
;      resultat (READ ID)
;
;  BASIC :  RUN"FDCMSR"
; =====================================================================
TXT     equ #BB5A
PILE    equ #7F00               ; releves empiles vers le bas
RELEV   equ #9000               ; resultats : lettre, n, (valeur, compte) x n

        org #8000
debut:  ld a,2
        call #BC0E
        di
        ld (sauve+1),sp
        ld ix,RELEV
        ld bc,#FA7E
        ld a,1
        out (c),a               ; moteur
        ld de,1500
        call pause
        ld a,5
        call seek
        ld a,'I'
        ld b,4
.id:    push bc
        push af
        ld hl,c_id
        call commande
        pop af
        push af
        call releve
        call resultat
        pop af
        pop bc
        djnz .id
        ld hl,c_lec
        call commande
        ld a,'R'
        call releve
        call donnees
        ld a,'r'
        call releve
        call resultat
        ld hl,c_abs
        call commande
        ld a,'N'
        call releve
        call resultat
        ld hl,c_sds
        call commande
        ld a,'T'
        call releve
        call resultat
        call etats_c
        call etats_z
        ld a,41
        call seek
        ld hl,c_id
        call commande
        ld a,'U'
        call releve
        call resultat
        ld hl,c_seek5           ; SEEK : D0 (lecteur occupe) jusqu'au SENSE INT
        call commande
        ld a,'S'
        call releve
        ld de,300
        call pause
        ld hl,c_sis
        call commande
        ld a,'s'
        call releve
        call resultat
        ld (ix+0),0
        ld bc,#FA7E
        xor a
        out (c),a
sauve:  ld sp,0
        ei
; --- affichage
        ld ix,RELEV
.lig:   ld a,(ix+0)
        inc ix
        or a
        jr z,.fin
        call TXT
        ld b,(ix+0)
        inc ix
.val:   ld a,' '
        call TXT
        ld a,(ix+0)
        call hexa
        ld a,':'
        call TXT
        ld a,(ix+2)
        call hexa
        ld a,(ix+1)
        call hexa
        ld de,3
        add ix,de
        djnz .val
        ld a,13
        call TXT
        ld a,10
        call TXT
        jr .lig
.fin:   ld hl,t_fin
.tf:    ld a,(hl)
        inc hl
        or a
        jr z,.stop
        call TXT
        jr .tf
.stop:  jr .stop

; --- releve : A = lettre. Compte les lectures de chaque valeur jusqu'a RQM = 1
releve: ld (ix+0),a
        ld (.rsp+1),sp
        ld sp,PILE
        ld bc,#FB7E
        in e,(c)
        ld a,e
        ld hl,1
        rla
        jr c,.der
.b:     in a,(c)                ; 4
        cp e                    ; 1
        jr nz,.ch               ; 2
        inc hl                  ; 2
        jp .b                   ; 3 = 12 us
.ch:    push hl
        push de
        ld e,a
        ld hl,1
        rla
        jr nc,.b
.der:   push hl
        push de
.rsp:   ld sp,0
        ld hl,PILE              ; relit dans l'ordre
        ld iy,PILE
        ld c,0
        push ix
        pop de
        inc de
        inc de                  ; DE = 1er triplet
.cop:   ld a,(iy-4)             ; E
        ld (de),a
        inc de
        ld l,a
        ld a,(iy-2)
        ld (de),a
        inc de
        ld a,(iy-1)
        ld (de),a
        inc de
        inc c
        push de
        ld de,-4
        add iy,de
        pop de
        ld a,c
        cp 24                   ; au plus 24 valeurs
        jr z,.cf
        ld a,l
        rla
        jr nc,.cop
.cf:    ld (ix+1),c
        push de
        pop ix
        ret

; --- lit et oublie les donnees jusqu'a la fin de l'execution
donnees: ld bc,#FB7E
.a:     in a,(c)
        jp p,.a
        and #20
        ret z
        inc c
        in a,(c)
        dec c
        in a,(c)                ; bit EXM a 0 : c'etait le dernier octet
        and #20
        jr nz,.a
        ret

; --- etat juste apres chaque octet de commande puis de resultat (READ ID)
etats_c: ld (ix+0),'C'
        ld (ix+1),2
        ld bc,#FB7E
        call pret
        inc c
        ld a,#4A
        out (c),a
        dec c
        in a,(c)
        ld (ix+2),a
        call pret
        inc c
        xor a
        out (c),a
        dec c
        in a,(c)
        ld (ix+5),a
        ld (ix+3),0
        ld (ix+4),0
        ld (ix+6),0
        ld (ix+7),0
        ld de,8
        add ix,de
        ret
etats_z: ld (ix+0),'Z'
        ld (ix+1),7
        inc ix
        inc ix
        ld d,7
.z:     ld bc,#FB7E
        call pret
        inc c
        in e,(c)
        dec c
        in a,(c)
        ld (ix+0),a
        ld (ix+1),e             ; octet de resultat dans le compte
        ld (ix+2),0
        inc ix
        inc ix
        inc ix
        dec d
        jr nz,.z
        ret

pret:   in a,(c)
        jp p,pret
        ret
; --- HL = longueur, octets
commande: ld bc,#FB7E
        ld e,(hl)
        inc hl
.o:     call pret
        inc c
        ld a,(hl)
        inc hl
        out (c),a
        dec c
        dec e
        jr nz,.o
        ret
resultat: ld bc,#FB7E
.r:     ld a,8
.p:     dec a
        jr nz,.p                ; laisse le 765 tomber CB
        in a,(c)
        jp p,.r
        and #40
        ret z
        inc c
        in a,(c)
        dec c
        jr .r
; --- A = piste
seek:   ld (c_seek+3),a
        ld hl,c_seek
        call commande
        ld de,900
        call pause
        ld hl,c_sis
        call commande
        jp resultat
; --- DE ms
pause:  ld b,249
.p:     djnz .p
        dec de
        ld a,d
        or e
        jr nz,pause
        ret
hexa:   push af
        rrca
        rrca
        rrca
        rrca
        call .h
        pop af
.h:     and 15
        cp 10
        sbc a,#69
        daa
        jp TXT

c_id:   db 2,#4A,0
c_lec:  db 9,#46,0,5,0,#C1,2,#C1,#2A,#FF
c_abs:  db 9,#46,0,5,0,#77,2,#77,#2A,#FF
c_sds:  db 2,#04,0
c_seek: db 3,#0F,0,0
c_seek5: db 3,#0F,0,40
c_sis:  db 1,#08
t_fin:  db 'FIN',13,10,0
fin:
        save 'FDCMSR.BIN',debut,fin-debut,DSK,'build/FDCMSR.DSK'
