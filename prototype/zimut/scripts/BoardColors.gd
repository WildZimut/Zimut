class_name BoardColors
extends RefCounted
## BoardColors.gd — Couleurs des cases de combat, communes au mode Tactique (Cell.gd, 2D) et aux
## combats d'Aventure (IsoGridView.gd, 3D) — déc. 2026.
##
## Code retenu (proche des tactiques au tour par tour classiques) :
##   • vert    : cases de déplacement possibles (et trajet en vert-jaune clair) ;
##   • bleu    : portée du sort, bleu franc et assez soutenu pour se lire sur le décor
##               (bleu clair et lumineux là où une cible est valable) ;
##   • gris    : dans la portée mais sans ligne de vue ;
##   • turquoise : cible alliée (soin, protection…) ;
##   • orange  : zone touchée par le sort à l'endroit visé.
## Le rouge reste réservé au danger (menace d'un ennemi, zones préparées par les monstres)
## et à la pastille d'ordre de tour des ennemis.

const MOVE := Color(0.30, 0.92, 0.28)
const PATH := Color(0.80, 1.0, 0.40)
## Portée du sort : bleu volontairement plus foncé depuis la V474 (les cases paraissaient délavées).
const RANGE := Color(0.14, 0.36, 0.88)
const TARGET := Color(0.45, 0.78, 1.0)
const NOLOS := Color(0.62, 0.66, 0.78)
const ALLY := Color(0.20, 0.90, 0.95)
const AOE := Color(1.0, 0.55, 0.25)


## Bord plus clair pour le plateau 2D.
static func edge(c: Color) -> Color:
	return Color(minf(1.0, c.r + 0.35), minf(1.0, c.g + 0.35), minf(1.0, c.b + 0.35))


static func with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)
