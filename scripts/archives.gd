extends Control
## apps/archives.tscn
## These entries remain dynamic to respond to storyline progress.
## To add more readable documents, edit refresh() below
## Unused in v1.0.

const Retro = preload("res://scripts/retro_ui.gd")
@onready var records: VBoxContainer = $Padding/Root/RecordsScroll/Records

func _ready() -> void:
	GameState.day_changed.connect(refresh)
	GameState.approval_changed.connect(refresh)
	refresh()

func on_app_opened() -> void:
	refresh()

# SECTION 1 / ONE ARCHIVED LINE. Styling is controlled by Retro.INK/ALERT.
func _line(text_value: String, warning: bool = false) -> void:
	var item: Label = Retro.label(text_value, 12, Retro.ALERT if warning else Retro.INK)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.custom_minimum_size.x = 260
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	records.add_child(item)

# SECTION 2 / STORY UNLOCKS. These follow the EXISTING 14-day plot.
func refresh() -> void:
	if records == null:
		return
	Retro.clear(records)
	if GameState.day == 1:
		_line("ACCESS DENIED / STAFF CLEARANCE REQUIRED", true)
		_line("Your orientation shifts have not been confirmed. Open the employee handbook for public policies.")
		return
	_line("› 001 / Orientation roster / authorized")
	if GameState.day >= 6:
		_line("› A-#0029 / Relief worker / coverage certification x2")
	if GameState.day >= 13:
		_line("› A-#0029 / TRANSFERRED / destination [REDACTED]", true)
	if GameState.day >= 8:
		records.add_child(HSeparator.new())
		_line("› WEEK 01 / ARCHIVED STAFFING FILE")
		_line("The archived signature does not match the login account.", true)
	if GameState.day >= 9:
		_line("› Compliance / Witness report / second signature missing")
		_line("› C-#2134 / Min-Jun C. / ADDED VOLUNTARILY TO A PREVIOUSLY COMPLETED TASK")
	if GameState.day >= 10:
		_line("› B-#1203 / TWO CONFIRMED PRESENCES AT ONE STATION", true)
	if GameState.day >= 11:
		_line("› B-#7308 / ABSENCE FORM / office light remains active")
	if GameState.day >= 12:
		_line("› UNREGISTERED OBJECT / intake not authorized")
	if GameState.day >= 13:
		_line("› APPROVED ROSTER / REPLACED BY AN OLDER VERSION", true)
	if GameState.day >= 14:
		records.add_child(HSeparator.new())
		_line("› #000 / PERSONNEL ALLOCATION / [YOUR ACCOUNT]", true)
		_line("STATUS: ON DUTY / ENTRY DATE UNAVAILABLE")
	if GameState.ending != "":
		records.add_child(HSeparator.new())
		_line("FINAL REPORT / REVIEW CYCLE 14/14", true)
		_line("The schedule is not a record. It is an instruction.")
		_line("Employee #000: " + GameState.ending + " / see Internal Mail for the final record.")
