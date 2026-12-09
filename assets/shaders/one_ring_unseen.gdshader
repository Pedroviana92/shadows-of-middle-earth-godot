shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	float dist = length(uv - vec2(0.5));
	float vig = smoothstep(0.28, 0.78, dist);
	float streak = sin(uv.y * 42.0 + TIME * 5.0 + sin(uv.x * 14.0)) * 0.5 + 0.5;
	vec3 unseen_tint = mix(vec3(0.08, 0.14, 0.26), vec3(0.95, 0.78, 0.28), streak * 0.25);
	COLOR = vec4(unseen_tint, vig * intensity * 0.65);
}
