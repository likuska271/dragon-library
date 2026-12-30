extends CanvasLayer
# Редактор персонажа как в DragonStudio: классические квадратики
# палитры с нормальными цветами (без вырвиглазных), пол, причёски,
# магическая кисть
# рисует прямо по лицу лучом, светится, симметрия, тряпочка, отмена штриха.
# Открывается кнопкой или V, закрывается только кнопкой «Готово».
var climber
var panel:PanelContainer
var rotate_box:HBoxContainer
var state={"skin":"4a4468","hair":"dcd8ce","shorts":"2e6b4f","brush":"ff5577",
	"eyes":"3a2d5c","gender":0,"hair_style":0,"name":"Искра"}
# Фиксированная точка S/V со скрина пользователя: умеренная насыщенность
# и яркость, диапазон белого/чёрного одинаковый для всех оттенков.
# Диапазоны: кожа и волосы мягкие, обводка/одежда/кисть яркие
# (как волосы раньше). Точка со скрина пользователя задаёт S/V.
const RANGES={"skin":[0.55,0.78],"hair":[0.55,0.78],
	"shorts":[0.78,0.96],"eyes":[0.78,0.96],"brush":[0.78,0.96]}
# Классика: квадратики палитры. У кожи третьим рядом полный диапазон:
# чёрный, белый и чистые насыщенные (жёлтый/зелёный/синий и др.) —
# по требованию пользователя кожа редактируется от чёрного до ярких.
# Старые 16 цветов на месте, сохранённый цвет не сдвигается;
# snap_state_colors притягивает только цвета вне палитры.
const PALETTES={
"skin":["4a4468","6b5b95","8a6d8f","5c3a5e","3f5a6b","6a8a6f","b08968","d9a066","f1c27d","ffdbac","7a4a3a","c97b84","9c6644","e0ac69","8d5524","f5e0c8","000000","ffffff","ffff00","00ff00","0000ff","00ffff","ff00ff","ff0000"],
"hair":["dcd8ce","ffffff","d9c7a7","b08968","6b4226","2b2118","8a3324","c96f2e","e3b505","7a8a99","4a4468","7b4b94","b565a7","4f772d","2e6b4f","315a7d"],
"shorts":["2e6b4f","315a7d","6b4226","8a3324","b5651d","d9a441","7b4b94","4a4468","5f6f52","9c6644","a26769","386641","1d3557","6d597a","b5838d","e5989b"],
"eyes":["3a2d5c","1d3557","315a7d","2e6b4f","386641","6b4226","8a3324","b5651d","7b4b94","b565a7","4a4468","5f6f52","9c6644","d9a441","2b2118","e5989b"],
"brush":["ff8fab","ffd166","8ecae6","90e0a8","cdb4db","ffffff","ffb703","fb8500","a2d2ff","b9fbc0","ffc8dd","e0aaff","90caf9","ffe5b4","d8f3dc","f1c27d"]}
var swatches={}
var skin_mat:ShaderMaterial
var hair_mat:ShaderMaterial
var shorts_mats=[]
var body_shorts_mats=[]
var eye_mats=[]
var body:MeshInstance3D
var hair_node:MeshInstance3D
var outfit:MeshInstance3D
var eyes_node:MeshInstance3D
var boy_meshes={}
var girl_meshes={}
var hunyuan_mesh:Mesh
var hunyuan_mat:ShaderMaterial
var hunyuan_btn:Button
var hair_meshes={}
var painting=false
var erase=false
var asymmetric=false
var undo_stack=[]
var pick_tris=[]
var stroke_down=false
var last_uv=Vector2(-1,-1)
var marks_img:Image
var marks_tex:ImageTexture
var marks_back_img:Image
var marks_back_tex:ImageTexture
var pick_side=1 # 1 спереди, -1 сзади
var atlas_tex:Texture2D
var dragging=false
var saved_cam={}
var saved_model_yaw=0.0
# область рисования: лицо и плечи, ниже плеч не расширять
const FACE_U0=0.110
const FACE_U1=0.228
const FACE_V0=0.688
const FACE_V1=0.792
# Ось симметрии измерена по мешам Boy/Girl (центр лица x=0 -> U):
# на холсте 512 она не по центру, а x~206-231 и гуляет по высоте
# (лоб/нос/подбородок/плечи, лицо в glTF смотрит в +Z). Старая 0.1665 (x=244.7)
# сдвигала зеркальный штрих от центра лица.
const FACE_AXIS=[[0.0,223.0],[96.0,210.0],[160.0,206.0],[224.0,207.0],[287.0,208.0],[351.0,230.0],[415.0,231.0],[479.0,226.0],[511.0,226.0]]
# Карта зеркала кисти по мешам (tests/BrushMirrorGen.py): canvas -> canvas
# точки (-x,y,z). Одна ось в canvas крива на шее/груди/плечах.
var mirror_map=PackedByteArray()
var mirror_map_back=PackedByteArray()
func mirror_point(x:float,y:float,side=1)->Vector2:
	if mirror_map.is_empty():
		mirror_map=FileAccess.get_file_as_bytes("res://assets/brush_mirror.bin")
		mirror_map_back=FileAccess.get_file_as_bytes("res://assets/brush_mirror_back.bin")
	var map=mirror_map if side>=0 else mirror_map_back
	if map.size()<129*129*4:
		return Vector2(2.0*face_axis_x(y)-x,y)
	var gx=clampf(x/4.0,0.0,128.0);var gy=clampf(y/4.0,0.0,128.0)
	var x0=int(gx);var y0=int(gy)
	var x1=mini(128,x0+1);var y1=mini(128,y0+1)
	var fx=gx-x0;var fy=gy-y0
	var pts=[]
	for yy in [y0,y1]:
		for xx in [x0,x1]:
			var o=(yy*129+xx)*4
			pts.append(Vector2(map.decode_s16(o),map.decode_s16(o+2)))
	return pts[0].lerp(pts[1],fx).lerp(pts[2].lerp(pts[3],fx),fy)
func face_axis_x(y:float)->float:
	for i in range(FACE_AXIS.size()-1):
		var a=FACE_AXIS[i];var b=FACE_AXIS[i+1]
		if y<=b[0]:return lerpf(a[1],b[1],clampf((y-a[0])/maxf(1.0,b[0]-a[0]),0.0,1.0))
	return FACE_AXIS[FACE_AXIS.size()-1][1]
const SAVE_PATH="user://editor.json"
const MARKS_PATH="user://face_marks.png"
const MARKS_BACK_PATH="user://face_marks_back.png"
const HAIR_NAMES=["Косички с пучком","Короткие","Длинные","Лысый"]
var customize_box:VBoxContainer
var magic_box:VBoxContainer
var girl_btn:Button
var boy_btn:Button
var style_btn:Button
var brush_btn:Button
var cloth_btn:Button
var symmetry_btn:Button
var sliders={}

func _ready():
	load_state()
	snap_state_colors()
	var sk=climber.model.get_node("Char/Skeleton3D")
	body=sk.get_node("mesh_0_007")
	hair_node=sk.get_node("Hair")
	outfit=sk.get_node("Outfit")
	eyes_node=sk.get_node("Starlight_008")
	boy_meshes={"body":body.mesh,"hair":shrink_hair(hair_node.mesh,0.90),"outfit":outfit.mesh,"eyes":eyes_node.mesh}
	load_girl_meshes()
	load_hunyuan_mesh()
	setup_hunyuan_material()
	atlas_tex=body.mesh.surface_get_material(0).albedo_texture
	setup_marks()
	setup_skin_material()
	setup_hair_material()
	hair_node.set_surface_override_material(0,hair_mat)
	for i in range(1,body.mesh.get_surface_count()):
		body_shorts_mats.append(body.mesh.surface_get_material(i).duplicate())
	for i in outfit.mesh.get_surface_count():
		var cm=make_cloth_material()
		cm.set_shader_parameter("surface_id",cloth_surface_id(outfit.mesh,i))
		shorts_mats.append(cm)
	# обводка глаз: Mauve + Ink, Frost (сам глаз) не трогаем
	for i in range(mini(2,eyes_node.mesh.get_surface_count())):
		eye_mats.append(eyes_node.mesh.surface_get_material(i).duplicate())
	build_ui()
	apply_all()

func setup_marks():
	marks_img=Image.create(512,512,false,Image.FORMAT_RGBA8)
	marks_img.fill(Color(0,0,0,0))
	if FileAccess.file_exists(MARKS_PATH):
		var img=Image.load_from_file(MARKS_PATH)
		if img and img.get_width()==512 and img.get_height()==512:
			img.convert(Image.FORMAT_RGBA8)
			marks_img=img
	marks_tex=ImageTexture.create_from_image(marks_img)
	marks_back_img=Image.create(512,512,false,Image.FORMAT_RGBA8)
	marks_back_img.fill(Color(0,0,0,0))
	if FileAccess.file_exists(MARKS_BACK_PATH):
		var bimg=Image.load_from_file(MARKS_BACK_PATH)
		if bimg and bimg.get_width()==512 and bimg.get_height()==512:
			bimg.convert(Image.FORMAT_RGBA8)
			marks_back_img=bimg
	marks_back_tex=ImageTexture.create_from_image(marks_back_img)

func setup_skin_material():
	# Кожа шейдером из assets/skin/skin.gdshader: атлас * skin_tint,
	# поры только bump/roughness (не в albedo), рисунок marks светится
	# по своей ч/б маске (альфа). Блёстки — просто допка к материалу
	# кожи (их почти не видно), в редакторе цвета для них нет: фикс. тёплый.
	skin_mat=ShaderMaterial.new()
	skin_mat.shader=load("res://assets/skin/skin.gdshader")
	skin_mat.set_shader_parameter("atlas_tex",atlas_tex)
	skin_mat.set_shader_parameter("marks",marks_tex)
	skin_mat.set_shader_parameter("marks_back",marks_back_tex)
	skin_mat.set_shader_parameter("pores_tex",load("res://assets/skin/skin_pores.jpg"))
	skin_mat.set_shader_parameter("sparkles_tex",load("res://assets/skin/skin_sparkles.jpg"))
	skin_mat.set_shader_parameter("sparkles_color",Color.html("ffe9b8"))

func setup_hair_material():
	# Физика волос v33: вес пряди запечён в COLOR_0.r меша (основание
	# и середина 0 — намертво как в покое, висящие кончики до 1).
	# Никакой коллизии по posed-костям: VERTEX в bind-позе, posed-
	# капсулы v32 размазывали пряди. Только константный вынос кончиков
	# наружу и sway максимум ~8 мм у самых кончиков.
	hair_mat=ShaderMaterial.new()
	var sh=Shader.new()
	sh.code="""
shader_type spatial;
render_mode cull_disabled;
uniform vec4 hair_tint : source_color = vec4(1.0);
uniform vec3 sway = vec3(0.0);
uniform vec3 sway_tip = vec3(0.0);
uniform float turn_lag = 0.0;
uniform vec3 head_pos = vec3(0.0, 1.72, 0.0);
uniform vec3 neck_pos = vec3(0.0, 1.48, 0.0);
uniform vec3 chest_pos = vec3(0.0, 1.28, 0.0);
uniform vec3 hips_pos = vec3(0.0, 0.92, 0.0);
void vertex() {
	// v33: VERTEX здесь в bind-позе, а позиции костей в позе анимации.
	// Коллизия по posed-капсулам (v32) каждый кадр по-разному тянула
	// вершины bind-меша до 7,5 см — пряди размазывались. Теперь только
	// константный вынос кончиков наружу в bind-пространстве (одинаков
	// каждый кадр, прядь цела) и едва заметный sway самых кончиков.
	float w = clamp(COLOR.r, 0.0, 1.0);
	float tip = smoothstep(0.55, 1.0, w);
	if (tip > 0.001) {
		vec3 radial = normalize(vec3(VERTEX.x, 0.0, VERTEX.z + 0.02) + vec3(0.0001, 0.0, 0.0));
		vec3 tangent = vec3(-radial.z, 0.0, radial.x);
		VERTEX += radial * 0.012 * tip;
		VERTEX += (sway_tip + tangent * turn_lag) * tip * tip;
	}
}
void fragment() {
	ALBEDO = hair_tint.rgb;
	ROUGHNESS = 0.75;
}
"""
	hair_mat.shader=sh

func cloth_surface_id(mesh:Mesh,i:int)->float:
	# surface_id по ИМЕНИ материала, не по индексу: порядок поверхностей
	# Outfit у девочки другой, чем у мальчика (Girl: Flax,Underwrap,
	# Edge,Mauve,Hemp,Brass; Boy: Mauve,Hemp,Brass,Flax,Underwrap,
	# Edge), и по индексу у девочки шнур получал sway кромки, узелок —
	# sway полотенца, а полотенце Flax не болталось вовсе.
	# 0 узелок, 1 полотенце+обмотка, 2 шнур, 3 полотенце, 4 бахрома,
	# 5 кромка/верёвка.
	var mat=mesh.surface_get_material(i)
	match mat.resource_name if mat else "":
		"Mauve":return 0.0
		"Hemp":return 1.0
		"Brass":return 2.0
		"Flax":return 3.0
		"Underwrap":return 4.0
		"Edge":return 5.0
	return float(i)

func make_cloth_material()->ShaderMaterial:
	# Ткань полотенчиков: sway только у низов полотенец/бахромы.
	# Верёвка, шнур и узелок НЕ двигаются шейдером совсем (v32:
	# верёвка отъезжала на носочках), кромка едва, полотенца
	# болтаются низом. Кости Cord/Wrap дополнительно пришпилены
	# к поясу в Balance на RockIdle.
	var m=ShaderMaterial.new()
	var sh=Shader.new()
	sh.code="""
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas_tex;
uniform vec4 cloth_tint : source_color = vec4(1.0);
uniform vec3 sway = vec3(0.0);
uniform float surface_id = 1.0;
uniform float crouch_lift = 0.0;
void vertex() {
	// VERTEX в bind-позе, сдвиги ниже скиннятся костями и едут вместе
	// с тазом сами. Раньше ry поправляли на hips_y: на носочках таз
	// ходит 0.89..0.96, и гейт заднего полотенца (ry<0.90) за цикл
	// переключал ~115 вершин — верх полотенца/бахрома дёргались
	// подъёмом +0.033 туда-сюда. Теперь ry только bind-высота.
	float ry = VERTEX.y;
	float sway_scale = 0.0;
	if (surface_id > 0.5 && surface_id < 1.5) sway_scale = 1.0;
	else if (surface_id > 2.5 && surface_id < 4.5) sway_scale = 1.0;
	else if (surface_id > 4.5) sway_scale = 0.0; // кромка/верёвка не колышется (поза C)
	// болтается только низ ниже пояса, пояс/верёвка (ry>0.90) — ноль
	float w = clamp((0.90 - ry) / 0.32, 0.0, 1.0);
	w = w * w * sway_scale;
	// в присядке ткань лежит на бёдрах, болтанка почти в ноль,
	// иначе полотенце качается, а верёвка нет — расходятся
	VERTEX += sway * w * (1.0 - 0.85 * crouch_lift);
	// заднее полотенце: верх на высоте переднего, по рельефу попы,
	// пол коллизии от ударов/бега. Только полотенца и кромка,
	// не шнур и не узелок.
	if (sway_scale > 0.5 && VERTEX.z < -0.10 && ry > 0.58 && ry < 0.90 && abs(VERTEX.x) < 0.115) {
		float bell = smoothstep(0.60, 0.88, ry);
		VERTEX.y += 0.012;
		VERTEX.z = -0.185 + (VERTEX.z + 0.185) * 0.82;
		VERTEX.z -= 0.003 + 0.007 * bell;
		VERTEX.z = min(VERTEX.z, -(0.145 + 0.030 * bell));
	}
	// присядка (crouch_lift из Balance): полотенце висит на тазе, а
	// бёдра в приседе поднимаются вперёд и протыкают переднюю панель
	// насквозь, бахрома клипится между ног сквозь шорты. Низ обмотки
	// расклёшиваем наружу от тела и чуть вверх, переднюю панель —
	// дополнительно вперёд на бёдра. Поле сдвига гладкое по всей
	// обмотке (только высота + радиальное направление): гейты по
	// x/z рвали длинную ленту кромки (5) на боку. Шнур (2) и
	// узелок (0) не двигаются.
	// v55: прежнее поле раздувало полотенце фартуком и уводило
	// кромку/верёвку от пояса (на поясе cw был 0.33), а шнур (2)
	// не двигался вовсе — верёвка и полотенце расходились. Теперь
	// одно гладкое поле для ВСЕХ поверхностей, включая шнур и
	// узелок: на поясе ноль (верх пришпилен), книзу нарастает;
	// передняя панель ложится вперёд-вверх на бёдра, задняя едва
	// назад, вбок почти не расклёшиваем.
	// шнур (2) и узелок (0) не толкаем: они висят на пришпиленных
	// костях Cord, толчок отрывал конец шнура сбоку (рендер v59)
	if (crouch_lift > 0.001 && !(surface_id < 0.5 || (surface_id > 1.5 && surface_id < 2.5))) {
		// v59: не колокол посередине (он скомкивал переднее полотенце
		// горизонтальным валиком-полкой, скрин пользователя), а поворот
		// панели вокруг пояса: на поясе ноль, книзу сдвиг нарастает,
		// низ ложится вперёд на бёдра, верх остаётся под верёвкой.
		float cw = 1.0 - smoothstep(0.66, 0.97, ry);
		cw = cw * cw * (3.0 - 2.0 * cw);
		float front = smoothstep(-0.02, 0.14, VERTEX.z);
		float back = 1.0 - smoothstep(-0.14, -0.02, VERTEX.z);
		float side = clamp(abs(VERTEX.x) / 0.16, 0.0, 1.0);
		VERTEX.z += crouch_lift * cw * (0.068 * front - 0.014 * back);
		VERTEX.x += sign(VERTEX.x) * crouch_lift * cw * 0.018 * side * (1.0 - 0.6 * front);
		VERTEX.y += crouch_lift * cw * (0.052 * front - 0.006 * back);
	}
	// не входить в тело/ноги: только полотенца/бахрома, не верёвка
	if (sway_scale > 0.5) {
		vec2 axis = VERTEX.xz;
		float r = length(axis);
		float min_r = ry > 1.1 ? 0.155 : 0.145;
		if (r < min_r && r > 0.001 && abs(VERTEX.x) < 0.13) {
			VERTEX.xz = axis / r * min_r;
		}
	}
}
void fragment() {
	ALBEDO = texture(atlas_tex, UV).rgb * cloth_tint.rgb;
	ROUGHNESS = 0.9;
}
"""
	m.shader=sh
	m.set_shader_parameter("atlas_tex",atlas_tex)
	return m

func load_state():
	if FileAccess.file_exists(SAVE_PATH):
		var d=JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if d is Dictionary:
			for k in state:if d.has(k):state[k]=d[k]

func snap_state_colors():
	for key in PALETTES:
		var cur=Color.html(str(state.get(key,PALETTES[key][0])))
		var best=PALETTES[key][0];var best_d=1e9
		for hex in PALETTES[key]:
			var c=Color.html(hex)
			var d=(c.r-cur.r)*(c.r-cur.r)+(c.g-cur.g)*(c.g-cur.g)+(c.b-cur.b)*(c.b-cur.b)
			if d<best_d:best_d=d;best=hex
		state[key]=best
func save_state():
	var f=FileAccess.open(SAVE_PATH,FileAccess.WRITE)
	f.store_string(JSON.stringify(state))
	if marks_img and marks_dirty:
		marks_img.save_png(MARKS_PATH)
		if marks_back_img:marks_back_img.save_png(MARKS_BACK_PATH)
		marks_dirty=false

func tint(hex:String,base:Color,max_ratio:float=3.0)->Color:
	# Множитель к базовому цвету атласа: albedo = base * tint = выбранный
	# hex. Для кожи max_ratio большой: чистый жёлтый ffff00 от базы
	# 4a4468 требует tint (3.45, 3.75, 0), зелёный (0, 3.75, 0),
	# синий (0, 0, 2.45), чёрный (0, 0, 0) — старый зажим 3.0 резал
	# жёлтый/зелёный/белый. Волосы/шортики/глаза живут на прежнем 3.0.
	var c=Color.html(hex)
	return Color(clampf(c.r/maxf(.05,base.r),0,max_ratio),
		clampf(c.g/maxf(.05,base.g),0,max_ratio),
		clampf(c.b/maxf(.05,base.b),0,max_ratio))

func hue_color(h:float,key:String="skin")->Color:
	var r=RANGES.get(key,RANGES.skin)
	return Color.from_hsv(h,r[0],r[1])

var save_timer:Timer
func apply_color(key:String):
	# Лёгкий путь ползунка: только материал, без пересборки меша,
	# причёски и без записи PNG на каждый тик (от этого всё висело).
	match key:
		"skin":skin_mat.set_shader_parameter("skin_tint",tint(state.skin,Color.html("4a4468"),16.0))
		"hair":hair_mat.set_shader_parameter("hair_tint",tint(state.hair,Color.html("dcd8ce")))
		"shorts":
			for m in body_shorts_mats:m.albedo_color=tint(state.shorts,Color.html("2e6b4f"))
			for m in shorts_mats:m.set_shader_parameter("cloth_tint",tint(state.shorts,Color.html("2e6b4f")))
		"eyes":
			for m in eye_mats:m.albedo_color=tint(state.eyes,Color.html("3a2d5c"))
	if hunyuan_mat:
		hunyuan_mat.set_shader_parameter("skin_color",Color.html(str(state.skin)))
		hunyuan_mat.set_shader_parameter("cloth_color",Color.html(str(state.shorts)))
		hunyuan_mat.set_shader_parameter("eye_color",Color.html(str(state.eyes)).lerp(Color(0.9,0.97,1.0),0.75))
func queue_save():
	if save_timer==null:
		save_timer=Timer.new();save_timer.one_shot=true;save_timer.wait_time=0.7
		save_timer.timeout.connect(save_state);add_child(save_timer)
	save_timer.start()
func apply_all():
	apply_gender()
	skin_mat.set_shader_parameter("skin_tint",tint(state.skin,Color.html("4a4468"),16.0))
	hair_mat.set_shader_parameter("hair_tint",tint(state.hair,Color.html("dcd8ce")))
	# шортики на теле + полотенчик/пояс Outfit одним цветом
	for m in body_shorts_mats:
		m.albedo_color=tint(state.shorts,Color.html("2e6b4f"))
	for m in shorts_mats:
		m.set_shader_parameter("cloth_tint",tint(state.shorts,Color.html("2e6b4f")))
	for m in eye_mats:
		m.albedo_color=tint(state.eyes,Color.html("3a2d5c"))
	apply_color("skin")
	refresh_buttons()

func load_hunyuan_mesh():
	# Третий персонаж: Hunyuan retopo, наши кости/анимации, кисти мальчика (4 пальца)
	var hy=preload("res://player/Hunyuan.glb").instantiate()
	var hsk=hy.get_node("Char/Skeleton3D")
	hunyuan_mesh=hsk.get_node("HunyuanBody").mesh
	hy.free()

func setup_hunyuan_material():
	# Зоны в vertex color: R кожа, G шортики, B светящиеся глаза. UV у Hunyuan нет.
	hunyuan_mat=ShaderMaterial.new()
	var sh=Shader.new()
	sh.code="""
shader_type spatial;
render_mode cull_disabled;
uniform vec4 skin_color : source_color = vec4(0.29,0.27,0.41,1.0);
uniform vec4 cloth_color : source_color = vec4(0.18,0.42,0.31,1.0);
uniform vec4 eye_color : source_color = vec4(0.85,0.95,1.0,1.0);
void fragment() {
	vec3 zone = COLOR.rgb;
	vec3 col = skin_color.rgb * zone.r + cloth_color.rgb * zone.g + eye_color.rgb * zone.b;
	ALBEDO = col;
	ROUGHNESS = 0.65;
	EMISSION = eye_color.rgb * zone.b * 1.6;
}
"""
	hunyuan_mat.shader=sh

# v72: голову уменьшили костью Head x0.93 (v64), а волосы остались
# прежнего размера и выглядели огромными. Масштабируем меш волос вокруг
# центра головы пропорционально (девочке сильнее — у неё пучок/косы).
func copy_blend_shapes(src:Mesh,out:ArrayMesh)->void:
	# v73: ArrayMesh без blend shapes спамил set_blend_shape_value
	# (3320 ошибок): анимации дёргают Joy/Blink, а пересобранный меш
	# терял их. Копируем имена; массивы поверхностей передаём ниже.
	out.set_blend_shape_mode(src.get_blend_shape_mode())
	for i in src.get_blend_shape_count():
		out.add_blend_shape(src.get_blend_shape_name(i))

func shrink_hair(src:Mesh,factor:float)->Mesh:
	var out=ArrayMesh.new()
	copy_blend_shapes(src,out)
	var center=Vector3(0.0,1.80,-0.02)
	for si in src.get_surface_count():
		var arrays=src.surface_get_arrays(si)
		var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX].duplicate()
		for i in verts.size():
			verts[i]=center+(verts[i]-center)*factor
		arrays[Mesh.ARRAY_VERTEX]=verts
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,src.surface_get_blend_shape_arrays(si))
		out.surface_set_material(si,src.surface_get_material(si))
	return out

# v72: нормальный топик девочки. Раньше поверхность Flax лежала ровно
# на коже (местами на 3 мм ВНУТРИ неё): тонула в груди, по бокам входила
# в кожу, верхняя линия сзади почти как спереди. Теперь: вынос наружу
# по нормали (толщина ткани, по бокам чуть больше), верхняя линия сзади
# плавно ниже, низ ленты чуть шире. Шорты той же поверхности (y<1.05)
# не трогаем.
# Настоящие кромки исходной ленты Flax по углу вокруг торса
# (0 перед, 90 бок/подмышка, 180 зад), замерено по Girl.glb.
# Исходник НЕ гладкий: передняя панель 1.199..1.347, задняя
# 1.133..1.305, между ними под подмышкой диагональный переход
# с провалом верхней кромки до 1.273 на 115 градусах. v73
# считала исходные кромки гладкими по dir_z, поэтому нижняя
# кромка под подмышкой поднималась горбом 1.191 против 1.171
# спереди и 1.163 сзади (ступенька/впадина), а верхняя клином
# ныряла до 1.263. u теперь считается от настоящих кромок:
# u=0 на нижней кромке и u=1 на верхней при любом угле, а
# новые кромки — одна ровная плавная линия: низ перед 1.171
# (чуть припущен), бок 1.167, зад лишь совсем чуть ниже 1.163;
# верх перед 1.353, бок 1.299, верх зада как был 1.245.
const TOP_ORIG_LOW=[[0.0,1.199],[80.0,1.199],[85.0,1.195],[90.0,1.187],[95.0,1.174],[100.0,1.159],[105.0,1.150],[110.0,1.143],[115.0,1.137],[125.0,1.133],[180.0,1.133]]
const TOP_ORIG_HIGH=[[0.0,1.347],[80.0,1.347],[85.0,1.324],[90.0,1.306],[95.0,1.298],[100.0,1.291],[105.0,1.284],[110.0,1.277],[115.0,1.273],[125.0,1.281],[140.0,1.305],[180.0,1.305]]
func _top_edge(pts:Array,a_deg:float)->float:
	for i in range(pts.size()-1):
		if a_deg<=pts[i+1][0]:
			var f=clampf((a_deg-pts[i][0])/maxf(0.001,pts[i+1][0]-pts[i][0]),0.0,1.0)
			return lerpf(pts[i][1],pts[i+1][1],f)
	return pts[pts.size()-1][1]
func _top_transform(v:Vector3,n:Vector3)->Vector3:
	if v.y<1.05:return v # шорты той же поверхности не трогаем
	var a=rad_to_deg(atan2(absf(v.x),v.z+0.01)) # 0 перед, 90 бок, 180 зад
	var orig_low=_top_edge(TOP_ORIG_LOW,a)
	var orig_high=_top_edge(TOP_ORIG_HIGH,a)
	var t=smoothstep(0.0,1.0,(1.0-cos(deg_to_rad(a)))*0.5)
	var new_low=lerpf(1.171,1.163,t)
	var new_high=lerpf(1.353,1.245,t)
	var u=clampf((v.y-orig_low)/maxf(0.02,orig_high-orig_low),0.0,1.0)
	v.y=lerpf(new_low,new_high,u)
	# верхний боковой угол передней панели (x до 0.193 при контуре
	# торса ~0.17) торчал под подмышкой клапаном-ухом: поджимаем
	# угол к торсу и не даём верхней кромке на боку подниматься
	# выше плавной линии перед->бок->зад
	var bell=smoothstep(65.0,85.0,a)*(1.0-smoothstep(100.0,120.0,a))
	var tuck=smoothstep(0.75,1.0,u)*bell
	v.x*=1.0-0.11*tuck
	v.z=-0.01+(v.z+0.01)*(1.0-0.11*tuck)
	v.y=minf(v.y,_top_edge([[0.0,1.36],[70.0,1.355],[80.0,1.318],[90.0,1.292],[100.0,1.27],[115.0,1.256],[140.0,1.247],[180.0,1.247]],a))
	# вынос по нормали с запасом: исходная ткань лежала на 5 мм
	# ВНУТРИ кожи груди, 14 мм спереди дают ~9 мм зазора, по
	# бокам чуть больше (кожа подмышки едет за плечом/рукой,
	# ткань почти только за Chest). У кромок нормали загиба
	# смотрят вниз/внутрь — вынос по ним делал шип-клапан под
	# подмышкой: направление прижимаем к радиальному наружу,
	# а у самих кромок вынос меньше, край лежит ближе к телу.
	var radial=Vector3(v.x,0.0,v.z+0.01)
	radial=radial.normalized() if radial.length()>0.001 else Vector3(0,0,1)
	var dir=n
	dir.y=maxf(dir.y,-0.15)
	if dir.length()<0.3 or dir.normalized().dot(radial)<0.25:
		dir=radial
	else:
		dir=(dir.normalized()*0.65+radial*0.35).normalized()
	var side=clampf(absf(n.x),0.0,1.0)
	var rim=0.55+0.45*pow(sin(PI*u),0.5)
	# вершины загиба/внутренней стороны ленты (нормаль вниз)
	# выносим слабо, иначе внутренняя оболочка вылезает сквозь
	# внешнюю клапаном-шипом под подмышкой
	var fold=clampf(1.0+n.y*0.9,0.15,1.0)
	v+=dir*(0.014+0.004*side)*rim*fold
	return v

func make_girl_top(src:Mesh,skin:Skin=null)->Mesh:
	var out=ArrayMesh.new()
	copy_blend_shapes(src,out)
	# Часть угловых вершин ленты взвешена на UpperArm/Shoulder
	# (до 75%): угол топика ехал за рукой и торчал под подмышкой
	# клапаном-ухом, а при поднятой руке отрывался от ленты.
	# Топик — ткань на торсе: вес руки/плеча переносим на Chest.
	var chest_bone=-1
	var arm_bones={}
	if skin:
		for bi in skin.get_bind_count():
			var bn=skin.get_bind_name(bi)
			if bn=="Chest":chest_bone=bi
			elif bn.begins_with("UpperArm") or bn.begins_with("Shoulder") or bn.begins_with("Forearm"):
				arm_bones[bi]=true
	for si in src.get_surface_count():
		var arrays=src.surface_get_arrays(si)
		var mat=src.surface_get_material(si)
		var blends:Array=src.surface_get_blend_shape_arrays(si)
		if mat!=null and mat.resource_name=="Flax":
			var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX].duplicate()
			var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			if chest_bone>=0 and arrays[Mesh.ARRAY_BONES] is PackedInt32Array and arrays[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array:
				var bones:PackedInt32Array=arrays[Mesh.ARRAY_BONES].duplicate()
				var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS].duplicate()
				var per=weights.size()/maxi(1,verts.size())
				for i in verts.size():
					if verts[i].y<1.05:continue
					for k in per:
						if arm_bones.has(bones[i*per+k]):
							bones[i*per+k]=chest_bone
				arrays[Mesh.ARRAY_BONES]=bones
				arrays[Mesh.ARRAY_WEIGHTS]=weights
			for i in verts.size():
				var n=normals[i] if i<normals.size() else Vector3(0,0,1)
				verts[i]=_top_transform(verts[i],n)
			arrays[Mesh.ARRAY_VERTEX]=verts
			# Blend массивы в Godot АБСОЛЮТНЫЕ, а Joy анимации
			# дёргают до 0.65 в Idle и до 1.0 в Pet/Feed. v73
			# в blend правилась только высота, без выноса по
			# нормали: Joy тянул ткань обратно внутрь груди
			# (исходная Flax на 5 мм внутри кожи) — грудь
			# торчала сквозь топик пятном. Тот же полный
			# трансформ в blend: морф-дельта торса нулевая,
			# поэтому Joy топик больше не двигает вовсе.
			for bi in blends.size():
				var barr:Array=blends[bi].duplicate()
				if barr.size()>Mesh.ARRAY_VERTEX and barr[Mesh.ARRAY_VERTEX] is PackedVector3Array:
					var bverts:PackedVector3Array=barr[Mesh.ARRAY_VERTEX].duplicate()
					for i in mini(bverts.size(),verts.size()):
						var n=normals[i] if i<normals.size() else Vector3(0,0,1)
						bverts[i]=_top_transform(bverts[i],n)
					barr[Mesh.ARRAY_VERTEX]=bverts
					blends[bi]=barr
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,blends)
		out.surface_set_material(si,mat)
	return out


func load_girl_meshes():
	var girl=preload("res://player/Girl.glb").instantiate()
	var gsk=girl.get_node("Char/Skeleton3D")
	girl_meshes={"body":make_girl_top(gsk.get_node("mesh_0_007").mesh,gsk.get_node("mesh_0_007").skin),
		"hair":shrink_hair(gsk.get_node("Hair").mesh,0.87),
		"outfit":gsk.get_node("Outfit").mesh,
		"eyes":gsk.get_node("Starlight_008").mesh}
	girl.free()

func apply_gender():
	climber.set_gender(int(state.gender))
	if int(state.gender)==2:
		body.mesh=hunyuan_mesh
		body.set_surface_override_material(0,hunyuan_mat)
		outfit.visible=false;eyes_node.visible=false;hair_node.visible=false
		return
	outfit.visible=true;eyes_node.visible=true
	var meshes=girl_meshes if int(state.gender)==1 else boy_meshes
	body.mesh=meshes.body
	outfit.mesh=meshes.outfit
	eyes_node.mesh=meshes.eyes
	body.set_surface_override_material(0,skin_mat)
	for i in body_shorts_mats.size():
		body.set_surface_override_material(i+1,body_shorts_mats[i])
	for i in outfit.mesh.get_surface_count():
		if i<shorts_mats.size():
			shorts_mats[i].set_shader_parameter("surface_id",cloth_surface_id(outfit.mesh,i))
			outfit.set_surface_override_material(i,shorts_mats[i])
	for i in eye_mats.size():
		eyes_node.set_surface_override_material(i,eye_mats[i])
	apply_hair_style()

func apply_hair_style():
	var style=int(state.hair_style)
	hair_node.visible=style!=3
	hair_node.scale=Vector3.ONE
	hair_node.position=Vector3.ZERO
	var base=(girl_meshes if int(state.gender)==1 else boy_meshes).hair
	var key=str(int(state.gender))+"_"+str(style)
	if style==0 or style==3:
		hair_node.mesh=base
	else:
		if not hair_meshes.has(key):
			hair_meshes[key]=make_hair_variant(style,base)
		hair_node.mesh=hair_meshes[key]
	hair_node.set_surface_override_material(0,hair_mat)

func make_hair_variant(style,base)->Mesh:
	var src:Mesh=base
	var out=ArrayMesh.new()
	copy_blend_shapes(src,out)
	for s in src.get_surface_count():
		var arrays=src.surface_get_arrays(s)
		var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX].duplicate()
		for i in verts.size():
			var v=verts[i]
			if style==1:
				verts[i]=Vector3(v.x*1.07,1.70+(v.y-1.70)*.84+.015,v.z*1.07)
			elif style==2:
				var y=v.y
				if y<1.86 and v.z<0.03:y=1.86+(y-1.86)*1.55
				verts[i]=Vector3(v.x*1.05,y,v.z*1.05)
		arrays[Mesh.ARRAY_VERTEX]=verts
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,src.surface_get_blend_shape_arrays(s))
		out.surface_set_material(s,src.surface_get_material(s))
	return out

func hex_color(hex:String)->Color:return Color.html("#"+hex)

func make_label(text:String,size:int=15,color:String="523428",
		align:HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT)->Label:
	var l=Label.new();l.text=text;l.horizontal_alignment=align
	l.add_theme_font_override("font",load("res://assets/art/DejaVuSerif-Bold.ttf"))
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",hex_color(color))
	return l

func style_box(bg:String,border:String="C59047")->StyleBoxFlat:
	var sb=StyleBoxFlat.new();sb.bg_color=hex_color(bg);sb.border_color=hex_color(border)
	sb.set_border_width_all(1);sb.set_corner_radius_all(3);sb.set_content_margin_all(6)
	return sb

func make_button(text:String,selected:bool=false)->Button:
	var b=Button.new();b.text=text
	b.add_theme_font_override("font",load("res://assets/art/DejaVuSerif-Bold.ttf"))
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_color_override("font_color",hex_color("FFECC9"))
	b.add_theme_color_override("font_hover_color",Color.WHITE)
	b.add_theme_stylebox_override("normal",style_box("975530" if selected else "234649"))
	b.add_theme_stylebox_override("hover",style_box("A65823" if selected else "2E5A5C"))
	b.add_theme_stylebox_override("pressed",style_box("975530"))
	return b

func refresh_button(b:Button,selected:bool):
	if b:b.add_theme_stylebox_override("normal",style_box("975530" if selected else "234649"))

func palette_row(title:String,key:String)->VBoxContainer:
	# Классические квадратики палитры, как раньше: 16 нормальных
	# цветов, выбранный с белой рамкой. Никаких ползунков и кислоты.
	var box=VBoxContainer.new();box.add_theme_constant_override("separation",2)
	box.add_child(make_label(title))
	var grid=GridContainer.new();grid.columns=8
	grid.add_theme_constant_override("h_separation",4)
	grid.add_theme_constant_override("v_separation",4)
	swatches[key]=[]
	for hex in PALETTES[key]:
		var b=Button.new()
		b.custom_minimum_size=Vector2(36,26)
		b.tooltip_text="#"+hex
		b.pressed.connect(func():
			state[key]=hex;apply_color(key);refresh_swatches();queue_save())
		grid.add_child(b)
		swatches[key].append([b,hex])
	box.add_child(grid)
	return box
func refresh_swatches():
	for key in swatches:
		for pair in swatches[key]:
			var b=pair[0];var hex=pair[1]
			var selected=str(state.get(key,""))==hex
			var sb=StyleBoxFlat.new()
			sb.bg_color=Color.html(hex)
			sb.border_color=Color.WHITE if selected else Color(0.25,0.18,0.12,0.85)
			sb.set_border_width_all(3 if selected else 1)
			sb.set_corner_radius_all(3)
			b.add_theme_stylebox_override("normal",sb)
			b.add_theme_stylebox_override("hover",sb)
			b.add_theme_stylebox_override("pressed",sb)
			b.text="✓" if selected else ""
			b.add_theme_color_override("font_color",Color.WHITE)
			b.add_theme_color_override("font_outline_color",Color(0,0,0,0.7))
			b.add_theme_constant_override("outline_size",4)
func refresh_buttons():
	refresh_swatches()
	refresh_button(girl_btn,int(state.gender)==1)
	refresh_button(boy_btn,int(state.gender)==0)
	refresh_button(hunyuan_btn,int(state.gender)==2)
	if style_btn:style_btn.text="Причёска: "+HAIR_NAMES[int(state.hair_style)]
	refresh_button(brush_btn,not erase)
	refresh_button(cloth_btn,erase)
	if symmetry_btn:
		symmetry_btn.text="Симметрия выключена" if asymmetric else "Симметрия включена"
		refresh_button(symmetry_btn,not asymmetric)

func build_ui():
	var btn=make_button("Редактор (V)")
	btn.position=Vector2(28,138) # v66: ниже полосок HP/выносливости и Скиллов
	btn.pressed.connect(open_editor)
	add_child(btn)
	panel=PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	panel.offset_left=-441;panel.offset_right=-21
	panel.offset_top=-340;panel.offset_bottom=340
	panel.visible=false
	var paper=StyleBoxTexture.new()
	paper.texture=load("res://assets/art/ui-texture.png")
	paper.set_content_margin_all(40)
	panel.add_theme_stylebox_override("panel",paper)
	add_child(panel)
	var stack=VBoxContainer.new();panel.add_child(stack)
	customize_box=VBoxContainer.new()
	customize_box.add_theme_constant_override("separation",4) # третий ряд кожи влез в панель
	stack.add_child(customize_box)
	customize_box.add_child(make_label("Создание персонажа",22,"523428",HORIZONTAL_ALIGNMENT_CENTER))
	var nick=LineEdit.new()
	nick.text=str(state.get("name","Искра"));nick.max_length=18
	nick.alignment=HORIZONTAL_ALIGNMENT_CENTER
	nick.add_theme_font_override("font",load("res://assets/art/DejaVuSerif-Bold.ttf"))
	nick.add_theme_font_size_override("font_size",16)
	nick.custom_minimum_size=Vector2(0,34)
	nick.text_changed.connect(func(t):state["name"]=t;save_state())
	customize_box.add_child(nick)
	var gender_row=HBoxContainer.new()
	gender_row.add_theme_constant_override("separation",10)
	girl_btn=make_button("Девочка",int(state.gender)==1)
	boy_btn=make_button("Мальчик",int(state.gender)==0)
	girl_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	boy_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	girl_btn.pressed.connect(func():state.gender=1;apply_all();save_state())
	boy_btn.pressed.connect(func():state.gender=0;apply_all();save_state())
	hunyuan_btn=make_button("Hunyuan",int(state.gender)==2)
	hunyuan_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hunyuan_btn.pressed.connect(func():state.gender=2;apply_all();save_state())
	gender_row.add_child(girl_btn);gender_row.add_child(boy_btn);gender_row.add_child(hunyuan_btn)
	customize_box.add_child(gender_row)
	customize_box.add_child(palette_row("Кожа","skin"))
	style_btn=make_button("")
	style_btn.pressed.connect(func():
		state.hair_style=(int(state.hair_style)+1)%HAIR_NAMES.size()
		apply_all();save_state())
	customize_box.add_child(style_btn)
	customize_box.add_child(palette_row("Волосы","hair"))
	customize_box.add_child(palette_row("Шортики / полотенчик","shorts"))
	customize_box.add_child(palette_row("Обводка глаз","eyes"))
	var brush_open=make_button("Магическая кисть")
	brush_open.custom_minimum_size=Vector2(0,45)
	brush_open.pressed.connect(start_ink)
	customize_box.add_child(brush_open)
	var done=make_button("Готово",true)
	done.custom_minimum_size=Vector2(0,44)
	done.pressed.connect(close_editor)
	customize_box.add_child(done)
	# магическая кисть как в DragonStudio
	magic_box=VBoxContainer.new()
	magic_box.add_theme_constant_override("separation",10)
	magic_box.visible=false
	stack.add_child(magic_box)
	magic_box.add_child(make_label("Магическая кисть",22,"523428",HORIZONTAL_ALIGNMENT_CENTER))
	magic_box.add_child(make_label("Рисуй мышкой прямо по лицу"))
	var tool_row=HBoxContainer.new()
	tool_row.add_theme_constant_override("separation",10)
	brush_btn=make_button("Кисть",true)
	cloth_btn=make_button("Тряпочка")
	brush_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cloth_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	brush_btn.custom_minimum_size=Vector2(0,56)
	cloth_btn.custom_minimum_size=Vector2(0,56)
	brush_btn.pressed.connect(func():erase=false;refresh_buttons())
	cloth_btn.pressed.connect(func():erase=true;refresh_buttons())
	tool_row.add_child(brush_btn);tool_row.add_child(cloth_btn)
	magic_box.add_child(tool_row)
	magic_box.add_child(palette_row("Цвет свечения","brush"))
	symmetry_btn=make_button("Симметрия включена",true)
	symmetry_btn.pressed.connect(func():asymmetric=not asymmetric;refresh_buttons())
	magic_box.add_child(symmetry_btn)
	var undo_row=HBoxContainer.new()
	undo_row.add_theme_constant_override("separation",10)
	var undo_btn=make_button("Отменить штрих")
	var clear_btn=make_button("Очистить всё")
	undo_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	clear_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	undo_btn.pressed.connect(undo_stroke)
	clear_btn.pressed.connect(func():
		remember_stroke();marks_img.fill(Color(0,0,0,0));marks_back_img.fill(Color(0,0,0,0));upload_marks())
	undo_row.add_child(undo_btn);undo_row.add_child(clear_btn)
	magic_box.add_child(undo_row)
	magic_box.add_child(make_label("Ctrl + Z    •    вернуть прошлый штрих",14))
	var apply_row=HBoxContainer.new()
	apply_row.add_theme_constant_override("separation",10)
	var cancel_btn=make_button("Отмена")
	var apply_btn=make_button("Применить",true)
	cancel_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	apply_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cancel_btn.custom_minimum_size=Vector2(0,44)
	apply_btn.custom_minimum_size=Vector2(0,44)
	cancel_btn.pressed.connect(func():finish_ink(false))
	apply_btn.pressed.connect(func():finish_ink(true))
	apply_row.add_child(cancel_btn);apply_row.add_child(apply_btn)
	magic_box.add_child(apply_row)
	# поворот превью как в DragonStudio
	rotate_box=HBoxContainer.new()
	rotate_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	rotate_box.offset_left=-330;rotate_box.offset_right=-110
	rotate_box.offset_top=-56;rotate_box.offset_bottom=-18
	rotate_box.add_theme_constant_override("separation",8)
	rotate_box.visible=false
	var rot_l=make_button("‹")
	var rot_c=make_button("Прямо")
	var rot_r=make_button("›")
	rot_l.custom_minimum_size=Vector2(48,36)
	rot_c.custom_minimum_size=Vector2(110,36)
	rot_r.custom_minimum_size=Vector2(48,36)
	rot_l.pressed.connect(func():climber.model.rotation.y-=deg_to_rad(30.0))
	rot_c.pressed.connect(func():climber.model.rotation.y=saved_model_yaw)
	rot_r.pressed.connect(func():climber.model.rotation.y+=deg_to_rad(30.0))
	rotate_box.add_child(rot_l);rotate_box.add_child(rot_c);rotate_box.add_child(rot_r)
	add_child(rotate_box)
	refresh_buttons()

func open_editor():
	if panel.visible:return
	panel.visible=true
	rotate_box.visible=true
	climber.editor_open=true
	climber.velocity=Vector3.ZERO
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	saved_cam={"yaw":climber.yaw,"pitch":climber.pitch,"distance":climber.distance}
	saved_model_yaw=climber.model.rotation.y
	climber.yaw=climber.model.rotation.y
	climber.pitch=0.08
	climber.distance=2.6

func close_editor():
	# Выход только по кнопке «Готово».
	if painting:finish_ink(true)
	panel.visible=false
	rotate_box.visible=false
	climber.editor_open=false
	climber.model.rotation.y=saved_model_yaw
	if not saved_cam.is_empty():
		climber.yaw=saved_cam.yaw;climber.pitch=saved_cam.pitch
		climber.distance=saved_cam.distance
	save_state()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _process(dt):
	# A/D крутят персонажа и в редакторе, и в магической кисти
	if panel.visible:
		var dir=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
		if dir!=0.0:climber.model.rotation.y+=dir*dt*1.9
func _unhandled_input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode==KEY_V and not panel.visible:
			open_editor();return
		if panel.visible and painting and e.keycode==KEY_Z and e.ctrl_pressed:
			undo_stroke();return
		if panel.visible:
			return # Esc/движение/прыжок редактор не закрывают
	if not panel.visible:return
	var panel_rect=panel.get_global_rect()
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT and painting:
		dragging=e.pressed # правой кнопкой крутить и в кисти
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if panel_rect.has_point(e.position):
			dragging=false;stroke_down=false;return
		if painting:
			stroke_down=e.pressed
			if e.pressed:
				remember_stroke()
				last_uv=pick_face(e.position)
				if last_uv.x>=0:stroke_segment(last_uv,last_uv)
			else:
				last_uv=Vector2(-1,-1)
		else:
			dragging=e.pressed
	elif e is InputEventMouseMotion:
		if painting and stroke_down:
			var uv=pick_face(e.position)
			if uv.x>=0:
				if last_uv.x>=0:stroke_segment(last_uv,uv)
				else:stroke_segment(uv,uv)
				last_uv=uv
		elif dragging:
			climber.model.rotation.y+=e.relative.x*0.01

# ---------- магическая кисть: луч по треугольникам лица, как в DragonStudio ----------
func build_pick_triangles():
	pick_tris.clear()
	var arrays=body.mesh.surface_get_arrays(0)
	var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var uvs:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var bones:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
	var idx:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var skeleton=body.get_parent() as Skeleton3D
	if skeleton:skeleton.force_update_all_bone_transforms()
	var bone_mats=[]
	var skin_res=body.skin
	if skin_res and skeleton:
		for i in skin_res.get_bind_count():
			var bi=skeleton.find_bone(skin_res.get_bind_name(i))
			bone_mats.append(skeleton.get_bone_global_pose(bi)*skin_res.get_bind_pose(i) if bi>=0 else Transform3D.IDENTITY)
	var per_vertex=8 if verts.size()>0 and bones.size()>=verts.size()*8 else 4
	var world=[]
	world.resize(verts.size())
	for vi in verts.size():
		var p=verts[vi]
		# только лицо/голова нужны, но считаем все вершины поверхности кожи
		if bone_mats.size()>0:
			var acc=Vector3.ZERO;var tw=0.0
			for k in per_vertex:
				var bi=bones[vi*per_vertex+k];var w=weights[vi*per_vertex+k]
				if w<=0.0 or bi<0 or bi>=bone_mats.size():continue
				acc+=(bone_mats[bi]*p)*w;tw+=w
			if tw>0.0:p=acc/tw
		world[vi]=body.global_transform*p
	if idx.size()>=3:
		for t in range(0,idx.size()-2,3):
			var a=idx[t];var b=idx[t+1];var c=idx[t+2]
			pick_tris.append([world[a],world[b],world[c],uvs[a],uvs[b],uvs[c]])

func pick_face(screen_pos:Vector2)->Vector2:
	var cam=climber.cam
	var origin=cam.project_ray_origin(screen_pos)
	var dir=cam.project_ray_normal(screen_pos)
	var best_t=1e9;var best_uv=Vector2(-1,-1);var best_local=Vector3.ZERO
	for tri in pick_tris:
		var a=tri[0];var b=tri[1];var c=tri[2]
		var e1=b-a;var e2=c-a
		var pvec=dir.cross(e2);var det=e1.dot(pvec)
		if absf(det)<1e-9:continue
		var inv=1.0/det;var tvec=origin-a
		var u=tvec.dot(pvec)*inv
		if u<-0.001 or u>1.001:continue
		var qvec=tvec.cross(e1);var v=dir.dot(qvec)*inv
		if v<-0.001 or u+v>1.001:continue
		var t=e2.dot(qvec)*inv
		if t<=0.0 or t>=best_t:continue
		best_t=t
		best_uv=tri[3]*(1.0-u-v)+tri[4]*u+tri[5]*v
		best_local=climber.model.global_transform.affine_inverse()*(origin+dir*t)
	if best_uv.x<FACE_U0 or best_uv.x>FACE_U1 or best_uv.y<FACE_V0 or best_uv.y>FACE_V1:
		return Vector2(-1,-1)
	pick_side=1 if best_local.z>=0.0 else -1
	return Vector2((best_uv.x-FACE_U0)/(FACE_U1-FACE_U0),
		(best_uv.y-FACE_V0)/(FACE_V1-FACE_V0))*511.0

func stroke_segment(a:Vector2,b:Vector2,side=0):
	if side==0:side=pick_side
	var img=marks_img if side>=0 else marks_back_img
	var r=9.0 if erase else 2.1 # как в DragonStudio
	var col=Color(0,0,0,0) if erase else Color.html(state.brush)
	var min_x=maxi(0,int(floor(minf(a.x,b.x)-r)))
	var max_x=mini(511,int(ceil(maxf(a.x,b.x)+r)))
	var min_y=maxi(0,int(floor(minf(a.y,b.y)-r)))
	var max_y=mini(511,int(ceil(maxf(a.y,b.y)+r)))
	var delta=b-a;var len2=maxf(0.0001,delta.length_squared())
	for y in range(min_y,max_y+1):
		for x in range(min_x,max_x+1):
			var p=Vector2(x,y)-a
			var tt=clampf(p.dot(delta)/len2,0.0,1.0)
			if (p-delta*tt).length_squared()>r*r:continue
			img.set_pixel(x,y,col)
			if not asymmetric:
				var mp=mirror_point(float(x),float(y),side)
				var mx=int(round(mp.x));var my=int(round(mp.y))
				if mx>=0 and mx<512 and my>=0 and my<512:img.set_pixel(mx,my,col)
	upload_marks()

func upload_marks():
	marks_dirty=true
	if marks_tex:marks_tex.update(marks_img)
	if marks_back_tex and marks_back_img:marks_back_tex.update(marks_back_img)

func remember_stroke():
	if undo_stack.size()>=12:undo_stack.remove_at(0)
	undo_stack.append([marks_img.duplicate(),marks_back_img.duplicate()])

func undo_stroke():
	if undo_stack.is_empty():return
	var pair=undo_stack[undo_stack.size()-1]
	marks_img=pair[0];marks_back_img=pair[1]
	undo_stack.remove_at(undo_stack.size()-1)
	upload_marks()

var saved_marks:Image
var saved_marks_back:Image
var marks_dirty=false
func start_ink():
	if int(state.gender)==2:return # у Hunyuan нет UV, кисть по лицу не работает
	painting=true;erase=false;stroke_down=false
	saved_marks=marks_img.duplicate();saved_marks_back=marks_back_img.duplicate()
	customize_box.visible=false;magic_box.visible=true
	rotate_box.visible=false
	climber.model.rotation.y=saved_model_yaw
	# лицо увеличивается, как в DragonStudio: камера близко к лицу,
	# персонаж по центру свободной части экрана (панель справа)
	climber.yaw=saved_model_yaw
	climber.pitch=0.02
	climber.distance=0.85
	climber.face_zoom=true
	if climber.ap:
		climber.ap.play("Idle");climber.ap.seek(0.0,true);climber.ap.pause()
	build_pick_triangles()
	refresh_buttons()

func finish_ink(accept:bool):
	if accept:
		save_state()
	elif saved_marks:
		marks_img=saved_marks;marks_back_img=saved_marks_back;upload_marks()
	painting=false;undo_stack.clear();stroke_down=false
	climber.face_zoom=false
	climber.pitch=0.08;climber.distance=2.6
	customize_box.visible=true;magic_box.visible=false
	rotate_box.visible=panel.visible
	if climber.ap:climber.ap.play()
	refresh_buttons()
