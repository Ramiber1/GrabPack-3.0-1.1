shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform vec2 blur_dir = vec2(0.0, 0.0);
uniform float max_blur = 0.004; // limite máximo dentro do shader
uniform int samples = 8;

void fragment() {
	vec2 clamped_dir = blur_dir;
	float dir_len = length(clamped_dir);
	if (dir_len > max_blur && dir_len > 0.00001) {
		clamped_dir = clamped_dir * (max_blur / dir_len);
	}

	vec4 color = texture(screen_texture, SCREEN_UV);
	if (length(clamped_dir) > 0.0001 && samples > 1) {
		vec4 accum = vec4(0.0);
		for (int i = 0; i < samples; i++) {
			float t = float(i) / float(samples - 1) - 0.5;
			vec2 offset = clamped_dir * t;
			accum += texture(screen_texture, clamp(SCREEN_UV + offset, vec2(0.001), vec2(0.999)));
		}
		color = accum / float(samples);
	}
	COLOR = color;
}