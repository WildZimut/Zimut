# Phase 5.4 — Fiche Personnage et activation du parcours moderne

## Comportement des parties

L'écran de création crée désormais les nouvelles parties avec le marqueur
`mastery_rules_version: 1`. Les appels historiques à new_game gardent leur
signature compatible ; le quatrième argument active explicitement la nouvelle
règle. Aucune sauvegarde existante n'est convertie automatiquement (même après
chargement, import ou migration additive). Les anciens bonus acquis, voies,
styles et builds restent disponibles pour ces sauvegardes. Une conversion
volontaire avec traitement des gains historiques nécessitera sa propre
validation de migration avant d'être proposée aux joueurs.

Dans le parcours moderne :
- quatre onglets Équipements, Caractéristiques, Maîtrise, Sorts. La fiche
  Équipements, son aperçu 3D et les objets effectivement portés sont conservés.
  Builds accessibles via leur action dédiée ; talents communs depuis Maîtrise.
- choix du build actif aux niveaux individuels 1/10/30/60, sélection gratuite
  hors combat, options dépendantes de la voie, descriptions des effets et
  sorts réservés. La configuration ne touche ni l'or, ni les objets, ni les
  niveaux de sorts, ni les talents communs.
- la sélection moderne ne cumule pas les anciens rangs et rendements de voie
  ni les bonus de cohérence des styles. Les styles restent dans les catalogues
  et dans le parcours de compatibilité.
- les vocations ne sont accessibles qu'au niveau 60 ; leurs sorts gardent
  aussi le niveau requis dans sorts.txt. Même filtrage dans les builds, la
  progression et le déploiement. Changer de vocation ne détruit pas les niveaux
  des sorts appris, mais les empêche d'être utilisés/améliorés hors vocation.
- les quatre libellés de maîtrise sont visibles ; faute de nouvelle tenue
  distincte validée, le stade Héros conserve le modèle 3D de Maître.
- l'API de choix exige le contexte hors combat. Les écrans actuels de fiche
  sont ouverts hors combat ; un appel de consultation en combat peut passer
  `in_combat = true` et les choix sont alors désactivés et refusés.

## Validation

Test dédié dans la CI : création sans écriture de slot, progression, refus en
combat, vocation et niveau des sorts indépendants, respec, sauvegarde JSON et
build actif, compatibilité et navigation dans la fiche. Les tests historiques
continuent à utiliser leur parcours de compatibilité explicite ou par défaut.
Le test de l'interface désactive uniquement la prévisualisation 3D pour
isoler les contrôles. Vérification visuelle et Android à réaliser au lot 5.5.
