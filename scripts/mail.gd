extends Control
## mail threads in data/mail_threads/*.json.

const Retro = preload("res://scripts/retro_ui.gd")
const MailContent = preload("res://scripts/mail_content.gd")
const Highlights = preload("res://scripts/evidence_highlighter.gd")

# Opening these messages records a story observation only.
# Investigation score is awarded separately when matching text is highlighted.
const STRANGE_MAIL_READ_EVENTS := {
	"story__meme_01": "observed_meme_01",
	"story__meme_02": "observed_meme_02",
	"story__adeline_corrupted_mail": "observed_adeline_corrupted_mail"
}

const MessageCardScene = preload("res://scenes/mail_message_card.tscn")
@onready var inbox: VBoxContainer = $Padding/Root/Columns/InboxPanel/InboxPadding/InboxLayout/InboxScroll/InboxList
@onready var inbox_heading: Label = $Padding/Root/Columns/InboxPanel/InboxPadding/InboxLayout/InboxHeading
@onready var subject_label: Label = $Padding/Root/Columns/ReadingPanel/ReadingPadding/ReadingLayout/Subject
@onready var from_label: Label = $Padding/Root/Columns/ReadingPanel/ReadingPadding/ReadingLayout/From
@onready var thread_scroll: ScrollContainer = $Padding/Root/Columns/ReadingPanel/ReadingPadding/ReadingLayout/ThreadScroll
@onready var thread_list: VBoxContainer = $Padding/Root/Columns/ReadingPanel/ReadingPadding/ReadingLayout/ThreadScroll/ThreadList
@onready var composer: HBoxContainer = $Padding/Root/Columns/ReadingPanel/ReadingPadding/ReadingLayout/Composer
@onready var send_button: Button = $Padding/Root/Columns/ReadingPanel/ReadingPadding/ReadingLayout/Composer/SendButton
@onready var reply_status: Label = $Padding/Root/Columns/ReadingPanel/ReadingPadding/ReadingLayout/Composer/ReplyStatus
var selected_id: String = ""
var current_letter: Dictionary = {}
var app_opened: bool = false
var mailbox_tab: String = "INBOX"
# ----player reply animation n sound----------
var _typing_id: String = ""
var _typing_elapsed: float = 0.0
var _typing_sfx_elapsed: float = 0.0
var _typing_target: RichTextLabel
var _typing_total: int = 0
const TYPEWRITER_CPS: float = 55.0

@onready var inbox_tab: Button = $Padding/Root/Tabs/InboxTab
@onready var sent_tab: Button = $Padding/Root/Tabs/SentTab
@onready var system_tab: Button = $Padding/Root/Tabs/SystemTab
# Later narrative follow-ups continue the original conversation on the RIGHT
const FOLLOW_UP_THREADS := {
	"henri_personal_d3": "Henri_coffee", "henri_routine_d3": "Henri_coffee", "henri_archived_d10": "Henri_coffee",
	"minjun_personal_d9": "minjun_intro", "minjun_routine_d9": "minjun_intro",
	"vita_private_d11": "diana_witness", "vita_formal_d11": "diana_witness"
}

func _story() -> Node:
	return get_node_or_null("/root/StoryMailManager")

func _process(delta: float) -> void:
	if _typing_id.is_empty():
		return
	_typing_elapsed += delta
	if is_instance_valid(_typing_target):
		var previous: int = _typing_target.visible_characters
		var current: int = mini(_typing_total, int(_typing_elapsed * TYPEWRITER_CPS))
		_typing_target.visible_characters = current
		_typing_sfx_elapsed += delta
		if current > previous and _typing_sfx_elapsed >= 0.22:
			AudioManager.play_sfx("typing", -12.0)
			_typing_sfx_elapsed = 0.0
	if int(_typing_elapsed * TYPEWRITER_CPS) >= _typing_total:
		# Show the complete reply.
		if is_instance_valid(_typing_target):
			_typing_target.visible_characters = -1

		# Stop the keyboard recording when typing finishes.
		if is_instance_valid(AudioManager.typing_voice):
			AudioManager.typing_voice.stop()
			AudioManager.typing_voice.queue_free()

		AudioManager.typing_voice = null
		_typing_id = ""
		_typing_target = null


func _thread_root(letter_id: String) -> String:
#    New narrative mail: story__thread_id__message_number -> story__thread_id.
	if letter_id.begins_with("story__"):
		var parts: PackedStringArray = letter_id.trim_prefix("story__").split("__")
		return "story__" + parts[0]
	if letter_id.ends_with("_sent"):
		letter_id = letter_id.trim_suffix("_sent")
	if letter_id.ends_with("_response"):
		letter_id = letter_id.trim_suffix("_response")
	return str(FOLLOW_UP_THREADS.get(letter_id, letter_id))

func _ready() -> void:
	send_button.pressed.connect(_send_reply)
	send_button.set_meta("ui_sfx", "none")
	inbox_tab.pressed.connect(_change_tab.bind("INBOX"))
	sent_tab.pressed.connect(_change_tab.bind("SENT"))
	system_tab.pressed.connect(_change_tab.bind("SYSTEM"))
	GameState.day_changed.connect(refresh)
	GameState.mail_changed.connect(refresh)
	refresh()

func _change_tab(tab: String) -> void:
	mailbox_tab = tab
	selected_id = ""
	refresh()
	# Merely switching tabs does not count as opening a letter.

func _is_system_sender(sender: String) -> bool:
	return ["Personnel Office", "Human Resources", "Staff Welfare", "Internal Communications", "IT Service Desk", "Ivan Dale", "Transfer Desk", "Office Systems", "Systems Desk", "Personnel Systems", "Personnel Compliance", "Personnel Continuity", "Personnel Allocation System", "Compliance", "Night Operations", "Special Projects"].has(sender)

# Roots follow their most recent incoming message (or outgoing in SENT).
# The original root remains the click target and title. Cards remain chronological.
func _ordered_roots(messages: Array) -> Array:
	var activity: Dictionary = {}
	var roots: Array = []
	for i in range(messages.size()):
		var letter: Dictionary = messages[i]
		var id: String = str(letter["id"])
		var root: String = _thread_root(id)
		if root == id:
			roots.append(letter)
		var outgoing: bool = str(letter.get("from", "")) == "YOU" or id.ends_with("_sent")
		if outgoing != (mailbox_tab == "SENT"):
			continue
		var stamp: Array = [int(letter.get("day", 0)), float(letter.get("received_at", 0.0)), i]
		if id in ["end_complete", "end_field", "end_terminated", "recruit_offer", "recruit_offer_response", "recruit_offer_sent"]:
			stamp[1] = 1.0e20
		if not activity.has(root) or _newer(stamp, activity[root]):
			activity[root] = stamp
	roots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_key: Array = activity.get(str(a["id"]), [int(a.get("day", 0)), 0.0, 0])
		var b_key: Array = activity.get(str(b["id"]), [int(b.get("day", 0)), 0.0, 0])
		return _newer(a_key, b_key)
	)
	return roots

func _newer(a: Array, b: Array) -> bool:
	for i in range(3):
		if a[i] != b[i]:
			return a[i] > b[i]
	return false

func refresh() -> void:
	if inbox == null:
		return
	inbox_tab.disabled = mailbox_tab == "INBOX"
	sent_tab.disabled = mailbox_tab == "SENT"
	system_tab.disabled = mailbox_tab == "SYSTEM"
	Retro.clear(inbox)
	var messages: Array = MailContent.letters()
	var roots: Array = []
	var unread_threads: int = 0
	for letter in _ordered_roots(messages):
		var id: String = str(letter["id"])
		if _thread_root(id) != id:
			continue
		if mailbox_tab == "SENT":
			var story_sent: bool = id.begins_with("story__") and _story() != null and _story().thread_has_outgoing(id)
			if not story_sent and not (GameState.typed_replies.has(id) or GameState.reply_choices.has(id)):
				continue
		if mailbox_tab == "SYSTEM" and not _is_system_sender(str(letter["from"])):
			continue
		roots.append(letter)
		# UNREAD BADGE: only received mail can be unread.
		# Outgoing *_sent messages must never create a black dot.
		var unread: bool = false
		for item in messages:
			var item_id: String = str(item["id"])
			if item_id.ends_with("_sent") or str(item.get("from", "")) == "YOU":
				continue
			if _thread_root(item_id) == id and not GameState.mail_is_read(item_id):
				unread = true
				break
		if unread:
			unread_threads += 1
		var btn := Button.new()
		btn.text = ("●" if unread else "  ") + str(letter["subject"])
		btn.custom_minimum_size.y = 50
		btn.clip_text = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_color_override("font_color", Retro.INK)
		btn.add_theme_color_override("font_hover_color", Retro.INK)
		btn.add_theme_color_override("font_pressed_color", Retro.INK)
		btn.pressed.connect(_open_thread.bind(letter))
		inbox.add_child(btn)
	# The previous heading in mail.tscn was a permanent "● unread" legend.
	# Replace it with the actual unread thread count in the current tab.
	inbox_heading.text = "%s / %02d UNREAD" % [mailbox_tab, unread_threads]
	if roots.is_empty():
		subject_label.text = "No messages in " + mailbox_tab
		from_label.text = ""
		Retro.clear(thread_list)
		composer.hide()
		return
	var selected: Dictionary = roots.front()
	var root_id: String = _thread_root(selected_id)
	if not root_id.is_empty():
		for letter in roots:
			if str(letter["id"]) == root_id:
				selected = letter
				break
	_display(selected)
	# Do not silently mark mail as read during background refreshes.
	# A thread is marked read only when the player opens it explicitly.


# ---------------- READ STATE / IMMEDIATE, SAVED ------------------
# Clicking a mail thread saves every received message in that thread as read.
# Never use call_deferred() or is_visible_in_tree() here: a virtual OS
# window may still be animating / changing visibility when clicked.
func _open_thread(letter: Dictionary) -> void:
	selected_id = _thread_root(str(letter["id"]))
	_mark_selected_thread_read_now()
	# GameState.mail_changed may have refreshed us already, but refreshing
	# here also works when this conversation was already fully read.
	refresh()
	thread_scroll.scroll_vertical = 0
	# Click-based ending trigger; background refresh/open never starts a movie.
	GameState.open_final_letter(selected_id)


# Ignore outgoing mail; incoming auto-replies have their own distinct IDs.
func _mark_selected_thread_read_now() -> void:
	var root_id: String = _thread_root(selected_id)
	if root_id.is_empty():
		return
	var unread_ids: Array[String] = []
	for entry in MailContent.letters():
		var entry_id: String = str(entry.get("id", ""))
		if entry_id.ends_with("_sent") or str(entry.get("from", "")) == "YOU":
			continue
		if _thread_root(entry_id) == root_id and not GameState.mail_is_read(entry_id):
			unread_ids.append(entry_id)
	if not unread_ids.is_empty():
		GameState.mark_mail_thread_read(unread_ids)
	# Opening a strange mail thread counts once as an observation case.
	# The optional mail highlight is independent of this score.
	if STRANGE_MAIL_READ_EVENTS.has(root_id):
		GameState.record_mail_event(str(STRANGE_MAIL_READ_EVENTS[root_id]))
	# This log is useful during testing. If it never appears after a click,
	# Godot is running an older mail.gd or the button does not reach this method.
	if OS.is_debug_build():
		print("[MAIL READ v2] thread=", root_id, " marked=", unread_ids.size(), " ids=", unread_ids)


# THREAD LAYOUT: every incoming, outgoing and follow-up letter is its own card.
# No fake separator characters inside a single text label.
func _display(letter: Dictionary) -> void:
	current_letter = letter
	selected_id = _thread_root(str(letter["id"]))
	subject_label.text = str(letter["subject"])
	from_label.text = "CONVERSATION / " + str(letter["from"])
	Retro.clear(thread_list)
	for entry in MailContent.letters():
		if _thread_root(str(entry["id"])) == selected_id:
			_add_message_card(entry)

	# StoryMail has multiple REPLY turns per conversation and optional unlock events.
	if selected_id.begins_with("story__") and _story() != null:
		var status: String = _story().reply_state(selected_id)
		composer.visible = status != "finished"
		send_button.disabled = status != "available" or GameState.week_finished
		send_button.text = "REPLY" if status == "available" else ("LOCKED" if status == "locked" else "SENT")
		reply_status.text = _story().reply_hint(selected_id) if status != "available" else "Optional: reply with the prepared message."
		return
	var replyable: bool = bool(letter.get("replyable", false))
	if selected_id == "recruit_offer":
		replyable = GameState.ending == "REVIEW" and GameState.recruitment_offered
	composer.visible = replyable
	if replyable:
		var already_replied: bool = GameState.typed_replies.has(selected_id) or GameState.reply_choices.has(selected_id)
		var ignored: bool = GameState.ignored_replies.has(selected_id)
		if selected_id == "recruit_offer":
			send_button.disabled = already_replied or not (GameState.ending == "REVIEW" and GameState.recruitment_offered)
			reply_status.text = "Reply if you want to accept Ivan's offer."
		else:
			send_button.disabled = already_replied or ignored or GameState.week_finished
			reply_status.text = "Reply sent; the next letter may change." if already_replied else ("No reply sent before clock-out." if ignored else "Optional: reply before CLOCK OUT.")
		send_button.text = "REPLIED" if already_replied else "REPLY"


# SINGLE LETTER: the reusable scene exposes its sender, direction and body.
# Change border, spacing or typography in scenes/mail_message_card.tscn.
func _add_message_card(letter: Dictionary) -> void:
	var card: PanelContainer = MessageCardScene.instantiate() as PanelContainer
	if card == null:
		return
	thread_list.add_child(card)
	var sender: Label = card.get_node("Padding/Content/Header/Sender") as Label
	var direction: Label = card.get_node("Padding/Content/Header/Direction") as Label
	var recipient: Label = card.get_node("Padding/Content/Recipient") as Label
	var message: RichTextLabel = card.get_node("Padding/Content/Message") as RichTextLabel
	var id: String = str(letter["id"])
	var outgoing: bool = id.ends_with("_sent") or str(letter["from"]) == "YOU"
	sender.text = "FROM: YOU" if outgoing else "FROM: " + str(letter["from"])
	direction.text = "SENT" if outgoing else ("FOLLOW-UP" if id.ends_with("_response") or bool(letter.get("is_followup", false)) else "RECEIVED")
	recipient.text = "TO: " + str(current_letter.get("from", "STAFF")) if outgoing else "TO: YOU"
	var source_body: String = _clean_message_body(str(letter["body"]))
	if not outgoing:
		message.bbcode_enabled = true
		message.text = Highlights.render(source_body, "mail", id)
	else:
		message.text = source_body
	# Mail highlighting is free-form. Only selected passages are saved.
	# A matching keyword in a newly highlighted passage confirms a Mail case.
	if not outgoing:
		message.selection_enabled = true
		var flag_btn: Button = Button.new()
		# A quiet, text-like action at the lower right of a letter.
		flag_btn.text = "mark text"
		flag_btn.flat = true
		flag_btn.focus_mode = Control.FOCUS_NONE
		flag_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		flag_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		flag_btn.custom_minimum_size = Vector2(65, 17)
		flag_btn.add_theme_font_size_override("font_size", 9)
		flag_btn.add_theme_color_override("font_color", Retro.MUTED)
		flag_btn.add_theme_color_override("font_hover_color", Retro.DEEP)
		flag_btn.tooltip_text = "Select a passage, then mark or unmark it."
		card.get_node("Padding/Content").add_child(flag_btn)
		flag_btn.pressed.connect(_flag_mail_message.bind(id, str(letter.get("subject", current_letter.get("subject", ""))), str(letter["from"]), str(letter["body"]), int(letter.get("day", GameState.day)), message, flag_btn))
	# Newly sent message is typed character-by-character. Stored data is already sent.
	# Closing/reopening shows the full saved message; it never sends twice.
	if id == _typing_id:
		_typing_target = message
		_typing_total = message.text.length()
		message.visible_characters = mini(_typing_total, int(_typing_elapsed * TYPEWRITER_CPS))

	# Outgoing mail is slightly blue; received mail resembles white paper.
	# The original blue-gray OS color palette remains intact.
	card.add_theme_stylebox_override("panel", Retro.frame(Color("#E0EBF8") if outgoing else Color("#F9FBFE"), Retro.EDGE, 1))
	sender.add_theme_color_override("font_color", Retro.INK)
	direction.add_theme_color_override("font_color", Retro.DEEP if outgoing else Retro.MUTED)
	recipient.add_theme_color_override("font_color", Retro.MUTED)
	message.add_theme_color_override("default_color", Retro.INK)


# Remove only the old synthetic delivery footers: the card itself now
# distinguishes received messages from your own replies.
func _clean_message_body(content: String) -> String:
	return content.replace("\n\n[Sent from your Holloway account]", "").replace("\n\n[Delivered shortly after your reply]", "")


# Following an instant reply, show the newest letter at the bottom.
# Newly selected conversations begin from their first letter instead.
func _scroll_to_latest() -> void:
	await get_tree().process_frame
	if not is_instance_valid(thread_scroll):
		return
	thread_scroll.scroll_vertical = int(thread_scroll.get_v_scroll_bar().max_value)

func _send_reply() -> void:
	# Replying to Ivan's FINAL invitation is allowed after the 14-day review.
	if selected_id == "recruit_offer":
		if GameState.accept_recruitment():
			refresh()
			_scroll_to_latest.call_deferred()
		return
	# STORY REPLY / Each step comes from data/mail_threads/<thread>.json.
	if selected_id.begins_with("story__") and _story() != null:
		var next_id: String = _story().next_reply_id(selected_id)
		if next_id.is_empty():
			return
		_typing_id = next_id
		_typing_elapsed = 0.0
		_typing_sfx_elapsed = 0.0
		_typing_target = null
		_typing_total = 0
		if _story().reply_to_thread(selected_id):
			refresh()
			_scroll_to_latest.call_deferred()
		else:
			_typing_id = ""
		return
	if not bool(current_letter.get("replyable", false)) and (current_letter.get("options", []) as Array).is_empty():
		return
	if GameState.typed_replies.has(selected_id) or GameState.reply_choices.has(selected_id) or GameState.ignored_replies.has(selected_id):
		return
	var original_id := selected_id
	var response: String = MailContent.quick_reply_text(original_id)
	# LEGACY REPLY / The original letters now use the same typewriter effect.
	_typing_id = original_id + "_sent"
	_typing_elapsed = 0.0
	_typing_sfx_elapsed = 0.0
	_typing_target = null
	_typing_total = 0
	GameState.send_text_reply(original_id, response)
	selected_id = original_id
	refresh()
	_scroll_to_latest.call_deferred()

func open_ending_letter() -> void:
	# Select the real final letter without marking it read or triggering the ending.
	var ending_id: String = str({"REVIEW":"end_complete", "COMPLETE":"end_complete", "FIELD":"end_field", "TERMINATED":"end_terminated", "RECRUITED":"recruit_offer"}.get(GameState.ending, ""))
	if ending_id.is_empty():
		return
	mailbox_tab = "INBOX"
	selected_id = ending_id
	refresh()
	var inbox_scroll: ScrollContainer = inbox.get_parent() as ScrollContainer
	if inbox_scroll != null:
		inbox_scroll.set_deferred("scroll_vertical", 0)

func on_app_opened() -> void:
	app_opened = true
	refresh()
	# The preview is not an explicit open; do not mark a thread read here.

func _flag_mail_message(letter_id: String, title: String, sender: String, body_text: String, sent_day: int, message: RichTextLabel, button: Button) -> void:
	var plain_text: String = _clean_message_body(body_text)
	var selection: Dictionary = Highlights.selected_span(message, plain_text)
	var on: bool = false
	if not selection.is_empty():
		var excerpt: String = str(selection["quote"])
		if excerpt.length() > 650:
			button.text = "SELECT SHORTER TEXT"
			return
		on = GameState.toggle_evidence_range("mail", letter_id, "Mail / " + title,
			excerpt, sent_day, int(selection["start"]))
		# This highlight is optional and does not change investigation score.
		message.bbcode_enabled = true
		message.text = Highlights.render(plain_text, "mail", letter_id)
		button.text = "marked" if on else "mark text"
	else:
		# Never flag an entire letter from a click without a selection.
		button.text = "select text"
