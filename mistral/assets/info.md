# Assets de référence et de diagnostic

Ces fichiers sont des documents de travail fournis pour le pilotage. Leur présence dans `mistral/assets` ne les transforme pas en assets utilisables dans le jeu.

## Vidéo d'inspiration artistique

- `Screen_Recording_20261222_161458_Google.mp4` : enregistrement Android de 38,56 s ajouté par Charlie. Les images montrent visiblement une arène **Dofus**, avec le titre « Volcasaurus - Pandawa - 3.8.4.9 - Release » et une interface Ankama.
- **Inspiration uniquement : IL NE FAUT PAS CHERCHER À REPRODUIRE LA VIDÉO À L'IDENTIQUE.** Ne copier ni personnages, boss, arènes, damier/croix, sorts, animations, trajectoires, FX, interfaces, textes, sons ou timings.
- Ne pas extraire ses images ou ressources pour le jeu, ne pas la dupliquer ailleurs dans le dépôt et ne pas utiliser ses captures comme preuves avant/après. Les livraisons doivent montrer des créations originales de **Zimut**, à vitesse normale.
- Pour les chantiers FX d’attaque et décors de donjon, ne retenir que les principes de fluidité, d’intensité, de visibilité des héros et invocations, d’ancrage, de proportions et de continuité geste–effet. Ne pas reproduire son arène, sa grille, ses sorts, ses gestes, ses trajectoires, ses FX, son interface, ses textes, ses sons ou ses timings.
- Les exigences communes sont dans `../README.md` et `../REFERENCE_QUALITE_VISUELLE.md`. Les recettes spécialisées sont préparées dans des PR indépendantes : `docs/zimut2/phase3/RECETTE_DONJON.md` (D1–D8), `docs/zimut2/phase4/RECETTE_ANDROID.md` (R1–R11), `docs/zimut2/phase5/phase5_8_2.md` (R2.1–R2.8) et `docs/zimut2/phase5/phase5_8_3.md` (pilote puis exemples par classe). Ces chemins sont cités en code inline car les fichiers peuvent ne pas encore exister sur la branche transversale.

## Vidéos Zimut de diagnostic phase 3

- `Screen_Recording_20261222_112008_Zimut~2.mp4`
- `Screen_Recording_20261222_112008_Zimut~5.mp4`
- `Screen_Recording_20261222_112008_Zimut~6.mp4`

Ces vidéos servent à reproduire les signalements d'enfoncement, de disparition ou d'occlusion dans la Sylve. Elles ne sont pas une direction artistique à copier. L'échantillonnage précédent n'a pas établi la cause des signalements : toute nouvelle session doit consigner build, mode, scène, position et caméra, reproduire sur le build courant et diagnostiquer avant de proposer un correctif. Ne pas présumer un bug de cache ou rouvrir les correctifs #632/#638 sans preuve.

Voir [../README.md](../README.md), [../ETAT_DES_LIEUX.md](../ETAT_DES_LIEUX.md) et [../REFERENCE_QUALITE_VISUELLE.md](../REFERENCE_QUALITE_VISUELLE.md).
