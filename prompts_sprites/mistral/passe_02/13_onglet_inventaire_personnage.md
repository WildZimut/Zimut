# 13 — Fenêtre Personnage : onglet INVENTAIRE

## Objectif
Ajouter un onglet **INVENTAIRE** dans la fenêtre Personnage, pour tout ce qui n'est pas du stuff
(consommables et futurs items) — et rendre la fenêtre accessible au-delà de « Mes Parties ».

## État actuel
- `CharacterSheetUI.gd` : onglets CARACTÉRISTIQUES (via `StatEffects`, affichage = calcul), sorts,
  voies… mais **aucun inventaire** des items non-stuff (qui n'existent pas encore, cf.
  `08_consommables_equipements.md` — les deux chantiers doivent s'aligner sur la même structure de
  données).
- La fenêtre Personnage n'est accessible que depuis « Mes Parties ».

## Périmètre proposé
1. Onglet INVENTAIRE : liste des items possédés (consommables, matériaux si pertinent), quantités,
   effets, origine (donjon, village, coffre de salle) ; lien direct avec l'emplacement
   « Consommables » de la fenêtre Équipements (poser / retirer depuis l'onglet).
2. **Accessibilité** : rendre la fenêtre Personnage ouvable depuis d'autres écrans (villes de
   Conquête, villages de la Sylve — par le menu existant), sans bloquer les états de jeu en cours
   (combat, intérieur).

## Garde-fous
- La fiche reste véridique : tout ce qui est affiché doit être ce que le combat calcule
  (principe `StatEffects`).
- Sauvegardes rétro-compatibles (inventaire absent = vide).
- Alignement préalable avec le modèle de données de `08` avant d'écrire le code.

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_progression.gd tests/test_combat.gd`
- Nouveau test : ouverture depuis chaque nouvel écran d'origine, ajout/retrait d'item, quantités
  cohérentes avec l'équipement consommable.
