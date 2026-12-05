; KIT5 - etape 5 du kit 6128+ : CARTTEST 128 Ko (8 pages) en kit, toutes en RAM de la Pico
; (page d'explication, resultats vers la PicoCPC). rasm kit5.asm -> KIT5.CPR
NP equ 8
KIT equ 1
        buildcpr "KIT5.CPR"
        include "../carttest.asm"
