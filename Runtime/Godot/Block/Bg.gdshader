shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D from_image : source_color, filter_linear, repeat_disable;
uniform sampler2D to_image : source_color, filter_linear, repeat_disable;
uniform sampler2D mask_image : filter_linear, repeat_disable;
uniform vec2 from_shown = vec2(1.0);
uniform vec2 to_shown = vec2(1.0);
// What a cover shows beside its picture. Transparent for the Bg of a Block.
uniform vec4 ground : source_color = vec4(0.0);
uniform bool has_from = false;
uniform bool has_to = false;
uniform bool has_mask = false;
uniform bool mask_uses_alpha = false;
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float softness : hint_range(0.001, 0.5) = 0.05;

vec4 picture(sampler2D image, vec2 uv, vec2 shown) {
	vec2 at = (uv - 0.5) * shown + 0.5;
	// Beyond a picture which is shown whole.
	if (any(lessThan(at, vec2(0.0))) || any(greaterThan(at, vec2(1.0)))) { return vec4(0.0); }
	return texture(image, at);
}

void fragment() {
	vec4 old_color = has_from ? picture(from_image, UV, from_shown) : vec4(0.0);
	vec4 new_color = has_to ? picture(to_image, UV, to_shown) : vec4(0.0);
	float amount = progress;
	if (has_mask) {
		vec4 mask_color = texture(mask_image, UV);
		float value = mask_uses_alpha ? mask_color.a : dot(mask_color.rgb, vec3(0.299, 0.587, 0.114));
		float threshold = mix(-softness, 1.0 + softness, progress);
		amount = smoothstep(value - softness, value + softness, threshold);
	}
	if (progress <= 0.0) { amount = 0.0; }
	if (progress >= 1.0) { amount = 1.0; }
	COLOR = mix(vec4(old_color.rgb * old_color.a, old_color.a),
		vec4(new_color.rgb * new_color.a, new_color.a) + vec4(ground.rgb, 1.0) * ground.a * (1.0 - new_color.a), amount);
}
