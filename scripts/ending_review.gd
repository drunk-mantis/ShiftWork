extends RefCounted
## All dates are planner dates
const Rules = preload("res://scripts/daily_directives.gd")
const REQUESTS := [
	{"days":[1,2,3], "a":"Aston M.", "shift":"NIGHT", "kind":"shift"},
	{"days":[2], "a":"Vita S.", "shift":"DAY", "kind":"shift"},
	{"days":[7], "a":"Vita S.", "b":"Adeline W.", "kind":"both_off"},
	{"days":[7], "a":"Vincent G.", "shift":"NIGHT", "kind":"shift"},
	{"days":[7], "a":"Aston M.", "shift":"OFF", "kind":"shift"},
	{"days":[9], "a":"Adeline W.", "shift":"DAY", "kind":"shift"},
	{"days":[8], "a":"Luciano D.", "shift":"NIGHT", "kind":"shift"},
	{"days":[10], "a":"Henri G.", "shift":"NIGHT", "kind":"avoid"},
	{"days":[10], "a":"Min-Jun C.", "shift":"GRAVEYARD", "kind":"shift"},
	{"days":[12], "a":"Min-Jun C.", "shift":"OFF", "kind":"shift"}
]
# D11 無法實現
static func grade(ratio: float) -> String:
	if ratio >= 0.8: return "EXCELLENT"
	if ratio >= 0.6: return "GOOD"
	if ratio >= 0.4: return "NORMAL"
	return "LIMITED"

static func _matches(request: Dictionary, board: Dictionary) -> bool:
	var a: String = Rules.shift_of(board, str(request["a"]))
	match str(request["kind"]):
		"both_off": return a == "OFF" and Rules.shift_of(board, str(request["b"])) == "OFF"
		"avoid": return a != str(request["shift"])
		"shift": return a == str(request["shift"])
	return false

static func _possible(request: Dictionary, record: Dictionary) -> bool:
	var day: int = int(record.get("day", 0))
	var board: Dictionary = record.get("board", {})
	var conditions: Dictionary = record.get("condition_before", {})
	var eligible: Array = []
	var active: Array = []
	for zone in ["POOL", "DAY", "NIGHT", "GRAVEYARD"]:
		for id in board.get(zone, []):
			if not active.has(id): active.append(id)
			if int(conditions.get(id, 100)) > 0 and not eligible.has(id): eligible.append(id)
	if not active.has(request["a"]): return false
	if request.has("b") and not active.has(request["b"]): return false

	if not eligible.has(request["a"]) or (request.has("b") and not eligible.has(request["b"])): return false
	if day < 1 or day > Rules.DEMANDS.size(): return false
	return _search(request, eligible, 0, Rules.DEMANDS[day - 1], Rules.applicable(day, eligible), {"DAY":[], "NIGHT":[], "GRAVEYARD":[]})

static func _search(request: Dictionary, eligible: Array, index: int, needs: Array, rules: Array, board: Dictionary) -> bool:
	if index == eligible.size():
		return _matches(request, board) and Rules.valid(board, eligible, needs, rules)
	var id: String = str(eligible[index])
	for shift in Rules.SHIFTS:
		board[shift].append(id)
		var found: bool = _search(request, eligible, index + 1, needs, rules, board)
		board[shift].pop_back()
		if found: return true
	return _search(request, eligible, index + 1, needs, rules, board)

static func calculate() -> Dictionary:
	var by_day: Dictionary = {}
	for record in GameState.history:
		by_day[int(record.get("day", 0))] = record
	var total: int = 0
	var fulfilled: int = 0
	for request in REQUESTS:
		var possible: int = 0
		var met: int = 0
		for day in request["days"]:
			if not by_day.has(day): continue
			var record: Dictionary = by_day[day]
			if not _possible(request, record): continue
			possible += 1
			if _matches(request, record.get("board", {})): met += 1
		if possible > 0:
			total += 1
			# Multi-day request: majority of feasible days.
			if met * 2 >= possible: fulfilled += 1
	var exhausted_days: int = 0
	for record in by_day.values():
		var board: Dictionary = record.get("board", {})
		var before: Dictionary = record.get("condition_before", {})
		for id in board.get("POOL", []):
			if int(before.get(id, 100)) <= 0:
				exhausted_days += 1
				break
#	Final shift exhaustion also counts once.
	if by_day.has(14):
		var final_board: Dictionary = by_day[14].get("board", {})
		var final_exhausted := false
		for shift in Rules.SHIFTS:
			for id in final_board.get(shift, []):
				if GameState.condition_for(str(id)) <= 0: final_exhausted = true
		if final_exhausted: exhausted_days += 1
	var completed: int = 0
	for day in range(1, 15):
		if by_day.has(day): completed += 1
	var management: String = "EXCELLENT" if exhausted_days == 0 else ("GOOD" if exhausted_days <= 2 else ("NORMAL" if exhausted_days <= 4 else "LIMITED"))
	var record_ratio: float = float(GameState.investigation_count()) / maxf(1.0, float(GameState.INVESTIGATION_CASES.size()))
	return {
		"compliance": "SATISFACTORY" if completed == 14 else "INCOMPLETE",
		"satisfaction": grade(float(fulfilled) / float(total)) if total > 0 else "NOT ASSESSED",
		"management": management if completed == 14 else "NOT ASSESSED",
		"records": grade(clampf(record_ratio - 0.1 * GameState.disciplinary_marks, 0.0, 1.0)),
		"fulfilled": fulfilled, "total": total
	}
