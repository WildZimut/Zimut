# Zimut 2.0 — Référence de qualité visuelle et mise en scène

Date : 22 décembre 2026  
Périmètre : phases 3 (monde), 4 (personnages/animations) et 5 (combat), avec un chantier transversal 5.8.  
Statut : direction validée pour préparer les travaux ; les choix artistiques importants et les changements structurants de gameplay restent soumis à validation utilisateur.

## NOUVELLES CONSIGNES PRIORITAIRES — 22 décembre 2026

**Décision confirmée par Charlie : conserver les six personnages 3D actuels pour Zimut 2.0.** Leur esthétique old-school/rétro est assumée et acceptable, même si elle contraste encore avec les décors ou les ennemis. La refonte graphique des héros (modélisation, géométrie, proportions, visages, couleurs de peau, textures, tenues de base et direction artistique) est reportée à une évolution future distincte, qui requerra une nouvelle décision utilisateur. Ce gel artistique prime sur les anciennes suggestions de retouche des héros ; il ne signifie pas l'abandon des travaux d'animation ou de mise en scène. Le plafond de **45 000 triangles par personnage** reste applicable, sans décimation ni remodelage imposé.

- Prioriser la locomotion et les animations de combat, les transitions, la posture, les appuis, les réactions et la synchronisation avec les FX. Améliorer l'éclairage de scène, les ombres, le cadrage, l'ancrage et la cohérence du décor par les systèmes de rendu existants, sans retoucher directement les modèles, leurs matériaux propres, leurs textures, leurs silhouettes, leurs squelettes ou leur skinning.
- Préférer les clips et réglages d'animation séparés des fichiers de modèle. Si une correction technique indispensable impose de modifier un asset 3D (p. ex. un clip embarqué), expliquer pourquoi, vérifier que les données de géométrie et l'apparence restent inchangées et demander un accord explicite avant modification. Ne pas lancer de chantier de refonte des personnages dans le cadre de 5.8.
- Le contraste rétro avec d'autres éléments n'est pas en soi un défaut bloquant. Tester les gains sur les modèles actuels, à cadrage comparable et vitesse normale. Aucun changement de gameplay, de progression ou du matériel équipé n'est autorisé pour compenser cette esthétique.
- Les objectifs de cette charte et la phase 5.8 constituent de nouvelles consignes de travail, à comparer avec les PR déjà réalisées ; ne pas les présenter comme des tâches déjà livrées. Une PR par sous-chantier et validation utilisateur comme auparavant.

## 1. Intention et origine de la référence

La vidéo de combat transmise par Charlie (lecture volontairement accélérée) est une référence de **qualité de réalisation**, non un modèle à reproduire. L'analyse de ses images retient la cohérence des décors, l'ancrage des personnages, la lisibilité de l'espace tactique, la continuité entre gestes et effets, la visibilité des combattants et une interface qui accompagne l'action. Aucun timing réel, aucune cadence d'attaque ni aucun objectif sonore n'est déduit de cette vidéo accélérée. Les éléments sonores ci-dessous sont une proposition propre à Zimut, non une transcription de la vidéo.

Dofus et Wakfu sont des références de finition et de lisibilité, pas des cibles de reproduction. Ne pas importer, tracer, extraire, reconstruire ou imiter étroitement leurs personnages, silhouettes reconnaissables, textures, animations spécifiques, cartes, niveaux, interfaces, icônes, sorts, effets distinctifs, textes, sons, musiques, logos ou ressources. Concevoir des formes, palettes, compositions et effets originaux issus de l'univers de Zimut. Documenter la provenance et les droits des ressources utilisées. Ne pas publier la vidéo ni des captures de celle-ci dans le dépôt. Les comparatifs demandés ci-dessous sont des captures de Zimut.

## 2. Direction artistique propre à Zimut

- Fantasy illustrée, cartoon cel-shading et proportions naturelles non chibi ; contours lisibles mais pas excessivement lourds, ombres dessinées et couleurs cohérentes. Éviter les silhouettes « pâte à modeler », la rigidité de pantin et le rendu excessivement réaliste.
- Conserver les six classes (Tank, Chasseur, Assassin, Heal, Mage, Sylvain), chacune identifiable au premier regard par sa posture, ses mouvements, son langage visuel et son équipement, sans reprendre la silhouette d'un personnage d'un autre jeu.
- Conserver les quatre maîtrises (Vagabond, Adepte niveau 10, Maître 30, Héros 60), la progression partagée et l'équipement visible. Les effets peuvent refléter une identité de classe ou une spécialisation sans créer de nouvelle règle de combat non validée.
- Préserver les cinq modes : Tactique, Aventure ISO, Aventure 3D, Conquête et JCC (inchangé). Ne pas réintroduire Diorama. Toute amélioration doit respecter le rendu et les contraintes propres au mode.
- Avant toute modification artistique importante, fournir des aperçus comparatifs dans Zimut et attendre l'accord du joueur avant push/intégration de cette modification. Conserver impérativement les modèles existants pour Zimut 2.0 conformément aux nouvelles consignes prioritaires : améliorer l'animation, l'éclairage et la mise en scène sans retouche artistique des héros.

## 3. Monde, lumière et échelle — phase 3

- Organiser chaque nation selon une identité originale (architecture, matériaux, végétation, relief, palette et usages). Construire un village, des hameaux, champs, pâturages, chemins, rivières et forêts qui forment des ensembles crédibles, et non une accumulation d'assets.
- Préserver la lecture du terrain : chemins, collisions, franchissements, cases jouables et obstacles doivent correspondre à ce qui est visible ; aucun pont incohérent, trou graphique ou élément masquant durablement un personnage.
- Maintenir une direction lumineuse cohérente, des ombres douces stylisées, une ombre de contact légère et une hiérarchie visuelle qui détache les personnages du décor. Éviter les éclairages trop complexes ou coûteux ; préférer des solutions simples et adaptées au mobile.
- Respecter le plan de sol réel de chaque mode. La PR #632 (déjà fusionnée sur zimut-2.0 lors de la rédaction) corrige le sol plat ISO ; contrôler cette correction en jeu et préserver le relief des modes 3D. Ne pas refaire ce travail ni réintroduire un décalage entre hauteur visuelle et position logique.
- Adapter l'échelle apparente, l'occlusion et le cadrage : barre de vie toujours visible, pieds en contact avec le sol, pas d'enfoncement ni lévitation. Les décors hauts doivent laisser le joueur comprendre où il peut aller.
- Commencer par une zone pilote de la Sylve ; proposer captures comparatives avant généralisation.

## 4. Personnages et animations — phase 4

- Budget maximal : **45 000 triangles par personnage**, et non 30 000. Ce plafond n'est ni un objectif obligatoire ni un minimum ; ne pas décimer systématiquement les modèles jusqu'à un seuil inférieur arbitraire. Relever les triangles réels exportés, mesurer aussi les équipements visibles et le coût en scène (matériaux, skinning, draw calls). Préserver squelette et équipements modulaires, variantes, silhouettes et modèles validés.
- Locomotion : appuis, transfert de poids, bassin/épaules, cadence adaptée à la vitesse, début/freinage, virages, changements de direction, transitions idle/marche/course ; tester diagonales et pentes en 3D, déplacement case à case en combat. Éviter le glissement des pieds, les traversées de vêtements et la double application du root motion.
- Combat : posture de garde vivante, anticipation, lancement, geste de suivi, réaction propre au résultat, récupération. Orienter le lanceur vers la cible et conserver l'orientation correcte à la fin de l'action ; l'esquive et la mort ne doivent pas déclencher des états incompatibles. Les postures restent stables à l'arrêt, naturellement fléchies pendant l'effort.
- Donner un vocabulaire de gestes original à chaque classe. Exemples à valider : Tank, poids et appuis protecteurs ; Chasseur, tension de l'arc et projection ; Assassin, impulsion courte et précise ; Heal, gestes de soutien et protection ; Mage, préparation et libération d'énergie ; Sylvain, gestes amples et organiques. Ces pistes ne fixent pas les sorts ni leurs règles.
- Vérifier les travaux 4.1/4.2 déjà consignés dans PHASE_04.md avant d'ajouter quoi que ce soit. La phase 5.8 consomme leurs animations et événements ; elle ne doit pas créer un deuxième système de locomotion/combat.

## 5. FX et mise en scène — phase 5

### Contrat d'une action de combat

1. **Préparation** : intention lisible, orientation et anticipation du geste.
2. **Lancement** : émission cohérente avec l'arme, la main ou le point d'origine ; projectile, effet de zone ou soutien selon le sort.
3. **Impact** : événement visuel et sonore synchronisé avec le résultat résolu par le moteur.
4. **Réaction** : réponse distincte selon le résultat existant (dégât, critique, soin, parade, esquive, immunité, etc.). Pas d'effet de dégât fictif lorsque le moteur ne l'a pas appliqué.
5. **Récupération** : retour naturel en garde et passage au prochain événement/tour sans attente inutile.

Le moteur de combat reste l'unique autorité des règles, cibles, dégâts et résultats. Le rendu consomme les événements existants (ou un adaptateur commun et testable), ne déclenche jamais une seconde résolution de dégâts, et ne bloque pas le déroulement si un clip/FX manque, est interrompu, accéléré ou désactivé. Prévoir des valeurs de secours et la libération des ressources. Les coups multi-cibles, invocations, esquives, critiques et effets différés restent conformes à l'ordre des événements du moteur. Ne pas modifier le catalogue des 522 entrées de référence, l'équilibrage, les coûts en PA, les maîtrises ni les sauvegardes dans une PR visuelle.

### Identité et lisibilité des FX

- Créer un vocabulaire original de formes, couleurs, matériaux et rythmes par classe, compatible avec les spécialisations existantes. Des familles de FX partagées et paramétrables évitent de produire 522 animations uniques.
- Privilégier une silhouette d'effet lisible, un point d'émission/impact précis, une durée proportionnée et une disparition propre, plutôt qu'une accumulation de particules. Les attaques, soins et contrôles doivent être distinguables sans dépendre de la couleur seule.
- Garder le terrain et les cibles visibles : vert = déplacements, bleu = sorts ; conserver la logique actuelle des cases et portées, utiliser contours/motifs/icônes si nécessaire. Aucun FX ne doit masquer durablement la timeline, les barres de vie, les obstacles ou les zones de sélection.
- Critiques : accent bref et original, identifiable sans excès de flash, sans changer le résultat. Prévoir une intensité d'effets réduite si utile et valider sur écran mobile.
- Caméra : conserver les mouvements dynamiques désactivables dans les réglages. Pas de caméra forcée ni de zoom qui désoriente ou fait perdre la cible. Revenir au cadrage tactique lisible ; l'option désactivée ne doit modifier ni le comportement des sorts ni la durée logique du tour.
- Son : gestes, projectiles, impacts, soins et ambiance avec ressources originales ou licenciées, volumes équilibrés et options déjà présentes respectées. Éviter le cumul sonore lors d'effets multiples. Rien n'est inféré de la piste sonore de la vidéo.
- Interface : préserver la simplicité Android, la timeline, les PA/PM/PV, la prévisualisation et les cinq onglets Personnage validés (HÉROS, Équipements, Caractéristiques, Maîtrise, Sorts) ; ne pas reproduire l'interface d'un autre jeu.

## 6. Phase 5.8 — Qualité visuelle et mise en scène des combats

Proposition de découpage approuvée pour la planification. **Une PR indépendante par sous-chantier** (ou plusieurs PR plus petites si nécessaire), jamais une PR monolithique. Vérifier les travaux déjà réalisés en 3, 4 et 5.5 : réutiliser ce qui est validé, inscrire « déjà réalisé » avec PR/SHA si applicable, ne pas dupliquer. Les dépendances restent explicites dans chaque PR.

| Sous-phase | Objectif et travail | Validation attendue |
|---|---|---|
| 5.8.1 | Synchroniser animations, points d'émission et FX avec les événements ; adaptateur partagé Tactique/ISO et Aventure lorsque applicable. | Mêlée, projectile, zone, soin, invocation et multi-cible : impact conforme à l'événement ; aucun double dégât, tour non bloqué, orientation conservée. |
| 5.8.2 | Réactions aux impacts/dégâts et autres résultats existants, en réutilisant les clips de phase 4. | Dégât, critique, soin, esquive, mort illustrés sans ambiguïté ; aucun retour idle prématuré, aucune animation orpheline. |
| 5.8.3 | Identité visuelle des sorts des six classes, familles FX originales paramétrables et aperçus avant intégration. | Au moins un exemple significatif par classe, comparatif Tactique/ISO, catalogue préservé et effets secondaires lisibles. |
| 5.8.4 | Ombres de contact, ancrage au sol, proportions et cadrage cohérents. Dépend des travaux phase 3/4. | Pas de pieds enterrés, lévitation, barres de vie cachées ; vérifier ISO plat et relief 3D. |
| 5.8.5 | Mise en valeur des coups critiques et moments forts via le résultat réel du moteur. | Critique distinguable d'une attaque normale, durée/flash maîtrisés ; pas de changement de dégâts. |
| 5.8.6 | Fluidité des transitions et séquences, gestion des interruptions, caméra optionnelle. | Enchaînements rapides, KO, annulations, effets multiples et mode caméra désactivé : pas de blocage ni perte de lisibilité. |
| 5.8.7 | Ambiances sonores et signaux d'action originaux/licenciés. | Cohérence geste/impact, volume réglable, pas de saturation en multi-cible ; provenance documentée. |
| 5.8.8 | Lisibilité et performance Android, optimisation mesurée des FX et éclairage. | Comparatif avant/après sur mêmes scènes, téléphone et réglages ; FPS/frame-time, mémoire, draw calls, chargement, stabilité ; aucune régression non acceptée. |

Ordre conseillé : établir une référence mesurée, 5.8.1 puis 5.8.2/3/4, 5.8.5/6/7, recette 5.8.8. Les mesures Android commencent dès la première PR ; ne pas attendre la fin. Cet ordre est indicatif, non un engagement de livraison dans un délai fixe.

## 7. Recette et budget Android

- Profil Godot existant et configuration Android prioritaire ; ne pas imposer de changement de renderer, de pipeline d'import ou de qualité graphique globale sans preuve et validation.
- Mesurer sur un smartphone Android représentatif, à appareil/réglages/scène identiques : FPS médian et bas percentile ou temps de frame p95, pics de mémoire, chargement, draw calls et particules simultanées ; inclure une scène de combat chargée (équipe, ennemis, invocations, effets de zone), pas seulement un héros isolé. Objectif de non-régression mesuré par rapport à la référence ; proposer un seuil chiffré raisonnable après mesure plutôt qu'inventer un budget FPS. Utiliser pooling, limites de particules, matériaux partagés, LOD si utile et désactivation hors écran sans sacrifier les informations tactiques.
- Tester les six classes, les modes applicables (Aventure ISO, Aventure 3D, Tactique et combats d'aventure), équipements variés, caméra activée/désactivée, qualité d'effets normale/réduite si proposée. Tester également retour de mode, reprise de sauvegarde et changements d'équipement.
- CI : tests de non-régression du moteur, couverture des événements, chemin de secours sans FX, vérification que le rendu ne modifie pas les résultats déterministes ; APK et EXE de test si disponibles. Un test headless ne valide ni le rendu, ni la fluidité sur appareil.
- Preuves : courtes vidéos avant/après de Zimut à vitesse normale (même scène, même sort, même cadrage), captures PNG, mesures et liste des tests. Indiquer clairement les vérifications non effectuées. Aucune validation utilisateur présumée à partir d'une CI verte.

## 8. Méthode de livraison et suivi

Lire [README.md](README.md) et les documents [phase 3](PHASE_03.md), [phase 4](PHASE_04.md), [phase 5](PHASE_05.md). Dans chaque PR : titre « Phase 5.8.x — … », périmètre, dépendances, fichiers, PR/SHA de référence, risques, tests réels, captures/vidéos et mesures, statut CI, APK/EXE ou lien vers build si disponible, reste à faire. Mettre à jour le suivi de phase. Cible zimut-2.0 après vérification ; CI verte avant Ready for Review, aucune fusion sans accord utilisateur. Les PR non fusionnées conservent leurs artefacts CI ; les pré-releases disponibles après intégration selon la configuration de publication en vigueur.

Ne pas dégrader les acquis des phases 0 à 5.7 ; ne pas modifier le JCC, la progression, les sauvegardes, les équipements validés ni les règles de combat pour des motifs purement visuels. Présenter les choix artistiques importants avant leur intégration et faire valider séparément toute décision de gameplay.

La réussite n'est pas la ressemblance avec la vidéo : c'est un combat Zimut original, agréable, lisible, fluide et cohérent, où le joueur perçoit que le personnage produit réellement l'action.
