extends Node
## mail manager
## ---------------------------------------------------------
## Each new conversation is a JSON file under res://data/mail_threads/ <- edit mail here
##----------------------------------------------------------

const CONTENT_DIR := "res://data/mail_threads"
const SAVE_FILE := "user://holloway_story_mail_v1.json"
const LegacyContent = preload("res://scripts/mail_content.gd")
const PREFIX := "story__"

var definitions: Dictionary = {}   # thread_id -> source JSON
var progress: Dictionary = {}      # thread_id -> {cursor, delivered, pending, ended}
var legacy_pending: Dictionary = {} # old mail id -> {ready_day, seconds}
var legacy_delivered: Dictionary = {} # old mail id -> workday
var events: Dictionary = {}        # event_id -> day observed
var _saved_day: int = 1
var _autosave_elapsed: float = 0.0


# SECTION 1 / LOAD STORY FILES AND PERSISTENT PROGRESS
func _ready() -> void:
	_load_definitions()
	_load_progress()
	_ensure_state()
	GameState.day_changed.connect(_on_day_changed)
	if _saved_day < GameState.day:
		_on_day_changed()
	else:
		_restore_immediate_pending()
		_ensure_legacy_schedule()
		_check_new_messages()


func _load_definitions() -> void:
	definitions.clear()
	var files: PackedStringArray = DirAccess.get_files_at(CONTENT_DIR)
	files.sort()
	for filename in files:
		if not filename.ends_with(".json"):
			continue
		var file := FileAccess.open(CONTENT_DIR + "/" + filename, FileAccess.READ)
		if file == null:
			push_warning("StoryMail cannot open " + filename)
			continue
		var data: Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if not (data is Dictionary):
			push_warning("StoryMail invalid JSON: " + filename)
			continue
		var thread_id: String = str(data.get("id", ""))
		if thread_id.is_empty() or thread_id.contains("__") or not (data.get("steps", null) is Array):
			push_warning("StoryMail invalid id/steps in " + filename)
			continue
		if definitions.has(thread_id):
			push_warning("StoryMail duplicate thread id: " + thread_id)
			continue
		definitions[thread_id] = data
	if OS.is_debug_build():
		print("[STORY MAIL] JSON threads loaded: ", definitions.size())


func _load_progress() -> void:
	if not FileAccess.file_exists(SAVE_FILE):
		return
	var file := FileAccess.open(SAVE_FILE, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return
	progress = parsed.get("progress", {})
	legacy_pending = parsed.get("legacy_pending", {})
	legacy_delivered = parsed.get("legacy_delivered", {})
	events = parsed.get("events", {})
	_saved_day = int(parsed.get("saved_day", GameState.day))


func _ensure_state() -> void:
	for thread_id in definitions.keys():
		if not progress.has(thread_id):
			progress[thread_id] = {"cursor":0, "delivered":[], "pending":{}, "ended":false}


func _save_progress() -> void:
	var file := FileAccess.open(SAVE_FILE, FileAccess.WRITE)
	if file == null:
		push_warning("StoryMail could not save progress")
		return
	file.store_string(JSON.stringify({
		"version":1, "progress":progress,
		"legacy_pending":legacy_pending, "legacy_delivered":legacy_delivered,
		"events":events, "saved_day":GameState.day
	}))
	file.close()

#-----------------------------------------------
# 平均散佈信件用
#-----------------------------------------------
func _ensure_legacy_schedule() -> void:
	var per_day_counts: Dictionary = {}
	var changed := false
	for letter in LegacyContent.LETTERS:
		var id: String = str(letter.get("id", ""))
		var start_day: int = int(letter.get("day", 1))
		if id.is_empty() or start_day < 1 or start_day > GameState.day:
			continue
		if legacy_delivered.has(id) or legacy_pending.has(id):
			continue
		# Old saves have already seen earlier days' mail; don't hide history.
		if GameState.day > 1 and start_day < GameState.day and _saved_day == 1:
			legacy_delivered[id] = start_day
			changed = true
			continue
		var n: int = int(per_day_counts.get(start_day, 0))
		per_day_counts[start_day] = n + 1
		var delay: float = 0.0 if n == 0 else randf_range(12.0 + 15.0 * (n - 1), 28.0 + 20.0 * (n - 1))
		legacy_pending[id] = {"ready_day":maxi(start_day, GameState.day), "seconds":delay}
		changed = true
	if changed:
		_save_progress()


func legacy_visible(id: String) -> bool:
	return legacy_delivered.has(id)

#-----------------------------------------------
# event gates / delivery rules
#-----------------------------------------------
func record_event(event_id: String) -> void:
	if event_id.is_empty() or events.has(event_id):
		return
	events[event_id] = GameState.day
	_save_progress()
	_check_new_messages()
	# UI needs to update disabled REPLY buttons even if no letter arrived.
	GameState.mail_changed.emit()


func _requirements_met(step: Dictionary) -> bool:
	if GameState.day < int(step.get("earliest_day", 1)):
		return false
	for event_id in step.get("requires_events", []):
		if not events.has(str(event_id)):
			return false

		var delay_days: int = int(step.get("event_delay_days", 0))
		var event_day: int = int(events[str(event_id)])

		if GameState.day < event_day + delay_days:
			return false
	return true


func _schedule_incoming(thread_id: String) -> bool:
	var def: Dictionary = definitions[thread_id]
	var state: Dictionary = progress[thread_id]
	var current_pending: Dictionary = state.get("pending", {})
	if bool(state.get("ended", false)) or not current_pending.is_empty():
		return false
	var cursor: int = int(state.get("cursor", 0))
	var steps: Array = def["steps"]
	if cursor >= steps.size():
		state["ended"] = true
		progress[thread_id] = state
		return true
	var step: Dictionary = steps[cursor]
	if str(step.get("type", "")) != "incoming":
		return false
	if GameState.day < int(def.get("start_day", 1)) or not _requirements_met(step):
		return false
	var delivery: Dictionary = step.get("delivery", {})
	var chance: float = clampf(float(delivery.get("chance", 1.0)), 0.0, 1.0)
	if randf() >= chance:
#	無回信不需顯示
		state["ended"] = true
		progress[thread_id] = state
		return true
	var mode: String = str(delivery.get("mode", "delay"))
	if mode == "never":
		state["ended"] = true
		progress[thread_id] = state
		return true
	var ready_day: int = GameState.day
	if mode == "next_day":
		ready_day += maxi(1, int(delivery.get("days", 1)))
	var low: float = maxf(0.0, float(delivery.get("min_seconds", 0.0)))
	var high: float = maxf(low, float(delivery.get("max_seconds", low)))
	state["pending"] = {"ready_day":ready_day, "seconds":0.0 if mode == "next_day" else randf_range(low, high)}
	progress[thread_id] = state
	return true


func _deliver_pending() -> bool:
	var changed := false
	for thread_id in definitions.keys():
		var state: Dictionary = progress[thread_id]
		var pending: Dictionary = state.get("pending", {})
		if pending.is_empty() or GameState.day < int(pending.get("ready_day", GameState.day)) or float(pending.get("seconds", 0.0)) > 0.0:
			continue
		var cursor: int = int(state["cursor"])
		var def: Dictionary = definitions[thread_id]
		var steps: Array = def["steps"]
		if cursor >= steps.size():
			continue
		var step: Dictionary = steps[cursor]
		var message: Dictionary = _make_letter(thread_id, step, cursor)
		var messages: Array = state.get("delivered", [])
		messages.append(message)
		if OS.is_debug_build():
			print("[STORY MAIL] delivered: ", message["id"], " at day ", GameState.day)
		state["delivered"] = messages
		state["cursor"] = cursor + 1
		state["pending"] = {}
		progress[thread_id] = state
		changed = true
	for id in legacy_pending.keys():
		var p: Dictionary = legacy_pending[id]
		if GameState.day >= int(p.get("ready_day", GameState.day)) and float(p.get("seconds", 0.0)) <= 0.0:
			legacy_delivered[id] = GameState.day
			legacy_pending.erase(id)
			changed = true
	return changed


func _make_letter(thread_id: String, step: Dictionary, step_index: int) -> Dictionary:
	var def: Dictionary = definitions[thread_id]
	var outgoing: bool = str(step.get("type", "")) == "player"
	return {
		"id":message_id(thread_id, step_index) + ("_sent" if outgoing else ""),
		"thread_id":PREFIX + thread_id,
		"day":GameState.day,
		"received_at":GameState.next_mail_timestamp(),
		"from":"YOU" if outgoing else str(step.get("from", def.get("from", "Unknown"))),
		"subject":str(def.get("subject", "Untitled")),
		"body":str(step.get("body", "")),
		"replyable":false,
		"is_followup": (step_index > 0 and not outgoing),
		"story_mail":true
	}


func message_id(thread_id: String, step_index: int) -> String:
	return PREFIX + thread_id if step_index == 0 else PREFIX + thread_id + "__" + str(step_index)


func root_id(thread_id: String) -> String:
	return PREFIX + thread_id

#-----------------------------------------------
# 回信狀態(UNLOCKED / LOCKED / WAITING / FINISHED)
#-----------------------------------------------
func _id_from_root(root: String) -> String:
	if not root.begins_with(PREFIX):
		return ""
	var tail: String = root.trim_prefix(PREFIX)
	return tail.split("__")[0]


func reply_state(root: String) -> String:
	var thread_id: String = _id_from_root(root)
	if not definitions.has(thread_id):
		return "finished"
	var state: Dictionary = progress[thread_id]
	if bool(state.get("ended", false)):
		return "finished"
	var steps: Array = definitions[thread_id]["steps"]
	var cursor: int = int(state.get("cursor", 0))
	if cursor >= steps.size():
		return "finished"
	var step: Dictionary = steps[cursor]
	if str(step.get("type", "")) != "player":
		return "waiting"
	return "available" if _requirements_met(step) else "locked"


func reply_hint(root: String) -> String:
	var thread_id: String = _id_from_root(root)
	if reply_state(root) == "locked":
		var step: Dictionary = definitions[thread_id]["steps"][int(progress[thread_id]["cursor"])]
		return str(step.get("locked_hint", "Further verification is required before you can reply."))
	if reply_state(root) == "waiting":
		return "SENT / Response pending (if any)."
	return ""


func next_reply_id(root: String) -> String:
	if reply_state(root) != "available":
		return ""
	var thread_id: String = _id_from_root(root)
	return message_id(thread_id, int(progress[thread_id]["cursor"])) + "_sent"


func reply_to_thread(root: String) -> bool:
	if reply_state(root) != "available" or GameState.week_finished:
		return false
	var thread_id: String = _id_from_root(root)
	var state: Dictionary = progress[thread_id]
	var cursor: int = int(state["cursor"])
	var step: Dictionary = definitions[thread_id]["steps"][cursor]
	var messages: Array = state.get("delivered", [])
	messages.append(_make_letter(thread_id, step, cursor))
	state["delivered"] = messages
	state["cursor"] = cursor + 1
	progress[thread_id] = state
	if OS.is_debug_build():
		print("[STORY MAIL] player replied: ", root, " step ", cursor)
	_schedule_incoming(thread_id)
	_save_progress()
	GameState.mail_changed.emit()
	return true


# Called by GameState.clock_out(), after the player had a chance to read and REPLY.
# An unlocked, unanswered reply step is treated as IGNORE (no new email sent).
# Event-locked replies remain pending until their prerequisite is satisfied.
func expire_unanswered_on_clock_out() -> void:
	var changed: bool = false
	for thread_id in definitions.keys():
		var state: Dictionary = progress.get(thread_id, {})
		if bool(state.get("ended", false)) or not state.get("pending", {}).is_empty():
			continue
		var cursor: int = int(state.get("cursor", 0))
		var steps: Array = definitions[thread_id].get("steps", [])
		if cursor <= 0 or cursor >= steps.size():
			continue
		var step: Dictionary = steps[cursor]
		if str(step.get("type", "")) != "player" or not _requirements_met(step):
			continue
		var messages: Array = state.get("delivered", [])
		if messages.is_empty():
			continue
		state["ended"] = true
		progress[thread_id] = state
		changed = true
	if changed:
		_save_progress()
		GameState.mail_changed.emit()

func thread_has_outgoing(root: String) -> bool:
	var thread_id: String = _id_from_root(root)
	if not progress.has(thread_id):
		return false
	for letter in progress[thread_id].get("delivered", []):
		if str(letter.get("from", "")) == "YOU":
			return true
	return false


func visible_letters() -> Array:
	var out: Array = []
	for thread_id in definitions.keys():
		var state: Dictionary = progress.get(thread_id, {})
		for letter in state.get("delivered", []):
			out.append(letter.duplicate(true))
	return out

#-----------------------------------------------
# timer n day transitions
#-----------------------------------------------
func _process(delta: float) -> void:
	if GameState.login_name.is_empty():
		return
	# Existing game event system can also unlock new story mail.
	var external_events: Variant = GameState.get("mail_story_events")
	if external_events is Dictionary:
		for key in external_events.keys():
			if not events.has(str(key)):
				record_event(str(key))
	# Opening an app sets a broad event. Clicking a specific record sets a precise one.
	for app_id in ["worklog", "personnel", "handbook"]:
		var event_id: String = app_id + "_opened"
		if int(GameState.apps_opened_day.get(app_id, 0)) > 0 and not events.has(event_id):
			record_event(event_id)
	var changed := false
	for thread_id in definitions.keys():
		if _schedule_incoming(thread_id):
			changed = true
	for thread_id in definitions.keys():
		var state: Dictionary = progress[thread_id]
		var p: Dictionary = state.get("pending", {})
		if not p.is_empty() and GameState.day >= int(p.get("ready_day", GameState.day)):
			p["seconds"] = maxf(0.0, float(p.get("seconds", 0.0)) - delta)
			state["pending"] = p
			progress[thread_id] = state
	for id in legacy_pending.keys():
		var p: Dictionary = legacy_pending[id]
		if GameState.day >= int(p.get("ready_day", GameState.day)):
			p["seconds"] = maxf(0.0, float(p.get("seconds", 0.0)) - delta)
			legacy_pending[id] = p
	if _deliver_pending():
		changed = true
	if changed:
		_save_progress()
		GameState.mail_changed.emit()
		_autosave_elapsed = 0.0
	else:
		_autosave_elapsed += delta
		if _autosave_elapsed >= 5.0:
			_autosave_elapsed = 0.0
			_save_progress()


func _on_day_changed() -> void:
	if GameState.day == 1 and _saved_day > 1 and GameState.history.is_empty():
		reset_progress()
		return
	_saved_day = GameState.day
	# Import roster events before scheduling morning mail, not on a later frame.
	for key in GameState.mail_story_events.keys():
		if not events.has(str(key)):
			events[str(key)] = int(GameState.mail_story_events[key])
	_flush_due_pending()
	_ensure_legacy_schedule()
	_check_new_messages()
	_save_progress()
	GameState.mail_changed.emit()

func _restore_immediate_pending() -> void:
	# Upgrading an existing save must not retain the old timer for morning mail.
	for thread_id in definitions.keys():
		var state: Dictionary = progress[thread_id]
		var pending: Dictionary = state.get("pending", {})
		if pending.is_empty() or int(pending.get("ready_day", GameState.day)) > GameState.day:
			continue
		var steps: Array = definitions[thread_id].get("steps", [])
		var cursor: int = int(state.get("cursor", 0))
		if cursor >= steps.size():
			continue
		var delivery: Dictionary = steps[cursor].get("delivery", {})
		if str(delivery.get("mode", "delay")) == "next_day" or float(delivery.get("max_seconds", 0.0)) <= 0.0:
			pending["seconds"] = 0.0
			state["pending"] = pending
			progress[thread_id] = state

func _flush_due_pending() -> void:
	# A queued letter whose due day has arrived cannot be held by real-time delay.
	for thread_id in progress.keys():
		var state: Dictionary = progress[thread_id]
		var pending: Dictionary = state.get("pending", {})
		if not pending.is_empty() and int(pending.get("ready_day", GameState.day)) <= GameState.day:
			pending["seconds"] = 0.0
			state["pending"] = pending
			progress[thread_id] = state
	for id in legacy_pending.keys():
		var pending: Dictionary = legacy_pending[id]
		if int(pending.get("ready_day", GameState.day)) <= GameState.day:
			pending["seconds"] = 0.0
			legacy_pending[id] = pending

func _check_new_messages() -> void:
	var changed := false
	for thread_id in definitions.keys():
		if _schedule_incoming(thread_id):
			changed = true
	if _deliver_pending():
		changed = true
	if changed:
		_save_progress()
		GameState.mail_changed.emit()


#---- Call from GameState.reset_demo() after it clears the existing mail data----
func reset_progress() -> void:
	progress.clear()
	legacy_pending.clear()
	legacy_delivered.clear()
	events.clear()
	_saved_day = GameState.day
	_ensure_state()
	_ensure_legacy_schedule()
	_save_progress()
	GameState.mail_changed.emit()
