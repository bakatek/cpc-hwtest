; DEBUG.ROM : diagnostic d'un CPC qui ne demarre pas, servi par la PicoCPC en ROM basse
; (fichier 0:/Debug.bug sur la carte SD). Ecrit pour le PicoCPC FW rebuild.
;
; Phase A, depuis la ROM, sans RAM ni pile : couleurs (fond bleu, cadre gris), CRTC standard,
;   test de la RAM &4000-&FFFF (motif tire de l'adresse, puis son complement). Cadre vert si
;   la RAM est bonne, rouge sinon (et on s'arrete : on ne peut plus rien executer en RAM).
; Phase B, recopiee en &8000 (pile en &BF00) : RAM &0000-&3FFF (ROM basse coupee), banques
;   &C4-&C7 du 6128, puis les ROM du CPC : la PicoCPC cesse de servir sa ROM basse (&E2),
;   somme de l'OS interne, police copiee, BASIC (ROM 0), ROM 7 ; la PicoCPC la sert de nouveau
;   (&E3). Enfin le clavier : les touches appuyees sont nommees.
; Chaque resultat part vers la PicoCPC par le canal &FBF2 (code &E1, longueur, octets). Elle
; l'ecrit dans 0:/DEBUG.TXT et renvoie une ligne de texte en &3000 (dans cette ROM, servie
; depuis sa RAM), que le programme affiche : 1er octet = couleur (1 blanc, 2 rouge, 3 vert).
;
; Rapports (&E1) :  1 debut
;   2 bloc RAM [&40 ou &00, bits faux, adresse fautive H, L, attendu, lu]
;   3 banque   [config &C4-&C7, bits faux, presente 0/1]
;   4 ROM      [0 OS interne, 1 BASIC, 7 ROM 7, somme L, somme H, ou-exclusif tournant]
;   5 clavier  [10 lignes]   6 fin des tests

CMDP    equ #FBF2
FONT    equ #B000                ; police (caracteres 0-&7F), recopiee de cette ROM
LINE    equ #BE00                ; tampon d'une ligne
VROW    equ #BF80                ; ligne d'ecran courante
VKEY    equ #BF81                ; dernier etat du clavier (10 octets)
STK     equ #BF00

; envoi d'un octet (A) a la PicoCPC, sans pile : attend qu'elle l'ait lu
macro PUTA
        ld bc,CMDP
        out (c),a
@w:     in a,(c)
        cp 1
        jr z,@w
mend

        org 0
        di
        im 1
        jp start

        org #38
        ei
        ret

start:  ld bc,#7F00              ; encre 0 : bleu
        out (c),c
        ld a,#44
        out (c),a
        ld bc,#7F01              ; encre 1 : blanc
        out (c),c
        ld a,#4B
        out (c),a
        ld bc,#7F02              ; encre 2 : rouge vif
        out (c),c
        ld a,#4C
        out (c),a
        ld bc,#7F03              ; encre 3 : vert vif
        out (c),c
        ld a,#52
        out (c),a
        ld bc,#7F10              ; cadre : gris (tests en cours)
        out (c),c
        ld a,#40
        out (c),a
        ld bc,#7F89              ; mode 1, ROM basse oui, ROM haute non
        out (c),c
        ld bc,#7FC0              ; RAM : configuration normale
        out (c),c
        ld hl,crtc               ; CRTC : ecran standard en &C000
        ld e,0
cr:     ld b,#BC
        out (c),e
        ld a,(hl)
        ld b,#BD
        out (c),a
        inc hl
        inc e
        ld a,e
        cp 14
        jr nz,cr
        ld bc,#F782              ; PPI : A sortie, B entree, C sortie
        out (c),c
        ld bc,#F600
        out (c),c

        ld a,#E1                 ; rapport 1 : debut
        PUTA
        ld a,1
        PUTA
        ld a,1
        PUTA

; --- RAM &4000-&FFFF, sans pile : D = motif (0 puis &FF), E = bits faux, IX = 1re adresse
;     fautive, IYL = attendu, IYH = lu
        ld e,0
        ld ix,0
        ld d,0
ra_pass:
        ld hl,#4000
ra_w:   ld a,l
        xor h
        xor d
        ld (hl),a
        inc hl
        ld a,h
        or a
        jr nz,ra_w
        ld hl,#4000
ra_r:   ld a,l
        xor h
        xor d
        ld c,a
        ld a,(hl)
        xor c
        jr z,ra_ok
        ld b,a
        or e
        ld e,a
        ld a,ixh
        or ixl
        jr nz,ra_ok
        ld a,h
        ld ixh,a
        ld a,l
        ld ixl,a
        ld iyl,c
        ld a,(hl)
        ld iyh,a
ra_ok:  inc hl
        ld a,h
        or a
        jr nz,ra_r
        ld a,d
        cpl
        ld d,a
        or a
        jr nz,ra_pass            ; motif &FF ensuite, puis fin (retour a 0)

        ld a,#E1                 ; rapport 2 : bloc &4000
        PUTA
        ld a,7
        PUTA
        ld a,2
        PUTA
        ld a,#40
        PUTA
        ld a,e
        PUTA
        ld a,ixh
        PUTA
        ld a,ixl
        PUTA
        ld a,iyl
        PUTA
        ld a,iyh
        PUTA

        ld a,e
        or a
        jr z,ram_ok
        ld bc,#7F10              ; RAM fautive : cadre rouge, plus rien a faire
        out (c),c
        ld a,#4C
        out (c),a
        ld a,#E1
        PUTA
        ld a,1
        PUTA
        ld a,6
        PUTA
dead:   jr dead

ram_ok: ld bc,#7F10              ; cadre vert
        out (c),c
        ld a,#52
        out (c),a
        ld hl,phb_rom            ; phase B en RAM
        ld de,#8000
        ld bc,phb_end-phb
        ldir
        ld sp,STK
        jp #8000

crtc:   defb 63,40,46,#8E,38,0,25,30,0,7,0,0,#30,0

; ===================================================================== phase B (en &8000)
phb_rom:
        org #8000,$
phb:    ld hl,#3800              ; police (la notre, dans cette ROM : ne depend pas de l'OS)
        ld de,FONT
        ld bc,#400
        ldir
        xor a
        ld (VROW),a
        ld hl,#C000              ; ecran efface (fond bleu)
        ld de,#C001
        ld bc,#3FFF
        ld (hl),0
        ldir
        ld hl,t_title
        call puts_local
        call show                ; resultat de la RAM &4000-&FFFF (derniere reponse)

; RAM &0000-&3FFF : ROM basse coupee pour la lecture
        ld bc,#7F8D
        out (c),c
        ld hl,0
        ld de,#4000
        call ramtest
        ld (rb+2),a              ; bits faux
        ld a,h
        ld (rb+3),a              ; adresse fautive H, L
        ld a,l
        ld (rb+4),a
        ld a,c
        ld (rb+5),a              ; attendu
        ld a,b
        ld (rb+6),a              ; lu
        ld bc,#7F89
        out (c),c
        xor a
        ld (rb+1),a              ; bloc &0000
        ld a,2
        ld (rb),a
        ld b,7
        call report
        call show

; banques du 6128 : &C4-&C7 en &4000 (presence : marque ecrite en &4000)
        ld a,#C4
bk:     ld (bk_c),a
        ld bc,#7FC0
        out (c),c
        ld a,#5A
        ld (#4000),a
        ld a,(bk_c)
        ld c,a
        ld b,#7F
        out (c),c
        ld a,#A5
        ld (#4000),a
        ld bc,#7FC0
        out (c),c
        ld a,(#4000)
        cp #5A                   ; intacte : la banque existe
        ld a,0
        jr nz,bk_no
        inc a
bk_no:  ld (rb+3),a
        ld a,(bk_c)
        ld c,a
        ld b,#7F
        out (c),c
        ld hl,#4000
        ld de,#8000
        call ramtest
        ld bc,#7FC0
        out (c),c
        ld (rb+2),a
        ld a,(bk_c)
        ld (rb+1),a
        ld a,3
        ld (rb),a
        ld b,4
        call report
        call show
        ld a,(bk_c)
        inc a
        cp #C8
        jr nz,bk

; ROM du CPC : la PicoCPC laisse passer les ROM internes
        ld a,#E2
        call putb
        ld bc,#7F89              ; la nouvelle carte de la PicoCPC s'applique a l'OUT suivant du Gate Array
        out (c),c
        ld hl,0                  ; OS interne
        ld a,0
        call romsum
        ld bc,#7F81              ; ROM haute oui
        out (c),c
        ld bc,#DF00              ; ROM 0 : BASIC
        out (c),c
        ld hl,#C000
        ld a,1
        call romsum
        ld bc,#DF07              ; ROM 7
        out (c),c
        ld hl,#C000
        ld a,7
        call romsum
        ld bc,#DF00
        out (c),c
        ld bc,#7F89
        out (c),c
        ld a,#E3                 ; la PicoCPC sert de nouveau cette ROM
        call putb
        ld bc,#7F89
        out (c),c
        ld hl,romres             ; les 3 rapports, maintenant que la reponse est lisible
        ld b,3
rres:   push bc
        push hl
        ld de,rb
        ld bc,6
        ldir
        ld b,6
        call report
        call show
        pop hl
        ld bc,6
        add hl,bc
        pop bc
        djnz rres

        ld a,6                   ; fin des tests
        ld (rb),a
        ld b,1
        call report
        call show

; clavier : touches appuyees nommees par la PicoCPC
        ld hl,VKEY
        ld b,10
kc:     ld (hl),#FF
        inc hl
        djnz kc
kloop:  ld hl,rb+1
        ld d,#40
kr:     call rowrd
        ld (hl),a
        inc hl
        inc d
        ld a,d
        cp #4A
        jr nz,kr
        ld hl,rb+1
        ld de,VKEY
        ld b,10
kcmp:   ld a,(de)
        cp (hl)
        jr nz,kchg
        inc hl
        inc de
        djnz kcmp
        jr kloop
kchg:   ld hl,rb+1
        ld de,VKEY
        ld bc,10
        ldir
        ld a,5
        ld (rb),a
        ld b,11
        call report
        ld a,22                  ; ligne fixe en bas
        ld (VROW),a
        call show
        ld a,22
        ld (VROW),a
        jr kloop

; ---- ramtest : HL debut, DE fin (exclue, 0 = &10000) ; motif tire de l'adresse puis son
;      complement. Retour : A bits faux, HL 1re adresse fautive, C attendu, B lu.
ramtest:
        ld (rt_beg),hl
        ld (rt_end),de
        xor a
        ld (rt_err),a
        ld (rt_pat),a
        ld hl,0
        ld (rt_bad),hl
rt_pass:
        ld hl,(rt_beg)
rt_w:   ld a,(rt_pat)
        xor l
        xor h
        ld (hl),a
        inc hl
        ld a,(rt_end+1)
        cp h
        jr nz,rt_w
        ld hl,(rt_beg)
rt_r:   ld a,(rt_pat)
        xor l
        xor h
        ld c,a
        ld a,(hl)
        xor c
        jr z,rt_ok
        ld b,a
        ld a,(rt_err)
        or b
        ld (rt_err),a
        ld a,(rt_got+1)          ; deja une adresse ?
        or a
        jr nz,rt_ok
        ld a,1
        ld (rt_got+1),a
        ld (rt_bad),hl
        ld a,c
        ld (rt_got),a
        ld a,(hl)
        ld (rt_got+2),a
rt_ok:  inc hl
        ld a,(rt_end+1)
        cp h
        jr nz,rt_r
        ld a,(rt_pat)
        cpl
        ld (rt_pat),a
        or a
        jr nz,rt_pass
        ld hl,(rt_bad)
        ld a,(rt_got)
        ld c,a
        ld a,(rt_got+2)
        ld b,a
        xor a
        ld (rt_got+1),a
        ld a,(rt_err)
        ret

; ---- romsum : HL debut (16 Ko), A = numero ; rapport range dans romres
romsum: push af
        ld de,0                  ; somme
        ld c,0                   ; ou-exclusif tournant
        ld b,0
rs:     ld a,(hl)
        add a,e
        ld e,a
        jr nc,rs1
        inc d
rs1:    ld a,c
        rlca
        xor (hl)
        ld c,a
        inc hl
        ld a,l
        or a
        jr nz,rs
        ld a,h
        and #3F
        jr nz,rs
        pop af
        push hl
        ld hl,romres_p
        ld b,(hl)
        inc hl
        ld h,(hl)
        ld l,b
        ld (hl),4
        inc hl
        ld (hl),a
        inc hl
        ld (hl),e
        inc hl
        ld (hl),d
        inc hl
        ld (hl),c
        inc hl
        ld (hl),0
        inc hl
        ld (romres_p),hl
        pop hl
        ret

; ---- report : rb[0..B-1] vers la PicoCPC (&E1, longueur, octets)
report: ld a,#E1
        call putb
        ld a,b
        call putb
        ld hl,rb
rp:     ld a,(hl)
        push bc
        call putb
        pop bc
        inc hl
        djnz rp
        ret

putb:   push bc
        ld bc,CMDP
        out (c),a
pw:     in a,(c)
        cp 1
        jr z,pw
        pop bc
        ret

; ---- rowrd : D = &40 + ligne -> A
rowrd:  push bc
        ld bc,#F40E
        out (c),c
        ld bc,#F6C0
        out (c),c
        ld bc,#F600
        out (c),c
        ld bc,#F792
        out (c),c
        ld b,#F6
        out (c),d
        ld b,#F4
        in a,(c)
        ld bc,#F782
        out (c),c
        ld bc,#F600
        out (c),c
        pop bc
        ret

; ---- show : ligne renvoyee par la PicoCPC (&3000 de cette ROM : couleur, texte, 0)
show:   ld hl,#3000
        ld de,LINE
        ld bc,80
        ldir                     ; ROM basse servie : lisible tant qu'elle est active
        ld hl,LINE
        ld a,(hl)
        or a
        ret z
        inc hl
        ld (pen),a
        call puts
        ret
puts_local:                      ; titre : couleur 1
        ld a,1
        ld (pen),a
puts:   ld a,(VROW)
        cp 25
        ret nc
        ld e,0                   ; colonne
pl:     ld a,(hl)
        or a
        jr z,pfin
        cp 32
        jr c,pnext
        cp 'a'                   ; minuscules : la police n'a que les majuscules
        jr c,pup
        cp 'z'+1
        jr nc,pup
        sub 32
pup:    push hl
        push de
        call putc
        pop de
        pop hl
        inc e
pnext:  inc hl
        ld a,e
        cp 40
        jr c,pl
pfin:   ld a,(VROW)
        inc a
        ld (VROW),a
        ret

; putc : A = caractere, E = colonne, ligne (VROW) ; mode 1, couleur (pen)
putc:   ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld bc,FONT
        add hl,bc                ; HL = dessin du caractere
        push hl
        ld a,(VROW)              ; ecran : &C000 + ligne*80 + colonne*2
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl                ; *16
        ld b,h
        ld c,l
        add hl,hl
        add hl,hl                ; *64
        add hl,bc                ; *80
        ld d,0
        sla e
        add hl,de
        ld bc,#C000
        add hl,bc
        ex de,hl                 ; DE = ecran
        pop hl
        ld b,8
pc1:    ld a,(hl)
        push hl
        ld c,a
        call pix                 ; 4 points de gauche
        ld (de),a
        inc de
        ld a,c
        rlca
        rlca
        rlca
        rlca
        call pix
        ld (de),a
        dec de
        ld a,d
        add a,8                  ; ligne de points suivante (+&800)
        ld d,a
        pop hl
        inc hl
        djnz pc1
        ret
; pix : bits 7-4 de A = 4 points allumes -> octet mode 1 dans la couleur (pen)
pix:    and #F0
        ld h,a
        ld a,(pen)
        ld l,0
        bit 0,a
        jr z,px1
        ld l,h                   ; bit 0 de l'encre : bits 7-4
px1:    bit 1,a
        jr z,px2
        ld a,h
        rrca
        rrca
        rrca
        rrca
        or l
        ld l,a                   ; bit 1 : bits 3-0
px2:    ld a,l
        ret

t_title: defb "PicoCPC FW rebuild : diagnostic du CPC",0
pen:    defb 1
bk_c:   defb 0
rt_beg: defw 0
rt_end: defw 0
rt_err: defb 0
rt_pat: defb 0
rt_bad: defw 0
rt_got: defb 0,0,0
romres_p: defw romres
romres: defs 18,0
rb:     defs 12,0
phb_end:

        org #3000                ; reponses de la PicoCPC (remplies par elle)
        defb 0
        org #3900                ; police &20-&5F (dessin du projet, cartfont.asm)
        include "cartfont.asm"
        org #3FFF
        defb 0
        save "DEBUG.ROM",0,#4000
