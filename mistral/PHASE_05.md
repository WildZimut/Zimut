# Phase 05 — Combat, maîtrises et gameplay

## Gel des héros et inspiration visuelle

**Ne pas recréer, régénérer, remodeler ou refondre les six personnages 3D.** Ne modifier ni leurs GLB/BLEND, maillages, matériaux, textures, visages, couleurs de peau, proportions, silhouettes, squelettes, skinning ou équipements modulaires. Le style old-school/rétro est assumé et le plafond confirmé reste de **45 000 triangles par personnage**, sans décimation ni remodelage. Toute exception sur un asset exige l'accord explicite préalable de Charlie.

La phase 5.8 porte uniquement sur les animations externes, FX originaux, lumière et ombres de scène, ancrage, caméra, lisibilité, son et performance Android. La vidéo Dofus de `mistral/assets` est une **inspiration uniquement** : ne reproduire à l'identique aucun personnage, décor, sort, animation, FX, interface, son ou timing. Une PR visuelle ne touche ni aux maîtrises, ni à l'équilibrage, ni aux règles du moteur.

**Branche source : dernière `origin/zimut-2.0`. Branche cible de PR : `zimut-2.0`.** Voir [README.md](README.md), [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md) et [REFERENCE_QUALITE_VISUELLE.md](REFERENCE_QUALITE_VISUELLE.md).

## État courant réactualisé au head `91331eb2`

- Les lots 5.0 à 5.5 (#621 à #626) sont fusionnés. La fiche Personnage unifiée (#627) et la couleur de maîtrise (#633) sont intégrées : **cinq onglets — HÉROS, Équipements, Caractéristiques, Maîtrise, Sorts**.
- La mesure 5.6 (#631) et les corrections #635 (sources de forge), #636 (reset des voies), #637 (auto-spells du build actif), #639 (Poison 2 → 4 PA), #641 (A18) et #642 (fallback A04) sont fusionnées. Les PR #640 à #651 sont intégrées à ce head ; vérifier les PR et issues ouvertes avant de choisir un chantier.
- A06, A07 et A18 sont corrigés avec tests dédiés. A04 est complété par #642 : une recette sans source ne crée plus d'objet vide. Ne pas rouvrir ces corrections sans nouvelle reproduction. A01 reste à remesurer après le passage à 4 PA.
- La simulation Python réalisée sur l'ancien head `8d763620` donnait pour le ratio DoT/direct de l'Assassin : **2,05 / 1,80 / 1,46 / 0,59** aux niveaux 1/10/30/60. Ce résultat est historique : ne pas en déduire un nouveau nerf automatique ; exécuter S01/S02 sous Godot puis valider sur appareil avant toute décision.
- Restent notamment les chantiers d'intégrité A02/A10/A11 et les mesures/décisions A03/A05/A08/A09/A12–A15, à revérifier sur le code courant. **A18 et le fallback A04 ne sont plus des restes à faire.** Le détail daté et les acquis #640–#651 sont dans [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md).
- Lot 5.7 : migration des sauvegardes et recette Android à poursuivre, sans suppression silencieuse des bonus historiques ni double progression.

## Sources obligatoires

1. [État des lieux courant](ETAT_DES_LIEUX.md), section A01–A18 et mesures post-fusion.
2. [Audit gameplay historique](../audit/AUDIT_GAMEPLAY_ZIMUT_2.MD) — extension `.MD` majuscule, base figée au commit `3b266d06`.
3. [Rapport 5.6](../docs/zimut2/phase5/phase5_6.md) — mesures et décisions datées ; son tableau d'anomalies initial n'est plus l'état courant.
4. Cartographier `prototype/zimut/data/{sorts,progression_sorts,sorts_styles,spell_icons,sorts_invocations,voies,voies_talents,classes_avancees_rangs}.txt` et `prototype/zimut/data/i18n/en.txt` sur la branche de travail avant modification.

## Travail demandé — une PR par chantier

### Intégrité avant équilibrage global

- Ne pas refaire A18 (#641) ni le fallback A04 (#642), tous deux fusionnés avec tests. Documenter le statut des deux haches sans recette exacte et effectuer leur recette joueur ; toute nouvelle anomalie doit être reproduite sur le head courant avant correction.
- Pour A02, unifier projections, infobulles et collisions avant S03. Pour A10, choisir la source canonique des invocations et aligner les fiches avant S13. Pour A11, ajouter les tests parseur/infobulle/colonnes avant toute édition massive.
- Conserver les 522 couples classe/nom du catalogue et l'index de progression synchronisé. Ne supprimer aucun contenu arbitrairement.

### Mesures puis décisions de gameplay

- Exécuter les scénarios S01–S18 pertinents avec graines, builds et résultats consignés. Commencer par S01/S02 après le Poison à 4 PA, puis S05/S06/S12 pour les classes, trios et la parité Tactique/ISO.
- A03 (plafond poison), A05 (minimum +1/niveau), A08 (XP de banc), A09 (creep), A12 (courbes ennemies), A13/A15 (menace et PM ISO) et A14 (trios) nécessitent une proposition chiffrée et une décision de Charlie avant intégration.
- Ne pas imposer une composition, supprimer le farm ou uniformiser les modes sans mesure. Préserver les identités des six classes et la possibilité de gagner par le placement.
- Pour 5.7, tester anciennes/nouvelles sauvegardes, migration, absence de double bonus et recette Android des cinq onglets.

## Critères de livraison

PR par sous-phase, tests de seuils et migration, captures des cinq onglets sur APK, matrice six classes, rapport avant/après avec graines, parité combat ISO/Tactique, mesures Android, CI verte et validation utilisateur distincte. Aucune fusion sans accord de Charlie.

## Suivi gameplay récent

| Chantier | PR / SHA merge | CI head PR | État courant | Validation distincte |
|---|---|---|---|---|
| 5.6 — mesure déterministe | [#631](https://github.com/WildZimut/Zimut/pull/631) / `dcf52a73` | verte | fusionnée | mesure, pas validation d'équilibrage |
| A04 — sources de forge | [#635](https://github.com/WildZimut/Zimut/pull/635) / `7a408792`, puis [#642](https://github.com/WildZimut/Zimut/pull/642) / `8af84cca` | `#635` : verte ; `#642` : non reconsignée ici | fusionnée, fallback supprimé par #642 | recette joueur et statut des deux haches à confirmer |
| A06 — reset des voies | [#636](https://github.com/WildZimut/Zimut/pull/636) / `908fd847` | verte | corrigée, test local passé | recette joueur à confirmer |
| A07 — auto-spells | [#637](https://github.com/WildZimut/Zimut/pull/637) / `2784836f` | verte | corrigée, test local passé | recette joueur à confirmer |
| A01/P2 — Poison 4 PA | [#639](https://github.com/WildZimut/Zimut/pull/639) / `18cb78f8` | verte | appliquée, ratios à confirmer sous Godot/appareil | P2 choisi ; effet en jeu à mesurer |
| A18 — DoT létal | [#641](https://github.com/WildZimut/Zimut/pull/641) / `fb77880d` | non reconsignée ici | `current_pv` utilisé, test dédié intégré | recette joueur à confirmer ; ne pas rouvrir sans reproduction |
| A11 — cohérence parseur/infobulle/colonnes | PR à compléter / SHA à reporter | à venir | test `test_a11_coherence_sorts` : 1 438 contrôles, 0 échec ; 4 divergences colonne≠texte consignées (Poison 49/88, Éviscération 30/88, Poison de ronce 33/60, Glyphe de surcharge 22/25) | arbitrage des 4 colonnes avant toute édition de données |

Le suivi complet #621–#651, avec SHA head/merge et validations distinctes, est dans [ETAT_DES_LIEUX.md](ETAT_DES_LIEUX.md).

## Phase 5.8 — Qualité visuelle et mise en scène des combats

Les livrables #645/#647/#648/#651 sont fusionnés, mais **aucun lot n'est pour autant déclaré visuellement validé sur Android ou par Charlie**. Le tableau distingue les acquis à réutiliser du prochain livrable. Une PR indépendante par sous-chantier, scénario, classe ou défaut ; ne pas créer 522 effets uniques, ne pas refaire les matrices/traces et ne pas copier la vidéo de référence.

**Priorité FX d’attaque et donjon :** héros, ennemis et invocations visibles ; effets intenses sans masquer les informations ; code `BoardColors` exact (vert `#126b14`, bleu `#080f70`, orange et rouge selon les usages) ; postures naturelles, ancrage et proportions cohérents ; articulation geste–déplacement–émission–impact–réaction. Les six héros restent strictement inchangés et toute modification artistique importante est présentée à Charlie avant intégration.

| Lot | Acquis intégrés à vérifier avant intervention | Prochain livrable indépendant |
|---|---|---|
| 5.8.1 — synchronisation | #576, #626 et [#645](https://github.com/WildZimut/Zimut/pull/645) : chronologies 2D/ISO et son ISO du coup fatal, rapport [`phase5_8_1.md`](../docs/zimut2/phase5/phase5_8_1.md) | Preuves visuelles APK et scénarios invocation/multi-cible après référence Android ; ne refaire une trace que pour une désynchronisation reproduite |
| 5.8.2 — réactions et rythme | #630, [#645](https://github.com/WildZimut/Zimut/pull/645), [#647](https://github.com/WildZimut/Zimut/pull/647) et [#651](https://github.com/WildZimut/Zimut/pull/651) ; cahier `docs/zimut2/phase5/phase5_8_2.md` préparé dans une PR dédiée | Exécuter R2.1–R2.8 : résultats réels, contact/projectile/zone, critique/fatal, soin/esquive/immunité, invocations, interruption/K.O., options et donjon/Android. Ne pas aligner automatiquement les salves 2D/ISO |
| 5.8.3 — FX d’attaque | [#648](https://github.com/WildZimut/Zimut/pull/648) : **786 contextes, 32 familles**, 628 rendus dédiés et fallbacks documentés ; rapport [`phase5_8_3.md`](../docs/zimut2/phase5/phase5_8_3.md), addendum préparé dans une PR dédiée | Choisir un pilote original avec Charlie, puis un exemple par classe/famille : visibilité, intensité sans masquage, `BoardColors`, postures, ancrage, articulation et mesures Android. La sélection runtime ne prouve pas la qualité visuelle |
| 5.8.4 — décors/ombres/ancrage/cadrage | Sol ISO #632, pieds/matrice #638, visibilité [#644](https://github.com/WildZimut/Zimut/pull/644)/[#650](https://github.com/WildZimut/Zimut/pull/650), diagnostic #649 ; recette `docs/zimut2/phase3/RECETTE_DONJON.md` préparée dans une PR phase 3 | Exécuter D1–D8 sur une salle pilote : décors denses mais lisibles, invocations visibles, échelle et huit foyers testés sans présumer de bug ; coordination phase 3/4 |
| 5.8.5 — critiques | [#647](https://github.com/WildZimut/Zimut/pull/647) : inventaire des appels et propositions C1–C4 | Arbitrer séparément C1–C4, puis mesurer un accent original sur appareil ; elles ne sont **pas approuvées** et aucun dégât ne change |
| 5.8.6 — transitions/caméra | [#651](https://github.com/WildZimut/Zimut/pull/651) : salves, interruptions, K.O. et caméra désactivée, rapport [`phase5_8_6.md`](../docs/zimut2/phase5/phase5_8_6.md) | Validation visuelle sur appareil ; toute décision de rythme coordonnée avec 5.8.2/5.8.3, sans refaire les traces ni bloquer le tour |
| 5.8.7 — son | Familles `STYLE_SFX` existantes et correction du coup fatal ISO dans #645 | Signaux originaux/licenciés, provenance, volumes et absence de saturation multi-cible ; ne pas déduire de timing de la vidéo |
| 5.8.8 — tactile/Android | [#646](https://github.com/WildZimut/Zimut/pull/646) et [`RECETTE_ANDROID.md`](../docs/zimut2/phase4/RECETTE_ANDROID.md), mesures headless existantes | Remplir les champs « À mesurer » sur la même salle de donjon, la même graine et une composition dense avant/après ; aucune optimisation sans référence appareil |

**Dépendances :** établir d’abord la référence Android et revérifier les issues #577–#579 ainsi que les rapports fusionnés avant de choisir un gap. La phase 4 possède les clips, la phase 3 les décors et l'occlusion, la phase 5.6 les règles. La 5.8 consomme ces systèmes sans les dupliquer. C1–C4, l’alignement automatique des salves et l’augmentation du plafond de huit foyers ne sont pas des décisions acquises.

## Méthode

Créer la branche depuis la dernière `origin/zimut-2.0`, vérifier le code et les PR/issues existantes, cibler `zimut-2.0`, exécuter les tests réellement pertinents et documenter les limites. **Draft** pendant l'implémentation, **Ready for Review** avec le lot et les preuves, **Ready to Merge** avec CI verte et preuves requises. Aucune fusion sans accord utilisateur. Mettre à jour le suivi avec PR, SHA, CI, fusion et validation utilisateur distincte.
