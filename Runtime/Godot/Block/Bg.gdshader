shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D from_image : source_color, filter_linear, repeat_disable;
uniform sampler2D to_image : source_color, filter_linear, repeat_disable;
uniform sampler2D mask_image : filter_linear, repeat_disable;
uniform bool has_from = false;
uniform bool has_to = false;
uniform bool has_mask = false;
uniform bool mask_uses_alpha = false;
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float softness : hint_range(0.001, 0.5) = 0.05;

void fragment() {
	vec4 old_color = has_from ? texture(from_image, UV) : vec4(0.0);
	vec4 new_color = has_to ? texture(to_image, UV) : vec4(0.0);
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
		vec4(new_color.rgb * new_color.a, new_color.a), amount);
}
