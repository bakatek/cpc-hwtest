# CARTCFG — code exécuté depuis une cartouche pendant les changements de configuration

**Fichier :** `src/cartcfg.asm` · **Cartouche :** `build/CARTCFG.CPR` (512 Ko, 32 pages)

## Pourquoi
Trouvé avec **Alcon** (cartouche CPR) sur **6128 + PicoCPC**, le 29/11/2026. Le jeu plantait au hasard : intro qui redémarre, son en boucle, opcodes faux, pendant l'intro comme pendant la partie.

La PicoCPC met la cartouche dans sa SRAM et **sert elle-même chaque lecture** de la cartouche. Le Z80 lit donc ses instructions dans la Pico pendant que son propre code envoie des `OUT &7Fxx` (configuration RAM, banques de l'extension) et des `OUT &DFxx` (page de cartouche). À chaque OUT, la Pico doit reprogrammer ses automates (PIO) avant le cycle suivant, alors que ce cycle est justement un **fetch dans la cartouche**, le plus pressé de tous. Sur un CPC sans PicoCPC, le test doit passer à 100 %.

Défauts trouvés avec ce scénario (firmware PicoCPC original, détails dans le dépôt du firmware) :
1. **Changement de banque** (`OUT &7FC8`…) recalculé entièrement, en ~750 cycles du RP2350 : le fetch suivant était servi trop tard, octet faux.
2. **Reprogrammation du quart du fetch en cours** pendant ce fetch : octet faux, ou plantage.
3. **Rafraîchissement (RFSH) qui attendait le core1** : quand le core1 finissait en retard le travail d'un fetch, le PIO restait bloqué sur la décision du rafraîchissement. Son anti-rebond de fin de cycle fusionnait alors le cycle suivant (une lecture d'opérande) avec le rafraîchissement. Ce cycle n'était pas servi et le Z80 lisait un octet faux au hasard. Corrigé en laissant le PIO traiter seul le rafraîchissement.
4. **Cas « mix »** (C1 / C3 avec la cartouche en `#C000`) : le même quart sert la cartouche en lecture et la page 7 de l'extension en écriture.
5. **Écriture C1 / C3 sous la ROM haute partie dans la RAM du CPC** (30/11/2026). Après `OUT &7FC1` exécuté depuis la cartouche, la PicoCPC ne reprogrammait pas tout de suite le quart `#C000` : c'est celui d'où vient le code, et changer ses automates pendant un fetch fausse l'octet lu. Mais l'aiguillage des écritures (signal RAMDIS) est décidé au tout début du cycle d'écriture, avant que le processeur de la Pico voie ce cycle. L'écriture en `#FF00+e` allait donc dans la RAM du CPC au lieu de la page 7 de l'extension. Le résultat restait juste tant que personne ne relisait cet octet : la relecture au tour C7 (variante 7) le montre. Corrigé en reprogrammant ce quart en dernier, au fetch suivant, mais seulement 24 cycles du RP2350 après la réponse : son automate a alors fini de servir l'octet. Reprogrammer seulement la partie « écriture » ne suffit pas ; l'essai a été abandonné (plantages). Avant la correction, la variante 7 échouait à chaque passe, au tour 7.

## Lancement
Charger `CARTCFG.CPR` comme une cartouche (PicoCPC : `|CRUN`). Il démarre seul, sans firmware.

**À utiliser sur un 6128, ou sur un CPC avec une extension mémoire** : il faut les configurations C4 à C7. Sinon, l'écran l'indique.

## Fonctionnement
- **Page 0** (ROM basse) : démarrage. Elle copie le programme en `#8000` et la routine de référence en `#0800`.
- **Pages 1 à 31** (`&DF #80+p`, vues en `#C000`) : la **routine de test**, au début de chaque page, suivie de données variées. Elle est exécutée depuis la **page 1** puis depuis la **page 31**, ROM haute active, ROM basse coupée (`&7F86`). La PicoCPC garde les premières pages d'une cartouche dans sa propre RAM (servies comme une ROM, le chemin le plus serré) et met les dernières dans sa SRAM (servies par les automates) : les deux chemins sont testés. Les pages ne sont pas vides, sinon la PicoCPC ne les chargerait pas.
- La même routine est d'abord exécutée **en RAM** (`#0800`), ce qui donne la **référence**, puis **depuis la cartouche**. Avant chaque exécution, les zones lues sont remplies de valeurs connues. Les 1 024 résultats doivent être identiques. Chaque résultat dépend de tous les précédents : un seul octet faux, opcode ou donnée, change la suite.

La routine fait 4 × 256 tours. Au tour `e`, la configuration est `#C0 + (e and 7) + 8 × banque`, avec banque = `(e / 8) and masque`. Les banques sont détectées au départ, au plus 8 par `&7F`. Les configurations C0, C1, C3 à C7 sont parcourues. **C2 est remplacée par C6** : C2 remappe aussi `#0000`–`#3FFF` (pages 4-5-6-7), où sont la pile, les tables et la routine de référence. Les autres configurations ne touchent jamais `#0000`–`#3FFF`.

À chaque tour :
1. `OUT &7F,cfg` (variantes 1, 3, 7) ;
2. **lecture immédiate** de `#7F00+e`, dans le quart `#4000` : RAM de base ou page d'extension selon la configuration ;
3. calculs à **opérandes immédiats** (octets lus dans la cartouche) ;
4. `OUT &DF,#81`, même page (variantes 2, 3, 7) ;
5. variante 7 : en C1 / C3, **écriture en `#FF00+e`**. Sous la ROM haute, elle va dans la **page 7 de l'extension**. Au tour C7 du même bloc de 8 tours (même banque), la routine relit aussi `#7F00+(e xor 6)` et `#7F00+(e xor 4)` : les octets écrits aux tours C1 et C3, vus par le quart `#4000`.

| Variante | Ce qui est testé |
|---|---|
| **1** | `OUT &7F` depuis la cartouche, toutes configurations et banques, lecture immédiate du quart `#4000` |
| **2** | `OUT &DF` seul : taux d'erreur de base des fetchs servis depuis la cartouche (sans changement de RAM) |
| **3** | `OUT &7F` + `OUT &DF` dans le même tour (le cas d'Alcon) |
| **7** | comme 3, plus les écritures C1 / C3 sous la ROM haute (cas « mix ») |

Interruptions coupées. Le test boucle sans fin.

## Écran
- Banques détectées et nombre de banques testées.
- **ERREURS** par variante, une colonne pour la page 1 et une pour la page 31 : nombre de passes dont le résultat diffère de la référence. Il doit rester à `0000`.
- **PASSES**.
- **Dernière erreur** : variante (+`&80` si page 31), tour fautif (0-&3FF), valeur attendue et valeur lue, **configuration de ce tour**.
- Mémoire, pour un diagnostic à distance (PicoCPC : `MEM 3000 48`) : `#3004` erreurs page 1 (4 × 16 bits), `#3020` erreurs page 31, `#3014` dernière erreur, `#3028` **première erreur** (variante, tour, attendu, lu), `#3002` passes.
- **EN COURS : VARIANTE n PAGE &DF &xx** : si la machine plante (écran figé ou redémarrage), c'est la variante qui tournait.
- Bord **vert** = aucune erreur, **rouge** = au moins une.

## Interpréter
| Observation | Piste |
|---|---|
| Erreurs en page 31 seulement | cartouche en SRAM (PicoCPC) : automates de /CE, marge du fetch |
| Erreurs en page 1 seulement | ROM servie par le core1 de la PicoCPC : réponse trop tardive |
| Erreurs en variante 2 | fetchs de la cartouche mal servis, même sans changement de RAM (marge du M1, rebonds) |
| Erreurs en 1 / 3, pas en 2 | traitement d'un `OUT &7F` trop lent pour le fetch qui suit (reprogrammation des automates) |
| Configuration fautive toujours `Cx` après un changement de banque (`C8`, `D0`…) | chemin du changement de banque |
| Erreurs en 7 seulement | cas « mix » (C1 / C3) : écriture vers l'extension depuis le quart de la cartouche |
| Redémarrage du CPC, `EN COURS` figé | octet faux sur un opcode ou une adresse de saut, le programme part ailleurs |

Laisser tourner au moins 10 minutes. Les défauts trouvés apparaissaient de quelques fois par minute à une fois toutes les quelques minutes.
