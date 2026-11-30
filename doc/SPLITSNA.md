# SPLITSNA — écran découpé par interruptions (sauvegarde et restauration .SNA)

**Fichier :** `src/splitsna.asm` · **Binaire :** `build/SPLITSNA.BIN`

## Pourquoi
Trouvé avec **Alcon** (cartouche CPR) sur **6128 + PicoCPC**, le 30/11/2026. Une sauvegarde `.SNA` du jeu se faisait bien (le jeu continuait), mais **l'instantané rechargé restait figé**.

Alcon découpe l'écran en plusieurs « trames CRTC » : son gestionnaire d'interruptions lit la VSYNC sur le PPI, compte les interruptions depuis la dernière VSYNC, et à chaque rang écrit les registres CRTC de la zone suivante. Un `.SNA` ne contient que les registres CRTC **du moment de la sauvegarde**, pas la position du balayage. Au rechargement, le CRTC repart du début d'une trame avec les registres d'une zone sans VSYNC. Il n'y a plus jamais de VSYNC, le compteur du jeu s'arrête et le jeu attend sans fin.

Correction côté PicoCPC (firmware maison) :
- la PicoCPC tient un journal des écritures CRTC, avec le numéro de l'interruption pendant laquelle chacune a eu lieu ;
- à la sauvegarde, elle mesure à quel rang de l'image tombe l'interruption détournée ;
- au chargement, le chargeur remet les registres du début de l'image, attend la VSYNC, rejoue les écritures du jeu à leur rang, puis lui rend la main juste avant la bonne interruption.

Le rang et les écritures sont rangés dans le `.JSON` qui accompagne le `.SNA` (clé `crtc_frame`).

Ce test reproduit ce schéma sans dépendre d'un jeu.

## Lancement
`MEMORY &7FFF:LOAD"SPLITSNA.BIN",&8000:CALL &8000`, sur 464, 664 ou 6128. Pas sur CPC+ : les registres de l'ASIC ne sont pas encore sauvegardés.

## Fonctionnement
L'image de 312 lignes est faite de **3 trames CRTC de 13 rangées** (R4 = 12) :

| Zone | Lignes | Rangées affichées | VSYNC |
|---|---|---|---|
| Z0 | 0–103 | 0–7 | non (R7 = 127) |
| Z1 | 104–207 | 8–15 | non (R7 = 127) |
| Z2 | 208–311 | 16–23 | **oui** (R7 = 4, ligne 240) |

Le gestionnaire d'interruptions lit la VSYNC **en premier**, comme Alcon, puis :
- **rang 0** (interruption de la VSYNC) : R7 = 127, adresse d'écran de Z0 ;
- **rang 3** : adresse d'écran de Z1 ;
- **rang 5** : R7 = 4 et adresse d'écran de Z2. C'est cette écriture qui donne la VSYNC suivante.

## Écran
- **Images** : compteur qui doit avancer (une image toutes les 20 ms).
- **Images IRRÉGULIÈRES** : VSYNC arrivée après un autre nombre d'interruptions que 6. Doit rester à `0000`.
- **Images SANS VSYNC** : 12 interruptions de suite sans VSYNC. Doit rester à `0000`.
- **Interruptions** : compteur total.
- Bord **vert** = aucune anomalie, **rouge** = au moins une.

Les compteurs d'anomalies ne démarrent qu'après 50 images en phase.

## Procédure (PicoCPC)
1. Lancer SPLITSNA, attendre le bord vert.
2. Sauvegarder (bouton SNA ou commande `SNAP`). Le compteur d'images doit continuer, bord vert.
3. Recharger l'instantané (redémarrage bouton SNA enfoncé, ou commande `BOOTSNA`).
4. Le compteur d'images doit repartir depuis sa valeur sauvegardée, **bord vert**, IRRÉGULIÈRES et SANS VSYNC à `0000`.
5. Refaire 2 à 4 plusieurs fois : chaque sauvegarde tombe à un rang différent.

## Interpréter
| Observation | Piste |
|---|---|
| Après rechargement, compteur d'images figé, SANS VSYNC qui monte | CRTC rechargé sans être remis en phase : plus de VSYNC |
| IRRÉGULIÈRES +1 à chaque rechargement, puis stable | phase approximative : la VSYNC ou l'interruption de reprise arrive au mauvais rang, le programme se recale seul |
| Rouge sans aucune sauvegarde | Gate Array ou CRTC : interruptions mal synchronisées sur la VSYNC (voir GATEST) |
