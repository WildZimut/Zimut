class_name BoardColors
extends RefCounted
## BoardColors.gd — Couleurs des cases de combat, communes au mode Tactique (Cell.gd, 2D) et aux
## combats d'Aventure (IsoGridView.gd, 3D) — déc. 2026.
##
## Code retenu (proche des tactiques au tour par tour classiques) :
##   • vert    : cases de déplacement possibles (et trajet en vert-jaune clair) ;
##   • bleu    : portée du sort — un seul bleu pour TOUS les sorts, volontairement très foncé ;
##   • gris    : dans la portée mais sans ligne de vue ;
##   • orange  : zone touchée par le sort à l'endroit visé.
## Le rouge reste réservé au danger (menace d'un ennemi, zones préparées par les monstres)
## et à la pastille d'ordre de tour des ennemis.
##
## V494 : deux codes sont imposés par le joueur et valent pour tout le jeu (tous les sorts, tous les
## personnages, Tactique comme Aventure) : cases de sort #080f70, cases de déplacement #7db81b.
## Les états secondaires (cible valable, cible alliée) ne changent plus le remplissage : ils allument
## le contour, pour que le bleu reste celui demandé.

## V491 : deux palettes commutables (Réglages → « Affichage lisible »). Les call sites continuent de
## lire BoardColors.MOVE, BoardColors.RANGE… ; seul le contenu change au basculement.
const _STD := {
	"move": Color(0.490196, 0.721569, 0.105882), "path": Color(0.80, 1.0, 0.40),
	"range": Color(0.031373, 0.058824, 0.439216), "target": Color(0.45, 0.78, 1.0),
	"nolos": Color(0.62, 0.66, 0.78), "ally": Color(0.20, 0.90, 0.95),
	"aoe": Color(1.0, 0.55, 0.25),
}
## Palette lisibilité : mêmes verts et bleus imposés (#7db81b / #080f70), accents renforcés sur les
## états secondaires. Sur un écran de téléphone en plein soleil, la portée reste reconnaissable.
const _READ := {
	"move": Color(0.490196, 0.721569, 0.105882), "path": Color(0.72, 1.0, 0.30),
	"range": Color(0.031373, 0.058824, 0.439216), "target": Color(0.62, 0.90, 1.0),
	"nolos": Color(0.48, 0.50, 0.58), "ally": Color(0.05, 0.80, 0.80),
	"aoe": Color(1.0, 0.48, 0.05),
}

## Déc. 2026 : dans les combats d'Aventure (herbe claire sous les cases), le vert #7db81b se confond
## avec le sol : les cases de déplacement y prennent ce vert foncé, en couleur pleine.
const MOVE_DEEP := Color(0.07, 0.42, 0.08)          # #126b14

static var MOVE: Color = _STD["move"]
static var PATH: Color = _STD["path"]
static var RANGE: Color = _STD["range"]
static var TARGET: Color = _STD["target"]
static var NOLOS: Color = _STD["nolos"]
static var ALLY: Color = _STD["ally"]
static var AOE: Color = _STD["aoe"]

static var _readable: bool = false


## L'affichage lisible est-il actif ?
static func readable() -> bool:
	return _readable


## Bascule la palette (appelé au chargement des réglages et au changement).
static func apply_mode(readable_on: bool) -> void:
	_readable = readable_on
	var pal: Dictionary = _READ if readable_on else _STD
	MOVE = pal["move"]
	PATH = pal["path"]
	RANGE = pal["range"]
	TARGET = pal["target"]
	NOLOS = pal["nolos"]
	ALLY = pal["ally"]
	AOE = pal["aoe"]


## Épaisseur de trait des surbrillances (plus franche en affichage lisible).
static func edge_width(base: float) -> float:
	return base + 1.6 if _readable else base


## Bord plus clair pour le plateau 2D.
static func edge(c: Color) -> Color:
	return Color(minf(1.0, c.r + 0.35), minf(1.0, c.g + 0.35), minf(1.0, c.b + 0.35))


static func with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)
