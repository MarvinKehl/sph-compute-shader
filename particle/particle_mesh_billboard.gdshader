shader_type spatial;
render_mode cull_disabled;

uniform sampler2D alpha_texture : hint_default_white;

void vertex() {
}

void fragment() {
	vec4 alpha_tex = texture(alpha_texture, UV);
	ALBEDO = COLOR.rgb*(1.-UV.y);
	ALPHA = alpha_tex.a*COLOR.a;
}

//void light() {
	// Called for every pixel for every light affecting the material.
	// Uncomment to replace the default light processing function with this one.
//}
