shader_type spatial;

uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 cloth_color : source_color = vec4(0.38, 0.12, 0.17, 1.0);

void fragment() {
	vec2 from_center = UV - vec2(0.5);
	float lit_area = 1.0 - smoothstep(0.10, 0.37, length(from_center * vec2(0.90, 1.16)));
	float grain = texture(weave, UV * 6.0).r;
	float folds = sin(from_center.x * 53.0 + sin(from_center.y * 17.0) * 0.85 + from_center.y * 39.0);
	float shadow_depth = smoothstep(0.105, 0.153, max(abs(from_center.x), abs(from_center.y)));
	float brightness = (0.19 + lit_area * 0.62 + folds * 0.027) * mix(0.68, 1.0, shadow_depth);
	ALBEDO = cloth_color.rgb * brightness * mix(0.76, 1.14, grain);
	ROUGHNESS = 0.92;
	SPECULAR = 0.18;
}
