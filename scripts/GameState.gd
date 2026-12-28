extends Node

signal sync_changed(new_sync: float, reason: String)
signal flag_changed(flag_name: String, value: Variant)
signal artifact_collected(artifact_id: String, count: int)
signal settings_changed()
signal callout_requested(eyebrow: String, title: String, body: String, accent: Color)
signal triptych_requested(triptych_id: String, focus_target: Vector3, title: String, subtitle: String, narration: String, style_mode: String)

func request_triptych(triptych_id: String, focus_target: Vector3, title: String, subtitle: String, narration: String, style_mode: String = "temporal") -> void:
	triptych_requested.emit(triptych_id, focus_target, title, subtitle, narration, style_mode)

var sync_score: float = 88.9
var current_zone: String = "apartment"
var current_zone_label: String = "JONAS'S APARTMENT · 3F"
var night: int = 1
var architect_eye: bool = false
var shroud_active: bool = false
var brownout_active: bool = false
var modal_open: bool = false
var triptych_active: bool = false

var flags: Dictionary = {
	"unit2b_open": false,
	"has_ego_tunnel": false,
	"book_bought": false,
	"archive_open": false,
	"drank_wine": false,
	"lamp_on": true,
	"breaker_on": true,
	"is_night2_or_3": false,
	"is_night3": false,
}

var collected_artifacts: Array[String] = []
var lore_data: Dictionary = {}
var dialogue_data: Dictionary = {}

# Modern Game Settings Suite
var config: Dictionary = {
	"preset": "high",
	"invert_y": false,
	"invert_x": false,
	"sensitivity": 1.0,
	"fov": 70.0,
	"cam_mode": "first",      # "first" | "third"
	"shoulder": "right",      # "left" | "center" | "right"
	"head_bob": true,
	"show_fps": true,
	"sdfgi": true,
	"ssr": true,
	"ssao": true,
	"volumetric_fog": true,
	"bloom": true,
	"master_vol": 0.80,
	"voice_enabled": true,
}

func _ready() -> void:
	_load_json_data()
	load_settings()

func _load_json_data() -> void:
	if FileAccess.file_exists("res://data/lore.json"):
		var txt := FileAccess.get_file_as_string("res://data/lore.json")
		var parsed = JSON.parse_string(txt)
		if typeof(parsed) == TYPE_DICTIONARY:
			lore_data = parsed
	if FileAccess.file_exists("res://data/dialogues.json"):
		var txt := FileAccess.get_file_as_string("res://data/dialogues.json")
		var parsed = JSON.parse_string(txt)
		if typeof(parsed) == TYPE_DICTIONARY:
			dialogue_data = parsed

func adjust_sync(delta: float, reason: String = "") -> void:
	sync_score = clampf(sync_score + delta, 55.0, 99.9)
	sync_changed.emit(sync_score, reason)
	if reason != "":
		var accent := Color(0.94, 0.72, 0.43) if delta >= 0.0 else Color(0.88, 0.43, 0.33)
		var sign_str := "+" if delta >= 0.0 else ""
		callout_requested.emit("ECHO // SYNC VARIANCE (%s%.1f%%)" % [sign_str, delta], "BASELINE %.1f%%" % sync_score, reason, accent)

func set_flag(flag_name: String, val: Variant = true) -> void:
	flags[flag_name] = val
	flag_changed.emit(flag_name, val)

func collect_artifact(artifact_id: String) -> Dictionary:
	var arts: Dictionary = lore_data.get("artifacts", {})
	var art: Dictionary = arts.get(artifact_id, {})
	if art.is_empty():
		return {}
	if not collected_artifacts.has(artifact_id):
		collected_artifacts.append(artifact_id)
		artifact_collected.emit(artifact_id, collected_artifacts.size())
	return art

func apply_preset(preset_name: String) -> void:
	config["preset"] = preset_name
	match preset_name:
		"low":
			config["sdfgi"] = false
			config["ssr"] = false
			config["ssao"] = false
			config["volumetric_fog"] = false
			config["bloom"] = false
		"medium":
			config["sdfgi"] = false
			config["ssr"] = true
			config["ssao"] = true
			config["volumetric_fog"] = true
			config["bloom"] = true
		"high":
			config["sdfgi"] = true
			config["ssr"] = true
			config["ssao"] = true
			config["volumetric_fog"] = true
			config["bloom"] = true
		"ultra":
			config["sdfgi"] = true
			config["ssr"] = true
			config["ssao"] = true
			config["volumetric_fog"] = true
			config["bloom"] = true
	save_settings()
	settings_changed.emit()

func save_settings() -> void:
	var f := FileAccess.open("user://concordance_settings.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(config, "\t"))

func load_settings() -> void:
	if not FileAccess.file_exists("user://concordance_settings.json"):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("user://concordance_settings.json"))
	if typeof(parsed) == TYPE_DICTIONARY:
		for k in parsed.keys():
			config[k] = parsed[k]
