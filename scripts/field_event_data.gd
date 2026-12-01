extends RefCounted
## field locations and duties
const DATA_PATH := "res://data/field_events.json"

static func get_shift_assignment(operational_day: int, shift_name: String) -> Dictionary:
    if not FileAccess.file_exists(DATA_PATH):
        push_warning("Field Events data not found: " + DATA_PATH)
        return {}
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
    if typeof(parsed) != TYPE_DICTIONARY:
        push_warning("Invalid Field Events JSON")
        return {}
    var full_data: Dictionary = parsed
    var days: Dictionary = full_data.get("days", {})
    var day_data: Dictionary = days.get("%02d" % operational_day, {})
    return day_data.get(shift_name, {})

static func get_tasks(operational_day: int, shift_name: String) -> Array:
    var assignment: Dictionary = get_shift_assignment(operational_day, shift_name)
    return assignment.get("tasks", [])

static func display_location(location: String) -> String:
    match location:
        "BIO":
            return "Containment: Sector A"
        "STORAGE":
            return "Containment: Sector B"
        "PORT":
            return "Port"
        "SECURITY":
            return "Security"
        _:
            return location
