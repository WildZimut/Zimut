# 09 — Lieux découverts : revoir la notion de découverte + brouillard

## Objectif
Revoir la notion de découverte de la carte du mode découverte : le jeu compte des « lieux
découverts » mais **il est difficile d'identifier lesquels**. Ajouter le brouillard de découverte
dans les vues 3D / ISO (déjà au TODO).

## État actuel
- Sylve : les planches sont « toujours révélées » ; `AdventureManager` V117 note que les cases
  « découvertes » d'anciennes sauvegardes sont ignorées.
- Un indicateur compte les lieux découverts (`ProgressionManager` : belvédères, reveal V…), mais
  aucun écran ne liste les lieux découverts vs non découverts.
- Monde ouvert 3D : révélations par belvédères (« Cartographie » de Conquête réutilise le même
  état).

## Périmètre proposé
1. **Écran ou panneau « Lieux découverts »** : liste par zone avec état découvert / inconnu,
   nom seulement après découverte ; accessible depuis la carte (et depuis l'indicateur existant,
   qui devient cliquable).
2. **Brouillard de découverte** dans les vues 3D / ISO : masque (brume/vignette) sur les zones non
   visitées, levé au passage ; la mini-carte suit le même état.
3. **Cohérence** : un seul état de découverte partagé entre vues (carte 2D, ISO, 3D, monde ouvert),
   sauvegardé rétro-compatiblement (état absent = zones déjà visitées conservées comme
   découvertes pour ne pas rejouer la découverte).

## Garde-fous
- Aucun lieu existant déplacé ; la découverte ne bloque jamais l'accès aux donjons déjà ouverts.
- Lisibilité : le brouillard ne doit pas masquer les sentiers praticables connus du joueur.

## Vérifications
- `godot --headless --path prototype/zimut -s tests/test_adventure_iso.gd tests/test_adv3d_donjons.gd`
- Nouveau test : découverte d'un lieu → compteur +1 ET le lieu est listé ; ancienne sauvegarde
  chargée sans regression.
