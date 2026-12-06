shader_type canvas_item;
uniform vec4 ink : source_color = vec4(1.0);
void fragment() {
	COLOR = vec4(ink.rgb, ink.a * texture(TEXTURE, UV).a);
}
