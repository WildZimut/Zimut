class_name GfxQuality
extends RefCounted
## GfxQuality.gd — Niveau de détail graphique (Réglages → « Qualité graphique »).
## Auto : « Économie » sur les téléphones modestes (moins de 6 cœurs), « Haute » sinon.
## Économie : herbe ×0,5, particules ×0,5, pas de halo lumineux (glow), moins d'effets de sorts
## simultanés, décors de sol masqués plus tôt au loin.

const LABELS: Array[String] = ["Auto", "Économie", "Haute", "Ultra"]


static func _setting() -> int:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return 0
	var gs: Node = tree.root.get_node_or_null("GameSettings")
	if gs == null or gs.get("graphics_quality") == null:
		return 0
	return int(gs.get("graphics_quality"))


## Les vues du plateau sont aussi chargées sans autoload (tests de Combat).
static func spell_camera() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var settings := tree.root.get_node_or_null("GameSettings") if tree != null else null
	return settings == null or bool(settings.get("spell_camera"))


## Vrai si on doit alléger le rendu.
static func low() -> bool:
	match _setting():
		1:
			return true
		2, 3:
			return false
	if OS.has_feature("mobile"):
		return OS.get_processor_count() < 6
	# PC à processeur graphique intégré (Intel Iris / UHD, AMD Radeon intégrée) : qualité Économie par défaut
	var gpu: String = RenderingServer.get_video_adapter_name().to_lower()
	return gpu.contains("intel") or (gpu.contains("radeon") and (gpu.contains("graphics") or gpu.contains("vega")))


## Facteur de densité (herbe, particules) : 0,5 en Économie, 1 en Haute, 1,4 en Ultra.
static func density() -> float:
	if low():
		return 0.5
	return 1.4 if ultra() else 1.0


## Palier « Ultra » choisi explicitement dans les Réglages (PC de bureau).
static func ultra() -> bool:
	return _setting() == 3


## Nombre d'images entre deux redessins des surbrillances animées (1 = chaque image).
## Économie : les tapis de sol, cases et runes se redessinent une image sur trois, ce qui suffit
## visuellement et épargne le processeur graphique des téléphones modestes.
static func redraw_stride() -> int:
	return 3 if low() else 1


## Halo lumineux autorisé (glow) : Haute et Ultra, jamais en Économie.
static func glow() -> bool:
	return not low()
