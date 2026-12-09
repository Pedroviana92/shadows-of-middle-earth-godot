shader_type canvas_item;

uniform float sway_speed : hint_range(0.5, 4.0) = 1.65;
uniform float sway_amount : hint_range(0.0, 14.0) = 4.5;
uniform float phase_offset = 0.0;

void vertex() {
	// Sway canopy top gently while keeping tree trunk rooted at base (UV.y == 1.0)
	float crown_mask = clamp(1.0 - UV.y, 0.0, 1.0);
	VERTEX.x += sin(TIME * sway_speed + phase_offset + VERTEX.y * 0.02) * sway_amount * crown_mask * crown_mask;
}
