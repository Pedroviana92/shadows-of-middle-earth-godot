shader_type canvas_item;

uniform vec4 deep_color : source_color = vec4(0.05, 0.16, 0.28, 0.95);
uniform vec4 shimmer_color : source_color = vec4(0.49, 0.86, 1.0, 1.0);
uniform vec4 star_color : source_color = vec4(0.99, 0.90, 0.45, 1.0);
uniform float speed : hint_range(0.2, 4.0) = 1.2;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float dist = length(p);
	if (dist > 1.0) {
		discard;
	}
	float t = TIME * speed;
	float ripple1 = sin(dist * 18.0 - t * 2.6) * 0.5 + 0.5;
	float ripple2 = sin(p.x * 11.0 + p.y * 9.0 + t * 1.8) * 0.5 + 0.5;
	float caustic = pow(ripple1 * ripple2, 2.0);
	float rim = smoothstep(0.78, 0.98, dist);
	vec3 col = mix(deep_color.rgb, shimmer_color.rgb, caustic * 0.65 + (1.0 - dist) * 0.22);
	col = mix(col, star_color.rgb, rim * 0.72);
	// Twinkling reflected stars inside Galadriel's Mirror
	float star = step(0.988, fract(sin(dot(floor(UV * 26.0), vec2(12.9898, 78.233))) * 43758.5453));
	col += star_color.rgb * star * (0.5 + 0.5 * sin(t * 3.5 + p.x * 12.0));
	float alpha = smoothstep(1.0, 0.92, dist);
	COLOR = vec4(col, alpha * 0.96);
}
