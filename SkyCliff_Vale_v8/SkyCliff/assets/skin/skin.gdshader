shader_type spatial;
render_mode cull_disabled;

// Кожа героини/героя (SkyCliff v46).
// Albedo = атлас * skin_tint, и больше ничего: бежевая текстура пор
// в albedo НЕ участвует (только bump + roughness), иначе чёрная/синяя
// кожа становилась бы грязно-бежевой. skin_tint считается в Editor.gd
// как выбранный цвет / базовый 4a4468 без верхнего зажима, поэтому
// достижимы и чёрный (tint 0,0,0), и чистые жёлтый/зелёный/синий
// (tint до ~3.75 по каналу).
//
// Узоры: отдельная чёрно-белая маска. Основной источник — альфа-канал
// рисунка marks/marks_back (холст лица 512x512, цвет штриха в rgb,
// маска в a). Дополнительно можно назначить pattern_mask (ч/б текстура
// в UV атласа, по умолчанию чёрная = выключена). Если маски нет,
// fallback — smoothstep по яркости рисунка.

uniform sampler2D atlas_tex : source_color, filter_linear_mipmap;
// skin_tint — множитель, а не цвет: без source_color, иначе значения
// >1 (нужны для чистых жёлтого/зелёного) пересчитывались бы как sRGB.
uniform vec4 skin_tint = vec4(1.0);

// Рисунок по лицу из редактора (спереди/сзади отдельные холсты).
uniform sampler2D marks : filter_linear_mipmap;
uniform sampler2D marks_back : filter_linear_mipmap;
// Необязательная внешняя ч/б маска узоров в UV атласа.
uniform sampler2D pattern_mask : hint_default_black, filter_linear_mipmap;
uniform vec4 pattern_color : source_color = vec4(1.0, 0.92, 0.78, 1.0);
uniform float pattern_emission : hint_range(0.0, 4.0) = 1.18; // мягкое свечение магической кисти

// Поры: только bump (нормаль из высоты) и вариация roughness.
uniform sampler2D pores_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float pores_tiling : hint_range(1.0, 64.0) = 48.0;
uniform float bump_strength : hint_range(0.0, 1.0) = 0.04;

// Блёстки: заметный шиммер по коже, в маске узоров — в полную силу.
// Это допка к материалу кожи, в редакторе цвета для них нет.
uniform sampler2D sparkles_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float sparkles_tiling : hint_range(1.0, 64.0) = 18.0;
uniform float sparkles_strength : hint_range(0.0, 1.0) = 0.55;
uniform vec4 sparkles_color : source_color = vec4(1.0, 0.91, 0.72, 1.0);

uniform float base_roughness : hint_range(0.0, 1.0) = 0.58;
// Лёгкий жирный блеск: широкий мягкий блик, а не зеркальность.
// Сила отдельно крутится в инспекторе, 0 возвращает прежнюю матовость.
uniform float oil_sheen_strength : hint_range(0.0, 1.0) = 0.35;
uniform vec4 rim_color : source_color = vec4(1.0, 0.78, 0.52, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.24;
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;

varying float v_nz;

void vertex() {
	v_nz = NORMAL.z;
}

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void fragment() {
	vec4 base = texture(atlas_tex, UV);

	// --- Рисунок по лицу и маска узоров ---
	// Холст marks покрывает только лицо/плечи в атласе, как раньше.
	vec2 m_uv = (UV - vec2(0.110, 0.688)) / vec2(0.118, 0.104);
	vec4 paint = vec4(0.0);
	vec3 halo = vec3(0.0);
	if (m_uv.x >= 0.0 && m_uv.x <= 1.0 && m_uv.y >= 0.0 && m_uv.y <= 1.0) {
		if (v_nz >= 0.0) {
			paint = texture(marks, m_uv);
			halo = texture(marks, m_uv, 2.4).rgb;
		} else {
			paint = texture(marks_back, m_uv);
			halo = texture(marks_back, m_uv, 2.4).rgb;
		}
	}
	// Отдельная ч/б маска: альфа рисунка marks (кисть пишет a=1) плюс
	// необязательная внешняя pattern_mask. Яркость — только fallback,
	// если маски в этой точке нет (например, mip-кромка штриха, где
	// альфа уже ~0, а цвет ещё есть). По яркости атласа маску не
	// считаем: атлас плоский, светилась бы вся кожа целиком.
	float paint_luma = luma(paint.rgb);
	float marks_mask = paint.a;
	float ext_mask = texture(pattern_mask, UV).r;
	float bw_mask = max(marks_mask, ext_mask);
	float luma_fallback = smoothstep(0.08, 0.65, paint_luma);
	float pattern_mask_value = clamp(
		bw_mask > 0.001 ? bw_mask : luma_fallback, 0.0, 1.0);

	// --- Поры: высота -> нормаль, цвет пор в albedo не идёт ---
	vec2 pores_uv = UV * pores_tiling;
	// bias -1 и eps пошире: на обычном mip-уровне градиент пор
	// усредняется в ноль и bump пропадает (проверено рендером).
	float pore_h = luma(texture(pores_tex, pores_uv).rgb);
	float eps = 0.008;
	float hx = luma(texture(pores_tex, pores_uv + vec2(eps, 0.0)).rgb)
		- luma(texture(pores_tex, pores_uv - vec2(eps, 0.0)).rgb);
	float hy = luma(texture(pores_tex, pores_uv + vec2(0.0, eps)).rgb)
		- luma(texture(pores_tex, pores_uv - vec2(0.0, eps)).rgb);
	NORMAL_MAP = vec3(
		clamp(0.5 - hx * bump_strength * 10.0, 0.0, 1.0),
		clamp(0.5 + hy * bump_strength * 10.0, 0.0, 1.0),
		1.0);
	NORMAL_MAP_DEPTH = 1.0;

	// --- Блёстки ---
	// bias -3: звёздочки 1-2 px, на обычном mip они усредняются в фон
	vec3 sparkle_rgb = texture(sparkles_tex, UV * sparkles_tiling, -3.0).rgb;
	// фон текстуры ~0.10, ядра звёзд 0.3-0.9: порог выше фона,
	// иначе блёстки заливают маску ровным свечением (проверено рендером)
	float spark = smoothstep(0.11, 0.26, luma(sparkle_rgb));
	float phase = fract(sin(dot(floor(UV * sparkles_tiling * 64.0), vec2(12.9898, 78.233))) * 43758.5453);
	float twinkle = 0.65 + 0.35 * sin(TIME * 2.2 + phase * 6.2831);
	// Полная сила в маске узоров, вне её — заметный шиммер (35%),
	// иначе блёсток на коже почти не видно.
	float sparkle_gate = 0.35 + 0.65 * pattern_mask_value;
	vec3 sparkle_emission = sparkles_color.rgb * spark * sparkles_strength
		* sparkle_gate * twinkle;

	// --- Rim ---
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	vec3 rim_emission = rim_color.rgb * fresnel * rim_strength;

	// --- Итог ---
	ALBEDO = base.rgb * skin_tint.rgb;
	// Жирный блеск пятнами очень низкой частоты: та же карта пор, но
	// сильно размытая масштабом, поэтому блик живой и неоднородный,
	// а не ровный пластиковый глянец по всей коже.
	float oil_patch = luma(texture(pores_tex, UV * 5.0, 3.0).rgb);
	float oil_amount = oil_sheen_strength
		* clamp(0.82 + (oil_patch - 0.63) * 0.55, 0.72, 1.08);
	// Поры чуть меняют шероховатость: тёмные углубления матовей.
	// Масло дополнительно сглаживает поверхность совсем немного.
	ROUGHNESS = clamp(base_roughness + (0.63 - pore_h) * 0.04
		- oil_amount * 0.14
		- spark * pattern_mask_value * 0.20, 0.30, 1.0);
	SPECULAR = clamp(0.25 + oil_amount * 0.72, 0.0, 1.0);
	EMISSION = paint.rgb * marks_mask * pattern_emission
		+ pattern_color.rgb * ext_mask * pattern_emission
		+ halo * pattern_emission * 0.38
		+ sparkle_emission
		+ rim_emission;
}
