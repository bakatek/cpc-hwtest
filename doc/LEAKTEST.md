# LEAKTEST — fuites de l'extension vers la RAM de base

**Fichier :** `leaktest.asm` + `cpclib.asm` · **Binaire :** `LEAKTEST.BIN`

## Question posée
Quand on écrit dans une page d'extension (octet `LT_CFG`, envoyé sur le registre `BASE_R`), la **RAM interne** (#4000-#7FFF en C0) reçoit-elle aussi l'écriture ? Et **dans quelles conditions** : rafales avec la page déjà sélectionnée, ou écriture **juste après** l'OUT de sélection ?

Origine : MEMTEST signale une fuite (test 0B) après des rafales PUSH sur la page &C4 d'un 464 avec PicoCPC (octets de base remis à &00 = valeur du premier motif PUSH).

## Registre de sélection (`BASE_R`, modification de Rodrik du 29/11/2026)
Le même octet ne désigne pas la même page selon le registre : en `#7Fxx` (forme Gate Array) la page est donnée par les bits 3-5 (pages 0-7) ; en `#7Exx` (registre « RAM7 ») par les bits 3-6 (pages 8-15). L'ancienne version sélectionnait la page en `#7FC0` dans les boucles 4-6 alors que `lt_sel` et les vérifications passaient par l'autre registre. La page écrite n'était donc jamais celle relue, et ces trois lignes donnaient le même nombre de « perdus » (`#4000`), que la mémoire soit saine ou non.

Désormais la sélection **et** le retour en config 0 passent par le même registre :
- `BASE_R` : `#7EC0` ou `#7FC0`, selon le registre à tester ;
- `LT_CFG` : l'octet de la page testée ;
- `RES_CFG` (`#C0`, config 0) : ne pas modifier.

## Pages testées (30/11/2026)
`BASE_R` et `LT_CFG` ne sont plus des constantes : le test passe tour à tour, une boucle de 6 scénarios par page, sur une liste de 8 pages :
- `&7FC4`–`&7FC7` : RAM étendue **interne** du 6128 (banque 0 ; sur 464 / 664 : 1re banque d'une extension) ;
- `&7FCC`, `&7FFF` : extension par le registre `#7Fxx` (banques 1 et 7) ;
- `&7EC4`, `&7EFF` : extension par le registre `#7Exx` (banques 8 et 15, PicoCPC 960 Ko).

Au départ, chaque page est détectée (`#A5` écrit dans la page, `#5A` en base `#4000`, la page doit relire `#A5` et la base garder `#5A`) ; les pages absentes sont sautées et marquées `----`. La valeur V change à chaque tour complet des pages.

L'écran ne montre que des **compteurs cumulés** : le tableau des scénarios (toutes pages confondues) et la ligne **PAGES** (fuites + perdus par page). Rien ne change de page en page à l'écran ; une page fautive se repère sur la ligne PAGES.

Validé le 30/11/2026 sur 6128 + PicoCPC (960 Ko) : 8 pages présentes, 0 fuite, 0 perdu.

## Déroulement
La RAM de base #4000-#7FFF contient un motif de référence (`L xor H xor #3C`). Pour chaque scénario :
1. **pré-remplissage lent** de la page avec `~V` (page fixe), puis contrôle de la base → statistiques de la ligne 0 ;
2. le **scénario** écrit `V` dans toute la page ;
3. contrôle de la page (**Perdu** = octet qui n'a pas reçu V) et de la base (**Fuite** = octet de base modifié, aussitôt réparé).

`V` change à chaque boucle : `#00`, `#FF`, `#55`, `#AA`.

## Scénarios
| Ligne | Scénario | Accès |
|---|---|---|
| 0 | Remplissage lent (référence) | `LD (HL),A` en boucle (~1 écriture / 9 µs), page fixe |
| 1 | PUSH déroulés | 8 192 PUSH (2 écritures consécutives sans lecture d'instruction), page fixe |
| 2 | LDI déroulés | 8 Ko copiés dans la page (lecture + écriture), page fixe |
| 3 | LD (HL),A déroulés | ~1 écriture / 3 µs, page fixe |
| 4 | OUT + écriture immédiate | pour chaque octet : `OUT page`, `LD (HL),A`, `OUT C0` |
| 5 | OUT + 4 NOP + écriture | idem avec ~4 µs entre la sélection et l'écriture |
| 6 | OUT + PUSH immédiat | `OUT page`, `PUSH`, `OUT C0` (×8 192) |

## Écran
Colonnes : **Iter** (nombre de passages), **Fuite** (octets de base modifiés, cumul), **Adr.** et **Lu** (dernière fuite : adresse, valeur lue), **Perdu** (octets non reçus par la page, cumul). Valeurs en hexadécimal. La ligne 0 n'a pas de colonne « Perdu » significative, et son **Iter** augmente 6 fois plus vite que les autres (un pré-remplissage avant chacun des 6 scénarios).

## Interpréter
| Observation | Conclusion probable |
|---|---|
| Fuites en 1 (et 6), pas en 0/3/4/5 | les **écritures consécutives** (PUSH) sont mal gérées par l'extension, page déjà sélectionnée |
| Fuites ou pertes en 4 mais pas en 5 | **sélection de page trop lente** : l'écriture arrive avant que la nouvelle config soit active |
| Pertes en 4/6 sans fuites | écriture perdue (ni base ni page) au moment du changement de page |
| Fuites partout, même en 0 | décodage, signal RAMDIS ou **connecteur** |
| Valeur lue = V | c'est bien l'écriture du scénario qui fuit |

## Utilisation
Laisser tourner quelques minutes et relever le tableau. Refaire après nettoyage du connecteur d'extension, puis sur un autre CPC si possible. Le tableau est directement transmissible au développeur de l'extension.
