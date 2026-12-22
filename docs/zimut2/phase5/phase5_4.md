# Phase 5.4 — Fiche Personnage et activation du parcours moderne

> **État historique du lot 5.4.** Les mentions « quatre onglets » et les états d'activation
> ci-dessous sont datés. L'interface courante compte **cinq onglets : HÉROS, Équipements,
> Caractéristiques, Maîtrise, Sorts** (#627/#633). Pour l'état courant et les prochains lots,
> suivre [`mistral/ETAT_DES_LIEUX.md`](../../../mistral/ETAT_DES_LIEUX.md) et
> [`mistral/PHASE_05.md`](../../../mistral/PHASE_05.md). Ne pas recréer les modèles 3D.

## Comportement des parties

L'écran de création crée désormais les nouvelles parties avec le marqueur
`mastery_rules_version: 1`. Les appels historiques à new_game gardent leur
signature compatible ; le quatrième argument active explicitement la nouvelle
règle. Aucune sauvegarde existante n'est convertie automatiquement (même après
chargement, import ou migration additive). Les anciens bonus acquis, voies,
styles et builds restent disponibles pour ces sauvegardes. Une conversion
volontaire est proposée dans la fiche revue après les tests du 21/12 :
voir « Correctif interface et compatibilité » ci-dessous.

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

## Correctif interface et compatibilité

Retour utilisateur : une partie 2.0 créée avant la phase 5.4 n'avait pas le
marqueur des nouvelles règles et affichait encore six onglets V1. La
présentation n'est plus conditionnée par ce marqueur : cinq onglets dans
toutes les sauvegardes. Le bandeau Héros présente toutes les classes éligibles
à la partie, dont les cinq héros encore verrouillés lors d'une nouvelle partie
2.0. Les classes verrouillées ne peuvent pas être sélectionnées, ni par clic
ni par appel direct à la sélection. Les anciennes classes réservées aux
parties V1 ne reviennent pas dans le roster 2.0.

Après clarification utilisateur : Héros est le premier onglet, et conserve
la vue d'ensemble d'origine avec les modifications rapides. Les quatre onglets
suivants sont Équipements (poupée 3D et builds), Caractéristiques, Maîtrise
et Sorts. Les caractéristiques et les sorts utilisent la largeur complète,
la même navigation et la même sélection de héros. Sorts : filtres Tous,
Débloqués, Équipés. Maîtrise : quatre paliers, talents communs et, si nécessaire,
accès aux voies historiques. L'onglet n'affiche plus les paliers des voies V1
comme s'ils s'appliquaient aux règles modernes.

Les sauvegardes 2.0 antérieures à la phase 5.4 peuvent activer les nouvelles
règles via Maîtrise, après confirmation et hors combat. Ce choix est volontaire :
les bonus/rangs/styles historiques ne s'appliquent ensuite plus ; les sorts
exclusifs suivent la vocation. Les niveaux de sorts, anciens choix, équipement,
talents, or et builds sont conservés dans la sauvegarde. Le budget de capital
est recalculé aux coûts de base ; si l'ancienne distribution est trop coûteuse,
les points sont rendus (répartis à nouveau si l'auto était active). Une version
inconnue ou une sauvegarde V1 à roster non limité n'est jamais convertie.

Le test CI de phase 5.4 vérifie désormais également la sauvegarde sans marqueur,
les six cartes du roster, l'impossibilité de sélectionner un héros verrouillé
et la confirmation de la conversion suivie de sa persistance JSON.
