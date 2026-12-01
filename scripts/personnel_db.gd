extends Control

## Layout and skin: apps/personnel_db.tscn
## Character data: scripts/game_state.gd


const ProfileData = preload(
    "res://scripts/personnel_profile_data.gd"
)
const CLERK_SAVE_PATH := "user://holloway_clerk_profile_v1.json"
const CLERK_PHOTO_PATH := "user://holloway_clerk_portrait.png"

# All entries are display-only; GameState remains the authoritative game state.
const CLERK_FIELDS := [
	["date_of_birth", "DATE OF BIRTH", false],
	["place_of_birth", "PLACE OF BIRTH", false],
	["personal_intro", "PERSONAL INTRODUCTION", true]
]

# Display-only options. GameState keeps the real staff IDs and condition values.
const SHOW_CONDITION_NUMBERS := false
const CLERK_ID_FROM_USERNAME := true

# The names in your current .tscn are "evaluation", "operational_consideration"
# and "recommended_assignme...". The lookup also accepts the newer names.
@onready var evaluation_text: RichTextLabel = _find_profile_text_node(
	["evaluation", "PersonnelEvaluation", "Biography"]
)
@onready var considerations_text: RichTextLabel = _find_profile_text_node(
	["OperationalConsiderations", "operational_consideration", "operational_considerations"]
)
@onready var recommendations_text: RichTextLabel = _find_profile_text_node(
	["RecommendedAssignments", "recommended_assignment", "recommended_assignments"]
)

const PERSONAL_INTROS := {
#   員工選擇填寫的自介
	"Vincent G.": "Would appreciate a quiet shift now and then.",
	"Henri G.": "It's a pleasure to make your acquaintance. I hope we shall get along well.",
	"Aston M.": "If there's a good song playing, a decent cup of tea, and someone willing to talk, I'm probably having a good day.\n\n“Don't wait for the weekend to feel alive.” — something I saw online once. Still believe it, though ;D",
	"Vita S.": "Life's too short to wear boring clothes or listen to boring music!!!\n\n Favourite Colour: Red\n Favourite genre: industrial-punk\n Motto: work hard, dance harder. \n everyone needs a little more colour in their life.",
	"Adeline W.": "I enjoy a pleasant workday and interesting company.",
	"Luciano D.": "I prefer not to make a habit of introducing myself. People tend to form their own impressions regardless.",
	"Min-Jun C.": ""
}

# work title
const POSITION_TITLES := {
	# The character sheet lists all seven as FIELD OFFICER.
	"Vincent G.": "FIELD OFFICER", "Henri G.": "FIELD OFFICER",
	"Aston M.": "FIELD OFFICER", "Vita S.": "FIELD OFFICER",
	"Adeline W.": "FIELD OFFICER", "Luciano D.": "FIELD OFFICER",
	"Min-Jun C.": "FIELD OFFICER"
}

@onready var directory_list: VBoxContainer = $Padding/Root/Columns/DirectoryPanel/DirectoryPadding/DirectoryRoot/DirectoryScroll/DirectoryList
@onready var entry_template: Button = $Padding/Root/Columns/DirectoryPanel/DirectoryPadding/DirectoryRoot/DirectoryScroll/DirectoryList/DirectoryEntryTemplate
@onready var directory_count: Label = $Padding/Root/Columns/DirectoryPanel/DirectoryPadding/DirectoryRoot/DirectoryCount
@onready var search_input: LineEdit = $Padding/Root/Columns/DirectoryPanel/DirectoryPadding/DirectoryRoot/Search

@onready var portrait: TextureRect = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/TopBlock/PhotoFrame/Portrait
@onready var person_name: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/TopBlock/HeaderTexts/PersonName
@onready var role_label: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/TopBlock/HeaderTexts/RoleLabel
@onready var identity_label: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/TopBlock/HeaderTexts/IdentityLabel
@onready var employment_label: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/TopBlock/HeaderTexts/EmploymentLabel
@onready var light: ColorRect = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/TopBlock/HeaderTexts/ConditionRow/Light
@onready var condition_text: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/TopBlock/HeaderTexts/ConditionRow/ConditionText
@onready var tabs: TabContainer = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs

@onready var birth_value: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/OFFICIAL/OfficialPad/OfficialBody/Fields/BirthValue
@onready var place_value: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/OFFICIAL/OfficialPad/OfficialBody/Fields/PlaceValue
@onready var department_value: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/OFFICIAL/OfficialPad/OfficialBody/Fields/DepartmentValue
@onready var status_value: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/OFFICIAL/OfficialPad/OfficialBody/Fields/StatusValue
@onready var access_value: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/OFFICIAL/OfficialPad/OfficialBody/Fields/AccessValue
# The old `biography` UI variable is replaced throughout by `evaluation_text`.
# Keep `GameState.biography(id)` only as a fallback for missing JSON evaluations.

@onready var condition_detail: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/WORK/WorkPad/WorkBody/ConditionDetail
@onready var field_value: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/WORK/WorkPad/WorkBody/performanceGrid/FieldValue
@onready var support_value: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/WORK/WorkPad/WorkBody/performanceGrid/SupportValue
@onready var combat_value: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/WORK/WorkPad/WorkBody/performanceGrid/CombatValue
@onready var subject_value: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/WORK/WorkPad/WorkBody/performanceGrid/SubjectValue
@onready var personal_text: RichTextLabel = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/PERSONAL/PersonalPad/PersonalBody/PersonalText
@onready var self_profile_box: VBoxContainer = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/PERSONAL/PersonalPad/PersonalBody/SelfProfileBox
@onready var origin_input: LineEdit = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/PERSONAL/PersonalPad/PersonalBody/SelfProfileBox/OriginInput
@onready var submit_self: Button = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/PERSONAL/PersonalPad/PersonalBody/SelfProfileBox/SubmitSelf
@onready var self_response: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/PERSONAL/PersonalPad/PersonalBody/SelfProfileBox/SelfResponse
@onready var note_editor: TextEdit = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/NOTES/NotesPad/NotesBody/NoteEditor
@onready var note_counter: Label = $Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/NOTES/NotesPad/NotesBody/NoteCounter

const NOTE_LIMIT := 120
var selected_id: String = "Vincent G."
var _is_loading_note: bool = false
var _is_ready: bool = false
var _clerk_profile: Dictionary = {}
var _inline_edit_button: Button = null
var _inline_edit_bar: HBoxContainer = null
var _inline_edit_panel: VBoxContainer = null
var _inline_fields: Dictionary = {}
var _inline_editing: bool = false
var _photo_picker: FileDialog = null
var _photo_indicator: Label = null
var _pending_photo: Image = null


func _ready() -> void:
	_clerk_profile = _read_saved_clerk_profile()
	_install_inline_editor()
	_is_ready = true
	search_input.text_changed.connect(_on_search_changed)
	note_editor.text_changed.connect(_on_note_changed)
	submit_self.pressed.connect(_submit_self_profile)
	GameState.day_changed.connect(refresh)
	GameState.condition_changed.connect(refresh)
	GameState.login_changed.connect(refresh)
	refresh()



func _find_profile_text_node(possible_names: Array[String]) -> RichTextLabel:
	# Search the actual scene tree so the script tolerates old/new node names.
	for node_name in possible_names:
		var found: Node = find_child(node_name, true, false)
		if found is RichTextLabel:
			return found as RichTextLabel

	# The screenshot cuts off long names; look for their prefixes as a fallback.
	var prefixes: Array[String] = []
	for node_name in possible_names:
		prefixes.append(node_name.to_lower())
	return _search_rich_text_recursively(self, prefixes)


func _search_rich_text_recursively(root: Node, prefixes: Array[String]) -> RichTextLabel:
	for child in root.get_children():
		if child is RichTextLabel:
			var child_name: String = str(child.name).to_lower()
			for prefix in prefixes:
				if child_name.begins_with(prefix) or prefix.begins_with(child_name):
					return child as RichTextLabel
		var nested: RichTextLabel = _search_rich_text_recursively(child, prefixes)
		if nested != null:
			return nested
	return null


func _profile_for(id: String) -> Dictionary:
	return ProfileData.get_profile(id)


func _set_profile_for(id: String) -> void:
	var profile: Dictionary = _profile_for(id)
	var official_text: String = str(profile.get("evaluation", "")).strip_edges()
	if official_text.is_empty():
		official_text = GameState.biography(id)
	if evaluation_text != null:
		evaluation_text.text = official_text
	if considerations_text != null:
		considerations_text.text = str(profile.get("operational_considerations", ""))
	if recommendations_text != null:
		recommendations_text.text = str(profile.get("recommended_assignments", ""))


func _clear_profile_text() -> void:
	if evaluation_text != null:
		evaluation_text.text = ""
	if considerations_text != null:
		considerations_text.text = ""
	if recommendations_text != null:
		recommendations_text.text = ""


func _clerk_display_number() -> String:
	# Cosmetic display-only value. Internal story identity remains self / #000.
	var custom_number: String = str(_clerk_profile.get("employee_id", "")).strip_edges()
	if not custom_number.is_empty():
		return custom_number
	# Purely visual. Keep internal GameState ID "self" / story identity #000.
	if not CLERK_ID_FROM_USERNAME:
		return "#000"
	var username: String = GameState.login_name.strip_edges().to_lower()
	if username.is_empty():
		return "#000"

	# FNV-1a 32-bit: deterministic for UTF-8 names, including CJK characters.
	# Cosmetic ID only, not a password hash or guaranteed unique personnel ID.
	var hash_value: int = 2166136261
	for unit in username.to_utf8_buffer():
		hash_value = ((hash_value ^ int(unit)) * 16777619) & 0xFFFFFFFF
	var digits: int = 1000 + (hash_value % 9000)
	return "CL-#%04d" % digits


func _visible_employee_ids() -> Array[String]:
	# Do not reveal new staff names before their first appearance.
	var ids: Array[String] = []
	for id in GameState.BASE_IDS:
		ids.append(id)
	if GameState.day >= 4:
		ids.append("Luciano D.")
	if GameState.day >= 6:
		ids.append("Min-Jun C.")
	return ids


func refresh() -> void:
	if not _is_ready:
		return
	_refresh_directory()
	if selected_id != "self" and not _visible_employee_ids().has(selected_id):
		selected_id = "Vincent G."
	show_employee(selected_id)


func _on_search_changed(_query: String) -> void:
	_refresh_directory()


func _refresh_directory() -> void:
	for child in directory_list.get_children():
		if child != entry_template:
			directory_list.remove_child(child)
			child.queue_free()

	var ids: Array[String] = _visible_employee_ids()
	directory_count.text = tr("%02d RECORDS FOUND") % ids.size()
	var query: String = search_input.text.strip_edges().to_lower()

	for id in ids:
		var person: Dictionary = GameState.EMPLOYEES[id]
		var display_number: String = _clean_number(str(person.get("number", "")))
		var profile: Dictionary = _profile_for(id)
		var profile_text: String = JSON.stringify(profile)
		var keywords: String = (
			id + " " +
			display_number + " " +
			JSON.stringify(person) + " " +
			profile_text + " " +
			profile_text.replace("_", " ") + " " +
			str(POSITION_TITLES.get(id, "")) + " " +
			str(PERSONAL_INTROS.get(id, "")) + " " +
			GameState.staff_status(id) + " " +
			_availability_word(id) + " " +
			GameState.get_note(id)
		).to_lower()
		if not query.is_empty() and not keywords.contains(query):
			continue
		_add_directory_entry(id, str(person.get("name", id)), display_number, GameState.staff_status(id))
	var clerk_number: String = _clerk_display_number()
	if query.is_empty() or "self".contains(query) or "your file".contains(query) or "clerk".contains(query) or clerk_number.to_lower().contains(query):
		var self_display_name: String = str(_clerk_profile.get("display_name", "CLERK")).strip_edges()
		if self_display_name.is_empty():
			self_display_name = "CLERK"
		_add_directory_entry("self", self_display_name, clerk_number, "LOCAL PROFILE")


func _add_directory_entry(id: String, name: String, number: String, status: String) -> void:
	var entry: Button = entry_template.duplicate() as Button
	entry.name = "DirectoryRow_%d" % directory_list.get_child_count()
	entry.visible = true
	entry.text = "%s\n%s" % [name, number]
	entry.tooltip_text = status
	entry.toggle_mode = true
	entry.button_pressed = id == selected_id
	entry.set_meta("employee_id", id)
	entry.pressed.connect(show_employee.bind(id))
	directory_list.add_child(entry)


func _clean_number(raw: String) -> String:
	# Compatible with older saves storing a full role in the ID field.
	# Normalize for DISPLAY ONLY. Do not alter save IDs or game data.
	var parts: PackedStringArray = raw.strip_edges().split(" ", false)
	if parts.size() > 1:
		return parts[parts.size() - 1]
	return raw


func _access_level(number: String) -> String:
	var dash: int = number.find("-")
	if dash <= 0:
		return ""
	var prefix: String = number.substr(0, dash)
	return prefix if prefix in ["A", "B", "C"] else ""


func _availability_word(id: String) -> String:
	var value: int = GameState.condition_for(id)
	if value <= 0:
		return "UNAVAILABLE"
	if value <= 30:
		return "CRITICAL"
	if value <= 69:
		return "TIRED"
	return "STABLE"


func _set_condition_light(value: int) -> void:
	if value <= 0:
		light.color = Color("#8D97A6")
	elif value <= 30:
		light.color = Color("#D26D63")
	elif value <= 69:
		light.color = Color("#DAB855")
	else:
		light.color = Color("#46B58A")


func show_employee(id: String) -> void:
# 點兩下展開
	if not _is_ready:
		selected_id = id
		return
	if id == "self":
		selected_id = id
		_display_self()
		_mark_selected()
		return
	if not GameState.EMPLOYEES.has(id):
		return
	selected_id = id
	_close_inline_editor()
	if _inline_edit_bar != null:
		_inline_edit_bar.visible = false
	var p: Dictionary = GameState.EMPLOYEES[id]
	var number: String = _clean_number(str(p.get("number", "")))
	var raw_photo: String = str(p.get("portrait", ""))
	if ResourceLoader.exists(raw_photo):
		portrait.texture = load(raw_photo) as Texture2D
	else:
		portrait.texture = null
	person_name.text = str(p.get("full_name", p.get("name", id)))
	role_label.text = str(POSITION_TITLES.get(id, ""))
	if role_label.text.is_empty():
		role_label.text = str(p.get("department", ""))
	identity_label.text = tr("EMPLOYEE ID: ") + number
	employment_label.text = GameState.staff_status(id)
	var condition: int = GameState.condition_for(id)
	condition_text.text = _availability_word(id)
	_set_condition_light(condition)

	birth_value.text = str(p.get("birthday", ""))
	place_value.text = str(p.get("birthplace", ""))
	department_value.text = str(p.get("department", ""))
	status_value.text = GameState.staff_status(id)
	access_value.text = _access_level(number)
	_set_profile_for(id)
	if SHOW_CONDITION_NUMBERS:
		condition_detail.text = "CONDITION %d / 100  ·  %s" % [condition, _availability_word(id)]
	else:
		condition_detail.text = "CURRENT STATUS  ·  %s" % _availability_word(id)
	_show_performance_assessment(id)
	personal_text.text = str(PERSONAL_INTROS.get(id, ""))
	self_profile_box.visible = false
	_load_note_for(id)
	_mark_selected()


func _show_performance_assessment(id: String) -> void:
	var profile: Dictionary = _profile_for(id)
	var ratings: Dictionary = profile.get("performance_assessment", {})
	print("CURRENT EMPLOYEE: ", id)
	print("LOADED RATINGS: ", ratings)
	field_value.text = str(ratings.get("field_performance", "NOT RATED"))
	support_value.text = str(ratings.get("operational_support", "NOT RATED"))
	combat_value.text = str(ratings.get("combat", "NOT RATED"))
	subject_value.text = str(ratings.get("subject_management", "NOT RATED"))


func _clear_performance_assessment() -> void:
	field_value.text = "N/A"
	support_value.text = "N/A"
	combat_value.text = "N/A"
	subject_value.text = "N/A"


func _load_note_for(id: String) -> void:
	_is_loading_note = true
	note_editor.text = GameState.get_note(id)
	_is_loading_note = false
	note_counter.text = "%d / %d" % [note_editor.text.length(), NOTE_LIMIT]
	note_editor.editable = true


func _on_note_changed() -> void:
	if _is_loading_note:
		return
	var text_value: String = note_editor.text.substr(0, NOTE_LIMIT)
	if note_editor.text != text_value:
		_is_loading_note = true
		note_editor.text = text_value
		_is_loading_note = false
	GameState.set_note(selected_id, text_value)
	note_counter.text = "%d / %d" % [text_value.length(), NOTE_LIMIT]


func _display_self() -> void:
	var photo_file: String = str(_clerk_profile.get("portrait_path", ""))
	portrait.texture = null
	if not photo_file.is_empty() and FileAccess.file_exists(photo_file):
		var image := Image.new()
		if image.load(photo_file) == OK:
			portrait.texture = ImageTexture.create_from_image(image)

	var default_name: String = GameState.login_name if not GameState.login_name.is_empty() else "UNREGISTERED CLERK"
	person_name.text = _clerk_value("display_name", default_name)
	role_label.text = _clerk_value("position", "PERSONNEL ALLOCATION CLERK")
	identity_label.text = tr("EMPLOYEE ID: ") + _clerk_display_number()
	employment_label.text = _clerk_value("account_type", "LOCAL ACCOUNT")
	condition_text.text = _clerk_value("assessment", "UNASSESSED")
	light.color = Color("#8D97A6")
	birth_value.text = _clerk_value("date_of_birth", "")
	place_value.text = _clerk_value("place_of_birth", str(GameState.self_profile.get("origin", "")))
	department_value.text = _clerk_value("department", "Personnel Allocation")
	status_value.text = _clerk_value("employment_status", "LOCAL ACCOUNT")
	access_value.text = _clerk_value("access_level", "")
	_clear_profile_text()
	if evaluation_text != null:
		evaluation_text.text = _clerk_value("evaluation", "")
	if considerations_text != null:
		considerations_text.text = _clerk_value("operational_considerations", "")
	if recommendations_text != null:
		recommendations_text.text = _clerk_value("recommended_assignments", "")
	condition_detail.text = "NOT ASSIGNED TO FIELD SHIFTS"
	_clear_performance_assessment()
	personal_text.text = _clerk_value("personal_intro", "")
	# OFFICIAL is the sole profile editor; PERSONAL is read-only.
	self_profile_box.visible = false
	origin_input.text = str(GameState.self_profile.get("origin", ""))
	submit_self.disabled = GameState.has_self_profile()
	self_response.text = "RECORD PREVIOUSLY SUBMITTED" if GameState.has_self_profile() else "Local story choice only; nothing is sent outside the game."
	_load_note_for("self")
	if _inline_edit_bar != null:
		_inline_edit_bar.visible = true
	tabs.current_tab = 0
	call_deferred("_scroll_official_to_top")


func _clerk_value(field_name: String, fallback: String) -> String:
	return str(_clerk_profile.get(field_name, fallback))


func _scroll_official_to_top() -> void:
	var node: Node = get_node_or_null(
        "Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/OFFICIAL/OfficialPad/OfficialBody"
	)
	while node != null:
		if node is ScrollContainer:
			(node as ScrollContainer).scroll_vertical = 0
			return
		node = node.get_parent()


func _read_saved_clerk_profile() -> Dictionary:
	if not FileAccess.file_exists(CLERK_SAVE_PATH):
		return {}
	var file := FileAccess.open(CLERK_SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("Cannot open clerk profile: " + CLERK_SAVE_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Invalid clerk profile JSON")
		return {}
	return parsed


func _default_clerk_profile() -> Dictionary:
	var default_name: String = GameState.login_name
	if default_name.is_empty():
		default_name = "UNREGISTERED CLERK"
	var result: Dictionary = {
		"display_name": default_name,
		"position": "PERSONNEL ALLOCATION CLERK",
		"employee_id": _clerk_display_number(),
		"account_type": "LOCAL ACCOUNT",
		"assessment": "UNASSESSED",
		"date_of_birth": "",
		"place_of_birth": str(GameState.self_profile.get("origin", "")),
		"department": "Personnel Allocation",
		"employment_status": "LOCAL ACCOUNT",
		"access_level": "",
		"evaluation": "",
		"operational_considerations": "",
		"recommended_assignments": "",
		"personal_intro": "",
		"portrait_path": ""
	}
	for key in _clerk_profile.keys():
		result[key] = _clerk_profile[key]
	return result


func _install_inline_editor() -> void:

	var official: Node = get_node_or_null(
        "Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/OFFICIAL/OfficialPad/OfficialBody"
	)
	if not (official is Container):
		push_error("Cannot locate OFFICIAL/OfficialBody container")
		return

	var host := official as Container
	var edit_header := HBoxContainer.new()
	edit_header.name = "ClerkEditBar"
	edit_header.visible = false
	edit_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_header.add_theme_constant_override("separation", 8)
	host.add_child(edit_header)
	host.move_child(edit_header, 0)
	_inline_edit_bar = edit_header

	_inline_edit_button = Button.new()
	_inline_edit_button.text = "EDIT MY FILE"
	_inline_edit_button.custom_minimum_size = Vector2(135, 28)
	_inline_edit_button.pressed.connect(_begin_inline_edit)
	edit_header.add_child(_inline_edit_button)

	var hint := Label.new()
	hint.text = "LOCAL PROFILE / EDITABLE"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_size_override("font_size", 10)
	edit_header.add_child(hint)

	_inline_edit_panel = VBoxContainer.new()
	_inline_edit_panel.name = "ClerkInlineForm"
	_inline_edit_panel.visible = false
	_inline_edit_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inline_edit_panel.add_theme_constant_override("separation", 7)
	host.add_child(_inline_edit_panel)
	host.move_child(_inline_edit_panel, 1)

	var warning := Label.new()
	warning.text = "LOCAL DISPLAY ONLY - DOES NOT CHANGE SYSTEM ACCESS."
	warning.add_theme_font_size_override("font_size", 10)
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inline_edit_panel.add_child(warning)

	for spec in CLERK_FIELDS:
		var key: String = str(spec[0])
		var title: String = str(spec[1])
		var multiline: bool = bool(spec[2])

		var field_label := Label.new()
		field_label.text = title
		field_label.add_theme_font_size_override("font_size", 11)
		_inline_edit_panel.add_child(field_label)

		if multiline:
			var multi := TextEdit.new()
			multi.name = "Edit_" + key
			multi.custom_minimum_size = Vector2(0, 92)
			multi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			multi.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			_inline_edit_panel.add_child(multi)
			_inline_fields[key] = multi
		else:
			var input := LineEdit.new()
			input.name = "Edit_" + key
			input.custom_minimum_size = Vector2(0, 27)
			input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_inline_edit_panel.add_child(input)
			_inline_fields[key] = input

	var photo_row := HBoxContainer.new()
	photo_row.add_theme_constant_override("separation", 8)
	_inline_edit_panel.add_child(photo_row)
	photo_row.visible = false
	var photo_btn := Button.new()
	photo_btn.text = "CHOOSE PHOTO..."
	photo_btn.pressed.connect(_choose_clerk_photo)
	photo_row.add_child(photo_btn)
	_photo_indicator = Label.new()
	_photo_indicator.text = "Optional PNG / JPEG"
	_photo_indicator.clip_text = true
	_photo_indicator.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	photo_row.add_child(_photo_indicator)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	_inline_edit_panel.add_child(buttons)
	var cancel_button := Button.new()
	cancel_button.text = "CANCEL"
	cancel_button.pressed.connect(_close_inline_editor)
	buttons.add_child(cancel_button)
	var save_button := Button.new()
	save_button.text = "SAVE CHANGES"
	save_button.pressed.connect(_save_inline_editor)
	buttons.add_child(save_button)

	_photo_picker = FileDialog.new()
	_photo_picker.access = FileDialog.ACCESS_FILESYSTEM
	_photo_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_photo_picker.add_filter("*.png, *.jpg, *.jpeg", "Images")
	_photo_picker.file_selected.connect(_photo_chosen)
	add_child(_photo_picker)


func _begin_inline_edit() -> void:
	if selected_id != "self" or _inline_edit_panel == null:
		return
	_pending_photo = null
	_photo_indicator.text = "Optional PNG / JPEG"
	var values := _default_clerk_profile()
	for spec in CLERK_FIELDS:
		var key: String = str(spec[0])
		var widget: Control = _inline_fields[key]
		var current_value: String = str(values.get(key, ""))
		if widget is LineEdit:
			(widget as LineEdit).text = current_value
		elif widget is TextEdit:
			(widget as TextEdit).text = current_value
	_inline_editing = true
	_inline_edit_panel.visible = true
	_inline_edit_button.text = "EDITING CLERK FILE"
	_inline_edit_button.disabled = true
	_set_official_preview_visibility(false)
	tabs.current_tab = 0


func _set_official_preview_visibility(preview_visible: bool) -> void:
	var root: Node = get_node_or_null(
        "Padding/Root/Columns/DetailPanel/DetailPadding/DetailRoot/Tabs/OFFICIAL/OfficialPad/OfficialBody"
	)
	if root == null:
		return
	for child in root.get_children():
		if child.name == "ClerkEditBar" or child.name == "ClerkInlineForm":
			continue
		if child is CanvasItem:
			(child as CanvasItem).visible = preview_visible


func _close_inline_editor() -> void:
	_inline_editing = false
	_pending_photo = null
	if _inline_edit_panel != null:
		_inline_edit_panel.visible = false
	if _inline_edit_button != null:
		_inline_edit_button.disabled = false
		_inline_edit_button.text = "EDIT MY FILE"
	_set_official_preview_visibility(true)


func _choose_clerk_photo() -> void:
	if _photo_picker != null:
		_photo_picker.popup_centered(Vector2i(680, 440))


func _photo_chosen(path: String) -> void:
	var img := Image.new()
	if img.load(path) != OK:
		_photo_indicator.text = "Could not read image"
		return
	_pending_photo = img
	_photo_indicator.text = path.get_file()


func _save_inline_editor() -> void:
	if selected_id != "self" or not _inline_editing:
		return
	var updated: Dictionary = _default_clerk_profile()
	for spec in CLERK_FIELDS:
		var key: String = str(spec[0])
		var widget: Control = _inline_fields[key]
		if widget is LineEdit:
			updated[key] = (widget as LineEdit).text
		elif widget is TextEdit:
			updated[key] = (widget as TextEdit).text

	if _pending_photo != null:
		var photo := _pending_photo.duplicate() as Image
		var max_side: int = maxi(photo.get_width(), photo.get_height())
		if max_side > 512:
			var factor: float = 512.0 / float(max_side)
			photo.resize(maxi(1, int(photo.get_width() * factor)), maxi(1, int(photo.get_height() * factor)))
		if photo.save_png(CLERK_PHOTO_PATH) == OK:
			updated["portrait_path"] = CLERK_PHOTO_PATH
		else:
			push_warning("Could not save clerk photo")
			updated["portrait_path"] = str(_clerk_profile.get("portrait_path", ""))
	else:
		updated["portrait_path"] = str(_clerk_profile.get("portrait_path", ""))

	var out := FileAccess.open(CLERK_SAVE_PATH, FileAccess.WRITE)
	if out == null:
		push_error("Could not save clerk profile: " + CLERK_SAVE_PATH)
		return
	out.store_string(JSON.stringify(updated, "  "))
	out.close()

	_clerk_profile = updated.duplicate(true)
	_close_inline_editor()
	_refresh_directory()
	_display_self()


func _submit_self_profile() -> void:
	if selected_id != "self" or GameState.has_self_profile():
		return
	GameState.set_self_profile(GameState.login_name, origin_input.text)
	submit_self.disabled = true
	self_response.text = "RECORD ACCEPTED / INDEXED AS " + _clerk_display_number()


func _mark_selected() -> void:
	for child in directory_list.get_children():
		if child is Button and child != entry_template:
			child.button_pressed = str(child.get_meta("employee_id", "")) == selected_id
