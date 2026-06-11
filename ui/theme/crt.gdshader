// CRT overlay: translucent scanlines + a green-tinted vignette + a slow rolling band, drawn on a
// full-rect ColorRect on top of the UI (mouse_filter = IGNORE) so it never blocks input and keeps
// text legible (low amplitude). When `informant_dread` is raised, a red "heartbeat" vignette pulses
// over everything — the informant's dread state from the original .ctc-screen--dread.
shader_type canvas_item;

uniform float scan_strength : hint_range(0.0, 0.3) = 0.10;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.45;
uniform float informant_dread : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// Tight horizontal scanlines + a faint slow-rolling band for the CRT feel.
	float scan = step(0.5, fract(UV.y * 340.0)) * scan_strength;
	float roll = smoothstep(0.0, 0.04, fract(UV.y * 1.5 - TIME * 0.05)) * 0.02;

	float d = distance(UV, vec2(0.5, 0.5));
	float vig = smoothstep(0.4, 1.0, d) * vignette_strength;

	vec3 tint = vec3(0.0, 0.03, 0.0);   // subtle green darkening
	float a = scan + vig + roll;

	if (informant_dread > 0.001) {
		float beat = 0.5 + 0.5 * sin(TIME * 3.5);   // ~0.55s heartbeat
		float redvig = smoothstep(0.2, 1.0, d) * (0.30 + 0.45 * beat) * informant_dread;
		tint = mix(tint, vec3(0.30, 0.0, 0.0), clamp(redvig, 0.0, 1.0));
		a += redvig;
	}

	COLOR = vec4(tint, clamp(a, 0.0, 0.95));
}
