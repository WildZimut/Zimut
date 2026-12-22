# Zimut 2.0 — Référence de qualité visuelle et mise en scène

Date : 22 décembre 2026  
Périmètre : phases 3 (monde), 4 (personnages/animations) et 5 (combat), avec un chantier transversal 5.8.  
Statut : direction validée pour préparer les travaux ; les choix artistiques importants et les changements structurants de gameplay restent soumis à validation utilisateur.

## NOUVELLES CONSIGNES PRIORITAIRES — 22 décembre 2026

**Décision confirmée par Charlie : IL NE FAUT PAS RECRÉER, REGÉNERER, REMODELER OU REFONDRE LES SIX PERSONNAGES 3D pour Zimut 2.0.** Leur esthétique old-school/rétro est assumée et acceptable, même si elle contraste avec les décors ou les ennemis. Sont gelés les GLB/BLEND, maillages, géométries, proportions, silhouettes, visages, couleurs de peau, matériaux, textures, tenues de base, squelettes, skinning et équipements modulaires. Ne pas exécuter les générateurs Blender ou scripts V4. Ce gel prime sur toutes les anciennes suggestions de retouche et sur toute direction artistique à long terme qui serait contradictoire.

Le plafond confirmé est de **45 000 triangles par personnage** : maximum, pas cible, sans décimation ni remodelage. Les chantiers courants sont limités aux clips/réglages d'animation séparés, au positionnement externe, aux FX originaux, à l'éclairage de scène, aux ombres, à l'ancrage, au cadrage, à la caméra, au son, à la lisibilité et à l'optimisation mesurée. Toute exception touchant un asset exige l'accord explicite préalable de Charlie après preuve de l'alternative et de l'absence de changement d'apparence ou de géométrie.

- Prioriser la locomotion et les animations de combat, les transitions, la posture, les appuis, les réactions et la synchronisation avec les FX. Améliorer l'éclairage de scène, les ombres, le cadrage, l'ancrage et la cohérence du décor par les systèmes de rendu existants, sans retoucher directement les modèles, leurs matériaux propres, leurs textures, leurs silhouettes, leurs squelettes ou leur skinning.
- Préférer les clips et réglages d'animation séparés des fichiers de modèle. Si une correction technique indispensable impose de modifier un asset 3D (p. ex. un clip embarqué), expliquer pourquoi, vérifier que les données de géométrie et l'apparence restent inchangées et demander un accord explicite avant modification. Ne pas lancer de chantier de refonte des personnages dans le cadre de 5.8.
- Le contraste rétro avec d'autres éléments n'est pas en soi un défaut bloquant. Tester les gains sur les modèles actuels, à cadrage comparable et vitesse normale. Aucun changement de gameplay, de progression ou du matériel équipé n'est autorisé pour compenser cette esthétique.
- Les objectifs de cette charte et la phase 5.8 constituent de nouvelles consignes de travail, à comparer avec les PR déjà réalisées ; ne pas les présenter comme des tâches déjà livrées. Une PR par sous-chantier et validation utilisateur comme auparavant.

## 1. Intention et origine de la référence

La vidéo [`assets/Screen_Recording_20261222_161458_Google.mp4`](assets/Screen_Recording_20261222_161458_Google.mp4), fournie par Charlie, montre visiblement une arène **Dofus** (titre « Volcasaurus - Pandawa - 3.8.4.9 - Release » et interface Ankama). Elle est conservée dans `mistral/assets` comme exemple fourni par le pilotage, **uniquement comme source d'inspiration**. On peut y observer des principes généraux : ancrage au sol, lisibilité de l'espace tactique, visibilité des combattants, continuité entre geste et effet et interface qui accompagne l'action.

**IL NE FAUT PAS CHERCHER À REPRODUIRE CETTE VIDÉO À L'IDENTIQUE.** Ne copier ni le Pandawa, le boss Volcasaurus, l'arène Vitrifiée, son damier et ses croix, les sorts, animations, trajectoires, FX, interfaces, textes, sons, musiques ou timings. Ne pas importer, tracer, extraire, reconstruire ou imiter étroitement ces éléments ou tout autre asset Dofus/Wakfu. Ne pas dupliquer la vidéo ni ses captures ailleurs dans le dépôt et ne pas utiliser ses images comme preuves avant/après. Concevoir des formes, palettes, compositions, effets et sons originaux issus de l'univers de Zimut, avec provenance et droits documentés.

Aucun timing réel, aucune cadence d'attaque et aucun objectif sonore ne sont déduits de cette vidéo. Les comparatifs demandés ci-dessous sont exclusivement des captures et vidéos originales de **Zimut**, à vitesse normale. Les fichiers `Zimut~2/5/6.mp4` sont des preuves de diagnostic phase 3, pas des modèles artistiques.

## 2. Direction artistique propre à Zimut

- Pour les **nouveaux décors, FX et interfaces uniquement**, la direction long terme peut associer fantasy illustrée, contours lisibles, ombres dessinées et couleurs cohérentes. Cette orientation ne s'applique pas aux six héros gelés et ne justifie aucune refonte. Leur style old-school/rétro, leurs proportions et leur rendu actuels sont conservés tels quels pour Zimut 2.0 ; les anciens objectifs « non chibi », « cel-shading » ou « éviter la pâte à modeler » ne sont pas des autorisations de retouche.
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

- Budget maximal confirmé : **45 000 triangles par personnage**. Ce plafond n'est ni un objectif obligatoire ni un minimum ; toute ancienne limite de 30 000 ou 36 000 est historique. Ne décimer, régénérer ou remodeler aucun modèle pour atteindre un seuil. Relever les triangles réels sans modifier les exports, mesurer aussi les équipements visibles et le coût en scène (matériaux, skinning, draw calls). Préserver strictement squelette, équipements modulaires, variantes, silhouettes, matériaux et modèles validés.
- Locomotion : appuis, transfert de poids, bassin/épaules, cadence adaptée à la vitesse, début/freinage, virages, changements de direction, transitions idle/marche/course ; tester diagonales et pentes en 3D, déplacement case à case en combat. Éviter le glissement des pieds, les traversées de vêtements et la double application du root motion.
- Combat : posture de garde vivante, anticipation, lancement, geste de suivi, réaction propre au résultat, récupération. Orienter le lanceur vers la cible et conserver l'orientation correcte à la fin de l'action ; l'esquive et la mort ne doivent pas déclencher des états incompatibles. Les postures restent stables à l'arrêt, naturellement fléchies pendant l'effort.
- Donner un vocabulaire de gestes original à chaque classe. Exemples à valider : Tank, poids et appuis protecteurs ; Chasseur, tension de l'arc et projection ; Assassin, impulsion courte et précise ; Heal, gestes de soutien et protection ; Mage, préparation et libération d'énergie ; Sylvain, gestes amples et organiques. Ces pistes ne fixent pas les sorts ni leurs règles.
- Vérifier les travaux 4.1, 4.2, 4.2b et 4.3 (#629, #630, #634, #638) ainsi que l'acquis VFX #576 avant d'ajouter quoi que ce soit. La phase 4 possède les clips ; la phase 5.8 consomme leurs animations et événements sans créer un deuxième système de locomotion/combat. Consulter [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md) pour les mesures et les restes à faire courants.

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

Découpage approuvé pour la planification. **Une PR indépendante par sous-chantier** (ou plusieurs PR plus petites si nécessaire), jamais une PR monolithique. Vérifier les travaux déjà réalisés en 3, 4, 5.5 et dans la PR #576 : réutiliser ce qui est validé, inscrire « déjà réalisé » avec PR/SHA si applicable, ne pas dupliquer. Les dépendances restent explicites dans chaque PR. Le statut courant et les acquis sont dans [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md) ; les issues [#577](https://github.com/WildZimut/Zimut/issues/577), [#578](https://github.com/WildZimut/Zimut/issues/578) et [#579](https://github.com/WildZimut/Zimut/issues/579) définissent les restes à faire, dans cet ordre de dépendance.

| Sous-phase | Objectif et travail | Validation attendue |
|---|---|---|
| 5.8.1 | Synchroniser animations, points d'émission et FX avec les événements ; adaptateur partagé Tactique/ISO et Aventure lorsque applicable. | Mêlée, projectile, zone, soin, invocation et multi-cible : impact conforme à l'événement ; aucun double dégât, tour non bloqué, orientation conservée. |
| 5.8.2 | Réactions aux impacts/dégâts et autres résultats existants, en réutilisant les clips de phase 4. | Dégât, critique, soin, esquive, mort illustrés sans ambiguïté ; aucun retour idle prématuré, aucune animation orpheline. |
| 5.8.3 | Identité visuelle des sorts des six classes, familles FX originales paramétrables et aperçus avant intégration. | Au moins un exemple significatif par classe, comparatif Tactique/ISO, catalogue préservé et effets secondaires lisibles. |
| 5.8.4 | Ombres de contact, ancrage au sol, échelle apparente et cadrage cohérents. Dépend des travaux phase 3/4. | Pas de pieds enterrés, lévitation, barres de vie cachées ; vérifier ISO plat et relief 3D. |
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

### Modèle de référence Android à remplir dans chaque PR visuelle

Ne pas inventer de valeur ni de seuil. Dupliquer ce tableau dans la PR, remplir la référence avant/après avec le même protocole et lier les preuves.

| Champ | Référence | Après |
|---|---|---|
| Téléphone, version Android, date et testeur | À mesurer | À mesurer |
| Build, SHA, pré-release ou artefact CI | À mesurer | À mesurer |
| Version Godot, renderer et qualité | À mesurer | À mesurer |
| Mode, scène, graine, équipe, ennemis et équipements | À mesurer | À mesurer |
| Caméra, qualité FX et durée de capture | À mesurer | À mesurer |
| FPS médian / bas percentile ou frame-time p95 | À mesurer | À mesurer |
| Mémoire maximale | À mesurer | À mesurer |
| Draw calls / particules simultanées | À mesurer | À mesurer |
| Chargement et stabilité | À mesurer | À mesurer |
| Vidéo Zimut originale à vitesse normale et captures | À fournir | À fournir |
| Tests headless et verdict CI | À consigner | À consigner |
| Validation appareil et validation utilisateur | À consigner séparément | À consigner séparément |

## 8. Méthode de livraison et suivi

Lire [README.md](README.md), [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md) et les documents [phase 3](PHASE_03.md), [phase 4](PHASE_04.md), [phase 5](PHASE_05.md). Dans chaque PR : titre « Phase 5.8.x — … », périmètre, dépendances, fichiers, PR/SHA de référence, risques, tests réels, captures/vidéos et mesures, statut CI, APK/EXE ou lien vers build si disponible, reste à faire. Mettre à jour le suivi de phase. Créer la branche depuis la dernière `origin/zimut-2.0` et cibler obligatoirement `zimut-2.0`.

**Draft** pendant l'implémentation ; **Ready for Review** lorsque le périmètre et les preuves sont prêts pour revue ; **Ready to Merge** seulement avec CI verte et preuves requises. Aucune fusion sans accord utilisateur. Les PR non fusionnées conservent leurs artefacts CI ; les pré-releases sont disponibles après intégration selon la configuration de publication en vigueur. Pour une PR seulement documentaire, ne pas déclarer de CI verte si les filtres du workflow n'ont déclenché aucun run.

Ne pas dégrader les acquis des phases 0 à 5.7 ; ne pas modifier le JCC, la progression, les sauvegardes, les équipements validés ni les règles de combat pour des motifs purement visuels. Présenter les choix artistiques importants avant leur intégration et faire valider séparément toute décision de gameplay.

La réussite n'est pas la ressemblance avec la vidéo et ne doit jamais conduire à une reproduction à l'identique : c'est un combat Zimut original, agréable, lisible, fluide et cohérent, avec les héros 3D actuels strictement préservés, où le joueur perçoit que le personnage produit réellement l'action.
