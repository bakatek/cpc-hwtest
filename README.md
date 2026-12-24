# CPC HW Test — suite de diagnostic matériel Amstrad CPC

Programmes de diagnostic en assembleur Z80 (**RASM**) pour localiser une panne sur **Amstrad CPC 464 / 6128 / Plus** : RAM de base, RAM paginée et extensions (y compris émulées, par ex. **PicoCPC**), Gate Array, Z80, bus, alimentation, et accès aux périphériques émulés (disquette, cartouche).

Chaque test tourne **sans le firmware** (DI ou interruptions maîtrisées, ROM basse et haute coupées) pour voir le vrai matériel, et boucle indéfiniment. On en sort par un **reset**.

## Programmes

| Programme | Source | Ce qui est testé | Documentation |
|---|---|---|---|
| **RAMTEST** | `src/ramtest464.asm` | **Les 64 Ko de RAM de base** (`#0000`–`#FFFF`), chaque octet, y compris l'écran et la zone où le programme est chargé.<br>• **1 – Motifs fixes** (bord bleu) : `00 FF 55 AA 33 CC 0F F0`, toute la RAM est remplie puis relue → bits collés, lignes de données<br>• **2 – Adresse dans adresse** (magenta) : octet = `L xor H`, puis l'inverse → lignes d'adresse, multiplexeurs 74LS153, alias<br>• **3 – March C-** (cyan) : `↑w0 ↑(r0,w1) ↑(r1,w0) ↓(r0,w1) ↓(r1,w0) r0` → cellules collées, couplages, transitions<br>• **4 – Pseudo-aléatoire** (jaune) : LFSR 16 bits, graine différente à chaque passe<br>• **5 – Rétention** (orange) : `55` puis `AA`, attente d'environ 4 s, relecture<br>• **6 – Bloc du programme** (blanc) : une routine relogeable copiée en `#4000` sauvegarde `#8000`–`#87FF`, lui applique les tests 1 à 5, puis le restaure<br>En cas d'erreur : adresse, attendu, lu, XOR et **bits fautifs D0–D7** (sur le 464, un bit correspond à un boîtier 4164).<br>*Pas de rafales ni de RAM paginée : voir BURSTTEST et MEMTEST.* | [doc/RAMTEST.md](doc/RAMTEST.md) |
| **MEMTEST** | `src/memtest.asm` | **Toute la RAM paginée** par `&7FC4`–`&7FFF`, puis `&7EC4`–`&7EFF` au-delà de 512 Ko (64 Ko du 6128, extensions jusqu'à 1 Mo, RAM émulée PicoCPC jusqu'à 960 Ko…), vue par la fenêtre `#4000`–`#7FFF`.<br>• **Détection** : 16 signatures par page → carte des pages `O` présente / `!` anomalie (trou, page partielle) / `.` absente<br>Sur chaque page, 4 tours d'affilée (`MX_ROUNDS`) :<br>• **01** motifs fixes · **02** adresse dans adresse (masque selon la page) · **03** March C- · **04** aléatoire · **05** **fuite** : la RAM interne `#4000`–`#7FFF` ne doit pas avoir bougé (signal RAMDIS)<br>Puis, toujours sur la page :<br>• **09 – Rafales** : 8 192 PUSH déroulés (16 Ko) relus par 8 192 POP avec 8 motifs 16 bits, puis 8 Ko copiés en LDI déroulés<br>• **0A – Exécution de code** : une routine pleine de préfixes CB/DD/ED/FD est copiée à 4 endroits et **exécutée depuis la page** juste après l'`OUT`, avec la pile en base puis dans la page → cycles M1 trop lents<br>• **0B–0F** : contrôle de fuite après chacune de ces étapes<br>Ensuite, sur toutes les pages :<br>• **06 – Croisé** : toutes les pages remplies puis toutes relues → alias entre banques<br>• **07 – Commutation rapide** : un `OUT` vers une page différente avant chaque écriture et chaque lecture<br>• **08 – Modes C1 / C3** : page 3 de l'extension en `#C000`, page de base 3 en `#4000` | [doc/MEMTEST.md](doc/MEMTEST.md) |
| **LEAKTEST** | `src/leaktest.asm` | **Fuites de l'extension vers la RAM interne**, scénario par scénario, sur 8 pages tour à tour : RAM étendue interne du 6128 (`&7FC4`–`&7FC7`), extension par `#7Fxx` (`&7FCC`, `&7FFF`) et par `#7Exx` (`&7EC4`, `&7EFF`), pages absentes sautées ; sélection et retour en config 0 par le même registre. Compteurs cumulés, ligne PAGES = erreurs par page. Écrit une valeur V dans toute la page et compte les octets de la RAM de base `#4000`–`#7FFF` modifiés (**fuites**, réparés aussitôt) et les octets de la page qui n'ont pas reçu V (**perdus**) :<br>• **0 – Remplissage lent** (référence) : `LD (HL),A` en boucle, page fixe<br>• **1 – PUSH déroulés** : 8 192 PUSH, page fixe (cas du test 0B de MEMTEST)<br>• **2 – LDI déroulés** : 8 Ko copiés dans la page<br>• **3 – LD (HL),A déroulés** : une écriture toutes les ~3 µs<br>• **4 – OUT + écriture immédiate** : pour chaque octet, `OUT` page, écriture, `OUT` C0<br>• **5 – OUT + 4 NOP + écriture** : même chose avec ~4 µs entre la sélection et l'écriture<br>• **6 – OUT + PUSH immédiat** (× 8 192)<br>Le tableau (compteurs, dernière adresse et valeur) permet de distinguer : écritures consécutives mal gérées, sélection de page trop lente, ou défaut de décodage / RAMDIS / connecteur. | [doc/LEAKTEST.md](doc/LEAKTEST.md) |
| **REFTEST** | `src/reftest.asm` | **RAM interne sans rafraîchissement** : octets perdus quand l'écran est coupé (R1 = 0) pendant 20 ms à 3 s, comparé à l'écran allumé. La colonne `R1=40` doit être à 0 ; la colonne `R1=0` mesure la tenue des puces de la machine, pas l'extension. Demande une page d'extension (`&7FC4`). |
| **MAPTEST** | `src/maptest.asm` | **Configurations C1 / C3, écriture sous ROM, exécution**, cas non couverts par MEMTEST (trouvés avec la démo *Batman Forever* sur 464 + PicoCPC). Utilise les 384 octets non affichés de l'écran (page 3) et la page 7 de l'extension, 16 valeurs par passe :<br>• **0 / 2** : écriture en **C3** par `#4000` (`LD` puis PUSH), relue en **C0** par `#C000` (C3 émulé sur 464)<br>• **1** : ces écritures ne doivent pas toucher la page de base 1<br>• **3** : écriture en C0 par `#C000`, relue en C3 par `#4000`<br>• **4 / 5** : écriture dans la page 7 en **C1 avec la ROM haute active** (POKE du BASIC), relue par `#4000` ; la page de base 3 ne doit pas bouger<br>• **6** : **exécution** de code dans la page 7 en `#C000` (C1)<br>• **7** : exécution de la page 3 en `#4000` (C3)<br>• **8** : code écrit en C3, exécuté en C0 (cas *Batman Forever*) | [doc/MAPTEST.md](doc/MAPTEST.md) |
| **C3TEST** | `src/c3test.asm` | **Écritures en C3 vers la page 3**, toutes formes d'instructions, sur 6 Ko de l'écran (les écritures perdues se voient). Demande au départ si l'on teste le **C3 émulé** (464 / 664 + extension, PicoCPC : broche GPIO33) ou le **C3 natif** du 6128, et vérifie que C3 agit. Trouvé avec les points parasites de la démo *phX* sur 464 + PicoCPC :<br>• **0** `LD (HL),A` · **1** `LDIR` · **2** `LDI` déroulés · **3** `PUSH` déroulés · **4** `LD (IX+d),A` · **5** `INC (HL)` (lecture + écriture)<br>• **6 / 7** : `OUT` C3, écriture (`LD` / `PUSH`), `OUT` C0, pour chaque octet<br>• **8** : écrit en C0 par `#C000`, relu en C3 par `#4000` · **9** : écrit puis relu en C3<br>• **A** : les écritures C3 ne doivent pas toucher la page de base 1 | [doc/C3TEST.md](doc/C3TEST.md) |
| **GATEST** | `src/gatest.asm` | **Gate Array** (40007 / 40010), interruptions actives.<br>• **Interruptions** : il doit y en avoir **exactement 6 par trame** (300 Hz), comptées entre deux VSYNC lues sur le PPI → erreurs INT/TRAME<br>• **Rafale d'OUT** : 256 × (bord, encre 2, encre 3, registre de mode) ; les bandes dans le bord sont normales<br>• **Pagination ROM** : ROM basse activée par blocs de 8 octets, la somme de `#1000`–`#3FFF` doit rester identique (signaux ROMEN / ROMDIS)<br>• **RAM sous la ROM** : ROM coupée, `#1000`–`#3FFF` doit garder son motif<br>• **12 HALT** par boucle (synchronisation façon démo)<br>Compteurs affichés toutes les secondes, tous doivent rester à `0000`. | [doc/GATEST.md](doc/GATEST.md) |
| **BURSTTEST** | `src/bursttest.asm` | **Accès bus à vitesse maximale** dans la RAM de base, façon démo, interruptions coupées.<br>• **LDI déroulés** : 4 096 LDI copient 4 Ko `#4000` → `#5000`, puis comparaison<br>• **PUSH blast** : 6 144 PUSH déroulés remplissent `#9000`–`#BFFF` (le motif 16 bits change à chaque boucle), puis 6 144 POP relisent et comparent<br>• **Lecture POP** : 2 048 POP font la somme de la source, comparée à la référence<br>• **Rafales d'OUT** : GA (encres 2–15, mode) et CRTC (R12/R13) réécrits avec les mêmes valeurs<br>• **PSG** : registres 0–7, 11 et 12 de l'AY écrits avec des valeurs aléatoires puis **relus** via le PPI (volumes à 0 : silencieux)<br>Un compteur d'erreurs par catégorie ; bord rouge dès qu'un compteur n'est plus nul. | [doc/BURSTTEST.md](doc/BURSTTEST.md) |
| **Z80TEST** | `src/z80test.asm` | **Jeu d'instructions et stabilité du Z80** à 100 % de charge (interruptions coupées). Chaque groupe produit une **signature 32 bits** des résultats et des drapeaux (bits 3 et 5 de F masqués) :<br>• **1 – ALU 8 bits** : ADD, ADC, SUB, SBC, AND, XOR, OR, CP × 256 × 256, retenue 0 et 1 (655 360 opérations)<br>• **2 – Unaires** : DAA, CPL, NEG, rotations, décalages, INC, DEC, CCF, SCF × 256 valeurs × 8 combinaisons C/N/H<br>• **3 – Préfixe CB** : les 32 opcodes CB sur A (dont SLL non documenté), code auto-modifiant<br>• **4 – Arithmétique 16 bits** : ADD / ADC / SBC HL,BC sur 16 384 paires aléatoires<br>• **5 – Instructions de bloc** : LDIR, LDDR, CPIR, CPDR sur 1 Ko (registres, drapeaux, contenu)<br>• **6 – IX/IY et échanges** : adressage indexé ±d, EX (SP),IX, EXX, EX AF,AF', RLD, RRD<br>• **7 – Multiplication** 16×16 → 32 bits sur 2 048 paires<br>La passe 1 sert de référence : toute signature différente ensuite = erreur. Les signatures de la passe 1 peuvent être comparées à celles d'un émulateur précis. | [doc/Z80TEST.md](doc/Z80TEST.md) |
| **PWRTEST** | `src/pwrtest.asm` | **Alimentation sous charge maximale**, à observer à l'oscilloscope sur le 5 V de la carte.<br>• **Moteur K7** : bit 4 du port C du PPI (appuyer sur PLAY sans cassette)<br>• **Son** : 3 voies AY en carré à ~110 Hz, en phase, volume 15<br>• **CPU + RAM** : 8 192 PUSH (16 Ko), LDIR de 16 Ko vers l'écran, relecture par 8 192 POP, mots `#FF00` / `#00FF` (chaque ligne de données bascule à chaque accès)<br>• **Écran** : 16 encres et bord en blanc vif<br>• **Deux régimes** alternés toutes les ~8 s : charge **fixe**, puis charge **pulsée** à ~2 Hz (moteur et son coupés et rallumés)<br>Arrêt avec bord rouge si la RAM perd une donnée sous charge. | [doc/PWRTEST.md](doc/PWRTEST.md) |
| **DSKTEST** | `src/dsktest.asm`<br>`src/mkdsktest.py` | **Accès disquette, cas limites** (contrôleur µPD765 réel ou émulé, PicoCPC…), en **lecture seule**, sur la disquette de test `DSKTEST.DSK` au contenu connu. Le contrôleur est piloté directement ; chaque attente a un délai maximum (un contrôleur bloqué est compté comme erreur, la machine ne se fige pas).<br>• **1 – Recalibrage et seek** (pistes 0 à 41, PCN vérifié)<br>• **2–3 – Lecture standard** 9 × 512, piste entière en une commande, 4 fois de suite à vitesse maximale (boucle façon chargeur de démo)<br>• **4 – 10 secteurs** par piste · **5 – Tailles** 128 à 2048 · **6 – Secteur de 4 Ko**<br>• **7 – IDs non standard** : C ≠ piste, C/H/R = `#FF`, H = 1, R = 0…<br>• **8 – Secteurs effacés** (READ DATA / READ DELETED DATA, bit CM)<br>• **9 – Erreur CRC simulée** · **A – Secteur inexistant** · **B – Piste non formatée** · **C – READ ID**<br>• **D – Pistes 40 et 41** · **E – Overrun** (lecture trop lente) · **F – Commande invalide**<br>Données vérifiées octet par octet, octets d'état ST0–ST2 comparés à ceux d'un vrai 765. Deux colonnes : **ERREURS** (accès faux) et **INFO** (écart de conformité sans danger pour les logiciels courants). | [doc/DSKTEST.md](doc/DSKTEST.md) |
| **CARTTEST** | `src/carttest.asm`<br>`src/cart128/256/512.asm` | **Cartouche (CPR)**, pour les plantages aléatoires des cartouches émulées sur CPC+ (Pang, Sonic…). Le test **est une cartouche** : il démarre seul et s'exécute depuis la cartouche, interruptions actives, comme un jeu. Trois tailles : 128 Ko (cartouches d'origine), 256 Ko, 512 Ko (maximum adressable).<br>• **1 – Signatures** : carte des 32 pages `&DF #80`–`#9F` (présente / miroir / absente), stable d'une passe à l'autre<br>• **2 – Lecture** `LD A,(HL)` de toutes les données ; page 0 : vue ROM basse = vue ROM haute<br>• **3 – Rafales** : LDI déroulés et somme par POP<br>• **4 – Exécution depuis la cartouche** (cycles M1) à 4 adresses par page, aussi juste après un `OUT &DF`<br>• **5 – Commutation rapide** : `OUT &DF` puis lecture immédiate, une page différente à chaque octet<br>• **6 – RMR2** (CPC+) : pages 0–7 en ROM basse à `#0000`, `#4000` et `#8000`<br>• **7 – Mappage `&DF` 0 / 7** (CPC+)<br>• **8 – Interruptions** : 6 par trame, avec la routine d'interruption dans la cartouche<br>Le test continue après une erreur ; la ligne **EN COURS** indique ce qui tournait en cas de plantage. Sur un CPC sans ASIC, les tests 6 et 7 sont sautés. | [doc/CARTTEST.md](doc/CARTTEST.md) |
| **CARTCFG** | `src/cartcfg.asm` | **Code exécuté depuis une cartouche pendant qu'il change la configuration RAM** (`OUT &7Fxx`, toutes configurations C0–C7 et banques) **et la page** (`OUT &DFxx`), pour les plantages aléatoires d'**Alcon** sur 6128 + PicoCPC. Cartouche de 512 Ko qui démarre seule ; la même routine est exécutée en RAM (référence), puis depuis la **page 1** (gardée dans la RAM de la Pico) et depuis la **page 31** (mise en SRAM), et les 1 024 résultats chaînés sont comparés :<br>• **1** `OUT &7F` + lecture immédiate de `#4000`<br>• **2** `OUT &DF` seul (fetchs de base)<br>• **3** `OUT &7F` + `OUT &DF`<br>• **7** idem + écritures C1/C3 sous la ROM haute (page 7 de l'extension, cas « mix »)<br>Compteur d'erreurs par variante et par page, configuration du tour fautif, ligne **EN COURS** en cas de plantage. 6128 ou extension nécessaire. | [doc/CARTCFG.md](doc/CARTCFG.md) |
| **SPLITSNA** | `src/splitsna.asm` | **Écran découpé par interruptions**, pour tester la sauvegarde et la restauration d'instantanés `.SNA` (Alcon figé après rechargement, 6128 + PicoCPC). L'image est faite de 3 trames CRTC de 13 rangées ; le gestionnaire d'interruptions lit la VSYNC puis écrit les registres CRTC selon son rang (0, 3, 5) ; seule la 3e zone a une VSYNC. Compteurs : images, images **irrégulières** (pas 6 interruptions entre deux VSYNC), images **sans VSYNC**. Après une sauvegarde puis un rechargement, tout doit rester à `0000`, bord vert. | [doc/SPLITSNA.md](doc/SPLITSNA.md) |
| **GLITCH** | `src/glitch.asm` | **Rebonds (impulsions parasites) sur toutes les entrées du RP2350B de la PicoCPC**, avec le firmware de test `pioglitch4`. Le firmware observe GPIO0-31 (analyseur PIO, 11 ns) et GPIO32-47 (lecture logicielle) pendant 11 activités (PUSH, LDI, LD, OUT + écriture en page `&C4` puis en RAM de base, ROM basse, IN, NOP) et compte les impulsions d'1 et 2 échantillons par broche : A8-A15, D0-D7, RFSH, IORQ, MREQ, RD/WR séparés selon le multiplexeur (A0-A7 non mesurables), D0-D7 séparés selon qui pilote (CPC / PicoCPC) ; v2 : compteurs par activité, creux/pics, position par rapport au multiplexeur, tracé du 1er rebond. Verdict sur le bus CPC : `AUCUN` ou `*** REBONDS`. | [doc/GLITCH.md](doc/GLITCH.md) |
| **PINMAP** | `src/pinmap.asm` | **Brochage du RP2350B de la PicoCPC**, avec le firmware de test `pioglitch4` : pour chacune des 48 GPIO, fonction (PIO0/1/2, SIO, I2C, SPI, UART, USB…), sens (entrée / vue en sortie) et rôle connu sur la carte (multiplexeur, bus, RFSH/IORQ/MREQ/RD-WR, ROMDIS/RAMDIS). Complément de GLITCH : une broche en sortie qui change est pilotée, ce n'est pas du bruit. | [doc/PINMAP.md](doc/PINMAP.md) |
| **DEBUG.ROM** | `src/debugrom.asm` (police : `cartfont.asm`) | **Diagnostic d'un CPC qui ne démarre pas**, servi par la PicoCPC en ROM basse (fichier `0:/Debug.bug` sur la SD, PicoCPC FW rebuild). Phase A depuis la ROM, sans RAM ni pile : couleurs, CRTC, test de `&4000-&FFFF` (motif tiré de l'adresse, puis son complément) ; cadre vert ou rouge. Phase B recopiée en `&8000` : `&0000-&3FFF` (ROM basse coupée), banques `&C4-&C7` (présence et contenu), sommes de l'OS interne (la PicoCPC cesse de servir sa ROM, `&E2` / `&E3`), du BASIC (ROM 0) et de la ROM 7, puis les touches appuyées. Résultats envoyés à la PicoCPC par `&FBF2` (code `&E1`), qui renvoie la ligne à afficher en `&3000`. | — |
| **AMXTEST** | `src/amxtest.asm` | **Souris AMX** sur le port joystick 0 (PicoCPC : `[USB] MouseAMX=1`). Lit la ligne 9 du clavier par le PSG environ 300 fois par seconde pendant 5 s, interruptions coupées, comme un logiciel AMX, et compte un pas par lecture où une direction est à 0. Résultats : `&8100` X (+ à droite), `&8102` Y (+ en haut), `&8104` boutons vus (bit 5 gauche / Fire 1, bit 4 droit / Fire 2, bit 6 milieu / Fire 3), `&8106` lectures (1500).<br>`MEMORY &7FFF:LOAD"AMXTEST.BIN",&8000:CALL &8000` puis `PRINT UNT(PEEK(&8100)+256*PEEK(&8101))`. Avec la souris de la page de l'ESP32 (déplacement connu) : compte exact attendu. | — |
| **OPLPLAY** | `src/oplplay.asm`<br>`src/mkoplsong.py` | **Carte son Willy (OPL3)** en `&FEBC`–`&FEBE` : vraie carte (OPL3LPT, S2P) ou émulée (PicoCPC, `[OPL] Emulate=1`).<br>• **Détection** par les timers de la puce, comme les programmes : timers arrêtés et indicateurs remis à zéro, état lu (attendu `&00`) ; timer 1 lancé, attente, état lu (attendu `&C0`). Une OPL3LPT est en écriture seule : la détection échoue mais la musique joue.<br>• **Musique originale** en boucle (8 mesures, écrite pour ce test) : mélodie, accords, basse, et un écho à droite sur le **banc 1** (mode OPL3, stéréo par `&C0`) ; écritures au rythme du VSYNC, comme un lecteur de musique. Compteur de boucles. Arrêt par reset. | — |
| **PCTEST** | `src/pctest.asm` | **Carte PlayCity** (Z80 CTC + 2 YMZ294) : vraie carte ou émulée (PicoCPC, `[PLAYCITY] Emulate=1`).<br>• **T1** NMI de la voie 1 en timer (prédiviseur 256, constante 32) : 488 sur 50 trames.<br>• **T2** NMI toutes les 32 µs pendant une boucle courte.<br>• **T3** voie 1 en compteur sur **CURSOR** du CRTC (curseur sur 8 lignes, constante 8) : 50 sur 50 trames.<br>• **T4** INT en **IM 2**, voie 2 en timer (16 ms) : 62 ; **T5** voies 2 + 3 en compteur 16 bits (10 ms) : 100 ; vecteurs `&14` / `&16`.<br>• **T6** lecture du compte de la voie 2 (`IN &F882`) : ~250 aussitôt, ~65 de moins 4,2 ms plus tard.<br>• **T7** voie 1 en timer avec **départ sur front** de CURSOR (bit 3) : aucune NMI curseur caché, puis 488 une fois visible.<br>Chaque test affiche son compte et OK / ECHEC.<br>• Puis une gamme à droite puis à gauche (les deux YMZ), en boucle. Arrêt par reset. | — |
| *(bibliothèque)* | `src/cpclib.asm` | Pas un test : routines communes (affichage mode 2 avec la fonte de la ROM, hexadécimal, attente, lecture et écriture de l'AY via le PPI), incluses par tous les tests sauf RAMTEST. | [doc/CPCLIB.md](doc/CPCLIB.md) |

Les binaires prêts à l'emploi (avec en-tête AMSDOS), la disquette de test `DSKTEST.DSK` et les cartouches `CART128/256/512.CPR` et `CARTCFG.CPR` sont dans [`build/`](build/), et aussi dans les [releases](../../releases). Le firmware de test PicoCPC `pioglitch4`, nécessaire à GLITCH et PINMAP, est dans [`firmware/pioglitch4/`](firmware/pioglitch4/README.md).

## Lancement

Depuis le BASIC (remplacer le nom du fichier) :

```
MEMORY &7FFF:LOAD"MEMTEST.BIN",&8000:CALL &8000
```

Tous les programmes se chargent et s'exécutent en `&8000`.

Deux exceptions :
- **DSKTEST** : mettre `DSKTEST.DSK` dans le lecteur A: puis `RUN"DSKTEST.BIN"` (le programme est sur la disquette).
- **CARTTEST** : charger `CART512.CPR` (ou 128 / 256) comme une cartouche (PicoCPC : `CCAT` / `CRUN`) ; il démarre seul.
- **CARTCFG** : charger `CARTCFG.CPR` de la même façon.

## Lecture des résultats

- Affichage en **mode 2** (80 colonnes) avec la fonte lue dans la ROM basse. Les nombres sont en hexadécimal (`&`).
- **Couleur du bord** : elle indique le test en cours. **Vert** = passe réussie, **rouge** = erreur, avec l'adresse, la valeur attendue, la valeur lue et le XOR à l'écran.
- Laisser tourner longtemps (de 30 min à plusieurs heures), à froid puis à chaud.

## Ordre conseillé pour une machine instable

1. **RAMTEST** (RAM de base)
2. **MEMTEST** (RAM paginée / extension), puis **LEAKTEST** si MEMTEST signale une fuite, **MAPTEST** (C1 / C3, écriture sous ROM) si un logiciel 128 Ko plante, et **C3TEST** si une démo laisse des points parasites à l'écran
3. **GATEST**
4. **BURSTTEST**
5. **Z80TEST** (comparer aussi les signatures de la passe 1 avec un émulateur précis : ACE-DL, CPCEC…)
6. **PWRTEST** (avec un oscilloscope sur le 5 V **de la carte**)

Pour les problèmes de périphériques émulés (PicoCPC…) : **DSKTEST** (disquette) et **CARTTEST** (cartouche, CPC+). Pour le bruit du bus vu par la PicoCPC : **GLITCH** et **PINMAP** (firmware de test `pioglitch4`, fourni dans [`firmware/pioglitch4/`](firmware/pioglitch4/README.md)).

## Assemblage

Il faut [RASM](https://github.com/EdouardBERGE/rasm) (testé avec la v3.3.0). La directive `save` en fin de source écrit le binaire avec son en-tête AMSDOS : pas besoin d'option `-ob`.

```sh
cd src
for f in ramtest464 memtest leaktest reftest maptest c3test gatest bursttest z80test pwrtest dsktest glitch glitch256 pinmap splitsna; do rasm $f.asm; done
for n in 128 256 512; do rasm cart$n.asm; done      # cartouches CARTTEST
python3 mkoplsong.py && rasm oplplay.asm           # OPLPLAY (musique : oplsong.inc)
rasm pctest.asm                                      # PCTEST
rasm amxtest.asm                                     # AMXTEST
rasm debugrom.asm                                    # DEBUG.ROM (firmware : fw/tools/mkdebug.sh)
rasm cartcfg.asm                                     # cartouche CARTCFG
python3 mkdsktest.py DSKTEST.BIN DSKTEST.DSK       # disquette de test (après dsktest)
mv *.BIN *.CPR DSKTEST.DSK ../build/
```

| Source | Binaire |
|---|---|
| `ramtest464.asm` | `RAMTEST.BIN` |
| `memtest.asm` | `MEMTEST.BIN` |
| `leaktest.asm` | `LEAKTEST.BIN` |
| `reftest.asm` | `REFTEST.BIN` |
| `maptest.asm` | `MAPTEST.BIN` |
| `c3test.asm` | `C3TEST.BIN` |
| `gatest.asm` | `GATEST.BIN` |
| `bursttest.asm` | `BURSTTEST.BIN` |
| `z80test.asm` | `Z80TEST.BIN` |
| `pwrtest.asm` | `PWRTEST.BIN` |
| `glitch.asm` | `GLITCH.BIN` |
| `glitch256.asm` | `GLITCH256.BIN` |
| `pinmap.asm` | `PINMAP.BIN` |
| `oplplay.asm` + `mkoplsong.py` | `OPLPLAY.BIN` |
| `pctest.asm` | `PCTEST.BIN` |
| `amxtest.asm` | `AMXTEST.BIN` |
| `debugrom.asm` (+ `cartfont.asm`) | `DEBUG.ROM` |
| `dsktest.asm` + `mkdsktest.py` | `DSKTEST.BIN`, `DSKTEST.DSK` |
| `cart128.asm` / `cart256.asm` / `cart512.asm` (incluent `carttest.asm` et `cartfont.asm`) | `CART128.CPR` / `CART256.CPR` / `CART512.CPR` |

`cpclib.asm` doit se trouver dans le même dossier : il est inclus **à la fin** de chaque source (sauf RAMTEST et CARTTEST, qui n'utilisent pas le firmware ni sa fonte). `mkdsktest.py` demande Python 3, sans module externe.

> **Note :** `BURSTTEST` dépasse 8 caractères. RASM tronque donc le nom dans l'en-tête AMSDOS (`BURSTTES.BIN`). Sur une disquette AMSDOS, utiliser un nom de 8 caractères au maximum.

## Limites

- MEMTEST couvre 512 Ko au maximum (port `&7Fxx` seul). Les extensions de 1 à 4 Mo, qui utilisent les bits d'adresse A8–A10, ne sont pas couvertes. Le mode C2 n'est pas testé.
- BURSTTEST ne travaille que dans la RAM de base : les rafales sur l'extension sont faites par MEMTEST (test 09).
- DSKTEST et CARTTEST n'ont pas encore été validés sur machine ni dans un émulateur : leur contenu (disquette, cartouches) a été vérifié par des scripts indépendants. Voir la section « Limites et validation » de leur documentation.

## Arborescence

```
src/    sources RASM (.asm) et générateur de la disquette de test (mkdsktest.py)
build/  binaires AMSDOS (.BIN), cartouches (.CPR), disquette de test (.DSK)
doc/    documentation détaillée de chaque test
firmware/pioglitch4/  firmware de test PicoCPC pour GLITCH et PINMAP (.uf2)
```
