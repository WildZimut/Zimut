# Commandes de planches « façon Wakfu » pour Mistral

Ces fiches décrivent, Nation par Nation, les **6 planches** qui donnent à une zone le rendu de la Sylve en vue
Iso (bêta). Elles sont générées par `generer.py` : modifier les textes là-bas puis relancer
`python3 prompts_sprites/mistral/generer.py`.

| Nation | Fiche |
|---|---|
| Brasier — Terres de Cendre | [brasier.md](brasier.md) |
| Brumes — Marais des Brumes | [brumes.md](brumes.md) |
| Montagne — Hauts Pics du Givre | [cimes.md](cimes.md) |
| Vents — Plateau des Vents | [vents.md](vents.md) |
| Ombres — Nécropole d'Ombre | [ombres.md](ombres.md) |
| Désert — Dunes Perdues | [sables.md](sables.md) |
| Marées — Côtes des Marées | [marees.md](marees.md) |
| Cristaux — Caverne de Cristal | [cristaux.md](cristaux.md) |
| Rouages — Ateliers des Rouages | [rouages.md](rouages.md) |

## Les 6 planches d'une Nation

| Planche | Grille | Chemin dans le dépôt | Outil de découpe |
|---|---|---|---|
| Tuiles de sol | 4 × 4 | `prompts_sprites/sols/<nation>_tuiles.png` | `tools/sol_tuiles.py <nation>` |
| Végétation et cultures | 5 × 5 | `prompts_sprites/decors_wk/<nation>_vegetation_v3.png` | `tools/decor_wk.py <nation>` |
| Village (1 case) | 5 × 5 | `prompts_sprites/decors_wk/<nation>_village.png` | idem |
| Grands bâtiments (parvis) | 4 × 4 | `prompts_sprites/decors_wk/<nation>_grands_batiments.png` | idem |
| Sites | 4 × 4 | `prompts_sprites/decors_wk/<nation>_sites.png` | idem |
| Entrées de donjon | 4 × 4 | `prompts_sprites/decors_wk/<nation>_donjons.png` | idem |

## Règles à rappeler à chaque demande

1. **Une planche à la fois**, avec le bloc « Style commun » en tête et les planches de la Sylve jointes en référence.
2. **Ordre des cases strict** (ligne par ligne, de gauche à droite) : les outils nomment les fichiers d'après la
   position. On adapte le *contenu* de chaque case à la Nation, jamais l'ordre.
3. **Un seul objet par case**, 75 à 85 % de la hauteur de la case, rien ne déborde ; fond blanc pur #FFFFFF ;
   **aucune plaque de sol sous les objets** (sauf le parvis des grands bâtiments) ; aucun texte.
4. **Envoi en fichier image binaire** sur `main` (jamais en texte ni en base64 : la planche arrive abîmée),
   après avoir vérifié que le PNG s'ouvre en 2048 × 2048. Ne pas toucher aux fichiers existants d'une autre Nation.
5. Si le résultat ne convient pas, demander une **correction ciblée** (case n°, défaut) plutôt qu'une nouvelle
   planche complète : le style reste homogène.

## Après réception

Claude vérifie chaque planche (lisibilité, ordre, plaques, couleurs), la compare au décor en place, la découpe
(`tools/sol_tuiles.py`, `tools/decor_wk.py`), corrige si besoin (plaques, teinte de la pierre), puis l'intègre.
Le jeu prend automatiquement le dossier `assets/sprites/decor/<nation>_wk/` et les tuiles `<nation>_wk_*` dès
qu'ils existent.

### Cas du Brasier

La seule zone du Brasier, les **Terres de Cendre**, est aujourd'hui une **île peinte** en vue Iso
(`brasier_cendres_peint`). Les planches du Brasier serviront si l'on passe cette zone en carte générée façon Wakfu
(réglage à ajouter), et dès maintenant pour les combats et les futures zones du Brasier.
