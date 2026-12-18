class_name Bestiaire
extends RefCounted
## Bestiaire.gd — monstres procéduraux des Nations (V556).
##
## Six familles dessinées par le code (AdvIsoProcActor) et déclinées aux couleurs et à l'élément de chaque
## Nation : golems, élémentaires, automates, limons, spectres et sentinelles. Chaque monstre a ses statistiques
## (dérivées d'un type de base de ennemis.txt), sa famille, son élément et son kit de sorts propre. Ils
## apparaissent dans les combats de la vue Iso (champs de bataille de la carte et salles de donjon) aux côtés
## des monstres illustrés, pour varier les rencontres.

## Familles : type de base (statistiques de ennemis.txt), multiplicateurs et règles.
const FAMILIES := {
	"golem": {"base": "Troll", "hp": 1.25, "atk": 0.9, "def": 10, "pa": 0, "pm": -1, "h": 1.15},
	"elementaire": {"base": "Dragonnet", "hp": 0.8, "atk": 1.0, "def": 0, "pa": 0, "pm": 1, "fly": true, "h": 1.0},
	"automate": {"base": "Squelette", "hp": 1.1, "atk": 1.0, "def": 8, "pa": 1, "pm": 0, "h": 1.0},
	"limon": {"base": "Gobelin", "hp": 1.35, "atk": 0.85, "def": 0, "pa": 0, "pm": 0, "regen": 4.0, "h": 0.8},
	"spectre": {"base": "Squelette", "hp": 0.85, "atk": 1.05, "def": -2, "pa": 0, "pm": 1, "fly": true, "h": 1.05},
	"sentinelle": {"base": "Troll", "hp": 1.0, "atk": 0.95, "def": 12, "pa": 1, "pm": -9, "h": 1.0},
}

## Monstres : famille, élément (effets des sorts), couleurs (corps, secondaire, lueur).
const TYPES := {
	"Golem de mousse": {"family": "golem", "elem": "mousse", "c1": Color(0.5, 0.5, 0.44), "c2": Color(0.35, 0.6, 0.25), "glow": Color(0.55, 1.0, 0.5)},
	"Limon sylvestre": {"family": "limon", "elem": "poison", "c1": Color(0.45, 0.8, 0.3), "c2": Color(0.25, 0.5, 0.2), "glow": Color(0.8, 1.0, 0.4)},
	"Sentinelle d'écorce": {"family": "sentinelle", "elem": "mousse", "c1": Color(0.45, 0.33, 0.22), "c2": Color(0.35, 0.6, 0.25), "glow": Color(0.6, 1.0, 0.45)},
	"Golem de braise": {"family": "golem", "elem": "feu", "c1": Color(0.36, 0.26, 0.24), "c2": Color(0.55, 0.22, 0.08), "glow": Color(1.0, 0.55, 0.15)},
	"Élémentaire de feu": {"family": "elementaire", "elem": "feu", "c1": Color(1.0, 0.45, 0.1), "c2": Color(1.0, 0.85, 0.3), "glow": Color(1.0, 0.6, 0.2)},
	"Automate de forge": {"family": "automate", "elem": "feu", "c1": Color(0.55, 0.32, 0.2), "c2": Color(0.3, 0.28, 0.27), "glow": Color(1.0, 0.55, 0.15)},
	"Spectre des brumes": {"family": "spectre", "elem": "brume", "c1": Color(0.5, 0.62, 0.66), "c2": Color(0.25, 0.35, 0.4), "glow": Color(0.6, 1.0, 0.9)},
	"Limon des marais": {"family": "limon", "elem": "brume", "c1": Color(0.4, 0.55, 0.45), "c2": Color(0.2, 0.3, 0.25), "glow": Color(0.7, 1.0, 0.8)},
	"Élémentaire de brume": {"family": "elementaire", "elem": "brume", "c1": Color(0.75, 0.88, 0.88), "c2": Color(0.5, 0.7, 0.7), "glow": Color(0.7, 1.0, 0.95)},
	"Golem de glace": {"family": "golem", "elem": "glace", "c1": Color(0.62, 0.75, 0.88), "c2": Color(0.9, 0.96, 1.0), "glow": Color(0.6, 0.9, 1.0)},
	"Élémentaire de givre": {"family": "elementaire", "elem": "glace", "c1": Color(0.65, 0.85, 1.0), "c2": Color(0.95, 1.0, 1.0), "glow": Color(0.7, 0.95, 1.0)},
	"Sentinelle runique": {"family": "sentinelle", "elem": "glace", "c1": Color(0.5, 0.52, 0.58), "c2": Color(0.7, 0.75, 0.85), "glow": Color(0.5, 0.85, 1.0)},
	"Élémentaire de vent": {"family": "elementaire", "elem": "vent", "c1": Color(0.8, 0.95, 1.0), "c2": Color(0.55, 0.8, 0.95), "glow": Color(0.85, 1.0, 1.0)},
	"Sentinelle céleste": {"family": "sentinelle", "elem": "vent", "c1": Color(0.85, 0.85, 0.9), "c2": Color(0.4, 0.6, 0.9), "glow": Color(0.7, 0.9, 1.0)},
	"Spectre des cimes": {"family": "spectre", "elem": "vent", "c1": Color(0.6, 0.72, 0.9), "c2": Color(0.3, 0.42, 0.7), "glow": Color(0.8, 0.95, 1.0)},
	"Spectre d'ombre": {"family": "spectre", "elem": "ombre", "c1": Color(0.2, 0.15, 0.28), "c2": Color(0.08, 0.05, 0.12), "glow": Color(0.75, 0.35, 1.0)},
	"Élémentaire d'ombre": {"family": "elementaire", "elem": "ombre", "c1": Color(0.3, 0.12, 0.45), "c2": Color(0.65, 0.3, 0.95), "glow": Color(0.7, 0.3, 1.0)},
	"Golem d'obsidienne": {"family": "golem", "elem": "ombre", "c1": Color(0.16, 0.13, 0.18), "c2": Color(0.35, 0.15, 0.45), "glow": Color(0.75, 0.35, 1.0)},
	"Golem de sable": {"family": "golem", "elem": "sable", "c1": Color(0.82, 0.68, 0.45), "c2": Color(0.65, 0.5, 0.3), "glow": Color(1.0, 0.8, 0.35)},
	"Sentinelle solaire": {"family": "sentinelle", "elem": "sable", "c1": Color(0.8, 0.66, 0.44), "c2": Color(0.3, 0.5, 0.6), "glow": Color(1.0, 0.85, 0.35)},
	"Élémentaire de sable": {"family": "elementaire", "elem": "sable", "c1": Color(0.9, 0.75, 0.5), "c2": Color(0.75, 0.6, 0.35), "glow": Color(1.0, 0.85, 0.45)},
	"Limon des abysses": {"family": "limon", "elem": "eau", "c1": Color(0.35, 0.6, 0.95), "c2": Color(0.7, 0.4, 0.9), "glow": Color(0.5, 0.9, 1.0)},
	"Élémentaire d'eau": {"family": "elementaire", "elem": "eau", "c1": Color(0.3, 0.65, 0.95), "c2": Color(0.75, 0.95, 1.0), "glow": Color(0.5, 0.85, 1.0)},
	"Golem de corail": {"family": "golem", "elem": "eau", "c1": Color(0.85, 0.5, 0.45), "c2": Color(0.95, 0.75, 0.55), "glow": Color(0.5, 0.9, 1.0)},
	"Golem de cristal": {"family": "golem", "elem": "cristal", "c1": Color(0.45, 0.4, 0.55), "c2": Color(0.75, 0.55, 0.95), "glow": Color(0.85, 0.6, 1.0)},
	"Sentinelle de cristal": {"family": "sentinelle", "elem": "cristal", "c1": Color(0.4, 0.38, 0.5), "c2": Color(0.7, 0.55, 0.95), "glow": Color(0.85, 0.65, 1.0)},
	"Élémentaire prismatique": {"family": "elementaire", "elem": "cristal", "c1": Color(0.8, 0.65, 1.0), "c2": Color(0.6, 0.95, 1.0), "glow": Color(0.9, 0.75, 1.0)},
	"Automate à vapeur": {"family": "automate", "elem": "vapeur", "c1": Color(0.72, 0.5, 0.28), "c2": Color(0.4, 0.38, 0.36), "glow": Color(1.0, 0.75, 0.3)},
	"Tourelle à engrenages": {"family": "sentinelle", "elem": "vapeur", "c1": Color(0.5, 0.45, 0.4), "c2": Color(0.78, 0.6, 0.3), "glow": Color(1.0, 0.6, 0.2)},
	"Golem de fer": {"family": "golem", "elem": "fer", "c1": Color(0.45, 0.45, 0.48), "c2": Color(0.6, 0.35, 0.2), "glow": Color(1.0, 0.6, 0.2)},
	"Gladiateur d'airain": {"family": "automate", "elem": "fer", "c1": Color(0.78, 0.30, 0.22), "c2": Color(0.82, 0.66, 0.32), "glow": Color(1.0, 0.78, 0.35)},
	"Sentinelle de la lice": {"family": "sentinelle", "elem": "sable", "c1": Color(0.80, 0.55, 0.40), "c2": Color(0.70, 0.22, 0.18), "glow": Color(1.0, 0.70, 0.30)},
	"Golem de grès rouge": {"family": "golem", "elem": "sable", "c1": Color(0.72, 0.42, 0.30), "c2": Color(0.52, 0.28, 0.20), "glow": Color(1.0, 0.62, 0.30)},
	"Golem de magnétite": {"family": "golem", "elem": "fer", "c1": Color(0.30, 0.33, 0.40), "c2": Color(0.40, 0.55, 0.85), "glow": Color(0.55, 0.78, 1.0)},
	"Élémentaire polaire": {"family": "elementaire", "elem": "fer", "c1": Color(0.40, 0.55, 0.90), "c2": Color(0.80, 0.85, 0.95), "glow": Color(0.60, 0.85, 1.0)},
	"Sentinelle aimantée": {"family": "sentinelle", "elem": "fer", "c1": Color(0.38, 0.42, 0.52), "c2": Color(0.45, 0.65, 1.0), "glow": Color(0.55, 0.80, 1.0)},
}

## Monstres de chaque Nation (les deux premiers sur la carte, les trois en donjon).
const NATION_MOBS := {
	"Forêt": ["Golem de mousse", "Limon sylvestre", "Sentinelle d'écorce"],
	"Brasier": ["Golem de braise", "Élémentaire de feu", "Automate de forge"],
	"Brumes": ["Spectre des brumes", "Limon des marais", "Élémentaire de brume"],
	"Montagne": ["Golem de glace", "Élémentaire de givre", "Sentinelle runique"],
	"Vents": ["Élémentaire de vent", "Sentinelle céleste", "Spectre des cimes"],
	"Ombres": ["Spectre d'ombre", "Élémentaire d'ombre", "Golem d'obsidienne"],
	"Désert": ["Golem de sable", "Sentinelle solaire", "Élémentaire de sable"],
	"Marées": ["Limon des abysses", "Élémentaire d'eau", "Golem de corail"],
	"Cristaux": ["Golem de cristal", "Sentinelle de cristal", "Élémentaire prismatique"],
	"Rouages": ["Automate à vapeur", "Tourelle à engrenages", "Golem de fer"],
	"Arènes": ["Gladiateur d'airain", "Sentinelle de la lice", "Golem de grès rouge"],
	"Aimants": ["Golem de magnétite", "Élémentaire polaire", "Sentinelle aimantée"],
}


static func is_proc(etype: String) -> bool:
	return TYPES.has(etype)


static func info(etype: String) -> Dictionary:
	return TYPES.get(etype, {})


static func family(etype: String) -> String:
	return String(TYPES.get(etype, {}).get("family", ""))


static func family_info(etype: String) -> Dictionary:
	return FAMILIES.get(family(etype), {})


static func base_type(etype: String) -> String:
	return String(family_info(etype).get("base", "Gobelin"))


static func nation_mobs(biome: String) -> Array:
	return NATION_MOBS.get(biome, [])


## Remplace une partie des ennemis d'un combat par les monstres procéduraux de la Nation (vue Iso seulement) :
## sur la carte, un sur deux environ (au moins un dans un groupe de trois ou plus) ; en salle de donjon, la
## moitié des sbires. Le boss (« BOSS ») n'est jamais remplacé.
static func mix(types: Array[String], biome: String, room: int, rng: RandomNumberGenerator) -> Array[String]:
	var mobs: Array = nation_mobs(biome)
	if mobs.is_empty():
		return types
	var pool: Array = mobs if room > 0 else mobs.slice(0, 2)
	var out: Array[String] = types.duplicate()
	var slots: Array[int] = []
	for i: int in range(out.size()):
		if out[i] != "BOSS":
			slots.append(i)
	if slots.is_empty():
		return out
	var want: int
	if room > 0:
		want = maxi(1, slots.size() / 2 + (1 if room >= 3 and slots.size() > 2 else 0))
	else:
		want = rng.randi_range(0, 1) + (1 if slots.size() >= 3 else 0)
		if want == 0 and rng.randf() < 0.5:
			want = 1
	want = mini(want, slots.size())
	for k: int in range(want):
		var j: int = rng.randi_range(k, slots.size() - 1)
		var t: int = slots[k]
		slots[k] = slots[j]
		slots[j] = t
		out[slots[k]] = String(pool[rng.randi_range(0, pool.size() - 1)])
	return out


## Applique la famille à une entité ennemie déjà construite sur les statistiques du type de base.
static func apply(enemy: Dictionary, etype: String, lvl: int) -> void:
	var f: Dictionary = family_info(etype)
	var pv: int = maxi(1, int(round(float(enemy["max_pv"]) * float(f.get("hp", 1.0)))))
	enemy["max_pv"] = pv
	enemy["current_pv"] = pv
	var atk: int = maxi(1, int(round(float(enemy["force"]) * float(f.get("atk", 1.0)))))
	enemy["force"] = atk
	enemy["intelligence"] = atk
	enemy["agility"] = atk / 2.0
	enemy["defense"] = maxi(0, int(enemy["defense"]) + int(f.get("def", 0)))
	enemy["max_pa"] = maxi(2, int(enemy["max_pa"]) + int(f.get("pa", 0)))
	enemy["current_pa"] = enemy["max_pa"]
	enemy["max_pm"] = maxi(0, int(enemy["max_pm"]) + int(f.get("pm", 0)))
	enemy["current_pm"] = enemy["max_pm"]
	enemy["classe"] = etype
	enemy["name"] = "%s Lv%d" % [etype, lvl]
	enemy["proc"] = etype
	enemy["color"] = info(etype).get("c1", Color(0.7, 0.7, 0.7))
	enemy["spells"] = spells(etype, atk)
	if bool(f.get("fly", false)):
		enemy["fly"] = true
	if float(f.get("regen", 0.0)) > 0.0:
		Combat.add_status(enemy, "regen", 999, float(f["regen"]))


# ── Sorts ────────────────────────────────────────────────────────────────────────────────────────────────

## Effet ajouté par l'élément (« + brûle (…) »), proportionné à la force.
static func _rider(elem: String, f: int) -> String:
	match elem:
		"feu": return " + brûle (%d dégâts/tour; 2 tours)" % int(f * 0.25)
		"glace": return " + ralentit 1 pm (2 tours)"
		"poison": return " + poison (%d dégâts/tour; 3 tours)" % int(f * 0.2)
		"brume": return " + affaiblit (-%d dégâts; 2 tours)" % int(f * 0.15)
		"ombre": return " + affaiblit (-%d dégâts; 2 tours)" % int(f * 0.18)
		"cristal": return " + affaiblit (-%d dégâts; 2 tours)" % int(f * 0.15)
		"eau": return " + ralentit 1 pm (1 tour)"
		"vent": return " + repousse de 1 case"
		"sable": return " + ralentit 1 pm (1 tour)"
		"mousse": return " + immobilise (1 tour)"
		"vapeur", "fer": return " + étourdit 1 tour (20%)"
	return ""


const ELEM_NAME := {"feu": "flammes", "glace": "givre", "poison": "venin", "brume": "brume", "ombre": "ombre", "cristal": "cristal",
	"eau": "écume", "vent": "rafale", "sable": "sable", "mousse": "ronces", "vapeur": "vapeur", "fer": "fer"}


static func spells(etype: String, force: int) -> Array:
	var e: String = String(info(etype).get("elem", ""))
	var en: String = String(ELEM_NAME.get(e, e))
	var r: String = _rider(e, force)
	var s: Array = []
	match family(etype):
		"golem":
			# colosse : frappe lourde, repousse, séisme annoncé autour de lui, carapace
			s.append(Combat._mk("Poing de %s" % en, 3, 1, "%d dégâts%s" % [int(force * 1.4), r]))
			s.append(Combat._mk("Écrasement", 3, 1, "%d dégâts + repousse de 2 cases" % int(force * 1.0)))
			s.append(Combat._mk("Séisme", 4, 2, "%d dégâts en croix + étourdit 1 tour (25%%) [zone croix 2] [tir ami] [annonce]" % int(force * 0.85)))
			s.append(Combat._mk("Carapace", 2, 0, "+25% défense (2 tours) [1/tour]", "Buff"))
		"elementaire":
			# lanceur volant : trait à distance, explosion annoncée, glyphe de son élément
			s.append(Combat._mk("Trait de %s" % en, 3, 5, "%d dégâts magiques%s [min 2]" % [int(force * 1.0), r]))
			s.append(Combat._mk("Explosion de %s" % en, 4, 4, "%d dégâts magiques en losange%s [zone losange 1] [annonce]" % [int(force * 0.85), r]))
			s.append(Combat._mk("Contact de %s" % en, 2, 1, "%d dégâts magiques" % int(force * 0.8)))
			match e:
				"vent":
					s.append(Combat._mk("Bourrasque", 2, 3, "%d dégâts + repousse de 2 cases [ligne]" % int(force * 0.5)))
				"ombre":
					s.append(Combat._mk("Étreinte d'ombre", 2, 4, "%d dégâts magiques + attire de 2 cases [min 2]" % int(force * 0.5)))
				"eau":
					s.append(Combat._mk("Vague", 3, 3, "%d dégâts en ligne + ralentit 1 pm (2 tours) [zone ligne 3]" % int(force * 0.8)))
				"feu":
					s.append(Combat._mk("Glyphe de flammes", 3, 4, "Trace un glyphe (croix; 3 tours) : ennemis %d dégâts + brûle %d dégâts/tour (2 tours)" % [int(force * 0.5), int(force * 0.25)], "Debuff"))
				"glace":
					s.append(Combat._mk("Prison de givre", 3, 4, "%d dégâts magiques + immobilise (1 tour) [min 2]" % int(force * 0.6)))
				_:
					s.append(Combat._mk("Glyphe de %s" % en, 3, 4, "Trace un glyphe (croix; 3 tours) : ennemis ralentis 1 pm (2 tours) + -15% dégâts", "Debuff"))
		"automate":
			# machine de guerre : salve en ligne, piston qui repousse, surchauffe
			s.append(Combat._mk("Salve de rivets", 3, 5, "%d dégâts [ligne]" % int(force * 0.95)))
			s.append(Combat._mk("Coup de piston", 3, 1, "%d dégâts + repousse de 2 cases%s" % [int(force * 1.1), r]))
			s.append(Combat._mk("Jet de %s" % en, 3, 3, "%d dégâts en cône%s [zone cone 3] [annonce]" % [int(force * 0.75), r]))
			s.append(Combat._mk("Surchauffe", 2, 0, "+30% dégâts (2 tours) [1/tour]", "Buff"))
		"limon":
			# gluant : englobe, acide, flaques qui ralentissent, se régénère
			s.append(Combat._mk("Engloutir", 3, 1, "%d dégâts + immobilise (1 tour)" % int(force * 1.2)))
			s.append(Combat._mk("Crachat acide", 2, 3, "%d dégâts%s" % [int(force * 0.8), r if r != "" else " + affaiblit (-%d dégâts; 2 tours)" % int(force * 0.15)]))
			s.append(Combat._mk("Flaque gluante", 3, 4, "Trace un glyphe (3x3; 3 tours) : ennemis ralentis 2 pm (2 tours)", "Debuff"))
			s.append(Combat._mk("Résorption", 3, 2, "Restaure %d PV" % int(force * 1.5), "Soin"))
		"spectre":
			# vole à travers tout : toucher glacé, cri qui étourdit, lien qui attire
			s.append(Combat._mk("Toucher spectral", 2, 1, "%d dégâts magiques%s" % [int(force * 1.15), r if r != "" else " + ralentit 1 pm (2 tours)"]))
			s.append(Combat._mk("Cri d'outre-tombe", 3, 3, "%d dégâts magiques en croix + étourdit 1 tour (25%%) [zone croix 1] [annonce]" % int(force * 0.75)))
			s.append(Combat._mk("Lien spectral", 2, 4, "%d dégâts magiques + attire de 2 cases [min 2]" % int(force * 0.5)))
		"sentinelle":
			# immobile : rayon à longue portée, protège ses alliés, onde qui repousse
			s.append(Combat._mk("Rayon de %s" % en, 3, 7, "%d dégâts magiques%s [ligne] [min 2]" % [int(force * 1.05), r]))
			s.append(Combat._mk("Onde de rejet", 3, 2, "%d dégâts magiques + repousse de 2 cases" % int(force * 0.7)))
			s.append(Combat._mk("Aura protectrice", 3, 5, "Restaure %d PV et +20%% défense (2 tours; allié)" % int(force * 1.1), "Soin"))
	return s


# ── Portraits (timeline, fiche) : une photo du modèle procédural ────────────────────────────────────────

static var _portraits: Dictionary = {}
static var _pending: Dictionary = {}


## Portrait du monstre (image du modèle procédural, rendue une fois puis gardée) ; null tant qu'il n'est pas
## prêt (le rendu est lancé au premier appel, l'interface le dessine à son prochain rafraîchissement).
static func portrait(etype: String) -> Texture2D:
	if _portraits.has(etype):
		return _portraits[etype]
	if not _pending.has(etype):
		_render_portrait(etype)
	return null


## Lance le rendu des portraits des monstres procéduraux d'une liste d'entités (début de combat).
static func prewarm(entities: Array) -> void:
	for e: Dictionary in entities:
		var t: String = String(e.get("proc", ""))
		if is_proc(t) and not _portraits.has(t) and not _pending.has(t):
			_render_portrait(t)


static func _render_portrait(etype: String) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null or DisplayServer.get_name() == "headless":
		return
	_pending[etype] = true
	var vp := SubViewport.new()
	vp.name = "PortraitMonstre"
	vp.size = Vector2i(256, 256)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# Charger le rendu uniquement après le démarrage des autoloads. Les règles
	# de combat utilisent aussi le bestiaire sans scène ni service audio.
	var renderer: GDScript = load("res://scripts/adventure_iso/AdvIsoProcActor.gd")
	var a: Node3D = renderer.monster(etype, 1.6)
	vp.add_child(a)
	a.rotation.y = 0.45
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var th: float = 1.6 * float(family_info(etype).get("h", 1.0))
	cam.size = th * 0.8
	vp.add_child(cam)
	cam.position = Vector3(0.0, th * 0.6, 6.0)
	cam.current = true
	tree.root.add_child.call_deferred(vp)
	for k: int in range(4):
		await tree.process_frame
	if is_instance_valid(vp):
		var img: Image = vp.get_texture().get_image()
		if img != null and not img.is_empty():
			_portraits[etype] = ImageTexture.create_from_image(img)
		vp.queue_free()
	_pending.erase(etype)
