extends RefCounted

const INK := Color("#243449")
const MUTED := Color("#63768e")
const PALE := Color("#eef2f9")
const PANEL := Color("#d9e3ef")
const EDGE := Color("#728aa9")
const BAR := Color("#3158cf")
const DEEP := Color("#24439e")
const MINT := Color("#9ed6e9")
const ALERT := Color("#ec4966")
const WARNING := Color("#f1cb69")
const DISABLED := Color("#aab5c3")
const WHITE := Color("#ffffff")

static func frame(bg: Color, edge: Color, thickness: int = 1) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = bg
    box.border_color = edge
    box.set_border_width_all(thickness)
    box.set_corner_radius_all(0)  # Sharp corners on every window, card and button made by Retro.frame()
    return box

static func retro_button(label_text: String, min_size: Vector2 = Vector2.ZERO) -> Button:
    var b := Button.new()
    b.text = label_text
    b.custom_minimum_size = min_size
    b.add_theme_stylebox_override("normal", frame(Color("#d6e3f3"), EDGE, 2))
    b.add_theme_stylebox_override("hover", frame(Color("#ffffff"), DEEP, 2))
    b.add_theme_stylebox_override("pressed", frame(Color("#a9c4e8"), DEEP, 2))
    b.add_theme_stylebox_override("disabled", frame(Color("#c0c7d3"), EDGE, 1))
    b.add_theme_stylebox_override("focus", frame(Color.TRANSPARENT, DEEP, 1))
    b.add_theme_color_override("font_color", INK)
    b.add_theme_color_override("font_hover_color", INK)
    b.add_theme_color_override("font_pressed_color", INK)
    b.add_theme_color_override("font_disabled_color", MUTED)
    b.add_theme_font_size_override("font_size", 13)
    b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    return b

static func label(text_value: String, size_px: int = 14, ink: Color = INK) -> Label:
    var lbl := Label.new()
    lbl.text = text_value
    lbl.add_theme_font_size_override("font_size", size_px)
    lbl.add_theme_color_override("font_color", ink)
    return lbl

static func panel(bg: Color = PALE) -> PanelContainer:
    var p := PanelContainer.new()
    p.add_theme_stylebox_override("panel", frame(bg, EDGE))
    return p

static func margins(parent: Node, amount: int = 8) -> MarginContainer:
    var m := MarginContainer.new()
    m.mouse_filter = Control.MOUSE_FILTER_IGNORE
    m.add_theme_constant_override("margin_left", amount)
    m.add_theme_constant_override("margin_right", amount)
    m.add_theme_constant_override("margin_top", amount)
    m.add_theme_constant_override("margin_bottom", amount)
    parent.add_child(m)
    return m

static func clear(node: Node) -> void:
    for child in node.get_children():
        node.remove_child(child)
        child.queue_free()
