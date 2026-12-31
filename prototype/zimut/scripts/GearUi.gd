class_name GearUi
## GearUi.gd — petits utilitaires partagés par les écrans d'équipement (fiche Personnage,
## Inventaire) : ordre et noms des emplacements, icônes, texte d'un objet, tri et filtres.

const ART := "res://assets/ui/forge/"
const SLOT_ORDER: Array[String] = ["arme", "bouclier", "casque", "armure", "bottes", "bague",
	"collier", "gants", "boucle_oreille", "cape"]
const SLOT_LABEL := {
	"arme": "Arme", "bouclier": "Bouclier", "casque": "Casque", "armure": "Armure",
	"bottes": "Bottes", "bague": "Bague", "collier": "Collier", "gants": "Gants",
	"boucle_oreille": "Boucle d'oreille", "cape": "Cape",
}
const RARITY_LABEL := {"commun": "Commun", "rare": "Rare", "epique": "Épique", "legendaire": "Légendaire"}


static func slot_of(item: Dictionary) -> String:
	# GearUi can be parsed by a SceneTree test before autoload identifiers
	# are registered (Godot 4.7). Resolve the actual manager at runtime.
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return ""
	var pm := tree.root.get_node_or_null("ProgressionManager")
	return String(pm.slot_for_type(String(item.get("type", "")))) if pm != null else ""


static func slot_label(slot: String) -> String:
	return String(SLOT_LABEL.get(slot, slot.capitalize()))


## Tuile d'icône d'un emplacement.
static func tile(slot: String, px: float) -> TextureRect:
	var t := TextureRect.new()
	var path: String = ART + "cat_%s.png" % (slot if SLOT_ORDER.has(slot) else "bague")
	t.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Deux lignes : nom (rang) puis rareté · niveau · caractéristiques.
static func item_text(it: Dictionary) -> String:
	var fx: Array[String] = ItemRules.fx_lines(ItemRules.parse_effect(String(it.get("effect", ""))))
	var mat: String = ItemRules.material_label(it)
	return "%s\n%s%s · niv. %d · %s%s" % [ItemRules.display_name(it), ItemRules.rarity_label(it), (" · " + mat) if mat != "" else "",
		int(it.get("level", 0)), ItemRules.stat_line(it), ("  ✦" if not fx.is_empty() else "")]


static func rarity_rank(it: Dictionary) -> int:
	return ItemRules.RARITY_ORDER.find(String(it.get("rarity", "commun")))


static func _line(box: Control, text: String, tint: Color = UiKit.C_TXT, px: int = 19) -> void:
	if text.is_empty() or text == "-":
		return
	var label := UiKit.lbl(text, px, tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)


static func _bonus(stats: Dictionary, fx: Dictionary) -> String:
	var parts := ItemRules.fx_lines(fx)
	var stats_text := ItemRules.stat_line(stats)
	if not stats_text.is_empty():
		parts.push_front(stats_text)
	return "  ·  ".join(parts)


## Détail commun aux fiches de la Forge, de l'inventaire et du personnage.
static func set_details(box: Control, it: Dictionary, eq: Dictionary, preview := false) -> void:
	var progress := ItemRules.set_progress(it, eq)
	if progress.is_empty():
		_line(box, "Cet objet ne fait partie d’aucune panoplie.", UiKit.C_DIM)
		return
	var count: int = progress.pieces.size()
	box.add_child(HSeparator.new())
	_line(box, "%s  ·  %d %s" % [progress.label, count, "pièce" if count == 1 else "pièces"], UiKit.C_GOLD, 22)
	_line(box, "  ·  ".join(progress.pieces), UiKit.C_DIM, 17)
	var active := _bonus(progress.active.stats, progress.active.fx)
	if active.is_empty():
		_line(box, "Aucun bonus de panoplie actif", UiKit.C_DIM)
	else:
		_line(box, ("Après échange   " if preview else "Cumul actif   ") + active, UiKit.C_GOOD)
	var tiers: Array = progress.bonus.keys()
	tiers.sort()
	for need: int in tiers:
		var tier: Dictionary = progress.bonus[need]
		var missing := need - count
		var state := "Actif" if missing <= 0 else ("Encore 1 pièce" if missing == 1 else "Encore %d pièces" % missing)
		_line(box, "%d pièces  ·  %s  —  %s" % [need, state, _bonus(tier, tier.get("fx", {}))],
			UiKit.C_GOOD if missing <= 0 else UiKit.C_GOLD, 18)


static func _comparison(box: Control, save: Dictionary, cls: String, slot: String, it: Dictionary) -> void:
	var eq := HeroGearRig.equipment(save, cls)
	var cur: Dictionary = eq.get(slot, {})
	box.add_child(HSeparator.new())
	_line(box, "%s   ·   %s" % [cls, "Emplacement libre" if cur.is_empty() else ItemRules.display_name(cur)], UiKit.C_GOLD, 21)
	var level := int(save.get("roster", {}).get(cls, {}).get("level", 1))
	if level < int(it.get("level", 1)):
		_line(box, "Aperçu au niveau %d requis" % it.level, UiKit.C_DIM)
	var swap := ItemRules.preview_swap(eq, slot, it)
	if swap.has("error"):
		_line(box, swap.error, UiKit.C_BAD)
		return
	if swap.shield:
		_line(box, "Retour au sac du bouclier " + ItemRules.display_name(eq.bouclier), UiKit.C_BAD)
	var gains: Array[String] = []
	var losses: Array[String] = []
	for k: String in ItemRules.STAT_KEYS:
		var a := int(swap.before.stats[k])
		var b := int(swap.after.stats[k])
		if a == b:
			continue
		var side := gains if b > a else losses
		side.append("%s %d → %d (%+d)" % [ItemRules.STAT_NAME[k], a, b, b - a])
	_line(box, "Équipement complet · panoplies et fortifications incluses", UiKit.C_DIM, 16)
	_line(box, "   ·   ".join(gains), UiKit.C_GOOD)
	_line(box, "   ·   ".join(losses), UiKit.C_BAD)
	if swap.before.fx != swap.after.fx:
		var old := ItemRules.fx_lines(swap.before.fx)
		var fresh := ItemRules.fx_lines(swap.after.fx)
		_line(box, "Effets avant   " + (" · ".join(old) if not old.is_empty() else "aucun"), UiKit.C_DIM)
		_line(box, "Effets après   " + (" · ".join(fresh) if not fresh.is_empty() else "aucun"), UiKit.C_TXT)
	elif gains.is_empty() and losses.is_empty():
		_line(box, "Caractéristiques et effets inchangés", UiKit.C_DIM)
	for change: String in swap.sets:
		_line(box, change, UiKit.C_BAD if change.begins_with("Perdu") else (UiKit.C_GOOD if change.begins_with("Acquis") else UiKit.C_GOLD))


class Comparison extends ColorRect:
	func dismiss() -> void:
		hide()
		queue_free()

	func _input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			dismiss()


## Le bouton de fermeture reste en dehors du défilement, même en trio.
static func inspect(host: Control, save: Dictionary, it: Dictionary, slot: String, cls: String = "", worn := false) -> void:
	if host.has_node("GearComparison"):
		return
	var veil := Comparison.new()
	veil.name = "GearComparison"
	veil.color = Color(0.02, 0.015, 0.02, 0.78)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	veil.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.name = "ComparisonPanel"
	var accent := ItemRules.rarity_color(it).lightened(0.25)
	panel.add_theme_stylebox_override("panel", UiKit.box(Color("#1e191a"), accent, 18, 2, 22))
	panel.custom_minimum_size = Vector2(820, 590)
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	content.add_child(top)
	var icons: GDScript = load("res://scripts/ForgeIcons.gd")
	top.add_child(icons.item_vignette(it, 80))
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(titles)
	_line(titles, ItemRules.display_name(it), accent, 25)
	_line(titles, "%s  ·  %s  ·  Niv. %d" % [slot_label(slot), ItemRules.rarity_label(it), it.get("level", 1)], UiKit.C_DIM, 17)
	var close := UiKit.btn("FERMER", Color("#916337"), 18, Vector2(138, 56))
	close.name = "CloseComparison"
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(veil.dismiss)
	top.add_child(close)
	content.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	TouchScroll.install(scroll)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 9)
	scroll.add_child(lines)
	_line(lines, ItemRules.stat_line(it))
	var effect := String(it.get("effect", ""))
	var effects := ItemRules.fx_lines(ItemRules.parse_effect(effect))
	_line(lines, "  ·  ".join(effects) if not effects.is_empty() else effect, accent)
	if worn:
		_line(lines, "Porté par " + cls, UiKit.C_GOOD)
		set_details(lines, it, HeroGearRig.equipment(save, cls))
		return
	var targets: Array[String] = []
	if cls.is_empty():
		for member: Dictionary in save.get("team", []):
			targets.append(String(member.classe))
	else:
		targets.append(cls)
	for hero: String in targets:
		_comparison(lines, save, hero, slot, it)
	if targets.size() == 1:
		var swap := ItemRules.preview_swap(HeroGearRig.equipment(save, targets[0]), slot, it)
		if swap.has("equipment"):
			set_details(lines, it, swap.equipment, true)
	elif targets.is_empty():
		set_details(lines, it, {})
