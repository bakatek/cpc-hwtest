# PicoCPC sur 6128+ : firmware de test et suite de tests

**Date :** 01/12/2026
**But :** vérifier sur un vrai 6128+ notre firmware PicoCPC (écrit de zéro, différent du firmware officiel), en particulier les cartouches (Sonic, CARTTEST, CARTCFG) et ce qui est propre au Plus : ASIC, RMR2 et pages `&DF`.

Ce firmware est validé sur 464 et 6128. **Il n'a jamais tourné sur un Plus** : un échec est possible, et chaque photo nous aide.

---

## 1. Ce que contient le paquet

| Dossier | Contenu |
|---|---|
| `firmware/picocpc_e2-20261201c.uf2` | le firmware à tester |
| `SD/` | fichiers à copier **à la racine de la carte SD** (voir § 2) |
| `SD/6128+.cfg` | configuration du 6128+ pour ce firmware |
| `SD/ROM/` | OS 6128 (clavier AZERTY `FR_PIPE`, et `UK`), BASIC 1.1, AMSDOS 0.5 (celle de `6128+.cfg`), AMSDOS 0.7 du Plus (en réserve) |
| `SD/Cartridge/` | CART128, CART256, CART512, CARTCFG (cartouches de test) |
| `SD/HDD/TESTS/` | programmes de test (MAPTEST, GATEST, Z80TEST…) |
| `SD/Floppy/` | `DSKTEST.DSK` (test du lecteur virtuel) |
| `docs-tests/` | documentation détaillée de chaque test |

---

## 2. Installation

1. **Sauvegarder la carte SD actuelle** (au moins `6128+.cfg`, qui va être remplacé) et garder le `.uf2` du firmware officiel pour revenir en arrière.
2. Copier le contenu de `SD/` à la racine de la SD.
   - **Jeux non fournis** (droits d'auteur), à garder sur la SD, ils y sont déjà avec le firmware officiel :
     - dans `Cartridge/` : `Sonic the Hedgehog.cpr`, `Pang Plus.cpr`, `(Plus Compat) Batman The Movie.cpr`, `(CPC) Alcon 2020.cpr`, `(CPC) Red Sunset.cpr` ;
     - dans `Floppy/` : `Batman (1986).dsk`.
   - Un jeu absent : sauter son test. Les dossiers `ROM`, `Cartridge`, `HDD` et `Floppy` existent déjà : les fichiers s'y ajoutent.
   - Clavier QWERTY : dans `6128+.cfg`, remplacer `L=OS6128_FR_PIPE.rom` par `L=OS6128_UK.rom`.
3. Flasher la Pico : bouton BOOTSEL enfoncé en branchant l'USB, puis copier `picocpc_e2-20261201c.uf2` sur le disque `RP2350` qui apparaît.
4. Remettre la carte sur le 6128+ (CPC éteint), puis allumer.

**Retour au firmware officiel :** même procédure (BOOTSEL), avec le `.uf2` officiel, et remettre l'ancien `6128+.cfg`.

**Saisie :** avec l'OS `FR_PIPE`, la touche `ù` donne `|`. Toutes les commandes ci-dessous se tapent au BASIC, suivies de ENTRÉE.

---

## 3. Les tests, dans l'ordre

Pour chaque test : **photographier l'écran final**, net et entier. Si l'écran se fige ou devient illisible, photographier aussi, et noter ce qui était à l'écran juste avant.

Pour revenir au BASIC après un test : **éteindre et rallumer le CPC.** Après un `|CRUN`, c'est aussi ce qui retire la cartouche.

### 3.1 Démarrage et détection

| Taper | Résultat attendu |
|---|---|
| *(allumage)* | Bannière Amstrad, puis `PicoCPC fw original - etape 3` et `BASIC 1.1`, `Ready` |
| `MODE 2:|INFO` | Une ligne indique **`Modele 6128+`**, l'extension (512 Ko) et le nombre de ROM |
| `|HELP` | Page d'aide avec les sujets `HDD FLOPPY CARTRIDGE ROM SYSTEM TESTS` |
| `|HELP,"cartridge"` | Liste `CCAT` et `CRUN` |

Si `|INFO` indique un autre modèle que `6128+` : créer à la racine de la SD un fichier `MODEL.TXT` contenant `6128+`, puis éteindre la PicoCPC (USB débranché) et le CPC, et rallumer. **Signaler ce cas** : la détection de l'ASIC aura échoué.

### 3.2 Cartouches de test (le plus important)

La numérotation de `|CRUN` est celle du **dernier `|CCAT`**. Toujours faire le `|CCAT` juste avant.

| Taper | Résultat attendu |
|---|---|
| `MODE 2:|CCAT,"cart*"` | `0 CART128`, `1 CART256`, `2 CART512`, `3 CARTCFG` |
| `|CRUN,0` (CART128), **laisser 10 min** | Écran CARTTEST, ligne **`MACHINE : CPC+ (ASIC DETECTE) : TESTS 1 A 8`** (si elle indique `PAS D'ASIC`, le signaler). Carte des pages `OOOOOOOO` puis `M` (miroirs). **Toutes les erreurs à `&0000`**, `INT/TRAME &06`, PASSES qui augmentent, bord vert, coin haut droit qui clignote |
| éteindre/rallumer, `|CCAT,"cart*"`, `|CRUN,1` (CART256), **10 min** | Idem, 16 pages `O` |
| éteindre/rallumer, `|CCAT,"cart*"`, `|CRUN,2` (CART512), **10 min, et 3 fois** | Idem, 32 pages `O`. **Regarder la page 12** (elle tombait avec le firmware officiel) |
| éteindre/rallumer, `|CCAT,"cart*"`, `|CRUN,3` (CARTCFG), **15 min** | `BANQUES D'EXTENSION DETECTEES : 8`. Variantes 1, 2, 3, 7 : **`0000` dans les colonnes page 1 et page 31**. PASSES qui augmentent |

En cas d'erreur, photographier la ligne **DERNIERE ERREUR** et la ligne **EN COURS**.

### 3.3 Jeux en cartouche

| Taper | Résultat attendu |
|---|---|
| `MODE 2:|CCAT,"sonic*"` puis `|CRUN,0` | Sonic démarre. **Jouer 15 min.** Noter tout plantage, gel ou image cassée, avec le moment où il arrive (niveau, action) |
| `|CCAT,"pang*"`, `|CRUN,0` | Pang Plus : jouer 5 min |
| `|CCAT,"(plus*"`, `|CRUN,0` | Batman The Movie : jouer 5 min |
| `|CCAT,"(cpc) a*"`, `|CRUN,0` | Alcon 2020 (cartouche CPC classique) : jouer 5 min |
| `|CCAT,"(cpc) r*"`, `|CRUN,0` | Red Sunset : écran titre, puis jouer un peu |

### 3.4 Tests du matériel (programmes du dossier HDD)

D'abord : `|CD,"TESTS"` (une fois, après chaque rallumage).

| Taper | Durée | Résultat attendu |
|---|---|---|
| `|RUN,"MAPTEST.BIN"` | 3 min | 14 lignes (0 à D), **colonne ERR à `0000` partout**, PASSE qui augmente |
| `|RUN,"C3TEST.BIN"` | 2 min | Lignes 0 à A, **ERR `0000`** |
| `|RUN,"GATEST.BIN"` | 5 min | `ERREURS INT/TRAME`, `ROM basse`, `RAM sous ROM` : **`& 0000`** |
| `|RUN,"BURSTTEST.BIN"` | 2 min | 4 compteurs **`0000`**, bord vert |
| `|RUN,"Z80TEST.BIN"` | 3 min | 7 groupes, **Erreurs `&0000`**. Signatures attendues (identiques sur tout Z80) : `7AC06B00 6E0CE9B0 B740A940 D52307AF C03DD117 0FC5D28B 4E66BCF9` |
| `|RUN,"SPLITSNA.BIN"` | 1 min | `Images IRREGULIERES .. 0000` et `Images SANS VSYNC .... 0000`, compteur d'images qui avance |

Commandes de la ROM PicoCPC (pas besoin de `|CD`) :

| Taper | Durée | Résultat attendu |
|---|---|---|
| `|MEMTEST` | 2 passes (~20 min) | Pages testées `O`, **aucune erreur**, `Passe` qui augmente |
| `|LEAKTEST` | 10 min | Colonnes `Fuite` et `Perdu` à **`0000`** partout, tableau des pages à `0000` |
| `|RAMTEST` | 2 min | Bord qui change de couleur, **jamais rouge** |

### 3.5 Lecteur de disquette virtuel

| Taper | Résultat attendu |
|---|---|
| `MODE 2:|DCAT,"dsktest*"` | Une ligne `NNN DSKTEST` : noter le numéro NNN |
| `|DLOAD,NNN` | `DSKTEST loaded in A:` (le lecteur virtuel remplace alors le lecteur interne) |
| `|CD,"TESTS":|RUN,"DSKTEST.BIN"`, **5 min** | 15 lignes, **ERREURS `&0000`** partout, PASSES qui augmentent. La colonne INFO peut montrer de petits écarts : les photographier |
| *(éteindre/rallumer)* `MODE 2:|DCAT,"bat*"`, puis `|DLOAD,NNN` (numéro de Batman), puis `RUN"BATMAN` | Le jeu se charge et démarre |
| `|DOFF` puis `CAT` | Le lecteur interne du 6128+ répond de nouveau (mettre une vraie disquette) |

### 3.6 Instantanés (facultatif)

Limite connue : l'état de l'ASIC (sprites, palette du Plus) **n'est pas encore sauvegardé**. Ne tester qu'avec une cartouche CPC classique.

| Action | Résultat attendu |
|---|---|
| Dans Alcon (§ 3.3), appuyer **ensemble sur les boutons gauche et droit** de la carte, puis relâcher | L'écran OLED affiche `SNA ...` ; le jeu continue (fichier `SNAPxxxx.SNA` dans le dossier courant du HDD) |
| Éteindre le CPC, puis le rallumer **en tenant le bouton droit** | Alcon reprend où il était |

---

## 4. Ce qu'il faut renvoyer

- les photos de chaque écran final (§ 3.1 à 3.5), nommées par test si possible ;
- pour Sonic et les jeux : « OK » ou une description du plantage (moment, image) ;
- le modèle exact de la SRAM de la carte (lot imprimé sur la puce, par exemple `2116`).

Merci !
