# Zimut 2.0 — lot P4/P5/P8

Dépend de #605. Convention CombatFacing partagée par les poses du mode Tactique et le rendu Iso (visée précise, repli sur orientation tactique). Les anciennes poses statiques suivent maintenant aussi la direction au repos après un pivot ou une attaque. Pas de changement de règles, de caméra ni de catalogue.

Cache de textures borné par nombre d’entrées et estimation en texels, LRU avec budget mobile réduit. Les textures référencées par les scènes restent valides ; ce budget ne mesure ni ne plafonne les autres caches, ressources actives ou la VRAM réelle. Tests de projection et cache sur Godot 4.8 isolé, CI complète nécessaire.

Phase 9 volontairement bloquée jusqu’à la validation sur appareil de la Sylve. Restent notamment une nouvelle composition de zone, des sprites/animations harmonisés par classe, le pipeline VFX, les mesures Android et les services de données approfondis. Aucun asset ancien supprimé ; pas de généralisation prématurée.
