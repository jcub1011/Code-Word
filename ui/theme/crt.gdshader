// Subtle CRT overlay: translucent horizontal scanlines + green-tinted vignette. Drawn on a
// full-rect ColorRect on top of the UI (mouse_filter = IGNORE), so it never blocks input and
// keeps text crisp (low amplitude).
shader_type canvas_item;

uniform float scan_strength : hint_range(0.0, 0.2) = 0.06;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	float scan = step(0.5, fract(UV.y * 320.0)) * scan_strength;
	float vig = smoothstep(0.45, 1.0, distance(UV, vec2(0.5, 0.5))) * vignette_strength;
	COLOR = vec4(0.0, 0.03, 0.0, scan + vig);
}
