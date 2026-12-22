# Passation Mistral — Zimut 2.0

## NOUVELLES CONSIGNES PRIORITAIRES — 22 décembre 2026

**Décision confirmée par Charlie : conserver les six personnages 3D actuels pour Zimut 2.0.** Leur esthétique old-school/rétro est assumée et acceptable, même si elle contraste encore avec les décors ou les ennemis. La refonte graphique des héros (modélisation, géométrie, proportions, visages, couleurs de peau, textures, tenues de base et direction artistique) est reportée à une évolution future distincte, qui requerra une nouvelle décision utilisateur. Ce gel artistique prime sur les anciennes suggestions de retouche des héros ; il ne signifie pas l'abandon des travaux d'animation ou de mise en scène. Le plafond de **45 000 triangles par personnage** reste applicable, sans décimation ni remodelage imposé.

La [nouvelle charte visuelle](REFERENCE_QUALITE_VISUELLE.md) et les ajouts signalés dans [phase 3](PHASE_03.md), [phase 4](PHASE_04.md) et [phase 5](PHASE_05.md) constituent de nouvelles consignes, à prendre en compte après vérification des travaux déjà effectués. Améliorer la qualité à modèles inchangés : animations, FX, éclairage, ombres, ancrage, cohérence du décor, caméra et lisibilité. Si une modification directe d'un asset de héros s'avère techniquement indispensable, obtenir un nouvel accord explicite avant de l'entreprendre. Les règles de PR, CI et validation utilisateur sont maintenues.


Priorités : phase 4 animations, phase 5 gameplay, puis phase 6 et phase 7 conditionnelle. Les phases 0–2 sont considérées validées par le pilotage, phase 3 partielle. Travailler sur des branches dédiées avec PR vers zimut-2.0, vérifier la cible et les divergences avec main avant toute modification. Ne pas fusionner sans validation utilisateur. CI verte et APK testable, bilan des fichiers, tests, risques et décisions. Ne pas confondre CI verte et validation sur appareil. Préserver cinq modes (Tactique, Aventure ISO, Aventure 3D, Conquête, JCC inchangé), sauvegardes, progression partagée, six classes et équipements visibles. Ne pas réintroduire Diorama. Lire audit/AUDIT_GAMEPLAY_ZIMUT_2.md si disponible : sa lecture sur zimut-2.0 a retourné 404 lors de la préparation, vérifier main et branches de travail avant de poursuivre la phase 5. Ne pas inventer son contenu. Tenir un journal de passation par PR. Ne pas modifier les modèles validés sans aperçus et accord. Android prioritaire. Les documents de phase sont des objectifs à vérifier contre le code, pas des constats d'audit exhaustif.

## Découpage obligatoire et traçabilité des PR

- Une PR par sous-phase ou chantier fonctionnel indépendant ; subdiviser les gros chantiers en PR testables. Ne jamais regrouper plusieurs phases dans une PR.
- Nommer chaque PR avec la phase/sous-phase (ex. `Phase 5.3 — Spécialisations des classes`). Identifier les dépendances et la branche cible.
- Décrire objectifs, fichiers modifiés, changements, critères d'acceptation, tests réellement exécutés, résultats CI, risques, décisions et reste à faire. Ajouter captures/vidéos pour les changements visuels et APK lorsque pertinent.
- Tenir un suivi par phase avec numéro et lien de PR, SHA, statut CI, statut de fusion et validation utilisateur distincte. Signaler les travaux partiels.
- CI verte avant Ready to Merge ; aucune fusion sans accord utilisateur. Ne pas mélanger corrections sans rapport. Préserver la possibilité de contrôler, tester ou annuler chaque chantier séparément.
