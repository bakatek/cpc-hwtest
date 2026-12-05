; KIT4 - etape 4 du kit 6128+ : CARTTEST 256 Ko (16 pages) en kit
; (page d'explication, resultats vers la PicoCPC). rasm kit4.asm -> KIT4.CPR
NP equ 16
KIT equ 1
        buildcpr "KIT4.CPR"
        include "../carttest.asm"
