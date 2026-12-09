shader_type canvas_item;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.96, 0.78, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(0.49, 0.83, 0.99, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 rgb = mix(tex.rgb, flash_color.rgb, flash_amount);
	if (rim_strength > 0.01 && tex.a > 0.1) {
		float edge = 1.0 - smoothstep(0.15, 0.85, tex.a);
		rgb = mix(rgb, rim_color.rgb, rim_strength * (0.35 + edge * 0.65));
	}
	COLOR = vec4(rgb, tex.a) * COLOR;
}
