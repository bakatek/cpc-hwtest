# PicoCPC sur 6128+ : lectures de cartouche erronées (Sonic plante)

**Date :** 30/11/2026
**Machine :** CPC 6128+ (ASIC), sans extension RAM externe
**Carte :** PicoCPC avec SRAM AS6C8008-55ZIN **lot 2116**
**Firmware :** firmware officiel de la PicoCPC
**Symptôme d'origine :** Sonic (cartouche émulée) plante au hasard. LEAKTEST ne montre aucune fuite.

Les photos d'écran sont jointes (`20261130_225028.jpg` à `20261130_230319.jpg`, nommées ci-dessous par leur heure). Elles sont de qualité moyenne mais lisibles.

---

## 1. Les tests utilisés

Deux programmes de test en cartouche (sources et `.CPR` disponibles) :

- **CARTTEST** (`CART512.CPR`, 32 pages de 16 Ko). C'est lui-même une cartouche : il démarre seul et s'exécute depuis la cartouche, interruptions actives, comme un jeu. Le contenu de chaque page est connu, chaque octet lu est vérifié. Tests :
  - **1** signatures des 32 pages (`&DF #80`–`#9F`), carte `O` présente / `M` miroir / `.` absente / `!` erreur ;
  - **2** lecture `LD A,(HL)` de toutes les données ;
  - **3** rafales LDI et POP ;
  - **4** exécution de code depuis la page (cycles M1), y compris juste après un `OUT &DF` ;
  - **5** `OUT &DF` suivi d'une lecture immédiate, page différente à chaque octet ;
  - **6** RMR2 : pages 0–7 en ROM basse à `#0000`, `#4000`, `#8000` ;
  - **7** mappage `&DF 0` / `&DF 7` ;
  - **8** interruptions (6 par trame).
  - La ligne **EN COURS** indique le test et la page en cours en cas de plantage.
- **CARTCFG** (`CARTCFG.CPR`, 512 Ko). Il exécute la même routine en RAM (référence), depuis la **page 1** et depuis la **page 31**. Cette routine change la configuration RAM (`OUT &7Fxx`) et la page (`OUT &DFxx`), puis lit. 1 024 résultats chaînés sont comparés à la référence. Variantes :
  - **1** `OUT &7F` + lecture `#4000` ;
  - **2** `OUT &DF` seul ;
  - **3** `OUT &7F` + `OUT &DF` ;
  - **7** comme 3 + écritures C1/C3 sous la ROM haute.
  - Les colonnes « page 1 » et « page 31 » ont été prévues pour un firmware qui garde le début de la cartouche dans la RAM du RP2350 et le reste en SRAM. **Avec le firmware officiel, je ne sais pas où chaque page est rangée** : c'est le premier point à vérifier de ton côté.

---

## 2. Résultats observés

### CARTCFG : erreurs isolées, puis plantage

| Photo | Passes | Compteurs non nuls | Dernière erreur |
|---|---|---|---|
| 225151 | 2 | aucun | — |
| 225207, 225213 | 1, 4 | aucun | — |
| 225157, 225154 | 5, 4 | variante 3, page 1 : **1** | variante `&03`, tour `&0300`, attendu `&A6`, **lu `&46`**, config `&C0` |
| 230136 | 3 | variante 3, page 1 : **1** | variante `&03`, tour `&03D4`, attendu `&8A`, **lu `&20`**, config `&C4` |
| 225222 | 8 | variante 7, page 31 : **1** | variante `&87` (7, page 31), tour `&02B8`, attendu `&A8`, **lu `&C7`**, config `&C0` |
| 225235, 225237 | 0 | variante 2, page 1 : 1 ; variante 7, page 31 : 1 | écran entièrement redessiné avec une **fonte abîmée** (traits manquants : « CARTCFG » devient « CAFTCFE ») |
| 230143 | — | — | **écran rayé** : plantage complet |

Ce que montrent ces chiffres :

- **Erreurs rares** : environ une toutes les quelques passes, soit quelques octets faux sur des millions de lectures.
- **Les deux pages sont touchées** (page 1 et page 31), dans les variantes 2, 3 et 7. La variante 1 n'est jamais touchée : elle ne fait pas d'`OUT &DF`.
- **Les octets lus sont entièrement faux**, pas un bit isolé :
  - `&A6` → `&46` (XOR `&E0`) ;
  - `&8A` → `&20` (XOR `&AA`) ;
  - `&A8` → `&C7` (XOR `&6F`).

  Ce n'est pas une ligne de donnée coupée ou collée. On lit une donnée **pas encore stable** au moment où le Z80 échantillonne, ou **l'octet d'une autre adresse ou d'une autre page**.
- **Fonte abîmée** : le test s'est relancé et a recopié sa fonte depuis la cartouche pendant une période où les lectures étaient fausses en série. Des bits de chaque ligne de caractère sont perdus. Ensuite, la machine plante.

### CARTTEST (CART512) : plantages et page 12

| Photo | Observation |
|---|---|
| 225028 | **Figé dès la 1re passe** : passes `&0000`, trames `&0000`, carte des pages encore `????`. EN COURS : **test 1, page `&0C`** (12). |
| 230319 | Passe 1 terminée. Carte des pages : toutes `O` **sauf la page 12, marquée `!`**. Erreurs aux tests 1 à 8, de 1 à 2 par test. **INT/TRAME = `&32` (50) au lieu de 6**. Dernière erreur : test `&06` (RMR2), page `&07`, adresse `&3952`, attendu `&F2`, lu `&FE`. EN COURS : test 2, page `&09`. |
| 230240 | Écran couvert de caractères au hasard, compteurs illisibles : le programme est parti n'importe où et écrit dans l'écran. EN COURS : test 2, page `&0D` (?). |

Ce que montrent ces chiffres :

- **La page 12 est en cause dans deux essais indépendants** : le blocage au test 1 sur la page `&0C`, puis la page 12 marquée `!` dans la carte des pages.
- Il y a aussi des erreurs ailleurs : test 6 en page 7, en ROM basse par RMR2, avec `&F2` lu `&FE`, ici un seul bit faux. Les erreurs ne sont donc pas limitées à la page 12.
- Après les erreurs, l'état de la machine se dégrade complètement : interruptions mal comptées, écran écrasé. C'est le comportement d'un code exécuté depuis la cartouche qui a lu une ou plusieurs mauvaises instructions, ce qui ressemble beaucoup au plantage aléatoire de Sonic.

---

## 3. Déductions

1. **Le problème vient des lectures de la cartouche émulée, pas d'une fuite RAM.** Cela explique qu'un LEAKTEST propre aille avec un Sonic qui plante : un jeu en cartouche exécute son code directement depuis la cartouche, et une seule instruction mal lue suffit à le faire planter.
2. **Les erreurs sont aléatoires et rares, et les octets sont faux en entier.** Cela correspond à une **marge de timing trop juste** : la donnée est présentée trop tard sur le bus, ou la page n'est pas encore prise en compte quand la lecture arrive. Les variantes avec `OUT &DF` sont touchées, celle sans `OUT &DF` ne l'est pas. La commutation de page juste avant la lecture semble donc aggraver le problème.
3. **La page 12 revient deux fois.** Hypothèse à vérifier : avec une cartouche de 512 Ko, c'est peut-être là que le firmware passe d'une zone de stockage à une autre (RAM du RP2350 vers SRAM externe, ou d'un bloc SRAM à un autre). Si la page 12 est la première page servie par la SRAM externe, son temps d'accès est probablement en cause.
4. **SRAM lot 2116.** Sur les cartes connues, les lots 2116 et 2325 de l'AS6C8008-55ZIN ont des timings différents du lot 1819. Si le réglage du firmware a été fait avec une SRAM 1819, la marge peut manquer avec une 2116. Cela suffirait à expliquer des erreurs rares et aléatoires.
5. **Mais des erreurs touchent aussi la page 1** (CARTCFG) **et la page 7 via RMR2** (CARTTEST). Si ces pages sont gardées dans la RAM du RP2350 et non dans la SRAM, la SRAM n'est pas la seule cause. Il faudrait alors regarder la réponse aux lectures juste après un `OUT &DF` ou un changement RMR2 : prise en compte de la nouvelle page, ou délai entre /MREQ et la présentation de la donnée sur le 6128+.

---

## 4. Pour reproduire et isoler

Sur ce 6128+, avec la même carte :

| Essai | Ce qu'il permet de trancher |
|---|---|
| **CART128.CPR** (8 pages), 10 min | Si les 8 pages sont toutes servies depuis la RAM du RP2350 : aucune erreur → la SRAM ou son timing est en cause ; erreurs → c'est la réponse du bus elle-même (commutation `&DF` / RMR2). |
| **CART256.CPR** (16 pages) | Les erreurs apparaissent-elles à partir de la page 12 ? |
| **CART512.CPR** plusieurs fois | La page 12 est-elle toujours celle qui tombe ? |
| Même carte sur un 6128+ connu bon, ou carte **SRAM 1819** sur ce 6128+ | Séparer l'effet de la carte (lot SRAM) de celui de l'ordinateur. |
| Firmware avec un délai de lecture SRAM allongé (si le réglage existe) | Si les erreurs disparaissent, la marge SRAM est confirmée. |

Ce qui aiderait de ton côté :

- **la répartition des pages d'une cartouche de 512 Ko** entre la RAM du RP2350 et la SRAM : la page 12 est-elle une frontière ?
- **le réglage de timing de lecture SRAM** et le lot de SRAM avec lequel il a été validé.

---

## 5. Résumé en une phrase

Sur ce 6128+ avec SRAM 2116, la cartouche émulée renvoie de temps en temps un octet faux, surtout autour d'un `OUT &DF` et sur la page 12 de CART512, ce qui suffit à faire planter un jeu comme Sonic. Ce comportement ressemble à une marge de timing trop juste en lecture, probablement liée au lot de SRAM, à confirmer avec CART128 et une carte SRAM 1819.
