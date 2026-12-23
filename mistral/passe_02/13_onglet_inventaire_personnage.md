# 13 — Fenêtre Personnage : onglet INVENTAIRE

## Objectif
Ajouter un onglet **INVENTAIRE** dans la fenêtre Personnage pour tout ce qui n'est pas du stuff
(consommables et futurs items), et rendre la fenêtre accessible au-delà de « Mes Parties ».
Chantier **phase 5** (interface Personnage) — à aligner au préalable avec
`08_consommables_equipements.md` (même structure de données).

## État actuel (`zimut-2.0`)
- Fiche Personnage unifiée : cinq onglets (PR #627, `CharacterSheetUI`) — pas d'inventaire des
  items non-stuff.
- L'inventaire existe côté données : `data["inventory"]` + équipement par classe
  (`ProgressionManager`) ; la fenêtre Équipements (`TeamEquipmentUI`) est l'écran d'équipement.
- La fiche n'est accessible que depuis « Mes Parties ».

## Périmètre proposé
1. Onglet INVENTAIRE : items possédés (consommables d'abord), quantités, effets, origine ; poser /
   retirer depuis l'onglet (lien direct avec l'emplacement Consommables d'Équipements).
2. **Accessibilité** : ouvrir la fiche Personnage depuis d'autres écrans (villes, villages) sans
   bloquer les états en cours (combat, intérieur).

## Garde-fous
- Fiche véridique : tout affiché = ce que le moteur calcule.
- Sauvegardes rétro-compatibles (inventaire absent = vide).
- Une PR indépendante ; ne pas refaire la fiche unifiée #627, l'étendre.

## Vérifications
- `godot --headless -s tests/test_progression.gd tests/test_combat.gd`
- Nouveau test : ouverture depuis chaque nouvel écran, ajout/retrait d'item, cohérence avec
  l'équipement consommable.
