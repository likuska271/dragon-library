shader_type spatial;
render_mode cull_disabled;
// v57: папоротник с физикой, как травка в начале (Grass.gdshader):
// в покое вайи немножко колышутся от ветра, а когда рядом бежишь —
// отгибаются от персонажа и пружинят. Текстура+альфа-маска — fern.png,
// vertex color — градиент-тинт основание->кончик.
uniform sampler2D fern_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 walker = vec3(0.0, -100.0, 0.0); // позиция персонажа, мир
uniform float walker_speed = 0.0; // скорость персонажа, м/с
uniform float wind_strength : hint_range(0.0, 1.5) = 0.7;

varying vec4 vc;

void vertex() {
	vc = COLOR;
	float u = 1.0 - UV.y; // 0 основание вайи, 1 кончик
	float bend = u * u; // гнётся в основном верхняя часть
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	// ветер: лёгкое колыхание, фаза от места куста, порывы волной
	float phase = dot(w.xz, vec2(1.23, 0.64));
	float gust = 0.56 + 0.44 * sin(phase * 0.52 - TIME * 1.52);
	float wave = 0.32 + 0.52 * sin(phase - TIME * 2.7)
		+ 0.16 * sin(dot(w.xz, vec2(-3.1, 4.7)) - TIME * 4.4);
	vec2 shift = vec2(0.10, 0.045) * wave * gust * wind_strength;
	// персонаж рядом: вайи отгибаются от него, тем сильнее, чем ближе
	// и чем быстрее бежит; пружинное дрожание при касании
	vec2 away = w.xz - walker.xz;
	float dist = length(away);
	float brush = (1.0 - smoothstep(0.15, 1.15, dist))
		* (1.0 - smoothstep(0.3, 1.4, abs(walker.y - w.y)));
	float speed_w = clamp(walker_speed / 5.7, 0.0, 1.0);
	float push = brush * (0.22 + 0.55 * speed_w);
	float spring = sin(TIME * 9.0 + phase * 3.0) * brush * (0.05 + 0.10 * speed_w);
	shift += away / max(dist, 0.03) * (push + spring);
	vec3 world_shift = vec3(shift.x, -min(0.30, dot(shift, shift) * 0.55), shift.y);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(world_shift * bend, 0.0)).xyz;
}

void fragment() {
	vec4 tex = texture(fern_tex, UV);
	ALBEDO = tex.rgb * vc.rgb * vec3(0.78, 0.90, 0.72);
	ALPHA = tex.a * vc.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.16, 0.28, 0.10);
}
