# Phase 5.1 — Socle des maîtrises

Le domaine `MasteryProgression` prépare les quatre stades individuels pour
les six classes de Zimut 2.0 : 1 / 10 / 30 / 60. Les deux approches Vagabond
et les deux techniques Maître de chaque voie sont déclarées dans
`data/mastery_choices.txt` ; les voies et vocations sont lues dans les
catalogues existants. Aucun sort, effet, statistique ou règle de l'IA
n'est changé.

## Migration et stockage

- `roster[classe].mastery_v2` version 1 : stade maximal acquis et choix
  libres (approach, voie, technique, vocation). Le stade se calcule sur
  le niveau individuel et le rang historique acquis (0 à 2).
- `roster[classe].builds[i].mastery_v2_choices` : choix du build, copiés
  en profondeur. Les anciens choix de voie/vocation compatibles sont
  repris à la création de cette clé. Les données historiques restent en
  place, y compris les vocations acquises avant le niveau 60.
- Le passage Héros exige le niveau individuel 60 ; les choix Héros sont
  issus des classes avancées de la voie. Les anciens héros ayant acquis
  Adepte/Maître en avance ne régressent pas. Une ancienne classe avancée
  n'est pas effacée et n'octroie pas Héros avant 60.
- Les maîtrises sont préparées au chargement du roster et au gain de
  niveau ; chaque build est indépendant. Réinitialisation ou changement
  gratuit hors combat, sans modifications des statistiques héritées.
  Un changement de voie libère uniquement technique et vocation modernes
  dépendantes. Une version future inconnue est laissée intacte.
- Classes historiques non modifiées par ce nouveau domaine.

## Activation différée

Cette PR ne change pas encore l'interface ni les autorisations de lancer
un ancien sort. Elle n'active ni les signatures, ni les nouveaux modes
de calcul de combat. Les anciennes règles, bonus de style et accès aux
classes avancées restent en vigueur jusqu'à la migration explicite et
l'activation de l'interface moderne dans un lot ultérieur ; ne pas
confondre stade préparé avec fonctionnalité déjà jouable.

Les tests purs exercent les 96 parcours de choix possibles (16 par classe),
les niveaux limites, les changements de voie, l'isolation des builds,
la migration, le refus en combat, le round-trip JSON et les versions
inconnues. Un test d'intégration supplémentaire est inscrit à la CI
pour `ProgressionManager` et `Builds` sans écrire de slot.
