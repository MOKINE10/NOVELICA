shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

varying vec4 output_modulate;

void vertex() {
	output_modulate = COLOR;
}

void fragment() {
	// Transparent SubViewports contain premultiplied RGB. Fade both RGB and alpha.
	vec4 composite = texture(TEXTURE, UV);
	COLOR = vec4(composite.rgb * output_modulate.rgb * output_modulate.a,
		composite.a * output_modulate.a);
}
