# C3TEST — écritures en configuration C3 vers la page 3

**Fichier :** `c3test.asm` + `cpclib.asm` · **Binaire :** `C3TEST.BIN`

```
MEMORY &7FFF:LOAD"C3TEST.BIN",&8000:CALL &8000
```

## Question posée
En configuration RAM **C3** (`OUT &7F00,&C3`), la page de base 3 (celle de l'écran, `#C000`) apparaît aussi en `#4000`. Tout ce qu'on écrit par `#4000` doit donc arriver dans la page 3, sans toucher la page 1, quelle que soit l'instruction qui écrit.

Deux machines très différentes répondent à cette question. Le test demande donc au départ laquelle on teste :

| Touche | Machine | Qui fait le C3 |
|---|---|---|
| **4** | 464 / 664 + extension (PicoCPC…) | **C3 émulé** : le 464 n'a pas cette configuration. L'extension sert les lectures en `#4000` et renvoie les écritures dans la DRAM de la page 3. Sur la PicoCPC, c'est sa broche **GPIO33** mise à 0 pendant le cycle : la carte redirige alors l'écriture vers la page 3. |
| **6** | 6128 | **C3 natif** : c'est le PAL de la carte mère qui décode. Une erreur désigne la carte mère ou la DRAM. |

Sans touche pendant environ 14 s, le test part avec « machine non précisée ». Il vérifie aussi lui-même si C3 agit : si `#4500` lu en C3 ne montre pas ce qui a été écrit en `#C500` en C0, il ajoute **« C3 SANS EFFET »** (464 sans émulation du C3 : tout est alors en erreur, c'est normal).

**Origine (11/2026).** Sur un 464 avec PicoCPC, la démo *phX* laissait des **points jaunes parasites sur le clown**. Elle écrit son image en C3 par `#4000`, et quelques écritures sur des milliers se perdaient. La broche GPIO33 passait à 0 trop tard dans le cycle : l'écriture partait alors dans la page 1. Ce délai dépend de la machine, il est réglable dans le firmware (`TIM … c3`, voir plus bas). MAPTEST ne voyait rien : il n'écrit que 384 octets, par `LD` et `PUSH`, deux formes que ce défaut épargnait justement en partie.

## Déroulement
La zone testée couvre **6 Ko de la page 3**. Dans chacun des 8 blocs de 2 Ko de l'écran, ce sont les octets `#x500-#x7FF` : lignes de texte 16 à 24, plus les 48 octets cachés. On la voit en `#C500…` en C0 et en `#4500…` en C3. Les écritures se voient donc **à l'écran**, dans le bas, comme sur le clown. Les lignes 0 à 15 gardent le tableau.

Interruptions et ROM coupées. Pour chaque test (sauf 8) :
1. En C0, la zone reçoit l'**inverse** de la valeur attendue, et la page de base 1 (`#4500…` en C0) reçoit un motif de référence (`#3C`).
2. En C3, écriture de toute la zone par `#4500…`, avec la forme d'instruction du test.
3. Retour en C0 : relecture de la zone par `#C500…` (ligne du test) et de la page 1 (ligne A).

Chaque passe fait **16 tours**, avec une valeur différente à chaque tour.

| Ligne | Test | Ce qui est fait en C3 | Ce que ça vise |
|---|---|---|---|
| 0 | `LD (HL),A` | Boucle d'écritures isolées, motif `L xor (H and #3F) xor clé` | Écriture juste après un M1 court |
| 1 | `LDIR` | Copie de 256 octets par page depuis `#A000` (page 2) | Rafale lecture / écriture, une écriture toutes les 21 T |
| 2 | `LDI` déroulés | Même copie, 16 `LDI` d'affilée | Rafale, une écriture toutes les 16 T |
| 3 | `PUSH` déroulés | 384 `PUSH` par bloc, mot (`clé xor #5A`, `clé`) | Deux écritures rapprochées, sans M1 entre elles |
| 4 | `LD (IX+d),A` | 8 écritures indexées par tour de boucle | Écriture après un long M1 (préfixe) et la lecture de `d` |
| 5 | `INC (HL)` | Zone préparée à `clé - 1`, chaque octet incrémenté | Lecture C3 puis écriture du même octet |
| 6 | `OUT` C3 + `LD (HL),A` + `OUT` C0 | Pour chaque octet : passage en C3, écriture, retour en C0 | Écriture **juste après le changement de configuration** |
| 7 | `OUT` C3 + `PUSH` + `OUT` C0 | Même chose avec un `PUSH` par mot | Rafale juste après le changement de configuration |
| 8 | C0 écr. → C3 lect. | Zone écrite par `#C500…` en C0, relue par `#4500…` en C3 | Lecture C3 (PicoCPC : la page 3 lue par `#4000`) |
| 9 | C3 écr. → C3 lect. | Après le test 2, relecture par `#4500…` sans quitter C3 | Cohérence de la lecture C3 après des écritures C3 |
| A | Fuite page 1 | Relecture de la page de base 1 après chaque test | Les écritures C3 ne doivent **pas** aller dans la page 1 |

## Écran
Pour chaque ligne :
- **ERR** : nombre d'erreurs cumulé depuis le lancement (saturé à `FFFF`) ;
- **ADR** : adresse de la dernière erreur, vue en C0 (`#Cxxx`) ou en C3 (`#4xxx`) ;
- **ATT** : valeur attendue ;
- **LU** : valeur lue.

Le numéro de passe s'affiche en haut à droite. Bord **vert** : tout est à 0. Bord **rouge** : au moins une erreur.

## Interpréter
| Observation | Conclusion probable |
|---|---|
| Erreurs en 0, 2, 6 et en A, rien en 1, 3, 7 | Écritures C3 **parties dans la page 1** quand l'écriture suit de près un M1. PicoCPC : GPIO33 à 0 trop tard, délai `c3` à réduire. |
| Erreurs en A seulement | La page 3 reçoit bien l'écriture, mais la page 1 aussi : l'extension ne bloque pas l'écriture interne. |
| Erreurs en 6 et 7 seulement | Changement de configuration pris en compte trop tard après l'`OUT`. |
| Erreurs en 5, 8 ou 9 | **Lecture** C3 fausse (PicoCPC : copie de la page 3 servie en `#4000` pas à jour). |
| Tout en erreur, « C3 SANS EFFET » | Pas de C3 sur cette machine (464 sans extension, ou extension qui n'émule pas C3). |
| Erreurs rares sur un 6128 | PAL, DRAM de la page 3 ou alimentation : comparer avec MEMTEST et RAMTEST. |

## Réglage sur la PicoCPC (firmware d'origine de ce dépôt)
Le moment où GPIO33 passe à 0 se règle **à chaud** par la commande USB `TIM settle fl mreq_off c3`. Le 4e nombre est le délai `c3`, de 1 à 16 cycles PIO de 2,8 ns après le début de l'accès. Il se règle aussi dans `0:/TIMING.TXT` avec `c3=N` sur la ligne du modèle. Laisser C3TEST tourner pendant qu'on change la valeur donne directement la fenêtre de bon fonctionnement de la machine.

## Résultats de référence (PicoCPC, 464, 29/11/2026)
Délai `c3` changé à chaud pendant que C3TEST tourne. Le tableau donne les erreurs nouvelles sur une passe (16 tours) :

| `c3` | 0 | 2 | 5 | 6 | 8 | 9 | A | Lecture |
|---|---|---|---|---|---|---|---|---|
| 1 à 6 | | | des milliers | | des milliers | des milliers | | GPIO33 trop tôt : **lectures C3 fausses** |
| 7 | 0 | 0 | 1 080 | 0 | 593 | 559 | 0 | limite basse |
| **8 à 14** | 0 | 0 | 0 | 0 | 0 | 0 | 0 | **bon** |
| 15 | 547 | 0 | 0 | 260 | 0 | 0 | 396 | limite haute : écritures parties dans la page 1 |
| 16 | 13 072 | 2 | 0 | 7 707 | 0 | 0 | des milliers | ancien réglage : points jaunes sur le clown de *phX* |

Les lignes 1, 3, 4 et 7 (`LDIR`, `PUSH`, `LD (IX+d)`) restent à 0 partout : ces écritures arrivent plus tard dans leur cycle et tolèrent un GPIO33 tardif. C'est pourquoi MAPTEST, qui écrit par `PUSH`, ne voyait pas le défaut.

Le firmware utilise maintenant **11**, le centre de la fenêtre de ce 464. Une autre machine (Gate Array, DRAM, température) peut avoir une fenêtre décalée : C3TEST permet de la retrouver.

## Limites
- **Pas d'interruptions.** Une démo écrit aussi en C3 depuis sa routine d'interruption ; ce cas n'est pas testé à part (les cycles d'écriture sont les mêmes).
- **Pas d'exécution de code en C3.** Voir MAPTEST, lignes 7 et 8.
- **Clavier lu sans le firmware.** Sur une PicoCPC, une touche « tapée » par le pont USB passe par le firmware du CPC et n'est pas vue : choisir au vrai clavier.
