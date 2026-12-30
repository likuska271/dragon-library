extends RefCounted
# Древние дубы и валуны из присланной карты mountain_forest_scene.zip
# (src/forest/forestBuilders.ts: buildAncientTree / buildOrganicBranchGeo /
# buildLeafClusterGeo / buildHangingVine / buildMossyRockGeo, текстуры —
# src/forest/textures.ts). Чужой код не запускался, только чтение;
# геометрия и материалы перенесены в Godot по тем же формулам:
# S-ствол с каннелюрами и наростами, корни-лапы по рельефу, ветвление
# в 3 уровня, лианы с лентами листьев, кроны — объёмные купола из
# 5 изогнутых карточек дубовых листьев одним MultiMesh.

# --- v72: запечённая сбуленная кора (Blender boolean union частей) ---
# Формат bark_baked.bin: "SKB1", u32 кол-во мешей; каждый: u16 длина
# имени, имя, u32 вершин, u32 индексов, затем f32 блоки pos/normal/uv/
# color и u32 индексы. Один цельный меш на группу коры: ствол+корни+
# ветви дерева, торс+голова энта, рука, нога — переходы цельные.
static var _baked: Dictionary = {}
static var _baked_loaded := false
static func baked_mesh(mesh_name: String) -> ArrayMesh:
	if not _baked_loaded:
		_baked_loaded = true
		var f := FileAccess.open("res://assets/forest/bark_baked.bin", FileAccess.READ)
		if f == null:
			push_warning("bark_baked.bin missing, procedural bark fallback")
			return null
		var data := f.get_buffer(f.get_length())
		if data.slice(0, 4).get_string_from_ascii() != "SKB1":
			push_warning("bark_baked.bin bad magic")
			return null
		var off := 4
		var count := data.decode_u32(off); off += 4
		for m in count:
			var nlen := data.decode_u16(off); off += 2
			var nm := data.slice(off, off + nlen).get_string_from_utf8(); off += nlen
			var vc := data.decode_u32(off); off += 4
			var ic := data.decode_u32(off); off += 4
			var pos := data.slice(off, off + vc * 12).to_float32_array(); off += vc * 12
			var nrm := data.slice(off, off + vc * 12).to_float32_array(); off += vc * 12
			var uv := data.slice(off, off + vc * 8).to_float32_array(); off += vc * 8
			var col := data.slice(off, off + vc * 12).to_float32_array(); off += vc * 12
			var idx := data.slice(off, off + ic * 4).to_int32_array(); off += ic * 4
			var verts := PackedVector3Array(); verts.resize(vc)
			var normals := PackedVector3Array(); normals.resize(vc)
			var uvs := PackedVector2Array(); uvs.resize(vc)
			var colors := PackedColorArray(); colors.resize(vc)
			for i in vc:
				verts[i] = Vector3(pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2])
				# v73: в bark_baked.bin нормали смотрят ВНУТРЬ меша, а
				# winding против Godot — деревья и энты были скорлупками
				# (передняя сторона отсекалась, монстров не видно).
				# Замер: faceNormal·outward > 0, vertexNormal·outward < 0.
				normals[i] = -Vector3(nrm[i * 3], nrm[i * 3 + 1], nrm[i * 3 + 2])
				uvs[i] = Vector2(uv[i * 2], uv[i * 2 + 1])
				colors[i] = Color(col[i * 3], col[i * 3 + 1], col[i * 3 + 2])
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_TEX_UV] = uvs
			arrays[Mesh.ARRAY_COLOR] = colors
			for t in range(0, idx.size() - 2, 3):
				var tmp := idx[t + 1]; idx[t + 1] = idx[t + 2]; idx[t + 2] = tmp
			arrays[Mesh.ARRAY_INDEX] = idx
			var raw := ArrayMesh.new()
			raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			# v72: без тангентов normal map коры ломается и ствол бледнеет
			var st := SurfaceTool.new()
			st.create_from(raw, 0)
			st.generate_tangents()
			_baked[nm] = st.commit()
	return _baked.get(mesh_name)

static func baked_tree_meta() -> Array:
	var txt := FileAccess.get_file_as_string("res://assets/forest/bark_baked.json")
	if txt.is_empty():
		return []
	var parsed: Variant = JSON.parse_string(txt)
	return parsed.get("trees", []) if parsed is Dictionary else []


static func bark_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = preload("res://assets/forest/oak_bark.webp")
	m.normal_enabled = true
	m.normal_texture = preload("res://assets/forest/oak_bark_normal.webp")
	m.normal_scale = 1.05 # v69: чешуя коры читается как в референсе
	m.albedo_color = Color(0.46, 0.43, 0.38) # v69: кора тёмная как в референсе, не бледная стена
	m.roughness = 0.96
	m.metallic = 0.01
	m.vertex_color_use_as_albedo = true
	m.texture_repeat = true
	return m

static func bark_material_baked() -> StandardMaterial3D:
	# v72: запечённая кора гладче процедурной (нет каннелюр в нормалях
	# в той же мере) и на солнце бледнела — темнее и рельефнее
	var m := bark_material()
	m.albedo_color = Color(0.40, 0.38, 0.32)
	m.normal_scale = 1.35
	return m

static func stone_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = preload("res://assets/forest/forest_stone.webp")
	m.normal_enabled = true
	m.normal_texture = preload("res://assets/forest/forest_stone_normal.webp")
	m.normal_scale = 0.32 # v69: камень читаемо, не каша
	m.uv1_scale = Vector3(0.65, 0.65, 0.65) # v69: текстура крупнее и тише
	m.albedo_color = Color(0.72, 0.78, 0.70) # v69: камень серо-зелёный, не бледный тент
	m.roughness = 0.94
	m.metallic = 0.02
	m.vertex_color_use_as_albedo = true
	m.texture_repeat = true
	return m

static func leaf_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaf_tex:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
varying vec4 vc;
void vertex(){
	vc=COLOR;
	vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	float ph=wp.x*0.37+wp.z*0.43;
	float sway=sin(TIME*1.15+ph)*0.5+sin(TIME*2.3+ph*1.7)*0.5;
	VERTEX.x+=sway*0.045*max(VERTEX.y+0.4,0.0);
	VERTEX.z+=cos(TIME*0.9+ph)*0.035*max(VERTEX.y+0.4,0.0);
}
void fragment(){
	vec4 tex=texture(leaf_tex,UV);
	ALBEDO=tex.rgb*vc.rgb*1.55;
	ALPHA=tex.a;
	ALPHA_SCISSOR_THRESHOLD=0.34;
	ROUGHNESS=0.78;
	SPECULAR=0.25;
	BACKLIGHT=vec3(0.10,0.16,0.05);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("leaf_tex", preload("res://assets/forest/oak_leaf_cluster.webp"))
	return m

static func vine_leaf_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D vine_tex:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
void vertex(){
	vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	float ph=wp.x*0.5+wp.z*0.4;
	VERTEX.x+=sin(TIME*1.3+ph+VERTEX.y*0.8)*0.05;
	VERTEX.z+=cos(TIME*1.05+ph)*0.04;
}
void fragment(){
	vec4 tex=texture(vine_tex,UV);
	ALBEDO=tex.rgb*1.35;
	ALPHA=tex.a;
	ALPHA_SCISSOR_THRESHOLD=0.32;
	ROUGHNESS=0.82;
	SPECULAR=0.2;
	BACKLIGHT=vec3(0.08,0.13,0.04);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("vine_tex", preload("res://assets/forest/vine_card.webp"))
	return m

# --- Catmull-Rom по точкам, как THREE.CatmullRomCurve3 ---
static func _catmull(pts: Array, t: float) -> Vector3:
	var n := pts.size()
	if n == 2:
		return (pts[0] as Vector3).lerp(pts[1], t)
	var seg := clampf(t, 0.0, 1.0) * float(n - 1)
	var i := mini(int(seg), n - 2)
	var u := seg - float(i)
	var p0: Vector3 = pts[maxi(i - 1, 0)]
	var p1: Vector3 = pts[i]
	var p2: Vector3 = pts[i + 1]
	var p3: Vector3 = pts[mini(i + 2, n - 1)]
	var u2 := u * u
	var u3 := u2 * u
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3)

static func _hash3(x: float, y: float, z: float) -> float:
	var n := sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453123
	return n - floor(n)

# v72: запекание коры — когда collect_on, каждая трубка дополнительно
# складывается отдельной частью в collect_parts, чтобы потом в Blender
# сбулить все части коры в один цельный меш (без пересекающихся оболочек)
static var collect_on := false
static var collect_parts: Array = []

# buildOrganicBranchGeo: лофт переменного радиуса вдоль сплайна,
# parallel-transport рамка, каннелюры-корни, нарост, мох/AO в vertex color
static func organic_tube(st: SurfaceTool, pts: Array, radius_at: Callable,
		radial: int, tubular: int, flute_amp: float, flute_freq: float,
		uv_x: float, uv_y: float, seed: int, burl_amp: float) -> void:
	var burl_t := 0.24 + fmod(float(seed) * 0.37, 0.42)
	var burl_ang := fmod(float(seed) * 2.13, TAU)
	var rings: Array = []
	var prev_tang := (_catmull(pts, 0.01) - _catmull(pts, 0.0)).normalized()
	var ref := Vector3.UP if absf(prev_tang.y) < 0.9 else Vector3.RIGHT
	var nrm := prev_tang.cross(ref).normalized()
	var bin := prev_tang.cross(nrm).normalized()
	for i in tubular + 1:
		var t := float(i) / float(tubular)
		var pt := _catmull(pts, t)
		var tang := (_catmull(pts, minf(t + 0.01, 1.0)) - _catmull(pts, maxf(t - 0.01, 0.0))).normalized()
		if i > 0 and tang.length() > 0.001:
			var q := Quaternion(prev_tang, tang)
			nrm = (q * nrm).normalized()
			bin = tang.cross(nrm).normalized()
			prev_tang = tang
		var base_r: float = radius_at.call(t)
		var ring: Array = []
		for j in radial + 1:
			var s := float(j) / float(radial)
			var theta := s * TAU
			var co := cos(theta)
			var si := sin(theta)
			var twist := theta + t * 1.15 + float(seed) * 0.4
			var flute := 0.0
			if flute_amp > 0.0:
				flute = flute_amp * pow(1.0 - t, 1.85) * (0.45 + 0.38 * sin(twist * flute_freq) + 0.24 * cos(twist * (flute_freq + 2.0) + 1.4))
			var burl := 0.0
			if burl_amp > 0.0:
				var dt := (t - burl_t) * 6.5
				var da := sin((theta - burl_ang) * 0.5) * 2.6
				burl = burl_amp * exp(-(dt * dt + da * da))
			# v68: был хэш-шум по вершинам — соседние вершины прыгали,
			# корни/ствол читались ломаными чёрными осколками. Теперь
			# гладкая непрерывная неровность по углу и длине.
			var knurl := (sin(theta * 3.0 + float(seed) * 1.7 + t * 5.0) * 0.6
				+ sin(theta * 5.0 - float(seed) + t * 9.0) * 0.4) * 0.045 * base_r
			var r := maxf(0.01, base_r * (1.0 + flute + burl) + knurl)
			var dir := (nrm * co + bin * si).normalized()
			var up_moss := maxf(0.0, dir.y * 0.78 + (1.0 - t) * 0.36) * 0.42
			var ao := 0.64 + 0.36 * smoothstep(0.0, 0.35, t) # v68: основание не проваливается в чёрное
			var col := Color(ao * (0.94 - up_moss * 0.38), ao * (0.9 + up_moss * 0.22), ao * (0.86 - up_moss * 0.42))
			ring.append([pt + dir * r, dir, Vector2(s * uv_x, t * uv_y), col])
		rings.append(ring)
	# v69: настоящие нормали по соседям кольца — рёбра коры и корней
	# затеняются объёмно, ствол не плоская стена
	for i in tubular + 1:
		for j in radial + 1:
			var jm := (j - 1 + radial) % radial
			var jp := (j + 1) % radial
			var im := maxi(i - 1, 0)
			var ip := mini(i + 1, tubular)
			var tang_a: Vector3 = rings[i][jp][0] - rings[i][jm][0]
			var tang_b: Vector3 = rings[ip][j][0] - rings[im][j][0]
			var vnrm := tang_b.cross(tang_a)
			if vnrm.length_squared() < 0.000001:
				vnrm = rings[i][j][1]
			else:
				vnrm = vnrm.normalized()
				if vnrm.dot(rings[i][j][1]) < 0.0:
					vnrm = -vnrm
			rings[i][j][1] = vnrm
	var part_tris: Array = []
	for i in tubular:
		for j in radial:
			var a: Array = rings[i][j]
			var b: Array = rings[i + 1][j]
			var c: Array = rings[i + 1][j + 1]
			var d: Array = rings[i][j + 1]
			for v in [a, b, d, b, c, d]: # v70: winding по Godot (CW снаружи), иначе передняя сторона отсекалась и ствол был скорлупкой
				st.set_normal(v[1])
				st.set_uv(v[2])
				st.set_color(v[3])
				st.add_vertex(v[0])
				if collect_on:
					part_tris.append([v[0], v[1], v[2], v[3]])
	if collect_on:
		collect_parts.append(part_tris)

# buildLeafClusterGeo: 5 изогнутых карточек куполом, нормали от центра купола
static func leaf_cluster_mesh() -> ArrayMesh:
	var sprigs := [
		[0.25, -0.18, 1.05, 0.0, 0.26, 0.0],
		[0.0, 0.56, 1.0, 0.0, 0.04, 0.36],
		[PI * 0.52, 0.52, 0.96, 0.34, 0.02, 0.0],
		[PI * 1.04, 0.58, 1.02, 0.0, 0.03, -0.36],
		[PI * 1.51, 0.54, 0.94, -0.34, 0.01, 0.0]]
	var dome := Vector3(0, -0.34, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sp in sprigs:
		var basis := Basis(Vector3.UP, sp[0]) * Basis(Vector3.RIGHT, sp[1])
		var grid: Array = []
		for iy in 3:
			var ty := float(iy) / 2.0
			var row: Array = []
			for ix in 3:
				var tx := float(ix) / 2.0
				var lx: float = (tx - 0.5) * 1.38 * sp[2]
				var lz: float = (ty - 0.18) * 1.32 * sp[2]
				var arch: float = sin(ty * PI) * 0.22 * sp[2]
				var cup: float = -pow(tx - 0.5, 2.0) * 0.38 * sp[2]
				var v := basis * Vector3(lx, arch + cup, lz) + Vector3(sp[3], sp[4], sp[5])
				var nrm := (v - dome).normalized()
				var ao := 0.52 + minf(1.0, v.length() * 0.92) * 0.28 + smoothstep(-0.35, 0.52, v.y) * 0.28
				row.append([v, nrm, Vector2(tx, ty), Color(ao * 0.98, ao, ao * 0.92)])
			grid.append(row)
		for iy in 2:
			for ix in 2:
				for v in [grid[iy][ix], grid[iy][ix + 1], grid[iy + 1][ix],
						grid[iy][ix + 1], grid[iy + 1][ix + 1], grid[iy + 1][ix]]:
					st.set_normal(v[1])
					st.set_uv(v[2])
					st.set_color(v[3])
					st.add_vertex(v[0])
	return st.commit()

# buildHangingVine: витой стебель + две скрещённые ленты листьев
static func _vine(wood: SurfaceTool, leaves: SurfaceTool, anchor: Vector3,
		drop: float, sc: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var sway_x := (rng.randf() - 0.5) * 0.48 * sc
	var sway_z := (rng.randf() - 0.5) * 0.48 * sc
	var coil := 0.14 * sc
	var pts := [anchor,
		anchor + Vector3(sway_x * 0.35 + coil, -drop * 0.25, sway_z * 0.3),
		anchor + Vector3(sway_x * 0.7 - coil, -drop * 0.52, sway_z * 0.65 + coil * 0.7),
		anchor + Vector3(sway_x + coil * 0.85, -drop * 0.78, -sway_z * 0.35 - coil * 0.5),
		anchor + Vector3(sway_x * 0.82 - coil * 0.4, -drop, sway_z * 0.25)]
	organic_tube(wood, pts, func(t: float) -> float: return 0.028 * sc * (1.0 - t * 0.72),
		4, 10, 0.0, 2.0, 0.5, 1.2, seed, 0.0)
	var segs := 9
	var half_w := (0.34 + rng.randf() * 0.14) * sc
	for p in 2:
		var twist_off := float(p) * PI * 0.5 + rng.randf() * 0.8
		var rows: Array = []
		for i in segs + 1:
			var t := float(i) / float(segs)
			var pt := _catmull(pts, t)
			var tang := (_catmull(pts, minf(t + 0.02, 1.0)) - _catmull(pts, maxf(t - 0.02, 0.0))).normalized()
			var side_a := tang.cross(Vector3.RIGHT)
			if side_a.length_squared() < 0.001:
				side_a = Vector3.BACK
			side_a = side_a.normalized()
			var side_b := tang.cross(side_a).normalized()
			var twist := twist_off + t * 2.1
			var side := side_a * cos(twist) + side_b * sin(twist)
			var w := half_w * (0.95 - t * 0.35)
			rows.append([pt - side * w, pt + side * w, tang.cross(side).normalized(), t])
		for i in segs:
			var a: Array = rows[i]
			var b: Array = rows[i + 1]
			var quad := [[a[0], Vector2(0, 1.0 - a[3])], [b[1], Vector2(1, 1.0 - b[3])],
				[a[1], Vector2(1, 1.0 - a[3])], [a[0], Vector2(0, 1.0 - a[3])],
				[b[0], Vector2(0, 1.0 - b[3])], [b[1], Vector2(1, 1.0 - b[3])]]
			for v in quad:
				leaves.set_normal(a[2])
				leaves.set_uv(v[1])
				leaves.add_vertex(v[0])

# buildAncientTree: одно дерево в общие SurfaceTool + трансформы крон
static func ancient_tree(wood: SurfaceTool, vine_leaves: SurfaceTool,
		leaf_xforms: Array, leaf_colors: Array, fungi: Array,
		x: float, z: float, sc: float, seed: int, lean: float,
		ground_fn: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var base_y: float = ground_fn.call(x, z)
	var origin := Vector3(x, base_y, z)
	var trunk_h := (7.4 + rng.randf() * 3.0) * sc
	var base_r := (0.64 + rng.randf() * 0.28) * sc
	var min_ground := base_y
	for k in 8:
		var a := float(k) / 8.0 * TAU
		min_ground = minf(min_ground, ground_fn.call(x + cos(a) * base_r * 1.15, z + sin(a) * base_r * 1.15))
	var sink_y := minf(0.0, min_ground - base_y) - 0.85 * sc
	var lean_x := lean * (1.5 + rng.randf() * 1.6) * sc + (rng.randf() - 0.5) * 1.3 * sc
	var lean_z := (rng.randf() - 0.5) * 1.5 * sc
	var sway_x := (rng.randf() - 0.5) * 0.85 * sc
	var sway_z := (rng.randf() - 0.5) * 0.85 * sc
	var trunk_pts := [origin + Vector3(0, sink_y, 0),
		origin + Vector3(sway_x * 0.35, trunk_h * 0.22, sway_z * 0.35),
		origin + Vector3(lean_x * 0.34 - sway_x * 0.25, trunk_h * 0.48, lean_z * 0.4 + sway_z * 0.2),
		origin + Vector3(lean_x * 0.72 + sway_x * 0.2, trunk_h * 0.75, lean_z * 0.72 - sway_z * 0.15),
		origin + Vector3(lean_x, trunk_h, lean_z)]
	var trunk_radius := func(t: float) -> float:
		return base_r * (1.16 * pow(1.0 - t, 1.32) + 0.34 * (1.0 - t) + 0.2)
	organic_tube(wood, trunk_pts, trunk_radius, 20, 22, 0.17,
		7.0 + float(rng.randi() % 3), maxf(2.6, snappedf(base_r * 4.6, 0.1)),
		maxf(3.2, trunk_h * 0.58), seed, 0.08) # v69: мелкая чешуя коры, без чёрных V
	# корни-лапы по рельефу
	var root_count := 5 + rng.randi() % 2
	for r in root_count:
		var ang := float(r) / float(root_count) * TAU + (rng.randf() - 0.5) * 0.5
		var reach := (2.15 + rng.randf() * 1.95) * sc
		var co := cos(ang)
		var si := sin(ang)
		var bend := (rng.randf() - 0.5) * 0.65 * sc
		# v68: корень ведём по рельефу частыми точками: центр чуть выше
		# земли (труба наполовину утоплена плавно), кончик уходит под
		# землю постепенно. Раньше 3 точки и центр ниже земли на склоне
		# давали ломаные чёрные клинья, торчащие из склона.
		var r_pts: Array = [origin + Vector3(0, (0.72 + rng.randf() * 0.22) * sc, 0),
			origin + Vector3(co * base_r * 0.55, 0.42 * sc, si * base_r * 0.55)]
		for frac in [0.22, 0.36, 0.50, 0.64, 0.78, 0.90]: # плотно по рельефу, без мостов через обрывы
			var bf: float = sin(frac * PI) # изгиб максимален в середине
			var px: float = co * reach * frac - si * bend * bf
			var pz: float = si * reach * frac + co * bend * bf
			var g: float = ground_fn.call(x + px, z + pz) - base_y
			var lift: float = lerpf(0.16, 0.015, frac) * sc
			# крутой спуск (берег ручья): корень уходит под землю, а не
			# торчит острым клином над водой
			if g < -0.6:
				lift = -0.45 * sc
			r_pts.append(origin + Vector3(px, g + lift, pz))
		var p3 := Vector2(co * reach - si * bend * 0.3, si * reach + co * bend * 0.3)
		var g3: float = ground_fn.call(x + p3.x, z + p3.y) - base_y
		r_pts.append(origin + Vector3(p3.x, g3 - 0.30 * sc, p3.y))
		organic_tube(wood, r_pts,
			func(t: float) -> float: return base_r * (0.33 * pow(1.0 - t, 1.25) + 0.02),
			10, 16, 0.05, 5.0, 1.6, 2.4, seed + r * 17, 0.02)
		# v72: воротник-нарост у основания корня — после булева переход
		# корень->ствол цельный и плавный, как у настоящего дуба
		var rdir := Vector3(co, -0.25, si).normalized()
		var rorg: Vector3 = origin + Vector3(co * base_r * 0.45, 0.55 * sc, si * base_r * 0.45)
		organic_tube(wood, [rorg - rdir * base_r * 0.5, rorg + rdir * base_r * 0.85],
			func(t: float) -> float: return base_r * lerpf(0.52, 0.30, t),
			10, 4, 0.06, 5.0, 1.2, 0.8, seed + r * 23, 0.03)
	# ветвление в 3 уровня
	var bough_count := 4 + rng.randi() % 3
	for b in bough_count:
		var start_t := 0.5 + rng.randf() * 0.44
		var org := _catmull(trunk_pts, start_t)
		var trunk_rad: float = trunk_radius.call(start_t)
		var ang := float(b) / float(bough_count) * TAU + (rng.randf() - 0.5) * 0.6
		var reach_bias := 1.5 if lean != 0.0 and cos(ang) * lean > 0.15 else 1.0
		var len_ := (3.1 + rng.randf() * 2.4) * sc * reach_bias
		var rise := (1.1 + rng.randf() * 2.1) * sc
		var mid1 := org + Vector3(cos(ang) * len_ * 0.36 + (rng.randf() - 0.5) * 0.5 * sc,
			rise * 0.48 + (rng.randf() - 0.5) * 0.45 * sc,
			sin(ang) * len_ * 0.36 + (rng.randf() - 0.5) * 0.5 * sc)
		var mid2 := org + Vector3(cos(ang + (rng.randf() - 0.5) * 0.32) * len_ * 0.72,
			rise * 0.8 + (rng.randf() - 0.4) * 0.6 * sc,
			sin(ang + (rng.randf() - 0.5) * 0.32) * len_ * 0.72)
		var end := org + Vector3(cos(ang + (rng.randf() - 0.5) * 0.4) * len_, rise,
			sin(ang + (rng.randf() - 0.5) * 0.4) * len_)
		var b_pts := [org + Vector3(0, -0.1 * sc, 0), mid1, mid2, end]
		organic_tube(wood, b_pts,
			func(t: float) -> float: return trunk_rad * 0.62 * pow(1.0 - t * 0.86, 0.92),
			8, 10, 0.04, 3.0, 0.9, 2.0, seed + b * 31, 0.05)
		# v72: воротник у основания сука
		var bdir := (mid1 - org).normalized()
		organic_tube(wood, [org - bdir * trunk_rad * 0.55, org + bdir * trunk_rad * 1.05],
			func(t: float) -> float: return trunk_rad * lerpf(0.95, 0.60, t),
			10, 4, 0.05, 4.0, 1.2, 0.8, seed + b * 37, 0.04)
		var anchors: Array = [end]
		for s in 2:
			var sub_t := 0.44 + float(s) * 0.28 + (rng.randf() - 0.5) * 0.08
			var sub_org := _catmull(b_pts, sub_t)
			var sub_ang := ang + (0.65 if s == 0 else -0.68) + (rng.randf() - 0.5) * 0.35
			var sub_len := len_ * (0.48 + rng.randf() * 0.24)
			var sub_mid := sub_org + Vector3(cos(sub_ang) * sub_len * 0.52,
				(0.45 + rng.randf() * 0.55) * sc, sin(sub_ang) * sub_len * 0.52)
			var sub_end := sub_org + Vector3(cos(sub_ang + (rng.randf() - 0.5) * 0.3) * sub_len,
				(0.7 + rng.randf() * 0.95) * sc, sin(sub_ang + (rng.randf() - 0.5) * 0.3) * sub_len)
			organic_tube(wood, [sub_org, sub_mid, sub_end],
				func(t: float) -> float: return trunk_rad * 0.28 * (1.0 - sub_t * 0.45) * (1.0 - t * 0.82),
				6, 6, 0.0, 3.0, 0.7, 1.4, seed + b * 59 + s * 13, 0.02)
			var sdir := (sub_mid - sub_org).normalized()
			var srad := trunk_rad * 0.28 * (1.0 - sub_t * 0.45)
			organic_tube(wood, [sub_org - sdir * srad * 0.8, sub_org + sdir * srad * 1.7],
				func(t: float) -> float: return srad * lerpf(1.55, 1.0, t),
				8, 3, 0.03, 3.0, 0.8, 0.6, seed + b * 61 + s * 7, 0.02)
			anchors.append(sub_end)
			var twig_ang := sub_ang + (0.55 if rng.randf() > 0.5 else -0.55)
			var twig_end := sub_mid + Vector3(cos(twig_ang) * sub_len * 0.55,
				(0.55 + rng.randf() * 0.5) * sc, sin(twig_ang) * sub_len * 0.55)
			organic_tube(wood, [sub_mid, twig_end],
				func(t: float) -> float: return trunk_rad * 0.1 * (1.0 - t * 0.72),
				4, 3, 0.0, 2.0, 0.5, 0.9, seed + b * 101 + s * 7, 0.0)
			anchors.append(twig_end)
		if b % 2 == 0 and sc > 0.78:
			_vine(wood, vine_leaves, _catmull(b_pts, 0.42 + rng.randf() * 0.36),
				(1.7 + rng.randf() * 2.2) * sc, sc, seed + b * 97)
		for anchor in anchors:
			for c in 3:
				var inner := c == 0
				var spread := 0.95 if inner else 2.15
				var pos: Vector3 = anchor + Vector3((rng.randf() - 0.5) * spread * sc,
					(-0.15 if inner else 0.18 + rng.randf() * 0.85) * sc,
					(rng.randf() - 0.5) * spread * sc)
				var cs := (1.55 + rng.randf() * 0.55 if inner else 1.25 + rng.randf() * 0.72) * sc
				var basis := Basis.from_euler(Vector3((rng.randf() - 0.5) * 0.42,
					rng.randf() * TAU, (rng.randf() - 0.5) * 0.42))
				basis = basis.scaled(Vector3(cs * (0.92 + rng.randf() * 0.24),
					cs * (0.78 + rng.randf() * 0.34), cs * (0.92 + rng.randf() * 0.24)))
				leaf_xforms.append(Transform3D(basis, pos))
				var sun := rng.randf() * 0.18 if inner else 0.30 + rng.randf() * 0.55
				leaf_colors.append(Color(0.42 + sun * 0.52, 0.54 + sun * 0.42, 0.34 + sun * 0.20))
	var crown: Vector3 = trunk_pts[trunk_pts.size() - 1]
	for c in 6:
		var pos := crown + Vector3((rng.randf() - 0.5) * 2.4 * sc,
			(0.4 + rng.randf() * 1.15) * sc, (rng.randf() - 0.5) * 2.4 * sc)
		var cs := (1.65 + rng.randf() * 0.85) * sc
		var basis := Basis.from_euler(Vector3((rng.randf() - 0.5) * 0.35,
			rng.randf() * TAU, (rng.randf() - 0.5) * 0.35))
		leaf_xforms.append(Transform3D(basis.scaled(Vector3(cs * 1.08, cs * 0.9, cs * 1.08)), pos))
		leaf_colors.append(Color(0.58 + rng.randf() * 0.30, 0.68 + rng.randf() * 0.22, 0.42 + rng.randf() * 0.16))
	if sc > 1.0:
		for f in 3:
			var fa := fmod(float(f) * 0.4 + float(seed), TAU)
			fungi.append(Transform3D(Basis.from_euler(Vector3(0.08, -fa, 0)).scaled(Vector3(1, 0.25, 1)),
				origin + Vector3(cos(fa) * base_r * 0.96, (1.1 + float(f) * 0.38) * sc, sin(fa) * base_r * 0.96)))

# buildMossyRockGeo: икосфера, гребни, сплющенный низ, мох/AO в vertex color
static func mossy_rock_mesh(seed: int, detail: int) -> ArrayMesh:
	detail = mini(detail, 1) # v69: крупные грани, не мелкая каша
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array = []
	for v in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
			Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
			Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
		verts.append(v.normalized())
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for d in detail:
		var cache := {}
		var next: Array = []
		for f in faces:
			var mids: Array = []
			for e in [[f[0], f[1]], [f[1], f[2]], [f[2], f[0]]]:
				var key := "%d_%d" % [mini(e[0], e[1]), maxi(e[0], e[1])]
				if not cache.has(key):
					cache[key] = verts.size()
					verts.append(((verts[e[0]] as Vector3) + (verts[e[1]] as Vector3)).normalized())
				mids.append(cache[key])
			next.append([f[0], mids[0], mids[2]])
			next.append([f[1], mids[1], mids[0]])
			next.append([f[2], mids[2], mids[1]])
			next.append([mids[0], mids[1], mids[2]])
		faces = next
	var displaced: Array = []
	for v in verts:
		var p: Vector3 = v
		# v69: плавная низкочастотная форма вместо хэш-шума на каждой вершине —
		# силуэт валуна читается, грани крупные и чистые
		var ph := float(seed) * 1.37
		var radial := 0.94 + 0.08 * sin(p.x * 2.1 + ph) + 0.06 * sin(p.y * 2.6 - p.z * 1.4 + ph * 1.7) + 0.04 * sin(p.z * 3.0 + p.x * 1.2 - ph)
		p = p * radial
		var taper := 1.0 - 0.14 * smoothstep(0.0, 1.0, p.y) # верх чуть уже низа
		p.x *= taper * 0.84 # v69: валун коренастый, не крыло
		p.z *= taper * 1.02
		p.y *= 0.84
		if p.y > 0.50:
			p.y = 0.50 + (p.y - 0.50) * 0.70 # верх чуть приплюснут, не купол и не тент
		if p.y < -0.20:
			p.y = -0.20 + (p.y + 0.20) * 0.35 # плоский низ, сидит в земле
		displaced.append(p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		var a: Vector3 = displaced[f[0]]
		var b: Vector3 = displaced[f[1]]
		var c: Vector3 = displaced[f[2]]
		var nrm := (b - a).cross(c - a).normalized()
		# v69: один цвет на всю грань (не градиентная каша по вершинам);
		# мох только на верхних гранях, бока — спокойный серо-зелёный сланец
		var centroid := (a + b + c) / 3.0
		var moss := smoothstep(0.38, 0.78, nrm.y) # v69: мох сверху как в референсе
		var ao := 0.94 + 0.10 * smoothstep(-0.35, 0.5, centroid.y) # v69: низ не чёрный провал
		var vary := 0.95 + _hash3(floor(centroid.x * 3.0) + seed, floor(centroid.y * 3.0), floor(centroid.z * 3.0) - seed) * 0.10
		var face_col := Color((0.96 * (1.0 - moss) + 0.52 * moss) * ao * vary,
			(1.00 * (1.0 - moss) + 0.78 * moss) * ao * vary,
			(0.92 * (1.0 - moss) + 0.42 * moss) * ao * vary)
		for p in [a, c, b]: # v70: winding по Godot, камень не скорлупка
			st.set_normal(nrm)
			st.set_uv(Vector2(p.x + p.z, p.y) * 0.30) # v69: ячейки камня не жираф
			st.set_color(face_col)
			st.add_vertex(p)
	st.generate_tangents()
	return st.commit()
