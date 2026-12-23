# 10 — Rapport d'audit : influence réelle du profil Économie sur le rendu

**Chantier 10/14** — audit demandé par [`10_verification_profil_eco.md`](10_verification_profil_eco.md).
**Périmètre audité** : `zimut-2.0` (0bc83781) — lecture de `GfxQuality.gd` et de chacun de ses
31 consommateurs, plus les PR ouvertes de la passe 02 (voir §5).
**Tests de vérification exécutés** : `test_vfx_tactique`, `test_iso_paysages`, `test_dungeon_salles`
(Verts) et `matrice_vfx_runtime` (matrice familles × qualité, Vert).

## 1. Résumé

- **Aucun écart bloquant trouvé sur le code fusionné** : chaque fonctionnalité récente auditée
  possède un chemin Économie réellement pris (testé par la matrice de familles × qualité).
- **Vigilance** : les PR ouvertes de la passe 02 (#672 → #678) n'ajoutent **aucune** référence à
  `GfxQuality` — leurs effets visuels nouveaux sont à re-vérifier sur appareil après fusion (§5).
- Les captures comparatives et la mesure Android ne peuvent pas être produites dans l'environnement
  de travail actuel (pas de serveur X ni d'appareil) : procédures exactes fournies en §4 —
  **jamais déclarées faites** (protocole [#646](https://github.com/WildZimut/Zimut/pull/646)).

## 2. Rappel du modèle (`scripts/GfxQuality.gd`)

| Réglage | Auto (0) | Économie (1) | Haute (2) | Ultra (3) |
|---|---|---|---|---|
| `low()` | mobile < 6 cœurs / GPU intégré PC | **true** | false | false |
| `density()` (herbe, particules) | = low ? 0,5 : 1,0 | 0,5 | 1,0 | 1,4 |
| `redraw_stride()` | = low ? 3 : 1 | 3 | 1 | 1 |
| `glow()` (halo) | = not low | false | true | true |

## 3. Tableau de conformité (fonctionnalité × chemin Éco)

| Fonctionnalité | Fichier : ligne | Chemin Économie | Verdict |
|---|---|---|---|
| Familles de sorts coupées (`meteor`, `quake`, `hammer`, `tornado`, `explosion`) | `adventure_iso/IsoSpellVfx.gd:11,372` | `ECONOMY_DISABLED_STYLES` + `GfxQuality.low()` → style non joué | ✅ pris |
| Matrice familles × qualité (786 contextes) | `tests/matrice_vfx_runtime.gd:147` | détecte une famille « inactive en Économie » comme anomalie | ✅ vert |
| Canopée (shader sol, biome Forêt) | `adventure_iso/AdvIsoWorld.gd:410` (`DA and not low()` → paramètre `canopy`) | pas d'animation de canopée, tuile statique | ✅ pris |
| Plumes/drapés animés (`IsoPlumes`) | `adventure_iso/AdvIsoWorld.gd:1302` (`speed = 0.0 if low()`) | shader présent mais immobile | ✅ pris |
| Inlay du plateau (`IsoInlay`) | `adventure_iso/AdvIsoPiece.gd:1058` (`motion = 0.0 if low()`) | pavage statique | ✅ pris |
| Arcades + reflets (`IsoArcades`/`IsoReflections`) | `adventure_iso/IsoArcades.gd:27` (`rich = not low()`) | travées allégées, pas de reflets | ✅ pris |
| Météo de zone (`IsoWeather`, poussière du héros) | `adventure_iso/AdvIsoExplorer.gd:56` (`not low()` avant `_build_weather()`) | pas de particules de météo ni poussière | ✅ pris |
| Météo 2D (feuilles/pluie) | `adventure_iso/AdvIsoWorld.gd:1587` (`_da_weather` : `if low(): return`) | aucune couche météo 2D | ✅ pris |
| Eau animée (shader) | `adventure_iso/AdvIsoWorld.gd:1302`, `region` à `1177` | eau figée (`speed 0`), pas de région animée | ✅ pris |
| MSAA 2× | `adventure_iso/AdvIsoWorld.gd:1387` (`enable_msaa` : return si low) | pas d'anticrénelage | ✅ pris |
| Halo (glow) environnement | `adventure_iso/AdvIsoWorld.gd:1425`, `adventure3d/AdventureOpen3D.gd:165` | `glow_enabled = false` | ✅ pris |
| Flammes des salles (braseros, bannières) | `adventure_iso/AdvIsoRoom.gd:590,786` (`not low()` avant le tween de flamme) | flamme statique, pas de tween en boucle | ✅ pris |
| Décor « riche » ISO | `adventure_iso/AdvIsoDecor.gd:303` | décor allégé | ✅ pris |
| Crêtes d'horizon 3D | `adventure3d/AdventureOpen3D.gd:105` | pas de crêtes lointaines | ✅ pris |
| Densité particules 3D (plancher bas) | `adventure3d/AdventureOpen3D.gd:272,298` (`maxi(8, … × density())`) | ×0,5, minimum 8 | ✅ pris |
| Oiseaux 3D | `adventure3d/Adv3DBirds.gd:41,83` | vol allégé | ✅ pris |
| Ambiance 3D (particules d'air) | `adventure3d/Adv3DAmbient.gd:79-80` | densité ×0,5 bornée | ✅ pris |
| Villages : villageois | `AdventureIso.gd:864` (3/village si low), `:995` → `AdvIsoVillagerLife.tick_interval(d, low())` | moins de villageois, mises à jour espacées, hors écran = zéro calcul | ✅ pris |
| Sons de village (grillons inclus) | `adventure_iso/AdvIsoVillageSound.gd` | audio seul (aucun coût GPU) — pas de chemin Éco nécessaire | ✅ conforme |
| Marquages au sol 2D (tapis, cases, runes) | `CellReactions.gd:46,78` | densité ×0,5 + redessin 1 image sur 3 | ✅ pris |
| Effets de sorts 2D (Tactique) | `SpellVfx2D.gd:18` (`HEAVY = ECONOMY_DISABLED_STYLES`), `GridManager.gd:57,1468,1518,1719,1943` | familles lourdes coupées, caméra de sort coupée, particules ×0,5 | ✅ pris |
| Effets de sorts ISO | `IsoSpellVfx.gd:767,798,865,976,1053,1061,1234` (traînées, anneaux, auras, étincelles ×0,5) | effets allégés, anneaux critiques conservés | ✅ pris |
| Vignettes/impacts ISO | `IsoGridView.gd:2352,2433,2547` | impacts allégés, secousses coupées | ✅ pris |
| Crête de combat ISO | `IsoCombat.gd:159` | pas d'auréole de boss | ✅ pris |

## 4. Points conformes notables

- Le réglage **Auto** retombe bien sur Économie pour un téléphone modeste (< 6 cœurs) et pour les
  GPU intégrés de PC (`GfxQuality.gd:36-44`).
- Les chemins Éco ne suppriment jamais une **information de jeu** : les anneaux d'impact critique
  (`IsoSpellVfx.gd:1053`), les étiquettes d'état des donjons et les sentiers restent visibles.

## 5. Vigilances — PR de la passe 02 en attente de fusion (à re-vérifier après fusion)

Ces PR n'ajoutent aucune référence à `GfxQuality` ; effets visuels nouveaux, donc hors matrice
actuelle. À contrôler sur appareil (protocole #646) une fois fusionnées :

| PR | Fonctionnalité nouvelle | Risque Éco | Niveau |
|---|---|---|---|
| #671 (02) | Télégraphes de zones (losanges qui palpitent, `IsoSpellVfx.telegraph`) | Tweens en boucle par case, borné `MAX_CELLS = 9` — coût probablement négligeable | faible |
| #673 (04) | Règles de salle (brume s2 : −1 portée ; sol glissant s3) | badge HUD = texte (négligeable) ; pas de particules nouvelles | faible |
| #674 (05) | Impacts : recul à poids variable, décalques persistants (glace/brûlé), compteur DoT | **décalques persistants** = meshes au sol qui s'accumulent pendant le combat — à compter sur une salle dense | moyen |
| #675 (06) | Vie nocturne : fenêtres allumées, grillons | fenêtres = matériaux émissifs (négligeable) ; grillons = audio | faible |
| #677/#678 (08/09) | Consommables, panneau Lieux | UI ponctuelle, aucun coût par image | faible |

## 6. Captures comparatives Économie / Haute — procédure (non exécutable ici)

L'environnement de travail n'a ni serveur X ni GPU : les captures `shot_*` n'y produisent pas
d'image. Sur un poste de développement (Linux), pour chaque scène :

```bash
# Qualité Haute puis Économie : le réglage persiste dans user://settings.json
# (« graphics_quality » : 2 = Haute, 1 = Économie) — ou Réglages → Qualité graphique dans le jeu.
xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-method gl_compatibility \
  --resolution 1920x864 --path prototype/zimut -s tests/shot_adventure_iso.gd -- /tmp/shots_eco
xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-method gl_compatibility \
  --resolution 1920x864 --path prototype/zimut -s tests/shot_salles_audit.gd -- /tmp/shots_eco
```

Comparaison attendue : canopée immobile, pas de météo, moins de villageois, flammes statiques,
pas de halo — mais mêmes lieux, mêmes sentiers, même lisibilité.

## 7. Mesure Android (protocole #646) — non réalisée

Les champs « À mesurer » de [`passe_01/REFERENCE_QUALITE_VISUELLE.md`](../passe_01/REFERENCE_QUALITE_VISUELLE.md)
(appareil, build, FPS médian, mémoire, draw calls) **restent à remplir** : aucun chiffre inventé.
Le test headless ne suffit jamais — conformément au protocole, la mesure se fait sur appareil avec
la recette Android existante.

## 8. Conclusion

- Le profil Économie est **réellement pris** pour toutes les fonctionnalités récentes auditées sur
  `zimut-2.0` : rien à corriger en PR de correctif à ce stade.
- Une seule vigilance de niveau « moyen » : les **décalques persistants** de la PR #674 — à
  re-compter sur une salle dense après fusion, une PR de plafond Éco pourra être ouverte si besoin.
