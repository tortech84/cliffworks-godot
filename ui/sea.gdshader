shader_type canvas_item;
// Su çizgisinin altını hafifçe dalgalandırır, üstündeki taşlar kımıldamaz.
void fragment() {
	float below = smoothstep(0.17, 0.24, UV.y);
	vec2 w = vec2(sin(UV.y * 60.0 + TIME * 1.3) + sin(UV.x * 31.0 - TIME * 0.9),
			sin(UV.x * 42.0 + TIME * 1.1) + sin(UV.y * 47.0 + TIME * 0.7));
	vec4 c = texture(TEXTURE, UV + w * vec2(0.0011, 0.0022) * below);
	float glint = pow(max(0.0, sin(UV.x * 90.0 + w.y * 1.5 + TIME * 0.6) * sin(UV.y * 130.0 - TIME * 0.8 + w.x)), 14.0);
	c.rgb += vec3(0.5) * glint * below;
	COLOR = c;
}
