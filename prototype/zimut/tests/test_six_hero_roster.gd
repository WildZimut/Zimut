extends SceneTree
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr(label)
func _initialize() -> void:
	var save := {"zimut2_roster": true, "progressive_team": true, "heroes_unlocked": [], "player": {"level": 1}}
	check(HeroUnlock.locked_pickable(save).size() == 6, "six candidate classes")
	check(not HeroUnlock.pick_initial(save, ["Druide"]), "reserved hero rejected")
	check(HeroUnlock.pick_initial(save, ["Tank"]), "one starter")
	check(HeroUnlock.team_capacity(save) == 1, "one slot")
	save.player.level = 10
	for c in ["Assassin", "Chasseur", "Mage", "Heal", "Sylvain"]:
		check(HeroUnlock.unlock(save, c), "level 10 unlock " + c)
	check(HeroUnlock.unlocked(save).size() == 6, "active roster complete")
	check(not HeroUnlock.all_unlocked(save), "JCC still level gated")
	save.player.level = 25
	check(HeroUnlock.apply_level_unlocks(save).is_empty(), "no automatic reserved hero")
	check(HeroUnlock.all_unlocked(save), "JCC accessible at legacy level")
	check(not HeroUnlock.is_unlocked(save, "Champion"), "Champion reserved")
	check(HeroUnlock.locked({ "heroes_unlocked": [] }).size() == 12, "historical catalogue")
	print("Six hero roster failures=", failures)
	quit(1 if failures else 0)
