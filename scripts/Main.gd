extends Node3D

@onready var world: Node3D = $World
@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var triptych: CanvasLayer = $TriptychCompositor
@onready var audio: Node = $ProceduralAudio

func _ready() -> void:
	player.interactable_focused.connect(hud.set_focus_prompt)
	player.interact_triggered.connect(_on_interact)
	player.zone_changed.connect(_on_zone_changed)
	hud.keypad_unlocked.connect(_on_unit2b_unlocked)
	GameState.triptych_requested.connect(_on_triptych_requested)

	# Render the live 3D apartment first, then freeze & slice into the Opening Ang Lee Hulk 3-Panel Triptych!
	print("[Concordance] Main ready — District 04 live!")
	get_tree().create_timer(0.75).timeout.connect(_play_opening_triptych)

func _play_opening_triptych() -> void:
	GameState.request_triptych(
		"opening",
		Vector3(0.4, 1.5, -2.0),
		"NIGHT I — THE UNSEEN GUARDIAN",
		"THE CHORUS // PANEL SEQUENCE 01",
		"You built the cage, Jonas. Now you live inside its tolerance band: 88.9%. Step into the rain on 4th Street—someone at Bainbridge Books left a door ajar."
	)

func _on_zone_changed(zone_id: String, zone_label: String) -> void:
	hud.set_zone_label(zone_label)
	audio.set_environment(zone_id)

func _on_triptych_requested(tid: String, focus_target: Vector3, title: String, subtitle: String, narration: String, style_mode: String = "temporal") -> void:
	audio.play_triptych_slash()
	triptych.play_triptych(tid, focus_target, title, subtitle, narration, style_mode)

func _on_unit2b_unlocked() -> void:
	world.unlock_unit2b()
	GameState.request_triptych(
		"unit2b_unlock",
		Vector3(9.8, 1.2, 11.2),
		"UNIT 2B — THE TIME CAPSULE",
		"CLUE UNLOCKED // ADMINISTRATIVE SEAL BREACHED",
		"The heavy steel latch slides back with a cold hiss. Inside waits what the Directorate tried to erase: a hand-written notebook and an air-gapped Whetstone slate.",
		"clue"
	)

func _on_interact(data: Dictionary) -> void:
	var itype: String = str(data.get("type", ""))
	match itype:
		"dialogue":
			hud.open_dialogue(str(data.get("dialogue_id", "")))
		"artifact":
			var art_id: String = str(data.get("artifact_id", ""))
			var first_time := not GameState.collected_artifacts.has(art_id)
			var clue_artifacts := ["comm_plaque", "invoice_2057", "whetstone_proto", "unit2b_journal", "brownout_telemetry"]
			if first_time and clue_artifacts.has(art_id):
				var art := GameState.collect_artifact(art_id)
				var fpos: Vector3 = player.global_position + (-player.global_transform.basis.z * 1.4) + Vector3(0, 1.2, 0)
				GameState.request_triptych(
					"clue_" + art_id,
					fpos,
					str(art.get("title", "KEY CLUE DISCOVERED")),
					"CONCORDANCE ARCHIVE // " + str(art.get("category", "CLUE")).to_upper(),
					str(art.get("summary", art.get("body", ""))).substr(0, 220),
					"clue"
				)
			else:
				audio.play_chime(false)
				hud.open_artifact(art_id)
		"keypad":
			if GameState.flags.get("unit2b_open", false):
				hud.show_callout("UNIT 2B", "SEAL ALREADY DISENGAGED", "The doorway into Unit 2B stands open.", Color(0.55, 0.85, 0.96))
			else:
				hud.open_keypad()
		"wine":
			if not GameState.flags.get("drank_wine", false):
				GameState.set_flag("drank_wine", true)
				if world.wine_glass_node:
					world.wine_glass_node.visible = false
				GameState.adjust_sync(1.4, "Apathic Wine steadied your baseline (+1.4% Sync). The edges of the room feel softer.")
		"ego_tunnel":
			if not GameState.flags.get("has_ego_tunnel", false):
				GameState.set_flag("has_ego_tunnel", true)
				GameState.collect_artifact("ego_tunnel")
				if world.ego_book_node:
					world.ego_book_node.visible = false
				GameState.request_triptych(
					"ego_tunnel_pickup",
					Vector3(-19.5, 1.3, 48.1),
					"UNINDEXED ARTIFACT — THE EGO TUNNEL",
					"0.04s TELEMETRY DROP DETECTED",
					"Thomas Metzinger. Unindexed. Prohibited. For forty milliseconds, your Echo failed to report what your fingers just pulled from the stack—as if something inside your hardware chose to look away.",
					"clue"
				)
		"read_book":
			if GameState.flags.get("has_ego_tunnel", false) and GameState.flags.get("book_bought", false):
				GameState.set_flag("is_night2_or_3", true)
				GameState.request_triptych(
					"night1_end",
					Vector3(2.35, 1.0, -2.3),
					"NIGHT I COMPLETE — THE ECHO DOES NOT REPORT",
					"THE CHORUS // CHAPTER TRANSITION",
					"Hours dissolve in the amber pool of the architect's lamp. When you look up, your Sync score hasn't moved—and something behind your eyes is finally awake.",
					"temporal"
				)
			else:
				hud.show_callout("JONAS'S APARTMENT", "WORN LEATHER ARMCHAIR", "You sink into the leather for a moment, watching rain refract across the north glass. Nothing to read tonight.", Color(0.94, 0.72, 0.43))
		"archive_door":
			if GameState.flags.get("archive_open", false):
				hud.show_callout("BAINBRIDGE ARCHIVE", "SANCTUARY OPEN", "The oak door to Miles's back-room archive is unlocked.", Color(0.45, 0.88, 0.66))
			elif GameState.flags.get("has_ego_tunnel", false):
				GameState.set_flag("archive_open", true)
				world.unlock_archive()
				GameState.request_triptych(
					"archive_open",
					Vector3(-16.0, 1.4, 34.5),
					"BAINBRIDGE ARCHIVE — THE HIDDEN ROOM",
					"UNINDEXED SANCTUARY",
					"The brass latch gives way. Warm emerald lamp-light spills across analog transceivers and the untouched 2057 Team Hybrid Charter.",
					"clue"
				)
			else:
				hud.show_callout("UNMARKED OAK DOOR", "LOCKED FROM WITHIN", "A heavy brass latch holds the back room shut. Miles only opens it to those who have already asked the right question.", Color(0.94, 0.72, 0.43))
		"kiosk":
			GameState.adjust_sync(0.8, "Logged routine Civic Micro-Task at Kiosk CRM-114.")
		"brownout_terminal":
			if GameState.brownout_active:
				var art := GameState.collect_artifact("brownout_telemetry")
				GameState.request_triptych(
					"clue_brownout",
					Vector3(-9.8, 1.0, 27.5),
					str(art.get("title", "BROWNOUT TELEMETRY CAPTURE")),
					"GRID VOLTAGE DIP // UNFILTERED PACKET",
					str(art.get("summary", "During the 8-second brownout, an unregistered packet bounced from Sector 04 straight into Zephyr Tower's core.")),
					"clue"
				)
			else:
				hud.show_callout("UTILITY JUNCTION 04-W", "PORT ENCRYPTED", "Municipal telemetry port is sealed under active grid voltage. Wait for a voltage dip.", Color(0.88, 0.43, 0.33))
		"flavor":
			hud.show_callout("OBSERVATION", str(data.get("label", "Inspect")), str(data.get("flavor", "")), Color(0.76, 0.86, 0.94))
