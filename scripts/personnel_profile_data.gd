
extends RefCounted

const DATA_PATH := "res://data/personnel_profiles.json"

static func get_profile(employee_key: String) -> Dictionary:
    if not FileAccess.file_exists(DATA_PATH):
        push_warning("Personnel profiles file not found.")
        return {}

    var file := FileAccess.open(DATA_PATH, FileAccess.READ)
    if file == null:
        push_warning("Could not open personnel profiles.")
        return {}

    var parsed: Variant = JSON.parse_string(file.get_as_text())

    if typeof(parsed) != TYPE_DICTIONARY:
        push_error("Invalid personnel profiles JSON.")
        return {}

    var profiles: Dictionary = parsed
    var profile: Dictionary = profiles.get(employee_key, {})
    return profile
