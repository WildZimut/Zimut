# Chronologie des combats

Lancer une version de développement avec `godot --path . -- --trace-combat` depuis prototype/zimut. Sans cet argument ou dans une version de production, aucun événement n’est imprimé.

Comparer dans les deux rendus à vitesse et qualité constantes une attaque de contact, un tir et une zone. Conserver les lignes COMBAT_TRACE. Chaque tableau JSON donne le temps monotone en microsecondes, le compteur de frames de processus, le rendu, l’instance de plateau, le numéro d’événement sur ce plateau, l’étape et son détail.

1. Prendre begin du cast comme origine. Relever les appels audio, la tentative de famille et le départ du projectile générique éventuel.
2. Comparer end du cast à begin de chaque damage qui suit sur ce plateau. Ne pas attribuer automatiquement un dégât périodique au dernier sort.
3. Relever damage_text et sound_request dans damage. Distinguer fatal et missing_target_view des impacts normaux.

Un appel audio ne mesure pas la sortie du haut-parleur. Une tentative de lecture peut être refusée. La frame de contact visuel nécessite une capture synchronisée. Les traces ne modifient ni les attentes ni la file.
