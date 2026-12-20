# Zimut 2.0 — équipement visible et maîtrise

## Rang de compagnie
- Vagabond : aucun rang de voie acquis.
- Adepte : premier rang acheté dans une voie.
- Maître : rang 4 (Maîtrise existante) atteint dans une voie.
- Héros : réservé, pas de déblocage ou bonus pour l'instant.

Le titre est conservé dans le roster, même lors d'une réinitialisation de voie.
Aucun bonus statistique supplémentaire : les effets et l'accès aux classes avancées restent gouvernés par les voies et rangs actifs. Les anciennes sauvegardes reconstituent le titre à partir de leurs rangs.

## Pilote Assassin / Chasseur
Dans Personnages > Équipement, bouton **Aperçu 3D (prototype)**. Le portrait habituel est conservé par défaut. Le mannequin temporaire montre la tenue de base et les objets effectivement portés. Aucune modification du contenu des classes ou du JCC.

Le résolveur EquipmentLook est indépendant du rendu. Il distingue notamment une épée à deux mains d'une paire d'épées, un arc et un casque en cuir. Certains types ne sont pas encore présents dans le catalogue actif ; les tests injectent ces exemples sans modifier la table de butin.

## Suites nécessaires avant activation en jeu
1. Retirer armes et accessoires intégrés aux maillages des héros : plusieurs GLB actuels fusionnent corps, tenue et armes.
2. Intégrer un vrai mannequin riggé, vêtements skinnés séparés, attaches nommées (mains, tête, dos) et variantes par silhouette. Réutiliser les animations existantes seulement après vérification des squelettes.
3. Définir les références d'apparence stables des objets (identifiant visuel dans les données, plutôt que détection textuelle du prototype).
4. Vérifier clipping, poses et changements d'armes en marche, attaque, sort et repos.
5. Intégrer le même cache d'apparence aux vues tactique, ISO et Aventure 3D. Conserver les anciens sprites/GLB en repli.
6. Mesurer mémoire, draw calls et temps d'image sur Android et valider sur deux classes avant généralisation.

Le prototype ne remplace pas encore le personnage en combat ou exploration et ne constitue pas un jeu d'assets final.
