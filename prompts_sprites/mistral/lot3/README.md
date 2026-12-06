# Lot 3 : corrections et compléments (commandes Mistral)

Après le lot 2 (bâtiments), trois demandes. Fiches générées par `generer.py`.

| Demande | Fiche | Planches |
|---|---|---|
| Sols plus homogènes (rayures des Ombres, patchwork des Marées) | [sols_ombres_marees.md](sols_ombres_marees.md) | `prompts_sprites/sols/ombres_tuiles.png`, `marees_tuiles.png` (remplacent les actuelles) |
| Retouches du Brasier (4 éléments trop « Sylve ») | [brasier_retouches.md](brasier_retouches.md) | `prompts_sprites/batiments/brasier_retouches.png` (2 × 2) |
| Rives : berges, escaliers, cascades, pontons en angle… | [rives/](rives/) | `prompts_sprites/batiments/<nation>_rives.png` (4 × 4), 9 Nations (pas les Vents) |

**Priorité** : 1) sols, 2) retouches du Brasier, 3) rives (Sylve d'abord pour valider, puis les autres).

Règles habituelles : une planche à la fois, « Style commun » en tête, ordre des cases strict, un objet par case,
fond blanc pur sans plaque de sol ni d'eau, aucun texte, envoi en fichier PNG binaire 2048 × 2048 sur `main`.
