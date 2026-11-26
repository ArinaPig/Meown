shader_type canvas_item;

uniform vec2 sample_step = vec2(0.03125);

void fragment() {
	vec2 sample_uv = (floor(UV / sample_step) + 0.5) * sample_step;
	sample_uv = min(sample_uv, vec2(1.0) - TEXTURE_PIXEL_SIZE * 0.5);
	COLOR = texture(TEXTURE, sample_uv);
}
