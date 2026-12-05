shader_type canvas_item;

// Pixel coordinates in the two original neighborhood decoration sheets.
uniform bool landscape = false;

bool inside_box(vec2 pixel, vec2 corner, vec2 size) {
	return all(greaterThanEqual(pixel, corner)) && all(lessThan(pixel, corner + size));
}

void fragment() {
	vec2 pixel = floor(UV / TEXTURE_PIXEL_SIZE);
	bool hidden;
	if (landscape) {
		hidden = inside_box(pixel, vec2(182, 162), vec2(20, 22))
			|| inside_box(pixel, vec2(351, 164), vec2(22, 22))
			|| inside_box(pixel, vec2(529, 165), vec2(20, 22))
			|| inside_box(pixel, vec2(218, 275), vec2(20, 22))
			|| inside_box(pixel, vec2(402, 269), vec2(22, 22));
	} else {
		hidden = inside_box(pixel, vec2(93, 110), vec2(20, 22))
			|| inside_box(pixel, vec2(186, 218), vec2(22, 22))
			|| inside_box(pixel, vec2(109, 305), vec2(20, 22));
		// The first cat overlaps the last fence post. Continue the post below its tip.
		if (inside_box(pixel, vec2(94, 110), vec2(5, 7))) {
			COLOR = texture(TEXTURE, vec2(pixel.x + 0.5, 106.5) * TEXTURE_PIXEL_SIZE);
			hidden = false;
		}
	}
	if (hidden) {
		discard;
	}
}
