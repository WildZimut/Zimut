# Sylve — structuration des villages et hameaux (P2/P7)

## Intention
Remplacer les maisons dispersées autour des lieux d'intérêt par cinq implantations
organisées sur les centres de village déjà générés (aucune migration de sauvegarde).
La place centrale reste libre ; chaque atelier ou maison prend une emprise solide
existante et un seuil relié aux sentiers. Les hameaux sont volontairement plus petits.
Deux parcelles cultivées et un pré sont recherchés par implantation, en périphérie,
en conservant les chemins, l'eau, les portes et les lieux. Une parcelle impossible
est omise (jamais forcée sur un obstacle). Les rues restent praticables.

## Rendu
Réemploi des maisons, ateliers, bâtiments publics et cultures de la planche
sylve_wk. Les sillons et la teinte des prés utilisent un masque par case sur le
shader du sol existant ; pas de nouvelle illustration ni de nouvelles instances
pour les parcelles. Les obstacles non bâtis du quartier restent visibles avec
des rochers/haies bas. Les grands paysages, falaises, sites et murs ne doivent
pas écraser les espaces réservés. Les seuils des intérieurs utilisent le plan.
La zone ISO générée de la Sylve est seule concernée ; les autres biomes et
les planches peintes conservent leur ancienne logique.

## Vérification
`godot --headless --path prototype/zimut -s tests/test_sylve_settlements.gd`
Teste la détermination, les rues, l'accès aux seuils, les parcelles continues,
les collisions inchangées, la stabilité au second appel, le masque et le Brasier.
Les tests P7 existants restent inscrits dans la CI.
À contrôler sur Android et PC : lisibilité des rangs de cultures au zoom normal,
ombres/pieds des maisons, accès aux seuils, passage au milieu des prés et contraste
en Économie/Haute. Ce premier lot ne déplace pas les villages existants ni les
donjons ; il ne crée pas de services agricoles ou de nouveaux bâtiments visitables.
