# 09 — Lieux découverts : revoir la notion de découverte + brouillard

## Objectif
Revoir la notion de découverte du mode découverte : le compteur « lieux découverts » existe mais
**il est difficile d'identifier lesquels**. Ajouter le brouillard de découverte dans les vues
3D / ISO (déjà au TODO). Chantier **phase 6**.

## Périmètre proposé
1. **Écran / panneau « Lieux découverts »** : liste par zone, état découvert / inconnu (nom
   révélé seulement après découverte) ; l'indicateur de compteur existant devient cliquable et
   ouvre ce panneau.
2. **Brouillard de découverte** dans les vues 3D / ISO : masque (brume/vignette) sur les zones non
   visitées, levé au passage ; la mini-carte suit le même état.
3. **Un seul état de découverte** partagé entre vues (carte 2D, ISO, 3D, monde ouvert),
   sauvegardé rétro-compatiblement (état absent = zones déjà visitées considérées découvertes,
   pour ne pas rejouer la découverte).

## Garde-fous
- Aucun lieu déplacé ; la découverte ne bloque jamais l'accès aux donjons déjà ouverts.
- Le brouillard ne masque pas les sentiers praticables connus du joueur.

## Vérifications
- `godot --headless -s tests/test_adventure_iso.gd tests/test_adv3d_donjons.gd`
- Nouveau test : découverte d'un lieu → compteur +1 ET lieu listé ; ancienne sauvegarde sans
  régression.
