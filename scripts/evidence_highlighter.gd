extends RefCounted
## Visual-only highlighting of individually flagged ranges in Activity Records & Mail
## Source text remains unmodified. Evidence IDs, day and report delivery remain in GameState
## The [bgcolor] tags and escaped [lb] do not count as selected characters

const YELLOW := "#E5D899"
const INK := "#273342"

static func escape_text(value: String) -> String:
    # [o] [x] [ ] and other source brackets must remain visible as literal text.
    return value.replace("[", "[lb]")

static func render(source_text: String, kind: String, source_id: String) -> String:
    var spans: Array[Dictionary] = []
    for evidence in GameState.flagged_evidence:
        if str(evidence.get("kind", "")) != kind or str(evidence.get("source_id", "")) != source_id:
            continue
        var excerpt: String = str(evidence.get("excerpt", ""))
        if excerpt.is_empty():
            continue
        # Old flags are supported as a fallback. A full-message flag remains a
        # discreet button state rather than flooding the entire card with yellow.
        if kind == "mail" and excerpt.begins_with("From: "):
            continue
        var start: int = int(evidence.get("anchor_start", -1))
        if start < 0 or start + excerpt.length() > source_text.length() or source_text.substr(start, excerpt.length()) != excerpt:
            start = source_text.find(excerpt)
        if start < 0:
            continue
        spans.append({"start":start, "end":start + excerpt.length()})
    if spans.is_empty():
        return escape_text(source_text)
    spans.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        return int(a["start"]) < int(b["start"])
    )
#   Visually combine touching/overlapping ranges. Individual saved flags
#   remain separate and can still be removed independently.
    var merged: Array[Dictionary] = []
    for current in spans:
        if merged.is_empty() or int(current["start"]) > int(merged.back()["end"]):
            merged.append(current.duplicate())
        else:
            var last: Dictionary = merged.back()
            last["end"] = maxi(int(last["end"]), int(current["end"]))
            merged[merged.size()-1] = last
    var cursor: int = 0
    var result: String = ""
    for span in merged:
        var begin: int = int(span["start"])
        var finish: int = int(span["end"])
        result += escape_text(source_text.substr(cursor, begin - cursor))
        result += "[bgcolor=" + YELLOW + "][color=" + INK + "]"
        result += escape_text(source_text.substr(begin, finish - begin))
        result += "[/color][/bgcolor]"
        cursor = finish
    result += escape_text(source_text.substr(cursor))
    return result

static func selected_span(label: RichTextLabel, plain_text: String) -> Dictionary:
    var excerpt: String = label.get_selected_text()
    if excerpt.strip_edges().is_empty():
        return {}
    var start: int = label.get_selection_from()
    if start < 0 or start + excerpt.length() > plain_text.length() or plain_text.substr(start, excerpt.length()) != excerpt:
#   A fallback for versions where the selection offset of an embedded
        start = plain_text.find(excerpt)
    if start < 0:
        return {}
#   strip
    var clean: String = excerpt.strip_edges()
    var local_index: int = excerpt.find(clean)
    start += maxi(0, local_index)
    if start + clean.length() > plain_text.length():
        return {}
    return {"start":start, "quote":clean}
