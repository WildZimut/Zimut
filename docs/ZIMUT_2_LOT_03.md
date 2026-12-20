# Zimut 2.0 — lot P3/P6/P7

Dépend de #604. Mes Parties offre désormais 5 modes : Tactique, Aventure ISO, 3D, Conquête et Cartes (JCC inchangé). L'entrée 2D/Diorama est retirée du menu, mais les anciennes scènes, données, assets et routes de retour restent disponibles pour compatibilité. Aucun nettoyage de ressources ni conversion destructrice des anciennes sauvegardes. Une partie choisissant ISO enregistre la vue iso dans son format existant.

La Sylve structurée de #602 devient la source commune des postes d'activité villageois : forge, herboristerie, champs, place et rive. Les figurants ne travaillent plus près d'un rocher arbitraire si le plan indique qu'aucun site correspondant n'existe. Les autres nations conservent leur logique. Ce lot ne refait pas le terrain ni les bâtiments : nouvelle composition et pathfinding des figurants à approfondir avant généralisation.

Le test de contrat des modes est adapté au choix utilisateur (ISO seul dans le menu) ; les contrôles de compatibilité des anciennes scènes restent. Test ciblé des postes sur terrain synthétique, exécuté en Godot 4.8 isolé. Validation visuelle et CI intégrée nécessaires.
