extends RefCounted


func run(context) -> void:
	var supply_script := load("res://src/gameplay/base/supply_station.gd")
	var stash_script := load("res://src/gameplay/base/stash_station.gd")
	context.assert_true(supply_script != null, "supply station script must load")
	context.assert_true(stash_script != null, "stash station script must load")
	if supply_script == null or stash_script == null:
		context.complete_suite()
		return

	var profile := {"stash_items": [], "supply_claim_active": false}
	var station = supply_script.new()
	var claim: Dictionary = station.claim(profile, "claim-1")
	context.assert_true(claim.accepted, "bankrupt player can claim recovery kit")
	context.assert_equal(profile.stash_items.size(), 3, "recovery kit provides pistol ammo and bandage")
	context.assert_true(profile.supply_claim_active, "claim remains active while supplied gear exists")
	var stash_before := JSON.stringify(profile.stash_items)
	profile.supply_claim_active = false
	context.assert_false(station.claim(profile, "claim-corrupt").accepted, "existing supplied instances prevent claim even if lock flag is stale")
	profile.supply_claim_active = true
	context.assert_false(station.claim(profile, "claim-2").accepted, "active recovery kit cannot be repeatedly claimed")
	context.assert_equal(JSON.stringify(profile.stash_items), stash_before, "repeated claim cannot mint items")
	context.assert_false(station.release_claim(profile), "claim lock cannot release while supplied gear remains")
	context.assert_true(profile.supply_claim_active, "owned recovery gear keeps claim locked")
	profile.stash_items = []
	context.assert_true(station.release_claim(profile), "raid loss releases claim after supplied gear is gone")
	context.assert_false(profile.supply_claim_active, "raid loss releases claim lock")
	context.assert_true(station.claim(profile, "claim-3").accepted, "released recovery claim can be used for another run")

	context.assert_false(stash_script.validate_launch([], 0.0).accepted, "empty loadout cannot launch")
	var incomplete := [{"definition_id": &"weapon_pistol"}]
	context.assert_false(stash_script.validate_launch(incomplete, 1.0).accepted, "weapon without ammunition cannot launch")
	var complete := [{"definition_id": &"weapon_pistol"}, {"definition_id": &"ammo_light"}]
	context.assert_true(stash_script.validate_launch(complete, 12.0).accepted, "complete loadout under hard limit can launch")
	context.assert_false(stash_script.validate_launch(complete, 31.0).accepted, "overweight loadout cannot launch")
	station.free()
	context.complete_suite()
