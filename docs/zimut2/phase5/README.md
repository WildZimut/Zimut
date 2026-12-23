# Zimut 2.0 — Phase 5 : maîtrise, progression et combat

> **Document de conception des lots 5.0 à 5.5, à lire avec sa date du 21 décembre 2026.**
> Les états d'activation et compteurs de ce fichier ne décrivent pas nécessairement le head courant.
> Pour les PR fusionnées, les corrections 5.6 et les prochains chantiers, suivre [`mistral/ETAT_DES_LIEUX.md`](../../../mistral/ETAT_DES_LIEUX.md) et [`mistral/PHASE_05.md`](../../../mistral/PHASE_05.md).
> Toute branche part de `origin/zimut-2.0` et toute PR cible `zimut-2.0`. Ne pas recréer les héros 3D ; leur limite confirmée est de 45 000 triangles, sans remodelage.

## Recette courante — effectifs de la Sylve

- [EFFECTIFS_GROUPES.md](EFFECTIFS_GROUPES.md) : diagnostic et contrat carte/combat pour le libellé des groupes, base documentaire `516e3d03`. Ce chantier courant est distinct des lots historiques 5.0 à 5.5 ci-dessous et ne doit pas modifier la progression pour masquer un écart d’affichage.

Décisions validées le 21 décembre 2026.

## Contrat de conception

- Branche d'intégration : `zimut-2.0`.
- Maîtrise **individuelle** des héros : Vagabond niveau 1, Adepte niveau 10,
  Maître niveau 30, Héros niveau 60 (contenu haut niveau).
- Les recrutements et les places d'équipe dépendent toujours du niveau du joueur :
  départ solo, recrutements 6/12/18/24/30, places 10/20.
- Un choix de gameplay à chaque stade, deux voies par classe, vocations héroïques
  issues des classes avancées. Les effets conditionnels comptent davantage que
  les seuls bonus numériques.
- Les styles ne constituent plus une mécanique de progression cible.
  Ne pas retirer brutalement les bonus acquis dans les sauvegardes historiques ;
  conserver les données existantes pour la migration et le mode de compatibilité.
- Changements de configuration hors combat gratuits dans le nouveau système.
- Fiche Personnage actuelle : **HÉROS**, puis Équipements, Caractéristiques, Maîtrise, Sorts
  (cinq onglets). Préserver la prévisualisation 3D et les équipements effectivement portés,
  sans recréer ou modifier les modèles des héros.
- Conservation des cinq modes, JCC inchangé, sauvegardes existantes préservées.
- 522 sorts de référence, y compris les classes historiques. Aucun
  changement d'équilibrage silencieux. Les sorts réservés aux classes avancées
  restent réservés ; le niveau individuel d'un sort et la maîtrise sont des
  contraintes distinctes.

## Lot 5.0 — Contrat du catalogue

`prototype/zimut/data/sorts.txt` est la source canonique des 522 couples
(classe, nom). `progression_sorts.txt` en est l'index **descriptif** par niveau :
il ne remplace ni les règles de maîtrise ni les restrictions de classe avancée.
Le nouvel index reprend l'intégralité du catalogue (144 sorts exclusifs
compris), résout les six divergences de niveau et complète les entrées absentes.
Aucune modification de `sorts.txt`, des icônes ou des effets.

Régénération :

```sh
python3 prototype/zimut/tools/generate_spell_progression.py
python3 prototype/zimut/tools/generate_spell_progression.py --check
```

Le test `test_phase5_catalog.gd` contrôle les effectifs par classe, les
identifiants, les niveaux, l'exhaustivité de l'index, les icônes et les
références des voies, rangs et classes avancées. Il est inscrit dans
`tests/ci/`, sans remplacement des tests historiques.

## Déploiement progressif

1. Contrat de données et tests.
2. Socle de maîtrise versionné ; données de préparation, choix et migration
   sans activation prématurée des effets.
3. Prototype de mécaniques Tank / Chasseur, tests de résolution et d'IA.
4. Extension aux quatre autres classes.
5. Nouvelle fiche Personnage et activation du parcours moderne sur nouvelles
   parties ; transition des anciennes parties contrôlée et explicite.
6. Harmonisation des combats et vérification Android.
7. Mesure du rythme, équilibrage explicite et vérification des sauvegardes.

Chaque PR doit rester fusionnable sans activer de fonctionnalité incomplète.
La CI du commit de tête et la mergeabilité conditionnent le passage Ready to Merge.
