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
	check(HeroUnlock.all_unlocked_level(save) == 30, "last recruitment at 30")
	check(HeroUnlock.all_unlocked_level() == 25, "legacy catalogue still ends at 25")
	var companions := ["Assassin", "Chasseur", "Mage", "Heal", "Sylvain"]
	for i in range(companions.size()):
		var milestone: int = 6 * (i + 1)
		save.player.level = milestone - 1
		check(HeroUnlock.pending_unlocks(save) == 0, "no early recruitment before " + str(milestone))
		check(HeroUnlock.next_unlock_level(save) == milestone, "next milestone " + str(milestone))
		check(not HeroUnlock.unlock(save, companions[i]), "early unlock rejected")
		save.player.level = milestone
		check(HeroUnlock.pending_unlocks(save) == 1, "one choice at " + str(milestone))
		check(HeroUnlock.unlock(save, companions[i]), "recruit " + companions[i])
		check(HeroUnlock.pending_unlocks(save) == 0, "one choice consumed")
		if i < companions.size() - 1:
			check(not HeroUnlock.all_unlocked(save), "JCC still locked before full roster")
	check(HeroUnlock.unlocked(save).size() == 6 and HeroUnlock.all_unlocked(save), "active roster complete at 30")
	check(HeroUnlock.apply_level_unlocks(save).is_empty(), "no automatic reserved hero")
	check(not HeroUnlock.is_unlocked(save, "Champion"), "Champion reserved")
	check(HeroUnlock.locked({"heroes_unlocked": []}).size() == 12, "historical catalogue")

	var existing := {"zimut2_roster": true, "progressive_team": true, "heroes_unlocked": ["Tank", "Mage", "Heal"], "player": {"level": 3}}
	check(HeroUnlock.unlocked(existing).size() == 3, "already acquired heroes retained")
	check(HeroUnlock.pending_unlocks(existing) == 0 and HeroUnlock.next_unlock_level(existing) == 18, "existing recruits count toward new milestones")
	existing.player.level = 18
	check(HeroUnlock.pending_unlocks(existing) == 1, "next new recruit at 18")
	var completed := save.duplicate(true)
	completed.player.level = 25
	check(HeroUnlock.all_unlocked_level(completed) == 25, "previous complete roster keeps old threshold")
	check(HeroUnlock.all_unlocked(completed), "previously acquired JCC access retained")
	print("Six hero roster failures=", failures)
	quit(1 if failures else 0)
