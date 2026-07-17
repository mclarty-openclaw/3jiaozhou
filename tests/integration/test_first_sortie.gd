extends RefCounted

const TutorialFlowScript = preload("res://src/gameplay/tutorial/tutorial_flow.gd")
const RaidStateScript = preload("res://src/domain/raid/raid_state.gd")
const RaidResultScript = preload("res://src/domain/raid/raid_result.gd")
const RaidSettlementScript = preload("res://src/domain/raid/raid_settlement_service.gd")
const ContainerScript = preload("res://src/gameplay/interaction/searchable_container.gd")
const ExtractionZoneScript = preload("res://src/gameplay/interaction/extraction_zone.gd")


func run(context) -> void:
	var tutorial = TutorialFlowScript.new()
	context.assert_true(tutorial.record_event(&"movement_completed"), "first sortie accepts click or keyboard movement")

	var container = ContainerScript.new()
	var loot_table := load("res://content/loot_tables/loot_tools.tres")
	container.configure("first-sortie-tools", 230331, loot_table, 1.0)
	context.assert_true(container.begin_search(1.0, false, false).accepted, "new player can start the guided search")
	var opened: Dictionary = container.advance_search(1.0)
	context.assert_equal(opened.state, &"open", "guided container opens after holding interact")
	var carried_items: Array = container.take_all_items()
	context.assert_true(not carried_items.is_empty(), "first guided search awards real project loot")
	context.assert_true(tutorial.record_event(&"loot_collected"), "loot advances the tutorial to extraction")

	var raid = RaidStateScript.new()
	context.assert_true(raid.start(900.0), "first sortie starts with the release duration")
	var zone = ExtractionZoneScript.new()
	zone.configure(raid, 10.0)
	context.assert_true(zone.begin(true, true).accepted, "west gate is available without a condition item")
	context.assert_false(tutorial.record_event(&"extraction_started"), "starting extraction keeps the hold prompt visible")
	context.assert_equal(zone.advance(10.0, true).state, &"complete", "holding interact completes first extraction")
	context.assert_true(tutorial.record_event(&"extraction_completed"), "completed extraction finishes the three-step tutorial")
	context.assert_true(tutorial.is_complete(), "new player can finish the complete contextual tutorial")

	var result = RaidResultScript.new()
	result.configure("first-sortie-230331", raid.state, carried_items, [])
	var profile := {"stash_items": [], "applied_settlement_ids": []}
	var settlement: Dictionary = RaidSettlementScript.apply(profile, result)
	context.assert_true(settlement.accepted, "first extraction settles without developer intervention")
	context.assert_equal(settlement.retained, carried_items.size(), "successful first extraction retains every carried stack")
	context.assert_equal(profile.stash_items.size(), carried_items.size(), "retained loot reaches the persistent stash")

	container.free()
	zone.free()
	context.complete_suite()
