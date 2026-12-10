class_name TerrainShape
extends RefCounted
## TerrainShape.gd — géométrie des bords de terrain (V491).
##
## Un losange de terrain reste net quand deux cases de même matière se touchent : sur ces côtés, il
## s'étend jusqu'au losange plein et les deux cases se rejoignent sans couture. Ailleurs il garde son
## bord rentré et `Cell._terrain_fill` ajoute un halo qui le fond dans le sol.
##
## Le calcul est sorti de `Cell` (qui dépend de l'autoload `Loc`) pour rester utilisable et testable
## tout seul : `TerrainShape.diamond()` ne dépend de rien.

## Ordre des quatre voisins : haut-droite, bas-droite, bas-gauche, haut-gauche (comme GridManager).
const DIRECTIONS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


## Losange du terrain [kind] pour les voisins [neighbors] : un coin rejoint le losange plein quand ses
## deux côtés touchent la même matière. [hw] et [hh] sont les demi-largeur et demi-hauteur du losange.
static func diamond(kind: String, neighbors: Array, base: float, hw: float, hh: float) -> PackedVector2Array:
	var ref := PackedVector2Array([
		Vector2(0.0, -hh), Vector2(hw, 0.0), Vector2(0.0, hh), Vector2(-hw, 0.0)
	])
	if kind == "" or neighbors.size() < 4:
		return _scaled(ref, base)
	var sc: Array[float] = [base, base, base, base]
	for i: int in range(4):
		if String(neighbors[i]) == kind:
			sc[i] = 1.0
	var out := PackedVector2Array()
	for i: int in range(4):
		out.append(ref[i] * maxf(sc[(i + 3) % 4], sc[i]))
	return out


static func _scaled(ref: PackedVector2Array, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in ref:
		out.append(p * k)
	return out
