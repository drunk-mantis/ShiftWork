shader_type canvas_item;
render_mode unshaded, blend_mix;

// Keep subtle: these are transparent bands OVER the UI, not a blur/distortion.
// Change strength in scenes/crt_overlay.tscn; 0 = invisible.
uniform float strength : hint_range(0.0, 0.16, 0.005) = 0.045;
uniform vec4 line_color : source_color = vec4(0.08, 0.13, 0.20, 1.0);

void fragment() {
    float row = mod(floor(FRAGCOORD.y), 4.0);
    float stripe = step(3.0, row);
    COLOR = vec4(line_color.rgb, strength * stripe);
}
