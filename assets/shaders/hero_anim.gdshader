shader_type canvas_item;

// Animated 2D Hero / Character Shader:
// Drives real walking/running leg stride shear, cloak flutter, idle breathing,
// attack recoil, white hit-flash, elemental rim glow, and One Ring Unseen World transparency!

uniform float move_speed : hint_range(0.0, 1.5) = 0.0;
uniform float walk_phase = 0.0;
uniform float attack_punch : hint_range(0.0, 1.0) = 0.0;
uniform float facing_sign = 1.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.96, 0.80, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(0.49, 0.83, 0.99, 1.0);
uniform float ring_alpha : hint_range(0.15, 1.0) = 1.0;

void vertex() {
	float stride = sin(walk_phase);
	float bounce = abs(stride);

	// 1. Idle rhythmic chest breathing (upper torso subtle expand)
	float torso_mask = smoothstep(0.75, 0.35, UV.y) * smoothstep(0.08, 0.28, UV.y);
	float breath = sin(TIME * 3.4) * 1.6 * (1.0 - move_speed * 0.5);
	VERTEX.y -= breath * torso_mask;
	VERTEX.x += (UV.x - 0.5) * breath * 1.4 * torso_mask;

	// 2. Running / Walking dynamic leg-stride & athletic torso lean!
	if (move_speed > 0.02) {
		float leg_mask = smoothstep(0.54, 0.96, UV.y);
		float left_right = (UV.x - 0.5) * 2.0;
		// Alternating foot-lift & horizontal stride pump on lower body
		VERTEX.x += stride * 13.5 * move_speed * leg_mask;
		VERTEX.y -= max(0.0, stride * left_right) * 11.0 * move_speed * leg_mask;

		// Dynamic upper-body forward athletic lean + vertical run bounce
		float upper_mask = smoothstep(0.65, 0.15, UV.y);
		VERTEX.x += facing_sign * 7.5 * move_speed * upper_mask;
		VERTEX.y -= bounce * 9.5 * move_speed;

		// Cloak / cape trailing flutter on outer silhouette edges
		float cloak_mask = smoothstep(0.22, 0.78, UV.y) * smoothstep(0.18, 0.48, abs(UV.x - 0.5));
		VERTEX.x -= facing_sign * (5.0 + sin(TIME * 14.0 + UV.y * 8.0) * 4.5) * move_speed * cloak_mask;
	}

	// 3. Crisp attack lunge forward on upper body
	if (attack_punch > 0.01) {
		float upper = smoothstep(0.7, 0.18, UV.y);
		VERTEX.x += facing_sign * attack_punch * 18.0 * upper;
		VERTEX.y -= attack_punch * 4.5 * upper;
	}
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 rgb = mix(tex.rgb, flash_color.rgb, flash_amount);
	if (rim_strength > 0.01 && tex.a > 0.1) {
		float edge = 1.0 - smoothstep(0.18, 0.85, tex.a);
		rgb = mix(rgb, rim_color.rgb, rim_strength * (0.32 + edge * 0.68));
	}
	COLOR = vec4(rgb, tex.a * ring_alpha) * COLOR;
}
