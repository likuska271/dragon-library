shader_type sky;
// Небо: градиент Dusk.jpg (v57: статичные облака из панорамы убраны,
 // остался чистый градиент) + живые процедурные облака + тела цикла.
uniform sampler2D dusk : source_color, filter_linear, repeat_enable;
uniform vec3 sun_dir = vec3(-0.52, 0.31, -0.795);
uniform float sun_strength = 1.0;
uniform vec3 sky_tint : source_color = vec3(1.0);
uniform vec2 cloud_offset = vec2(0.0);
uniform vec3 cloud_tint : source_color = vec3(1.0, 0.945, 0.863);
uniform float cloud_alpha = 0.0;
uniform vec3 moon_dir = vec3(0.4, 0.5, 0.6);
uniform float moon_alpha = 0.0;
uniform vec3 planet_dir = vec3(0.5, -0.6, 0.62);
uniform float planet_alpha = 0.0;
uniform vec3 planet_light_dir = vec3(-0.52, 0.31, -0.795);
uniform float eclipse = 0.0; // планета перекрывает солнце: тёмный диск + корона

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.13 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec2 uv = vec2(0.5 + atan(d.x, -d.z) / 6.2831853, (1.5707963 - asin(clamp(d.y, -1.0, 1.0))) / 2.0908);
	vec3 c = texture(dusk, vec2(uv.x, clamp(uv.y, 0.001, 0.999))).rgb;
	// v54: запечённое солнце и его свечение убраны из самой панорамы
	// Dusk.jpg. Раньше диск уже двигался по sun_dir, а широкое
	// свечение оставалось на старом месте в картинке, и они
	// расходились. Теперь диск и свечение рисуются здесь из одного
	// и того же l — расстояния до sun_dir, поэтому glow всегда
	// ровно вокруг диска, куда бы солнце ни ушло, и гаснет вместе
	// с ним под горизонтом (DayCycle.sun_strength).
	c *= sky_tint;
	// v57: живые облака по гайдам (Godot sky shader, fbm + domain
	// warping): два слоя с параллаксом — нижние кучевые и высокие
	// перистые, дрейф cloud_offset заметно виден, форма плывёт и
	// меняется от warp, серебристая кромка к солнцу. Статичных
	// облаков в панораме больше нет. Рисуются до солнца/планеты,
	// чтобы свечение и корона затмения были поверх облаков.
	if (cloud_alpha > 0.001 && d.y > -0.02) {
		vec2 proj = d.xz / (abs(d.y) + 0.22);
		float horizon_fade = smoothstep(-0.02, 0.15, d.y);
		// нижний слой: кучевые, domain-warped fbm
		vec2 cp = proj * 1.15 + cloud_offset;
		float warp = fbm(cp * 0.7 + cloud_offset * 0.35);
		float n = fbm(cp + (warp - 0.5) * 1.25);
		float cover = smoothstep(0.54, 0.76, n);
		// свет: плотность в сторону солнца меньше — кромка светится
		vec2 sun_xz = normalize(sun_dir.xz + vec2(0.001));
		float n_sun = fbm(cp + sun_xz * 0.10 + (warp - 0.5) * 1.25);
		float silver = clamp((n - n_sun) * 3.2, 0.0, 1.0);
		float shade = smoothstep(0.50, 0.92, n);
		vec3 cloud_shadow = cloud_tint * vec3(0.55, 0.58, 0.72);
		vec3 cloud_col = mix(cloud_shadow, cloud_tint * 1.12, shade);
		cloud_col += vec3(1.0, 0.82, 0.58) * silver * sun_strength * 0.35;
		c = mix(c, cloud_col, cover * horizon_fade * cloud_alpha);
		// верхний слой: перистые, быстрее и мельче (параллакс)
		if (!AT_CUBEMAP_PASS) {
			vec2 cp2 = proj * 2.1 - cloud_offset * 1.8 + vec2(7.3, 2.9);
			float w2 = fbm(cp2 * 0.6);
			float ridged = 1.0 - abs(2.0 * fbm(cp2 + (w2 - 0.5) * 1.2) - 1.0);
			float wispy = smoothstep(0.62, 0.88, ridged) * 0.32;
			c = mix(c, cloud_tint * 1.05, wispy * horizon_fade * cloud_alpha);
		}
	}
	float l = distance(d, normalize(sun_dir));
	c += vec3(1., .72, .38) * sun_strength * (.38 * exp(-5. * l) + .18 * exp(-14. * l) + .7 * (1. - smoothstep(.049, .057, l)));
	// большая планета: голубовато-фиолетовая, с полосами, даёт белую ночь.
	// Диск заметно больше луны и солнца. v68: блур убран полностью —
	// край диска чёткий, гало вокруг планеты нет (корона затмения ниже
	// не тронута, она только в белую ночь).
	if (planet_alpha > 0.001) {
		vec3 pd = normalize(planet_dir);
		vec3 pright = normalize(cross(vec3(0.0, 1.0, 0.0), pd));
		vec3 pup = cross(pd, pright);
		float pradius = 0.175; // ~10° радиус, ~20° поперёк: большая планета
		vec2 plocal = vec2(dot(d, pright), dot(d, pup)) / pradius;
		float pr = length(plocal);
		float pdisc = (1.0 - smoothstep(0.994, 1.0, pr)) * smoothstep(0.90, 0.95, dot(d, pd)); // чёткий край ~1px; второй множитель — только защита от обратной стороны неба, внутри диска всегда 1
		if (pdisc > 0.001) {
			float pz = sqrt(max(0.0, 1.0 - pr * pr));
			vec3 pnormal = normalize(pright * plocal.x + pup * plocal.y + pd * pz);
			// v70: картинка планеты чёткая под чёткий контур диска —
			// резкие границы полос, мелкая детализация облаков,
			// терминатор и край не размывают диск в акварель
			float pdiff = clamp(dot(pnormal, normalize(planet_light_dir)) * 1.55 - 0.12, 0.0, 1.0);
			float lat = plocal.y + 0.10 * sin(plocal.x * 3.1 + 1.3)
				+ 0.035 * sin(plocal.x * 9.0 - plocal.y * 5.0);
			float band = smoothstep(.32, .68, 0.5 + 0.5 * sin(lat * 8.5));
			float band2 = smoothstep(.30, .70, 0.5 + 0.5 * sin(lat * 21.0 + 2.0));
			vec3 pcol = mix(vec3(.28, .31, .66), vec3(.56, .66, .96), band);
			pcol = mix(pcol, vec3(.84, .88, 1.0), band2 * .42);
			pcol = mix(pcol, vec3(.45, .75, .85), smoothstep(.55, .95, abs(plocal.y)) * .35);
			float streak = fbm(vec2(plocal.x * 2.2 + 3.7, lat * 13.0));
			float detail = fbm(plocal * 6.5 + vec2(1.3, 4.1));
			float fine = fbm(plocal * 14.0 + vec2(7.9, 2.2));
			pcol *= 0.86 + streak * 0.22 + detail * 0.16 + fine * 0.10;
			pcol = mix(pcol, vec3(.88, .92, 1.0), smoothstep(.62, .78, detail) * .28);
			pcol *= (0.60 + 0.52 * pdiff) * (0.88 + 0.12 * pz);
			// в затмении диск тёмный сине-фиолетовый, край светится
			vec3 ecol = vec3(.10, .12, .30) * (0.7 + 0.6 * band) + vec3(.35, .45, .95) * pow(1.0 - pz, 2.5) * 1.4;
			pcol = mix(pcol, ecol, eclipse);
			c = mix(c, pcol, pdisc * planet_alpha);
		}
		float lp = distance(d, pd);
		// v57: свечение затмения — яркая корона ровно по краю диска планеты
		// и широкое сине-фиолетовое гало; небо и карта при этом тёмные,
		// поэтому корона читается ещё красивее
		c += eclipse * vec3(.80, .86, 1.0) * .80 * exp(-17.0 * abs(lp - 0.175));
		c += eclipse * vec3(.45, .52, .95) * .10 * exp(-7.0 * abs(lp - 0.175));
	}
	// красная луна ночью: маленький диск с тёмными пятнами и красным ореолом
	if (moon_alpha > 0.001) {
		vec3 md = normalize(moon_dir);
		vec3 mright = normalize(cross(vec3(0.0, 1.0, 0.0), md));
		vec3 mup = cross(md, mright);
		vec2 mlocal = vec2(dot(d, mright), dot(d, mup)) / 0.040;
		float mr = length(mlocal);
		float mdisc = (1.0 - smoothstep(0.94, 1.0, mr)) * smoothstep(0.9985, 0.9993, dot(d, md));
		if (mdisc > 0.001) {
			float maria = fbm(mlocal * 2.6 + vec2(4.7, 1.9));
			vec3 mcol = mix(vec3(.48, .10, .08), vec3(1.0, .34, .20), smoothstep(.35, .75, maria));
			mcol *= 0.80 + 0.35 * sqrt(max(0.0, 1.0 - mr * mr));
			c = mix(c, mcol, mdisc * moon_alpha);
		}
		float lm = distance(d, md);
		c += moon_alpha * vec3(.85, .25, .16) * .14 * exp(-10. * lm);
	}
	COLOR = c;
}
