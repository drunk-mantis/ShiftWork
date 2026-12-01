extends RefCounted
## All dates refer to the day the roster is prepared, not duty day.
const SHIFTS := ["DAY", "NIGHT", "GRAVEYARD"]
const DEMANDS := [
	[1,1,1],[2,1,1],[1,2,1],[2,1,2],
	[1,2,2],[2,2,2],[2,1,2],[2,2,2],
	[2,2,2],[2,2,2],[2,1,2],[2,1,1],[1,2,1],[2,1,2]]
const SOLO_COST := 5
const DIRECTIVES := {
	1: [{"type":"required", "a":"Vincent G.", "shift":"DAY", "text":"Vincent G. must work DAY."}],
	2: [{"type":"required", "a":"Henri G.", "shift":"GRAVEYARD", "text":"Henri G. must work GRAVEYARD."}],
	3: [{"type":"forbidden", "a":"Aston M.", "shift":"GRAVEYARD", "text":"Aston M. must not work GRAVEYARD."}],
	4: [{"type":"duty", "a":"Luciano D.", "text":"Luciano D. must be assigned to duty."}],
	5: [{"type":"separate", "a":"Vincent G.", "b":"Henri G.", "text":"Vincent G. and Henri G. must work separate shifts if assigned."}],
	6: [{"type":"partner", "a":"Min-Jun C.", "text":"Min-Jun C. must not work alone."}],
	8: [{"type":"separate", "a":"Vincent G.", "b":"Henri G.", "text":"Vincent G. and Henri G. must work separate shifts if assigned."}],
	9: [{"type":"partner", "a":"Adeline W.", "text":"Adeline W. must not work alone."}],
	10: [{"type":"either", "a":"Vincent G.", "b":"Henri G.", "shift":"GRAVEYARD", "text":"Vincent G. or Henri G. must cover GRAVEYARD."}],
	11: [{"type":"physical", "shift":"GRAVEYARD", "text":"GRAVEYARD requires at least two personnel."}],
	12: [{"type":"forbidden", "a":"Vita S.", "shift":"GRAVEYARD", "text":"Vita S. must not work GRAVEYARD."}],
	13: [{"type": "forbidden", "a": "Vincent G.", "shift": "DAY", "text": "Vincent G. must not work DAY."},{"type": "partner", "a": "Aston M.", "text": "If Aston works, another employee must share his shift."}],
	14: [{"type": "forbidden", "a": "Henri G.", "shift": "DAY", "text": "Henri G. must not work DAY."},{"type": "separate", "a": "Vincent G.", "b": "Min-Jun C.", "text": "Vincent G. and Min-Jun C. must work separate shifts."}]
}

static func applicable(day: int, eligible: Array) -> Array:
	var result: Array = []
	for rule in DIRECTIVES.get(day, []):
		var a: String = str(rule.get("a", ""))
		var b: String = str(rule.get("b", ""))
		if str(rule["type"]) == "either":
			if not eligible.has(a) and not eligible.has(b):
				continue
		elif not a.is_empty() and not eligible.has(a):
			continue
		elif not b.is_empty() and not eligible.has(b):
			continue
		result.append(rule)
	return result

static func shift_of(roster: Dictionary, id: String) -> String:
	for shift in SHIFTS:
		if roster.get(shift, []).has(id):
			return shift
	return "OFF"

static func met(rule: Dictionary, roster: Dictionary) -> bool:
	var a: String = shift_of(roster, str(rule.get("a", "")))
	var b: String = shift_of(roster, str(rule.get("b", "")))
	var shift: String = str(rule.get("shift", ""))
	match str(rule["type"]):
		"required": return a == shift
		"forbidden": return a != shift
		"duty": return a != "OFF"
		"separate": return a == "OFF" or b == "OFF" or a != b
		"partner": return a == "OFF" or roster.get(a, []).size() >= 2
		"either": return a == shift or b == shift
		"physical": return roster.get(shift, []).size() >= 2
	return false

static func units(staff: Array) -> int:
	var total: int = 0
	for id in staff:
		total += 2 if id == "Luciano D." else 1
	return total

static func valid(roster: Dictionary, eligible: Array, needs: Array, rules: Array) -> bool:
	var seen: Array = []
	for i in range(SHIFTS.size()):
		var staff: Array = roster.get(SHIFTS[i], [])
		if units(staff) < int(needs[i]):
			return false
		if staff.has("Vita S.") and staff.size() < 2:
			return false
		for id in staff:
			if not eligible.has(id) or seen.has(id):
				return false
			seen.append(id)
	for rule in rules:
		if not met(rule, roster):
			return false
	return true

static func exists(eligible: Array, needs: Array, rules: Array) -> bool:
	return _search(0, eligible, needs, rules, {"DAY":[],"NIGHT":[],"GRAVEYARD":[]})

static func _search(index: int, eligible: Array, needs: Array, rules: Array, roster: Dictionary) -> bool:
	if index == eligible.size():
		return valid(roster, eligible, needs, rules)
	var id: String = str(eligible[index])
	for shift in SHIFTS:
		roster[shift].append(id)
		var found: bool = _search(index + 1, eligible, needs, rules, roster)
		roster[shift].pop_back()
		if found:
			return true
	return _search(index + 1, eligible, needs, rules, roster)
