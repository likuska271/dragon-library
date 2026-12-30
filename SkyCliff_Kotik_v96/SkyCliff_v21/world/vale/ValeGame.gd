extends "res://world/Mountain.gd"
# v82: наш персонаж и вся механика SkyCliff на карте Приливной долины
# (SkyCliff_Vale_v5). Карта — дочерний узел Vale (World.gd), дракон
# Skyrider оставлен как был. Здесь: герой, сумка/редактор/скиллы/чат,
# HP/выносливость, смерть, костёр, манекен, мечи по карте, кабаны,
# энты, скелеты, две ночи (DayCycle), карта сверху на M.
# v89: камни и палки накиданы по долине (просьба Anzhelika 2026-12-26),
# подбираются на E и респаунятся на месте, как в горном лесу.

var vale
var vale_map
var teleport_menu:PanelContainer
var life
var kicked_corpses:Array=[] # v85: летящие от пинка трупы
var riding:=false
var climb_tree=null # {center:Vector2,r:float,top:float,angle:float}
var ground_body:StaticBody3D
var ground_shape:CollisionShape3D
var ground_center:=Vector2(1e9,1e9)
var hero_old:=Vector3.ZERO
const SPAWN_XZ:=Vector2(0,54) # деревня, как visit(1) карты
const GROUND_SIZE:=256.0
const GROUND_STEP:=2.0

class ValeForest:
	# Адаптер под API ForestMap, который ждут Mountain/Climber:
	# surface_h/ground_h/foes/built/arch_x/path_x.
	var vale
	var foes:Array=[]
	var built:=true
	var hero
	func surface_h(x:float,z:float)->float:return vale.ground(x,z)
	func ground_h(x:float,z:float)->float:return vale.ground(x,z)
	func surface_normal(x:float,z:float)->Vector3:
		var e:=1.2
		var dx:=surface_h(x+e,z)-surface_h(x-e,z)
		var dz:=surface_h(x,z+e)-surface_h(x,z-e)
		return Vector3(-dx,2.0*e,-dz).normalized()
	func arch_x()->float:return 0.0
	func path_x(z:float)->float:return vale.path_x(z)

func hero_pos()->Vector3:return $Climber.global_position
func hero_yaw()->float:return $Climber.yaw
func hero_eye_pos()->Vector3:return $Climber.global_position+Vector3.UP*1.73

func _ready()->void:
	vale=$Vale
	vale.hero_mode=true
	vale.host=self
	vale.external_sky=true
	# небо/солнце карты Vale выключаем: дальше наши две ночи
	for child in vale.get_children():
		if child is WorldEnvironment:child.queue_free()
	if vale.sun:vale.sun.light_energy=0.0; vale.sun.shadow_enabled=false; vale.sun.visible=false
	var vf:=ValeForest.new(); vf.vale=vale; vf.hero=$Climber
	forest=vf
	# спавн героя в деревне
	var sy:float=vale.ground(SPAWN_XZ.x,SPAWN_XZ.y)
	$Climber.spawn_override=Vector3(SPAWN_XZ.x,sy+0.1,SPAWN_XZ.y)
	$Climber.global_position=$Climber.spawn_override
	$Climber.yaw=0.0
	$Climber.model.rotation.y=PI
	$Climber.focus=$Climber.global_position+Vector3.UP*1.62
	hero_old=$Climber.global_position
	# механика: сумка, редактор персонажа, скиллы, чат
	bag_ui=preload("res://ui/Bag.gd").new(); bag_ui.name="BagUI"; bag_ui.climber=$Climber; add_child(bag_ui)
	var editor=preload("res://ui/Editor.gd").new(); editor.name="EditorUI"; editor.climber=$Climber; add_child(editor)
	var skills=preload("res://ui/Skills.gd").new(); skills.name="Skills"; skills.hero=$Climber; add_child(skills)
	var chat=preload("res://ui/Chat.gd").new(); chat.name="ChatUI"; chat.climber=$Climber; add_child(chat)
	(func(): if not $Climber.override_input: editor.open_editor()).call_deferred()
	route=[[0,0,0,1],[0,0,0,1],[0,0,0,1],[0,0,0,1],[0,0,0,1],[0,0,0,1],[0,0,0,1],[0,0,0,1],[0,0,0,1]]
	build_ground_body()
	rebuild_ground(true)
	build_dummy_vale()
	build_weapon()
	build_bag3d()
	build_foes()
	build_life()
	scatter_resources_vale()
	build_cheat_sheet()
	build_campfire(Vector3(3.2,sy,49.0),true)
	# небо двух ночей и свет как в основной игре
	var sky:=Sky.new()
	var sm:=ShaderMaterial.new()
	sm.shader=preload("res://world/sky/Sunset.gdshader")
	sm.set_shader_parameter("dusk",preload("res://world/sky/Dusk.jpg"))
	sky_mat=sm
	sky.sky_material=sm
	env.sky=sky
	env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c4ccfa")
	env.ambient_light_sky_contribution=0.0
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=0.98
	env.fog_enabled=true
	env.fog_density=.0018 # v82: долина большая, туман основной карты её съедал
	env.fog_light_color=Color("e1b5c5")
	env.fog_sky_affect=.07
	env.fog_sun_scatter=.025
	var world_env:=WorldEnvironment.new()
	world_env.environment=env
	add_child(world_env)
	add_child(sun)
	sun.look_at(Vector3(.56,-.56,.795))
	sun.light_color=Color("ffcc92")
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=190.0 # v82: масштаб долины
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_bias=.06
	sun.shadow_blur=10.0
	sun.shadow_opacity=.68
	sun.light_angular_distance=6.0
	sun.directional_shadow_blend_splits=true
	add_child(fill)
	fill.look_at(Vector3(.55,-.45,-.66))
	fill.light_color=Color("ffdac2")
	lighting()
	var rim_sh:=Shader.new()
	rim_sh.code="shader_type spatial;\nrender_mode blend_add, depth_draw_never, cull_back, unshaded;\nvoid fragment(){float f=pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),2.8);ALBEDO=vec3(1.,.82,.55);ALPHA=f*.26;}"
	var rim_mat:=ShaderMaterial.new(); rim_mat.shader=rim_sh
	for mi in $Climber.model.find_children("*","MeshInstance3D",true,false):mi.material_overlay=rim_mat
	cycle=preload("res://world/sky/DayCycle.gd").new()
	cycle.name="DayCycle"; add_child(cycle); cycle.setup(self)
	build_hud()
	build_teleport_menu()
	# карта сверху на M
	var map_layer:=CanvasLayer.new(); map_layer.layer=8; add_child(map_layer)
	vale_map=preload("res://world/vale/ValeMap.gd").new()
	vale_map.name="ValeMap"; vale_map.host=self; vale_map.visible=false
	map_layer.add_child(vale_map)
	vale.eye.position=hero_eye_pos()
	vale.refresh()

func build_hud()->void:
	var layer:=CanvasLayer.new()
	add_child(layer)
	hud=label(layer,19); hud.position=Vector2(28,22)
	var hp_bg:=Panel.new(); hp_bg.position=Vector2(28,50); hp_bg.size=Vector2(220,16)
	var hbs:=StyleBoxFlat.new(); hbs.bg_color=Color(.12,.05,.06,.78); hbs.border_color=Color("c9a24d"); hbs.set_border_width_all(1); hbs.set_corner_radius_all(4)
	hp_bg.add_theme_stylebox_override("panel",hbs); layer.add_child(hp_bg)
	hp_fill=Panel.new(); hp_fill.position=Vector2(29,51); hp_fill.size=Vector2(218,14)
	var hfs:=StyleBoxFlat.new(); hfs.bg_color=Color("d94f4f"); hfs.set_corner_radius_all(3)
	hp_fill.add_theme_stylebox_override("panel",hfs); layer.add_child(hp_fill)
	hp_label=label(layer,13); hp_label.position=Vector2(34,50); hp_label.text="HP 100"
	var st_bg:=Panel.new(); st_bg.position=Vector2(28,70); st_bg.size=Vector2(220,12)
	var sbs:=StyleBoxFlat.new(); sbs.bg_color=Color(.04,.10,.08,.78); sbs.border_color=Color("c9a24d"); sbs.set_border_width_all(1); sbs.set_corner_radius_all(4)
	st_bg.add_theme_stylebox_override("panel",sbs); layer.add_child(st_bg)
	stamina_fill=Panel.new(); stamina_fill.position=Vector2(29,71); stamina_fill.size=Vector2(218,10)
	var sfs:=StyleBoxFlat.new(); sfs.bg_color=Color("4fd8a8"); sfs.set_corner_radius_all(3)
	stamina_fill.add_theme_stylebox_override("panel",sfs); layer.add_child(stamina_fill)
	status=label(layer,17)
	status.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	status.position=Vector2(28,get_viewport().get_visible_rect().size.y-52)
	var dlayer:=CanvasLayer.new(); dlayer.layer=10; add_child(dlayer)
	death_rect=ColorRect.new(); death_rect.color=Color(.05,.03,.12,0)
	death_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	dlayer.add_child(death_rect)
	death_label=label(dlayer,44); death_label.text="Ты умер"
	death_label.anchor_left=.5; death_label.anchor_right=.5; death_label.anchor_top=.5; death_label.anchor_bottom=.5
	death_label.offset_left=-110; death_label.offset_right=110; death_label.offset_top=-170; death_label.offset_bottom=-105
	death_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	death_label.visible=false
	death_count=label(dlayer,84); death_count.text="5"
	death_count.anchor_left=.5; death_count.anchor_right=.5; death_count.anchor_top=.5; death_count.anchor_bottom=.5
	death_count.offset_left=-60; death_count.offset_right=60; death_count.offset_top=-100; death_count.offset_bottom=10
	death_count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	death_count.visible=false

# --- физическая земля долины: heightmap-тайл за героем ---
func build_ground_body()->void:
	ground_body=StaticBody3D.new()
	ground_body.name="ValeGround"
	ground_body.collision_layer=1
	ground_body.collision_mask=0
	ground_shape=CollisionShape3D.new()
	ground_body.add_child(ground_shape)
	add_child(ground_body)

func rebuild_ground(force:=false)->void:
	var hp:Vector3=$Climber.global_position
	var c:=Vector2(floor(hp.x/64.)*64.,floor(hp.z/64.)*64.)
	if not force and c.distance_to(ground_center)<32.:return
	ground_center=c
	var n:=int(GROUND_SIZE/GROUND_STEP)+1
	var heights:=PackedFloat32Array()
	heights.resize(n*n)
	for j in n:
		for i in n:
			var x:=c.x-GROUND_SIZE*.5+float(i)*GROUND_STEP
			var z:=c.y-GROUND_SIZE*.5+float(j)*GROUND_STEP
			heights[j*n+i]=vale.ground(x,z)
	var shape:=HeightMapShape3D.new()
	shape.map_width=n; shape.map_depth=n
	shape.map_data=heights
	ground_shape.shape=shape
	ground_shape.scale=Vector3(GROUND_STEP,1,GROUND_STEP)
	ground_body.global_position=Vector3(c.x,0,c.y)

func build_dummy_vale()->void:
	# манекен у деревни, как в основной игре
	var oak:="8A5A33"
	var dp:=Vector3(-3.4,0,47.0)
	dummy_pos=Vector3(dp.x,vale.ground(dp.x,dp.z),dp.z)
	part(self,dummy_pos+Vector3.UP*.045,Vector3(1.12,.09,1.12),oak,2,true)
	part(self,dummy_pos+Vector3.UP*.76,Vector3(.55,1.55,.52),oak,0,true)
	dummy=Node3D.new(); dummy.name="Dummy"; dummy.position=dummy_pos
	dummy.rotation.y=PI
	add_child(dummy)
	dummy_swing=Node3D.new(); dummy.add_child(dummy_swing)
	part(dummy_swing,Vector3(0,.91,0),Vector3(.68,.52,.58),"9F593B",3)
	part(dummy_swing,Vector3(0,1.17,0),Vector3(1.84,.155,.18),oak)
	part(dummy_swing,Vector3(0,1.72,0),Vector3(.54,.56,.54),"F5BE66",1)
	part(dummy_swing,Vector3(0,1.82,0),Vector3(.56,.065,.56),"8F3E33",2)
	for i in [-1,1]:
		part(dummy_swing,Vector3(float(i)*.115,1.69,.257),Vector3(.048,.067,.028),"35243B",1)
		part(dummy_swing,Vector3(float(i)*.82,1.17,0),Vector3(.32,.33,.34),"8F3E33",1)
	for i in 5:
		var w:=.68-float(i)*.132
		part(dummy_swing,Vector3(0,1.04,.365+float(i)*.032),Vector3(w,w,.055),"9A4A3A" if i%2==0 else "E8D9B0",1)

func build_weapon()->void:
	# v82: мечи покиданы немножко по долине — у спавна, деревни,
	# кабаньей поляны, руин, утёса дракона и города. E подбирает.
	var spots:Array=[
		[Vector2(-1.6,50.5),35],[Vector2(1.8,51.5),-15],[Vector2(6.5,44.0),80],
		[Vector2(-14.0,22.0),120],[Vector2(30.0,34.0),-60],
		[Vector2(-118.0,-88.0),45],[Vector2(104.0,158.0),10],
		[Vector2(-1512.0,258.0),-30]]
	for i in spots.size():
		var sword=$Climber.weapon_profile.make_model()
		sword.name="WorldWeapon" if i==0 else "WorldWeapon"+str(i+1)
		var sp:Vector2=spots[i][0]
		var yaw:=deg_to_rad(float(spots[i][1]))
		var blade_dir:=Vector3(sin(yaw),0,cos(yaw))
		var gt:=ground_transform(sp.x,sp.y,blade_dir,$Climber.weapon_profile.rest_height(),vale.ground(sp.x,sp.y)+1.0)
		gt.basis=gt.basis*Basis(Vector3.RIGHT,PI/2)
		sword.transform=gt
		add_child(sword)

func boar_rock(x:float,z:float,s:float)->void:
	# большой камень для механики кабана: разгон — удар — оглушение
	var gy:float=vale.ground(x,z)
	var rock:=MeshInstance3D.new()
	var sm:=SphereMesh.new(); sm.radius=.5; sm.height=1.0; sm.radial_segments=18; sm.rings=10
	rock.mesh=sm
	rock.scale=Vector3(1.9*s,1.45*s,1.7*s)
	rock.position=Vector3(x,gy+.32*s,z)
	rock.rotation.y=x*.37
	var mat:=StandardMaterial3D.new(); mat.albedo_color=Color("5d574f"); mat.roughness=.95
	rock.material_override=mat
	add_child(rock)
	var body:=StaticBody3D.new()
	body.set_meta("boar_rock",true)
	body.position=rock.position
	var cs:=CollisionShape3D.new()
	var bs:=BoxShape3D.new(); bs.size=Vector3(1.7*s,1.4*s,1.5*s)
	cs.shape=bs; body.add_child(cs); add_child(body)

func build_foes()->void:
	var Boar=preload("res://actors/boar/Boar.gd")
	var Ent=preload("res://actors/skeleton/Ent.gd")
	var Skeleton=preload("res://actors/skeleton/Skeleton.gd")
	var AncientOak=preload("res://world/forest/AncientOak.gd")
	# кабанчики — поляна восточнее деревни, с камнями-укрытиями
	for bp in [[28.,30.],[37.,19.],[24.,43.],[45.,37.],[52.,24.],[18.,16.]]:
		var boar=Boar.new(); boar.hero=$Climber; boar.yard=null
		boar.position=Vector3(bp[0],vale.ground(bp[0],bp[1])+0.15,bp[1])
		boar.rotation.y=randf()*TAU
		add_child(boar); forest.foes.append(boar)
	boar_rock(33.0,27.0,1.0); boar_rock(27.0,37.0,1.2); boar_rock(41.0,31.0,.9)
	# v86: стены домов деревни — твёрдые, кабан бьётся и оглушается
	for house in vale.houses:
		var hb:=StaticBody3D.new(); hb.set_meta("boar_obstacle",true)
		hb.position=Vector3(house.x,vale.ground(house.x,house.y)+1.6,house.y)
		hb.rotation.y=house.z
		var hcs:=CollisionShape3D.new(); var hbs:=BoxShape3D.new()
		hbs.size=Vector3(7.5,3.2,6.5); hcs.shape=hbs; hb.add_child(hcs); add_child(hb)
	# монстры-деревья — спят дубами по краям деревни и у тропы
	var bark=AncientOak.bark_material_baked(); var leaf=AncientOak.leaf_material()
	var i:=0
	for pp in [[-38.,8.],[-31.,-26.],[54.,-8.]]:
		var e=Ent.new(); e.variant=i; e.bark_m=bark; e.leaf_m=leaf; i+=1
		e.hero=$Climber
		e.position=Vector3(pp[0],vale.ground(pp[0],pp[1]),pp[1])
		add_child(e); forest.foes.append(e)
	# скелеты — руины на северо-западе и пара у входа в пещеру
	var spots:Array=[[-118.,-88.,"Minion"],[-131.,-101.,"Warrior"],[-112.,-103.,"Rogue"],[-126.,-82.,"Minion"],[48.,-282.,"Warrior"],[60.,-284.,"Minion"],[62.,-288.,"Rogue"],[-498.,-50.,"Warrior"],[-120.,-115.,"Minion"]]
	for sp in spots:
		var sk=Skeleton.new(); sk.kind=sp[2]; sk.hero=$Climber
		sk.position=Vector3(sp[0],vale.ground(sp[0],sp[1]),sp[1])
		sk.rotation.y=randf()*TAU
		add_child(sk); forest.foes.append(sk)

func scatter_resources_vale()->void:
	# v89: накидать камни и палки — подбираемые (E в сумку), с респауном
	# на том же месте (камень 90 с, палка 60 с — Mountain.RESPAWN_SECONDS).
	# Места: деревня/полянка, луг кроликов, кабанья поляна, грибная роща,
	# олений луг. Не на спавне и не в костре.
	var rng:=RandomNumberGenerator.new(); rng.seed=89089
	var centers:Array=[Vector2(0,54),Vector2(16,66),Vector2(30,80),Vector2(33,30),Vector2(-64,84),Vector2(-58,6)]
	var placed:={"stone":0,"stick":0}
	for id in ["stone","stick"]:
		var want:int=36 if id=="stone" else 30
		var guard:=0
		while placed[id]<want and guard<want*30:
			guard+=1
			var c:Vector2=centers[guard%centers.size()]
			var a:float=rng.randf()*TAU
			var r:float=rng.randf_range(3.5,17.0)
			var x:float=c.x+cos(a)*r; var z:float=c.y+sin(a)*r
			var y:float=vale.ground(x,z)
			if y<0.6 or y>60.0:continue
			if Vector2(x,z).distance_to(SPAWN_XZ)<2.6:continue
			if Vector2(x,z).distance_to(Vector2(3.2,49.0))<1.8:continue
			drop_food(id,Vector3(x,y,z),true)
			placed[id]+=1
	print("v89 scatter stone=",placed.stone," stick=",placed.stick)

func build_life()->void:
	# v83: веткохваты, стражи островов, звери, NPC, места, пещеры, рыбы
	life=preload("res://world/vale/V83Life.gd").new()
	life.name="V83Life"
	add_child(life)
	life.setup(self)
	for foe in life.foes:forest.foes.append(foe)

func go_wild()->void:
	# U — к руинам со скелетами
	teleport_to(Vector3(-118,0,-80),"Руины")

func teleport_to(p:Vector3,label_text:="")->void:
	if riding:return
	if life and life.ridden_rabbit:life.dismount_rabbit()
	var y:float=vale.ground(p.x,p.z)
	$Climber.reset(false)
	$Climber.global_position=Vector3(p.x,y+0.15,p.z)
	$Climber.focus=$Climber.global_position+Vector3.UP*1.62
	$Climber.reset_physics_interpolation()
	hero_old=$Climber.global_position
	rebuild_ground(true)
	vale.eye.position=hero_eye_pos()
	vale.last=Vector2i(999,999); vale.refresh()
	if label_text!="":hint_text=label_text; hint_t=2.4

func teleport_visit(i:int)->void:
	# клавиши 1-9 карты Vale телепортируют героя, а не камеру
	match i:
		1:teleport_to(Vector3(0,0,54),"Деревня")
		2:teleport_to(Vector3(-123,0,-55),"Красная долина")
		3:
			var n:Vector3=vale.rider.nest
			teleport_to(n+Vector3(4,0,2.4),"Утёс дракона — E в седло")
		4:teleport_to(Vector3(198,0,7),"Риф")
		5:teleport_to(Vector3(112,0,385),"Долина сверху")
		6:
			var g:Vector3=vale.grove.up[0]
			teleport_to(Vector3(g.x,0,g.z),"Лес исполинов")
		7:
			var g2:Vector3=vale.grove.first
			teleport_to(Vector3(g2.x,0,g2.z),"Лес исполинов")
		8:
			var v:Vector3=vale.grove.vines.preview
			teleport_to(Vector3(v.x,0,v.z),"Лианы")
		9:teleport_to(Vector3(198,0,1),"Риф")

# --- v84: телепорт отдельным меню (F6), цифры отданы оружию ---
func build_teleport_menu()->void:
	var layer:=CanvasLayer.new(); layer.layer=9; add_child(layer)
	teleport_menu=PanelContainer.new(); teleport_menu.name="TeleportMenu"
	teleport_menu.set_anchors_preset(Control.PRESET_CENTER)
	teleport_menu.offset_left=-150; teleport_menu.offset_right=150
	teleport_menu.offset_top=-260; teleport_menu.offset_bottom=260
	var sb:=StyleBoxFlat.new(); sb.bg_color=Color(.07,.06,.12,.92)
	sb.border_color=Color("c9a24d"); sb.set_border_width_all(2); sb.set_corner_radius_all(10)
	sb.set_content_margin_all(14)
	teleport_menu.add_theme_stylebox_override("panel",sb)
	layer.add_child(teleport_menu)
	var box:=VBoxContainer.new(); box.add_theme_constant_override("separation",6)
	teleport_menu.add_child(box)
	var title:=Label.new(); title.text="Телепорт  (F6 — закрыть)"
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",20)
	title.add_theme_color_override("font_color",Color("ffd76a"))
	box.add_child(title)
	var spots:Array=[
		["Деревня",1],["Красная долина",2],["Утёс дракона",3],["Риф",4],
		["Долина сверху",5],["Лес исполинов",6],["Лианы",8],
		["Руины · скелеты",-1],["Город",-2],["Пещера 1",-3],["Пещера 2",-4],
		["Горный лес (F10)",-5]]
	for spot in spots:
		var b:=Button.new(); b.text=spot[0]; b.custom_minimum_size=Vector2(260,34)
		b.add_theme_font_size_override("font_size",17)
		var code:int=spot[1]
		b.pressed.connect(func(): teleport_menu_go(code))
		box.add_child(b)
	teleport_menu.visible=false

func toggle_teleport_menu(show_it:Variant=null)->void:
	if teleport_menu==null or riding:return
	teleport_menu.visible=(not teleport_menu.visible) if show_it==null else bool(show_it)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if teleport_menu.visible else Input.MOUSE_MODE_CAPTURED

func teleport_menu_go(code:int)->void:
	toggle_teleport_menu(false)
	if code>0:teleport_visit(code)
	elif code==-1:teleport_to(Vector3(-118,0,-80),"Руины")
	elif code==-2:teleport_to(vale.towns.CITY+Vector3(0,0,20),"Город")
	elif code==-3:teleport_to(vale.caves.MOUTHS[0]+Vector3(0,0,15),"Пещера")
	elif code==-4:teleport_to(vale.caves.MOUTHS[1]+Vector3(0,0,15),"Пещера")
	elif code==-5:get_tree().change_scene_to_file("res://world/Mountain.tscn")

func toggle_map()->void:
	if vale_map==null:return
	vale_map.visible=not vale_map.visible
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if vale_map.visible else Input.MOUSE_MODE_CAPTURED

func map_markers()->Array:
	var out:Array=[]
	out.append([Vector3(0,0,40),"Деревня",Color("ffd76a")])
	out.append([vale.rider.position,"Дракон",Color("54f4e1")])
	out.append([Vector3(-125,0,-95),"Руины · скелеты",Color("e8e4da")])
	out.append([Vector3(33,0,30),"Кабаны",Color("ff9766")])
	if life:
		for m in life.markers_list:out.append(m)
	out.append([Vector3(-38,0,8),"Энты",Color("7ac74f")])
	out.append([vale.towns.CITY,"Город",Color("ffb457")])
	for m in vale.caves.MOUTHS:out.append([m,"Пещера",Color("b48cff")])
	out.append([vale.grove.CENTER,"Лес исполинов",Color("3f9e4d")])
	out.append([Vector3(198,0,-25),"Риф",Color("4fd8ff")])
	for wi in range(1,9):
		var sw=get_node_or_null("WorldWeapon" if wi==1 else "WorldWeapon"+str(wi))
		if sw and sw.visible:out.append([sw.global_position,"",Color("fff3b0")])
	for foe in forest.foes:
		if is_instance_valid(foe) and foe.hp>0:
			var c:Color=foe.get("marker_color") if foe.get("marker_color")!=null else (Color("ff9766") if foe.get("blood_kind") in ["red","crimson"] else (Color("7ac74f") if foe.get("blood_kind")=="amber" else Color("e8e4da")))
			out.append([foe.global_position,"",c])
	return out

# --- v87: коллизия леса, лазанье по деревьям, мобы только на ветвях ---
func hero_on_branches()->bool:
	if climb_tree!=null:return true
	var hp:Vector3=$Climber.global_position
	return hp.y>vale.ground(hp.x,hp.z)+6.0 and not riding and not (life and life.ridden_rabbit)

func nearest_climb_trunk(max_extra:float=1.15):
	var hp:Vector3=$Climber.global_position
	var best=null; var best_d:=1e9
	for t in vale.grove.trunks:
		var d:float=Vector2(hp.x-t.x,hp.z-t.z).length()-t.y
		if d<max_extra and d<best_d:
			best_d=d; best={"center":Vector2(t.x,t.z),"r":t.y,"top":44.0}
	if life:
		for t in life.climb_trees:
			var d2:float=Vector2(hp.x-t[0],hp.z-t[1]).length()-t[2]
			if d2<max_extra and d2<best_d:
				best_d=d2; best={"center":Vector2(t[0],t[1]),"r":t[2],"top":t[3]}
	return best

func start_tree_climb(tree=null)->bool:
	if tree==null:tree=nearest_climb_trunk()
	if tree==null:return false
	var hero=$Climber
	var hp:Vector3=hero.global_position
	var dir:=Vector2(hp.x-tree.center.x,hp.z-tree.center.y)
	if dir.length()<.01:dir=Vector2(0,1)
	tree.angle=atan2(dir.x,dir.y)
	climb_tree=tree
	hero.velocity=Vector3.ZERO
	hero.set_physics_process(false)
	_place_on_trunk()
	if hero.ap:hero.ap.play("ClimbUp",.15)
	hint_text="Лезешь по дереву: W/S вверх-вниз · A/D вокруг ствола · Space отпрыгнуть"
	hint_t=2.4
	return true

func _place_on_trunk()->void:
	var hero=$Climber
	var a:float=climb_tree.angle
	var rr:float=climb_tree.r+.34
	hero.global_position=Vector3(climb_tree.center.x+sin(a)*rr,hero.global_position.y,climb_tree.center.y+cos(a)*rr)
	hero.model.rotation.y=a+PI
	hero.yaw=a+PI
	hero.focus=hero.global_position+Vector3.UP*1.62

func end_tree_climb(leap:bool)->void:
	var hero=$Climber
	var a:float=climb_tree.angle
	climb_tree=null
	hero.set_physics_process(true)
	hero.velocity=Vector3(sin(a)*3.2,4.6,cos(a)*3.2) if leap else Vector3.ZERO
	if hero.ap:hero.ap.play("Jump" if leap else "Idle",.12)

func tick_tree_climb(dt:float)->void:
	var hero=$Climber
	var up:=float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S))
	if hero.override_input:up=-hero.drive.z
	var side:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
	if hero.override_input:side=hero.drive.x
	climb_tree.angle+=side*dt*1.1/maxf(.6,climb_tree.r)
	var gy:float=vale.ground(climb_tree.center.x,climb_tree.center.y)
	hero.global_position.y=clampf(hero.global_position.y+up*2.5*dt,gy,climb_tree.top)
	_place_on_trunk()
	if hero.ap:
		if hero.ap.current_animation!="ClimbUp":hero.ap.play("ClimbUp",.15)
		hero.ap.speed_scale=clampf(absf(up),0.0,1.0)*1.15
	if Input.is_physical_key_pressed(KEY_SPACE) and not hero.override_input:
		end_tree_climb(true); return
	if hero.global_position.y<=gy+.05 and up<0.0:
		end_tree_climb(false); return
	if hero.global_position.y>=climb_tree.top-.05 and up>0.0:
		# наверх — шаг на ветвь: поддержка support() удержит на ветках
		var a:float=climb_tree.angle
		end_tree_climb(false)
		hero.global_position+=Vector3(sin(a),0,cos(a))*1.2
		hero.velocity=Vector3(sin(a)*1.6,1.2,cos(a)*1.6)


func _physics_process(_dt)->void:
	if riding:return
	if climb_tree!=null:
		tick_tree_climb(_dt)
		hero_old=$Climber.global_position
		return
	if life and life.ridden_rabbit:
		hero_old=$Climber.global_position
		return
	rebuild_ground()
	$Climber.on_branch=false
	# аналитические столкновения карты: дома/город, руины, стволы
	var hero=$Climber
	var p:Vector3=hero.global_position+Vector3.UP*1.73
	var old:Vector3=hero_old+Vector3.UP*1.73
	var q:Vector3=vale.towns.collide(p,old)
	if q.x!=p.x or q.z!=p.z:
		hero.global_position.x=q.x; hero.global_position.z=q.z
		p=hero.global_position+Vector3.UP*1.73
	for obstacle in vale.blocks:
		var rel:Vector3=(p-obstacle[0]).rotated(Vector3.UP,-obstacle[1])
		if rel.y<obstacle[3]+1.6 and rel.y>-2. and absf(rel.x)<obstacle[2].x and absf(rel.z)<obstacle[2].y:
			hero.global_position.x=hero_old.x; hero.global_position.z=hero_old.z
			break
	var cell:=Vector2i(floori(hero.global_position.x/vale.TILE),floori(hero.global_position.z/vale.TILE))
	if vale.tiles.has(cell):
		for t in vale.tiles[cell].get_meta("trunks",[]):
			var d:Vector2=Vector2(hero.global_position.x-t.x,hero.global_position.z-t.z)
			if d.length()<t.y+.30:
				d=d.normalized()*(t.y+.30)
				hero.global_position.x=t.x+d.x; hero.global_position.z=t.z+d.y
	# вода: герой плавает у поверхности, а не тонет в бездну
	var gy:float=vale.ground(hero.global_position.x,hero.global_position.z)
	if gy<-1.16 and hero.global_position.y<0.25:
		hero.global_position.y=move_toward(hero.global_position.y,0.05,.06)
		hero.velocity.y=maxf(hero.velocity.y,-.4)
	# коллизия стволов леса исполинов (раньше сквозь них ходили)
	if absf(hero.global_position.x+865.)<249. and absf(hero.global_position.z-226.)<201.:
		if hero.global_position.y<40.0:
			for t in vale.grove.trunks:
				var diff:=Vector2(hero.global_position.x-t.x,hero.global_position.z-t.z)
				if diff.length()<t.y+.34:
					if diff.length()<.01:diff=Vector2(0,1)
					diff=diff.normalized()*(t.y+.34)
					hero.global_position.x=t.x+diff.x; hero.global_position.z=t.z+diff.y
		# стояние на ветвях: support веток/лиан держит героя;
		# v90: ветка — пол (on_branch): с неё можно прыгать (Space),
		# анимация не бежит нонстоп, гравитация не тянет сквозь ветку
		var sup:float=vale.grove.support(hero.global_position.x,hero.global_position.z,hero.global_position.y,gy)
		hero.on_branch=false
		hero.support_normal=Vector3.UP
		if sup>gy+1.0 and hero.global_position.y<=sup+.38 and hero.velocity.y<=.6:
			hero.global_position.y=sup
			hero.velocity.y=0.0
			hero.in_jump=false
			hero.on_branch=true
			# v92: нормаль ветки по градиенту support — подкат по ветке
			# скользит вниз до самого низа, руление A/D держит на ветке
			var e:=0.7
			var hx:float=hero.global_position.x; var hz:float=hero.global_position.z
			var gx:float=(vale.grove.support(hx+e,hz,hero.global_position.y+2.0,gy)-vale.grove.support(hx-e,hz,hero.global_position.y+2.0,gy))/(2.0*e)
			var gz:float=(vale.grove.support(hx,hz+e,hero.global_position.y+2.0,gy)-vale.grove.support(hx,hz-e,hero.global_position.y+2.0,gy))/(2.0*e)
			var grad:=Vector2(gx,gz)
			if grad.length()>0.9:grad=grad.normalized()*0.9
			hero.support_normal=Vector3(-grad.x,1.0,-grad.y).normalized()
	# Space у ствола — ухватиться и лезть
	if Input.is_physical_key_pressed(KEY_SPACE) and not hero.override_input and hero.velocity.y>-.5:
		start_tree_climb()
	hero.over_water=gy<-1.16
	hero.swimming=hero.over_water and (hero.global_position.y<0.35 or (hero.velocity.y<0.0 and hero.global_position.y<2.5))
	hero_old=hero.global_position

func _process(dt)->void:
	super._process(dt)
	update_kicked_corpses(dt)
	# туман долины слабее, чем в горном лесу: границы не съедают мир
	env.fog_density=(cycle.fog_density if cycle else .006)*0.32
	# вода одна бирюза сверху и под водой: поверхность water.gdshader
	# (.05,.62,.60), под водой тот же цвет туманом и ambient
	var cam_y:float=$Camera.global_position.y
	if cam_y<0.05 and vale.ground($Camera.global_position.x,$Camera.global_position.z)<-1.0:
		env.fog_light_color=Color(.04,.55,.55)
		env.fog_density=.045
		env.fog_sky_affect=.98
		env.ambient_light_color=Color(.10,.62,.60)
	else:
		env.fog_sky_affect=.07
	if hud:
		var t:="ПРИЛИВНАЯ ДОЛИНА"
		if t!=hud_cache:hud_cache=t; hud.text=t
	if status and not riding:
		var s:="WASD движение · Shift бег · Ctrl присед · Пробел прыжок · E предмет/дракон · B сумка · C сесть · ЛКМ удар · T приручить (палка) · F пнуть труп · M карта · 1 кулаки · 2 меч · F6 телепорт · F10 горный лес"
		if life and life.ridden_rabbit:
			s="Кролик: WASD прыжки · Shift быстрее · Space большой прыжок · E слезть"
		elif climb_tree!=null:
			s="Дерево: W/S вверх-вниз · A/D вокруг ствола · Space отпрыгнуть"
		elif life and life.nearest_rabbit(5.5,true)!=null:
			s="E — в седло кролика · G — зелье уменьшения, кролик в сумку"
		elif life and life.nearest_rabbit(6.5,false)!=null:
			s="Большой кролик: T — приручить (палка), потом E — в седло"
		if life and life.nearest_tameable()!=null:
			s="T — приручить (нужна палка в сумке)"
		for foe in forest.foes:
			if is_instance_valid(foe) and foe.hp<=0 and foe.get("blood_kind")=="red" and $Climber.position.distance_to(foe.position)<2.9:
				s="E — взять бивни кабана"; break
		if vale.rider.position.distance_to($Climber.global_position)<6.0:
			s="E — в седло дракона"
		if nearest_corpse(2.3)!=null:
			s="F — пнуть труп"
		if hint_t>0:s=hint_text
		if s!=status_cache:status_cache=s; status.text=s

func _unhandled_input(e)->void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F6:
		toggle_teleport_menu()
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE and teleport_menu and teleport_menu.visible:
		toggle_teleport_menu(false)
	if e is InputEventKey and e.pressed and e.keycode in [KEY_F7,KEY_F8,KEY_F9]:
		level=1. if e.keycode==KEY_F9 else clamp(level+(.1 if e.keycode==KEY_F8 else -.1),.3,1.9)
		lighting(); announce=2.3
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F10:
		get_tree().change_scene_to_file("res://world/Mountain.tscn")
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_TAB:
		hud.visible=not hud.visible; status.visible=hud.visible
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_E:
		if life and life.try_ride_rabbit():pass
		else:try_dragon()
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_G:
		if life:life.shrink_rabbit()
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_T:
		if life:life.try_tame()
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_H:
		if life:life.toggle_rabbit_stay()

func release_bag_rabbit()->bool:
	# кролик из сумки (для теста): расширяется рядом приручённым
	if life==null:return false
	return life.release_bag_rabbit()

func try_dragon()->void:
	# E у дракона — в седло/посадка; рядом с мечом/лутом E остаётся подбором
	if not riding:
		if vale.rider.position.distance_to($Climber.global_position)>6.0:return
		if not $Climber.weapon_taken:
			for wi in range(1,9):
				var sw=get_node_or_null("WorldWeapon" if wi==1 else "WorldWeapon"+str(wi))
				if sw and sw.visible and $Climber.global_position.distance_to(sw.position)<=2.2:return
		vale.eye.position=hero_eye_pos()
		vale.eye.rotation=Vector3(.05,$Climber.yaw+PI,0)
		vale.rider.toggle(vale)
		if vale.rider.flying:
			riding=true
			$Climber.visible=false
			$Climber.set_physics_process(false)
			$Climber.set_process_unhandled_input(false)
			$Climber.set_process(false)
			hint_text="Полёт на драконе · E посадка"; hint_t=3.0
	else:
		vale.rider.toggle(vale)
		if not vale.rider.flying:
			riding=false
			var p:Vector3=vale.eye.position
			$Climber.visible=true
			$Climber.set_physics_process(true)
			$Climber.set_process_unhandled_input(true)
			$Climber.set_process(true)
			$Climber.global_position=Vector3(p.x,vale.ground(p.x,p.z)+0.15,p.z)
			$Climber.velocity=Vector3.ZERO
			$Climber.focus=$Climber.global_position+Vector3.UP*1.62
			$Climber.reset_physics_interpolation()
			hero_old=$Climber.global_position
			rebuild_ground(true)
			$Camera.current=true
			hint_text="Посадка"; hint_t=2.0

# --- v85: трупы можно пинать (F/J + анимация пинка героя) ---
func nearest_corpse(max_d:float):
	var best=null; var bd:=max_d
	for foe in forest.foes:
		if not is_instance_valid(foe):continue
		var hp=foe.get("hp")
		if hp==null or float(hp)>0.0:continue
		var d:float=$Climber.global_position.distance_to(foe.global_position)
		if d<bd:bd=d; best=foe
	return best

func update_kicked_corpses(dt:float)->void:
	var hero=$Climber
	# контакт ноги с трупом — на середине анимации пинка (~0.33 c)
	if hero.kick_t>=0.42 and hero.kick_t<=0.65 and not hero.kick_struck:
		hero.kick_struck=true
		var facing:Vector3=hero.facing.slide(Vector3.UP).normalized()
		if facing.length()<0.1:facing=Vector3(0,0,-1)
		var corpse=nearest_corpse(1.9)
		if corpse!=null:
			var to:Vector3=corpse.global_position-hero.global_position; to.y=0.0
			if to.length()<0.1 or to.normalized().dot(facing)>0.1:
				kicked_corpses.append({"node":corpse,"vel":facing*6.0+Vector3.UP*3.3,"axis":Vector3.UP.cross(facing).normalized(),"spin":7.0,"yaw":corpse.rotation.y})
				hero.play_sound(hero.THUD,-10.0)
				hint_text="Труп улетел!"; hint_t=1.2
	for i in range(kicked_corpses.size()-1,-1,-1):
		var c=kicked_corpses[i]
		var node:Node3D=c.node
		if not is_instance_valid(node):
			kicked_corpses.remove_at(i); continue
		var vel:Vector3=c.vel
		vel.y-=14.0*dt
		node.position+=vel*dt
		node.rotate(c.axis,c.spin*dt)
		var gy:float=vale.ground(node.position.x,node.position.z)+0.12
		if node.position.y<gy:
			node.position.y=gy
			if vel.y<-1.6:
				vel.y=-vel.y*0.32; c.spin*=0.55
			else:
				vel.y=0.0; c.spin=move_toward(c.spin,0.0,dt*14.0)
				# труп ложится обратно, не торчит под углом
				node.rotation.x=move_toward(node.rotation.x,0.0,dt*3.0)
				node.rotation.z=move_toward(node.rotation.z,0.0,dt*3.0)
		var flat:=Vector3(vel.x,0,vel.z)*exp(-dt*1.1)
		vel.x=flat.x; vel.z=flat.z
		c.vel=vel
		if vel.length()<0.08 and node.position.y<=gy+0.01:
			node.rotation.x=0.0; node.rotation.z=0.0
			kicked_corpses.remove_at(i)
