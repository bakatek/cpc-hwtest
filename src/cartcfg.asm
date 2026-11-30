; =====================================================================
;  CARTCFG - code execute depuis une cartouche pendant qu'il change la
;  configuration RAM (OUT &7Fxx) et la page de cartouche (OUT &DFxx) - RASM
;
;  Trouve avec Alcon (cartouche CPR) sur 6128 + PicoCPC (29/11/2026) : la
;  PicoCPC met la cartouche dans sa SRAM et la sert elle-meme. Chaque OUT de
;  configuration oblige la Pico a reprogrammer ses automates pendant que le
;  Z80 continue a lire ses instructions dans la cartouche : redemarrages de
;  l'intro, son en boucle, opcodes faux au hasard.
;
;  Le test EST une cartouche (CARTCFG.CPR, 2 pages de 16 Ko) :
;   page 0 (ROM basse) : demarrage, copie du programme en #8000 (RAM)
;   page 1 (&DF #81, vue en #C000) : la routine de test, executee la
;   (ROM haute active, ROM basse coupee : mode #86)
;  La meme routine est copiee en RAM (#0800) et executee d'abord depuis la
;  RAM : c'est la reference. Puis depuis la cartouche : les 1024 resultats
;  doivent etre identiques (chaque resultat depend de tous les precedents).
;
;  La routine fait 4 x 256 tours ; au tour e, configuration
;  #C0 + (e and 7) + 8 x banque (banque = (e / 8) and masque, banques
;  detectees au depart), C2 remplacee par C6 (C2 remappe aussi #0000-#3FFF,
;  ou sont la pile et les tables) :
;   - OUT &7F,cfg (variantes 1, 3, 7)
;   - lecture IMMEDIATE de #7F00+e (quart #4000 : base ou extension selon cfg)
;   - calculs a operandes immediats (octets lus dans la cartouche)
;   - OUT &DF,#81 (meme page : variantes 2, 3, 7)
;   - variante 7 : en C1 / C3, ecriture en #FF00+e. Sous la ROM haute, elle
;     va dans la page 7 de l'extension (cas « mix » de la PicoCPC : meme quart
;     pour la cartouche en lecture et l'extension en ecriture), relue plus
;     tard en C7 par #7F00+e.
;  Variantes : 1 = OUT &7F seul, 2 = OUT &DF seul (lecture de base depuis la
;  cartouche), 3 = les deux, 7 = les deux + ecritures C1/C3.
;
;  Pile, variables et tables en #0000-#3FFF (jamais remappe par &7Fxx).
;  Interruptions coupees.
; =====================================================================

VERSION equ 1
FONT    equ #3800           ; fonte en ROM basse (page 0), lue par cpclib
RXRAM   equ #0800           ; copie de la routine en RAM (reference)
REF     equ #1000           ; 1024 resultats de reference
RESU     equ #1400           ; 1024 resultats depuis la cartouche
VARS    equ #3000
v_bmask equ VARS            ; masque des banques (0, 1, 3, 7)
v_nb    equ VARS+1          ; banques detectees
v_pass  equ VARS+2          ; 2 o
v_err   equ VARS+4          ; 4 x 2 o : erreurs par variante (1, 2, 3, 7)
v_crash equ VARS+12         ; 4 x 2 o : plantages (non utilise, place)
v_last  equ VARS+20         ; derniere erreur : variante, index (2), attendu, lu
v_var   equ VARS+26
v_dfv   equ VARS+27         ; valeur &DF de la page executee (#81 ou #9F)
v_src   equ VARS+28         ; 0 = page 1, 1 = page 31
v_err2  equ VARS+32         ; 4 x 2 o : erreurs depuis la page 31
v_first equ VARS+40         ; 1re erreur (comme v_last, jamais ecrasee) ; VARS+45 = 1 si prise
V_LEN   equ 48
STACK   equ #3F00

        buildcpr "CARTCFG.CPR"

; =====================================================================
; PAGE 0 : demarrage (ROM basse en #0000)
; =====================================================================
        bank 0
        org #0000
        di
        jp boot
        ds #10-$,#FF
        db "CARTCFG",0,VERSION
        ds #40-$,#FF
boot:   di
        ld bc,#7F8A              ; mode 2, ROM basse ON, ROM haute OFF
        out (c),c
        ld bc,#7FC0
        out (c),c
        ld hl,prog_src           ; programme -> #8000 (lecture ROM, ecriture RAM)
        ld de,#8000
        ld bc,prog_end-prog_start
        ldir
        ld hl,rx_src             ; routine de reference -> #0800 (sous la ROM basse :
        ld de,RXRAM              ; ecriture en RAM)
        ld bc,rx_end-rx_start
        ldir
        jp #8000

rx_src:
        ; routine relogeable (JR seulement) : meme code ici et en page 1
macro RXCODE,s
        ld ixl,a                 ; variante
        ld ixh,4                 ; 4 x 256 tours
        ld de,0                  ; D = resultat cumule, E = tour
rxlp{s}:  ld a,e
        and 7
        cp 2
        jr nz,rx0{s}
        ld a,6                   ; pas de C2 : elle remappe aussi #0000 (pile, tables)
rx0{s}:  ld c,a                   ; config RAM 0,1,6,3,4,5,6,7
        ld a,e
        rrca
        rrca
        rrca
        ld hl,v_bmask
        and (hl)                 ; banque
        rlca
        rlca
        rlca
        or c
        or #C0
        ld c,a
        ld a,ixl
        rrca
        jr nc,rx1{s}
        ld b,#7F
        out (c),c                ; OUT &7F,cfg
rx1{s}:   ld h,#7F
        ld l,e
        ld a,(hl)                ; lecture immediate du quart #4000
        ld b,a
        ld a,e
        and 7
        cp 7
        jr nz,rx4{s}
        ld a,l                   ; C7 : relit aussi les octets ecrits en C1 (e-6) et C3 (e-4)
        xor 6                    ; dans la page 7 (variante 7, sous la ROM haute)
        ld l,a
        ld a,(hl)
        add a,b
        ld b,a
        ld a,l
        xor 2
        ld l,a
        ld a,(hl)
        xor b
        ld b,a
rx4{s}:  ld a,b
        add a,d
        rlca
        xor e
        ld d,a
        ld a,ixl
        and 2
        jr z,rx2{s}
        ld a,(v_dfv)
        ld c,a
        ld b,#DF
        out (c),c                ; OUT &DF (page inchangee)
rx2{s}:   ld a,d
        add a,#5A
        rrca
        adc a,e
        xor #C3
        sub #17
        ld d,a
        ld a,ixl
        and 4
        jr z,rx3{s}
        ld a,e
        and 5
        cp 1                     ; C1 ou C3
        jr nz,rx3{s}
        ld h,#FF
        ld l,e
        ld (hl),d                ; sous la ROM haute -> page 7 de l'extension
rx3{s}:   ld (iy+0),d
        inc iy
        inc e
        jr nz,rxlp{s}
        dec ixh
        jr nz,rxlp{s}
        ld bc,#7FC0
        out (c),c
        ret
mend
rx_start:
        RXCODE 0
rx_end:

prog_src:
; ---------------------------------------------------------------------
; programme principal, execute en RAM (#8000), ROM basse coupee
; ---------------------------------------------------------------------
        org #8000,prog_src
prog_start:
        di
        ld bc,#7F8E              ; ROM basse et haute OFF
        out (c),c
        ld sp,STACK
        ld bc,#F782              ; PPI
        out (c),c
        ld bc,#F600
        out (c),c
        ld hl,crtc               ; CRTC : valeurs standard, ecran en #C000
        ld bc,#BC00
ini1:   out (c),c
        ld a,(hl)
        inc b
        out (c),a
        dec b
        inc hl
        inc c
        ld a,c
        cp 16
        jr nz,ini1
        call lib_silence
        call lib_init
        ld a,#54
        call lib_border
        call lib_cls
        ld hl,VARS
        ld de,VARS+1
        ld bc,V_LEN-1
        ld (hl),0
        ldir
        call detect
        call screen

main:   xor a
        call source
        ld a,1
        call source
        ld hl,(v_pass)
        inc hl
        ld (v_pass),hl
        call show
        ld hl,v_err              ; bord vert si aucune erreur, rouge sinon
        ld b,16
        xor a
mn1:    or (hl)
        inc hl
        djnz mn1
        ld a,#56
        jr z,mn2
        ld a,#4C
mn2:    call lib_border
        jr main

; ---------------------------------------------------------------------
; banques de l'extension : signature en #4000 (C4 + 8 x b), b = 0..7
; ---------------------------------------------------------------------
detect: ld b,#7F                 ; signatures de 7 a 0 : sur un 6128 sans extension,
        ld e,7                   ; les banques 1-7 sont des miroirs de la banque 0
dt1:    ld a,e
        rlca
        rlca
        rlca
        or #C4
        ld c,a
        out (c),c
        ld a,e
        ld (#4000),a
        cpl
        ld (#4001),a
        dec e
        jp p,dt1
        ld e,0
dt2:    ld a,e
        rlca
        rlca
        rlca
        or #C4
        ld c,a
        out (c),c
        ld a,(#4000)
        cp e
        jr nz,dt3
        ld a,(#4001)
        cpl
        cp e
        jr nz,dt3
        inc e
        ld a,e
        cp 8
        jr nz,dt2
dt3:    ld c,#C0
        out (c),c
        ld a,e
        ld (v_nb),a
        ld b,0                   ; masque = plus grande puissance de 2 <= nb, moins 1
        cp 2
        jr c,dt4
        ld b,1
        cp 4
        jr c,dt4
        ld b,3
        cp 8
        jr c,dt4
        ld b,7
dt4:    ld a,b
        ld (v_bmask),a
        ret

; ---------------------------------------------------------------------
; remplit #7F00-#7FFF de la page de base 1 et des pages 4-7 des banques
; ---------------------------------------------------------------------
fill:   ld b,#7F
        ld c,#C0
        out (c),c
        ld d,#E1
        call fill1
        ld a,(v_bmask)
        ld e,a                   ; banque
fl1:    ld a,e
        rlca
        rlca
        rlca
        or #C4
        ld c,a
        ld d,4
fl2:    out (c),c
        ld a,d
        xor e
        rrca
        rrca
        rrca
        rrca
        xor #3C
        xor d
        push de
        ld d,a
        call fill1
        pop de
        inc c
        inc d
        ld a,d
        cp 8
        jr nz,fl2
        dec e
        jp p,fl1
        ld c,#C0
        out (c),c
        ret
fill1:  ld hl,#7F00              ; D = graine
fi1:    ld a,l
        xor d
        add a,l
        ld (hl),a
        inc l
        jr nz,fi1
        ret

; ---------------------------------------------------------------------
; une variante (A) : reference en RAM puis cartouche, comparaison
; ---------------------------------------------------------------------
source: ld (v_src),a              ; 0 : page 1 (#81), 1 : page 31 (#9F)
        or a
        ld a,#81
        jr z,so1
        ld a,#9F
so1:    ld (v_dfv),a
        ld a,1
        call variant
        ld a,2
        call variant
        ld a,3
        call variant
        ld a,7
        jp variant

variant:
        ld (v_var),a
        call running
        call fill
        call seldf
        ld bc,#7F86              ; mode 2, ROM basse OFF, ROM haute ON
        out (c),c
        ld iy,REF
        ld a,(v_var)
        call RXRAM
        call fill
        call seldf
        ld bc,#7F86
        out (c),c
        ld iy,RESU
        ld a,(v_var)
        call #C000               ; DEPUIS LA CARTOUCHE
        ld bc,#7F8E
        out (c),c
        ld hl,REF                ; comparaison
        ld de,RESU
        ld bc,1024
vc1:    ld a,(de)
        cp (hl)
        jr nz,vc_err
        inc hl
        inc de
        dec bc
        ld a,b
        or c
        jr nz,vc1
        ret
vc_err: ld (v_last+4),a          ; lu
        ld a,(hl)
        ld (v_last+3),a          ; attendu
        ld bc,REF
        or a
        sbc hl,bc
        ld (v_last+1),hl         ; index (tour)
        ld a,(v_var)
        ld b,a
        ld a,(v_src)
        rrca
        or b                     ; bit 7 = page 31
        ld (v_last),a
        ld a,(v_first+5)
        or a
        jr nz,ve1
        inc a
        ld (v_first+5),a
        ld hl,v_last
        ld de,v_first
        ld bc,5
        ldir
ve1:    call vslot               ; HL = compteur de la variante
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc de
        ld (hl),d
        dec hl
        ld (hl),e
        ret
seldf:  ld a,(v_dfv)
        ld c,a
        ld b,#DF
        out (c),c
        ret
vslot:  ld a,(v_var)             ; 1,2,3,7 -> 0,1,2,3
        cp 7
        jr nz,vs1
        ld a,4
vs1:    dec a
        add a,a
        ld l,a
        ld h,0
        ld bc,v_err
        ld a,(v_src)
        or a
        jr z,vs2
        ld bc,v_err2
vs2:    add hl,bc
        ret

; ---------------------------------------------------------------------
; affichage
; ---------------------------------------------------------------------
screen: ld de,#0000
        call lib_locate
        ld hl,m_title
        call lib_prt
        ld de,#0200
        call lib_locate
        ld hl,m_banks
        call lib_prt
        ld a,(v_nb)
        call lib_hexn
        ld hl,m_used
        call lib_prt
        ld a,(v_bmask)
        inc a
        call lib_hexn
        ld a,(v_nb)
        or a
        jr nz,sc1
        ld de,#0300
        call lib_locate
        ld hl,m_noext
        call lib_prt
sc1:    ld de,#0500
        call lib_locate
        ld hl,m_head
        call lib_prt
        ld de,#0600
        call lib_locate
        ld hl,m_v1
        call lib_prt
        ld de,#0700
        call lib_locate
        ld hl,m_v2
        call lib_prt
        ld de,#0800
        call lib_locate
        ld hl,m_v3
        call lib_prt
        ld de,#0900
        call lib_locate
        ld hl,m_v7
        call lib_prt
        jr show

show:   ld de,#0630
        ld hl,v_err
        call shcol
        ld de,#063C
        ld hl,v_err2
        call shcol
        jr sh2
shcol:  ld b,4
sh1:    push bc
        push de
        push hl
        call lib_locate
        pop hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        push hl
        ex de,hl
        call lib_hex16
        pop hl
        pop de
        inc d
        pop bc
        djnz sh1
        ret
sh2:    ld de,#0B00
        call lib_locate
        ld hl,m_pass
        call lib_prt
        ld hl,(v_pass)
        call lib_hex16
        ld de,#0C00
        call lib_locate
        ld hl,m_last
        call lib_prt
        ld a,(v_last)
        call lib_hex8
        ld hl,m_idx
        call lib_prt
        ld hl,(v_last+1)
        call lib_hex16
        ld hl,m_exp
        call lib_prt
        ld a,(v_last+3)
        call lib_hex8
        ld hl,m_got
        call lib_prt
        ld a,(v_last+4)
        call lib_hex8
        ld de,#0D00
        call lib_locate
        ld hl,m_cfg
        call lib_prt
        ld hl,(v_last+1)         ; config du tour fautif
        ld a,l
        and 7
        cp 2
        jr nz,shc1
        ld a,6
shc1:   ld c,a
        ld a,l
        rrca
        rrca
        rrca
        ld hl,v_bmask
        and (hl)
        rlca
        rlca
        rlca
        or c
        or #C0
        call lib_hex8
        ret

running:                         ; ligne EN COURS : reste a l'ecran si la machine plante
        ld de,#0F00
        call lib_locate
        ld hl,m_run
        call lib_prt
        ld a,(v_var)
        call lib_hexn
        ld hl,m_rpg
        call lib_prt
        ld a,(v_dfv)
        call lib_hex8
        ret

crtc:   db 63,40,46,#8E,38,0,25,30,0,7,0,0,#30,0,0,0
m_title: db "CARTCFG V1 - CODE EN CARTOUCHE + OUT &7F / &DF (PICOCPC)",0
m_banks: db "BANQUES D'EXTENSION DETECTEES : ",0
m_used:  db "   TESTEES : ",0
m_noext: db "PAS DE C4-C7 : 6128 OU EXTENSION NECESSAIRE",0
m_head:  db "VARIANTE                                    PAGE 1 (&81)  PAGE 31 (&9F)",0
m_v1:    db "1 OUT &7F (TOUTES CONFIGS) + LECTURE &4000",0
m_v2:    db "2 OUT &DF SEUL (FETCH DE BASE)",0
m_v3:    db "3 OUT &7F + OUT &DF",0
m_v7:    db "7 COMME 3 + ECRITURES C1/C3 SOUS LA ROM",0
m_pass:  db "PASSES : ",0
m_last:  db "DERNIERE ERREUR : VARIANTE (+&80 = PAGE 31) &",0
m_idx:   db " TOUR &",0
m_exp:   db " ATTENDU &",0
m_got:   db " LU &",0
m_cfg:   db "CONFIGURATION DE CE TOUR : &",0
m_run:   db "EN COURS : VARIANTE ",0
m_rpg:   db " PAGE &DF &",0

        include "cpclib.asm"
prog_end:
        org prog_src+prog_end-prog_start
        assert $ <= FONT+#100

        org FONT+#100
        include "cartfont.asm"

; =====================================================================
; PAGES 1 a 31 : la routine en #C000 (ROM haute, &DF #80+p), puis des donnees
; variees (les pages vides ne sont pas chargees : la PicoCPC garde les
; premieres pages dans sa RAM, met les dernieres dans sa SRAM)
; =====================================================================
        repeat 31,pp
        bank pp
        org #C000
        RXCODE {pp}
        tg=pp*#3B
        repeat #10000-$
        tg=(tg*5+#1D)&#FF
        db tg
        rend
        rend
