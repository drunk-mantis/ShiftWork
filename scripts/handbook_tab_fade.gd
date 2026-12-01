extends TabContainer
## Subtle right-edge fade for an overflowing Handbook tab bar.
## Attach only to the TabContainer, not to the Handbook root.

const FADE_WIDTH := 66.0
const ARROW_SPACE := 43.0
const FADE_COLOR := Color(0.968, 0.980, 1.0)

var _tab_bar: TabBar
var _right_fade: TextureRect

func _ready() -> void:
    _tab_bar = get_tab_bar()

    var gradient := Gradient.new()
    gradient.set_color(0, Color(FADE_COLOR.r, FADE_COLOR.g, FADE_COLOR.b, 0.0))
    gradient.set_color(1, Color(FADE_COLOR.r, FADE_COLOR.g, FADE_COLOR.b, 0.56))
    gradient.add_point(0.58, Color(FADE_COLOR.r, FADE_COLOR.g, FADE_COLOR.b, 0.11))

    var fade_texture := GradientTexture2D.new()
    fade_texture.gradient = gradient
    fade_texture.width = 128
    fade_texture.height = 4
    fade_texture.fill_from = Vector2(0.0, 0.5)
    fade_texture.fill_to = Vector2(1.0, 0.5)

    _right_fade = TextureRect.new()
    _right_fade.name = "RightTabFade"
    _right_fade.texture = fade_texture
    _right_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _right_fade.stretch_mode = TextureRect.STRETCH_SCALE
    _right_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _right_fade.z_index = 4
    _tab_bar.add_child(_right_fade)

    # Cover only the right edge of the tabs. Keep the scroll arrows clear.
    _right_fade.anchor_left = 1.0
    _right_fade.anchor_right = 1.0
    _right_fade.anchor_top = 0.0
    _right_fade.anchor_bottom = 1.0
    _right_fade.offset_left = -ARROW_SPACE - FADE_WIDTH
    _right_fade.offset_right = -ARROW_SPACE
    _right_fade.offset_top = 1.0
    _right_fade.offset_bottom = -1.0
    _right_fade.visible = false

func _process(_delta: float) -> void:
    # No gradient if all tabs fit in the available width.
    if _tab_bar != null and _right_fade != null:
        _right_fade.visible = _tab_bar.get_offset_buttons_visible()
