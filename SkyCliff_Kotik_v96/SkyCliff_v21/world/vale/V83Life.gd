extends Node3D
# v83: жизнь долины по списку Anzhelika — веткохваты 10+10, летающие
# стражи островов 8 (в т.ч. кровавые острова), овцы/курицы/олени/
# волки по 6, медведи 3, грибные спрайты 12 + светящиеся грибы 11,
# рыбы 112 косяками, NPC 14, школа магии света, грибная роща,
# мастерские, приручение палкой (T), магические пещеры.
# Кабаны 6 / энты 3 / скелеты 9 / дракон 1 — в ValeGame.build_foes.
const Kit=preload("res://actors/v83/MeshKit.gd")
const Creature=preload("res://actors/v83/Creature.gd")
const Flowers=preload("res://world/vale/FantasyFlowers.gd")
var host
var hero
var creatures:Array=[]
var foes:Array=[]
var counts:={}
var markers_list:Array=[]
var fish_mm:MultiMesh
var fish_data:Array=[]
var orbs:Array=[]
var orb_center:=Vector3.ZERO
var spirits:Array=[]
var resonance:Array=[]
var spirit_cd:=0.0
var resonance_cd:=0.0
var tamed_boars:Array=[]
var ridden_rabbit=null
var shrunk_rabbits:Array=[]
var rng:=RandomNumberGenerator.new()
var school_pos:=Vector3.ZERO
var grove_pos:=Vector3.ZERO
var workshop_pos:=Vector3.ZERO
var blood_islands:=[3,6,10]
var clock:=0.0
var flower_pivots:Array=[] # совместимость с тестом v86
var flower_rigs:Array=[] # v87 точный порт пака
var climb_trees:Array=[] # [x,z,r,top] высокие деревья у деревни

func ground(x:float,z:float)->float:return host.vale.ground(x,z)

func spawn(kind:String,variant:int,pos:Vector3,hp:int,seed_value:int,pname:String="")->Node3D:
	var c=Creature.new()
	c.kind=kind; c.variant=variant; c.hero=hero; c.host=host
	c.hp=hp; c.max_hp=hp; c.seed_value=seed_value; c.name_text=pname
	c.position=pos
	add_child(c)
	creatures.append(c)
	counts[kind]=int(counts.get(kind,0))+1
	return c

func setup(p_host)->void:
	host=p_host
	hero=host.get_node("Climber")
	rng.seed=83083
	build_vetkohvats()
	build_flyers_and_blood_islands()
	build_animals()
	# v90: зайцы с карты убраны совсем (просьба Anzhelika) —
	# кролик остался только уменьшённым в сумке/чите, спавн из сумки работает.
	counts["rabbit"]=0
	# v87: дома школы/мастерских убраны — карта как была
	build_mushroom_grove()
	build_npcs()
	build_caves_magic()
	build_fish()
	build_fantasy_flowers()
	markers_list=[
		[grove_pos,"Грибная роща",Color("54e0c8")],
		[host.vale.grove.CENTER,"Веткохваты исполинов",Color("a8d45a")],
		[Vector3(185,0,-5),"Рыбы",Color("4fd8ff")],
	]
	for i in blood_islands:
		markers_list.append([host.vale.isles.center(i),"Кровавый остров",Color("ff5a3c")])

# ---------- гнёзда и высокие деревья ----------
func make_nest(pos:Vector3,scale_v:float,egg:Color)->void:
	var k=Kit.new(); k.begin(int(pos.x*3.0+pos.z))
	for ring in range(3):
		var pts:Array=[]; var rads:Array=[]
		var r:float=(.85-.16*ring)*scale_v
		for i in range(13):
			var a:float=TAU*float(i)/12.0
			pts.append(Vector3(cos(a)*r,(.10*ring+.05*sin(a*3.0+ring))*scale_v,sin(a)*r))
			rads.append(.075*scale_v)
		k.tube(pts,rads,Color("5d4630") if ring%2==0 else Color("6e5638"),7)
	for i in range(8):
		var a:float=float(i)*2.4
		k.leaf(Vector3(cos(a)*.7*scale_v,.12*scale_v,sin(a)*.7*scale_v),Vector3(cos(a),.3,sin(a)),.5*scale_v,Color("5d7a35") if i%2==0 else Color("7d9b3a"))
	k.ellipsoid(Vector3(0,.10*scale_v,0),Vector3(.62,.16,.62)*scale_v,Color("4a3826"),13,9)
	for i in range(3):
		var a2:float=float(i)*2.1
		k.ellipsoid(Vector3(cos(a2)*.24*scale_v,.30*scale_v,sin(a2)*.24*scale_v),Vector3(.15,.19,.15)*scale_v,egg,11,9)
	var nest:MeshInstance3D=k.commit()
	nest.position=pos
	add_child(nest)

func tall_tree(x:float,z:float,height:float,seed_value:int)->Array:
	# высокое дерево у деревни: ствол, толстые ветки-перчи, кроны Vale
	var gy:float=ground(x,z)
	var lean:=Vector3(sin(seed_value*1.7)*1.6,0,cos(seed_value*2.3)*1.6)
	var top:=Vector3(x+lean.x,gy+height,z+lean.z)
	var k=Kit.new(); k.begin(seed_value)
	k.tube([Vector3(x,gy-1.0,z),Vector3(x+lean.x*.3,gy+height*.45,z+lean.z*.3),top],[.85,.55,.30],Color("5d4630"),11)
	for i in range(5): # корни-лапы по земле
		var a:float=float(i)*TAU/5.0+seed_value
		k.tube([Vector3(x,gy+.7,z),Vector3(x+cos(a)*1.7,gy+.12,z+sin(a)*1.7)],[.34,.10],Color("4e3a28"),8)
	var perches:Array=[]
	for i in range(4):
		var a:float=float(i)*TAU/4.0+seed_value*.7
		var base:Vector3=Vector3(x+lean.x*.55,gy+height*(.62+.09*i),z+lean.z*.55)
		var tip:Vector3=base+Vector3(cos(a)*(3.4+.5*sin(i*2.0)),1.5+.4*i,sin(a)*(3.4+.5*cos(i*1.7)))
		k.tube([base,base.lerp(tip,.5)+Vector3.UP*.35,tip],[.30,.19,.09],Color("5d4630"),9)
		perches.append(tip+Vector3.UP*.16)
		var crown:=MeshInstance3D.new()
		crown.mesh=host.vale.flora.bank["crown"+str((seed_value+i)%4)]
		crown.position=tip+Vector3(cos(a),0,sin(a))*1.5+Vector3.UP*1.8
		crown.scale=Vector3.ONE*1.9
		crown.rotation.y=a
		add_child(crown)
	var trunk:MeshInstance3D=k.commit()
	add_child(trunk)
	climb_trees.append([x,z,.8,gy+height*.8])
	var tbody:=StaticBody3D.new(); tbody.set_meta("boar_obstacle",true)
	tbody.position=Vector3(x,gy+2.2,z)
	var tcs:=CollisionShape3D.new(); var tcyl:=CylinderShape3D.new()
	tcyl.radius=.8; tcyl.height=4.4; tcs.shape=tcyl; tbody.add_child(tcs); add_child(tbody)
	var crown_top:=MeshInstance3D.new()
	crown_top.mesh=host.vale.flora.bank["crown"+str(seed_value%4)]
	crown_top.position=top+Vector3.UP*2.1
	crown_top.scale=Vector3.ONE*2.4
	add_child(crown_top)
	perches.append(top+Vector3.UP*.25)
	return perches

func build_vetkohvats()->void:
	# v86: веткохваты живут ТОЛЬКО на больших деревьях леса исполинов,
	# как в v8: светлые (листовидные) на западе, тёмные (иглистые) на
	# востоке, гнёзда и перчи — Grove.perches готовых исполинов.
	# Высокие деревья у деревни остаются декорацией без жителей.
	for ti in range(4):
		var trees=[[-28.0,48.0,13.0],[34.0,58.0,12.0],[-42.0,74.0,15.0],[58.0,44.0,12.5]]
		tall_tree(trees[ti][0],trees[ti][1],trees[ti][2],ti+3)
	var grove=host.vale.grove
	var west:Array=[]; var east:Array=[]
	for seats in grove.perches:
		var positions:Array=[]
		for seat in seats:
			var pos:Vector3=seat
			pos.y=grove.support(pos.x,pos.z,pos.y,0.)
			positions.append(pos)
		if positions.is_empty():continue
		var nest=Creature.fauna(host.vale.flora).nest(self)
		nest.position=positions[mini(1,positions.size()-1)]
		(east if positions[0].x>grove.CENTER.x else west).append(positions)
	# маршруты: перчи своей стороны, прыжки между большими деревьями
	var placed:=0
	for side in [west,east]:
		var route:Array=[]
		for positions in side:route.append_array(positions)
		if route.is_empty():continue
		for i in range(10):
			var perch:Vector3=route[(i*3+1)%route.size()]
			var night:bool=side==east
			var c=spawn("vetkohvat",1 if night else 0,perch,55,200+placed)
			c.perches=route; c.perch_i=(i*3+1)%route.size()
			c.girth=.38; c.marker_color=Color("37e0c8") if night else Color("a8d45a")
			c.rotation.y=rng.randf()*TAU
			foes.append(c); placed+=1
	counts["vetkohvat_leaf"]=10; counts["vetkohvat_spined"]=10
	counts["vetkohvat_grove_groups"]=grove.perches.size()

# ---------- v87: fantasy_flowers_pack как в паке ----------
func build_fantasy_flowers()->void:
	# точный порт fantasyFlowers.ts: 6 видов, скульптурные лепестки,
	# lathe-колокольчик/фонарик, гало, маятниковая физика
	var spots:Array=[]
	for i in range(48):
		var a:=rng.randf()*TAU; var r:=rng.randf_range(8.,52.)
		var cx:float=[0.,30.,-64.,16.][i%4]; var cz:float=[54.,80.,84.,66.][i%4]
		var x:=cx+cos(a)*r*.7; var z:=cz+sin(a)*r*.55
		var y:=ground(x,z)
		if y<1.5 or y>60.:continue
		spots.append(Vector3(x,y,z))
	# ряд для осмотра у деревни: все 6 видов подряд
	for i in range(6):
		var x2:float=-7.5+3.0*i; var z2:=46.0
		spots.append(Vector3(x2,ground(x2,z2),z2))
	for i in range(spots.size()):
		var kind:int=i%6 if i<spots.size()-6 else i-(spots.size()-6)
		var rig:Dictionary=Flowers.build(kind,rng.randf_range(.78,1.12),1000+i*17)
		rig.group.position=spots[i]+Vector3.DOWN*.04
		rig.group.rotation.y=rng.randf()*TAU
		add_child(rig.group)
		flower_rigs.append(rig)
		flower_pivots.append({"node":rig.group,"phase":rig.phase})
	counts["fantasy_flowers"]=spots.size()

# ---------- летающие стражи и кровавые острова ----------
func build_flyers_and_blood_islands()->void:
	var isles=host.vale.isles
	for idx in blood_islands:
		var c:Vector3=isles.center(idx)
		var r:float=isles.DATA[idx].w
		var k=Kit.new(); k.begin(idx*31)
		var glow=Kit.new(); glow.begin(idx*37)
		for i in range(9): # красные кристаллы и тёмные шипы
			var a:float=float(i)*2.4+idx
			var p:=Vector3(c.x+cos(a)*r*.55,0,c.z+sin(a)*r*.55)
			p.y=isles.top(idx,p)-.4
			glow.cone(p,p+Vector3(cos(a)*1.2,3.2+1.6*sin(i*1.7),sin(a)*1.2),.55,Color("d93a26"),6)
			k.cone(p+Vector3(2.2,0,1.4),p+Vector3(3.0,4.6,1.8),.7,Color("33262c"),7)
		for i in range(5): # костяные дуги
			var a2:float=float(i)*1.7+idx
			var base:=Vector3(c.x+cos(a2)*r*.38,0,c.z+sin(a2)*r*.38)
			base.y=isles.top(idx,base)-.2
			k.tube([base,base+Vector3(1.8,2.6,0),base+Vector3(3.6,.2,0)],[.16,.12,.16],Color("ddd2bc"),8)
		for i in range(10): # тлеющие угли в воздухе
			var a3:float=float(i)*2.9
			glow.ellipsoid(Vector3(c.x+cos(a3)*r*.7,c.y+3.0+2.0*sin(i*2.2),c.z+sin(a3)*r*.7),Vector3(.16,.16,.16),Color("ff7a3c"),8,6)
		add_child(k.commit())
		add_child(glow.commit(Kit.glow_mat()))
	var storm_islands=[0,1,5,7,8]
	var all_islands:Array=storm_islands+blood_islands
	for i in range(all_islands.size()):
		var idx:int=all_islands[i]
		var c2:Vector3=isles.center(idx)
		var r2:float=isles.DATA[idx].w
		var blood:bool=idx in blood_islands
		var nest_p:=Vector3(c2.x+r2*.42,0,c2.z+r2*.30)
		nest_p.y=isles.top(idx,nest_p)+.55
		make_nest(nest_p,2.0,Color("e8b8a8") if blood else Color("d8e2ea"))
		var start:=Vector3(c2.x+r2+12.0,c2.y+13.0,c2.z)
		var f=spawn("flyer",1 if blood else 0,start,120,300+i)
		f.circle_center=c2; f.circle_radius=r2+13.0; f.circle_height=13.0
		f.perches=[nest_p]; f.girth=.85
		f.marker_color=Color("ff5a3c") if blood else Color("54c8e8")
		f.state="circle"; f.wait=rng.randf_range(16.0,30.0)
		foes.append(f)
	counts["flyer_storm"]=5; counts["flyer_blood"]=3

# ---------- звери ----------
func build_animals()->void:
	for i in range(6):
		var p:=Vector3(16.0+rng.randf_range(-5,5),0,66.0+rng.randf_range(-5,5))
		p.y=ground(p.x,p.z)
		var s=spawn("sheep",i%3,p,35,400+i); s.tameable=true; s.girth=.4; foes.append(s)
	for i in range(6):
		var p2:=Vector3(7.0+rng.randf_range(-3,3),0,58.0+rng.randf_range(-3,3))
		p2.y=ground(p2.x,p2.z)
		var ch=spawn("chicken",i%3,p2,12,420+i); ch.tameable=true; ch.girth=.22; foes.append(ch)
	for i in range(6):
		var p3:=Vector3(-58.0+rng.randf_range(-9,9),0,6.0+rng.randf_range(-9,9))
		p3.y=ground(p3.x,p3.z)
		var d=spawn("deer",i%2,p3,60,440+i); d.tameable=true; d.girth=.42; foes.append(d)
	for i in range(6):
		var base:Vector3=Vector3(-24,0,-58) if i<3 else Vector3(78,0,18)
		var p4:=base+Vector3(rng.randf_range(-6,6),0,rng.randf_range(-6,6))
		p4.y=ground(p4.x,p4.z)
		var w=spawn("wolf",0,p4,70,460+i); w.tameable=true; w.girth=.4; foes.append(w)
	for i in range(3):
		var spots=[Vector3(-88,0,58),Vector3(66,0,-34),Vector3(-70,0,-72)]
		var p5:Vector3=spots[i]; p5.y=ground(p5.x,p5.z)
		var b=spawn("bear",0,p5,170,480+i); b.tameable=true; b.girth=.7; foes.append(b)

# ---------- v87: большие кролики ----------
func build_rabbits()->void:
	# v89: зайцы НЕ на полянке у деревни (просьба Anzhelika) — все 6
	# только на дальнем лугу восточнее. В сумке тест-кролик остался.
	for i in range(6):
		var base:=Vector3(30.0,0,80.0)
		var p:=base+Vector3(rng.randf_range(-5,5),0,rng.randf_range(-5,5))
		p.y=ground(p.x,p.z)
		var r=spawn("rabbit",i%3,p,80,600+i,"Большой кролик")
		r.tameable=true; r.girth=1.5
		r.marker_color=Color("d9c9a8")
		r.rotation.y=rng.randf()*TAU
		foes.append(r)
	counts["rabbit"]=6

func nearest_rabbit(max_d:float=5.5,tamed_only:bool=true):
	var best=null; var best_d:=max_d
	for c in creatures:
		if c.kind=="rabbit" and c.hp>0 and c.visible and (c.tamed or not tamed_only):
			var d:float=hero.global_position.distance_to(c.global_position)
			if d<best_d:best_d=d; best=c
	return best

func try_ride_rabbit()->bool:
	# E: в седло приручённого кролика / слезть
	if ridden_rabbit!=null:
		dismount_rabbit()
		return true
	var r=nearest_rabbit(5.5,true)
	if r==null:return false
	ridden_rabbit=r
	r.ridden=true; r.state="idle"; r.wait=0.0
	# v90: герой привязан к точке спины; physics interpolation НЕ
	# отключаем — она сглаживает скачки между физическими кадрами
	# на мониторе с высокой частотой, герой едет вместе со спиной.
	hero.sitting=true; hero.velocity=Vector3.ZERO
	hero.set_physics_process(false)
	hero.rabbit_ride=r
	r.mount_from=hero.global_position
	r.mount_t=0.0; hero.rabbit_mount_t=0.0
	hero.ap.speed_scale=1.15
	hero.ap.play("Jump",.12)
	hero.yaw=r.rotation.y-PI
	host.hint_text="Кролик: WASD ходьба · Shift скакать · Space большой прыжок · H оставаться · E слезть"; host.hint_t=3.2
	return true

func dismount_rabbit()->void:
	if ridden_rabbit==null:return
	var r=ridden_rabbit
	r.ridden=false; r.state="idle"; r.wait=.4; r.mount_t=-1.0
	hero.rabbit_ride=null; hero.rabbit_mount_t=-1.0
	ridden_rabbit=null
	hero.sitting=false
	hero.set_physics_process(true)
	var side:=Vector3(cos(r.rotation.y),0,-sin(r.rotation.y))
	var p:Vector3=r.global_position+side*2.8
	hero.global_position=Vector3(p.x,ground(p.x,p.z)+.15,p.z)
	hero.velocity=Vector3.ZERO
	hero.focus=hero.global_position+Vector3.UP*1.62
	hero.reset_physics_interpolation()
	host.hero_old=hero.global_position
	hero.ap.play("Idle",.18)
	host.hint_text="Слез с кролика"; host.hint_t=1.6

func toggle_rabbit_stay()->bool:
	# H: кнопка «оставаться» — приручённый кролик ждёт на месте /
	# снова идёт следом. Работает и верхом (слез — и он ждёт там).
	var r=ridden_rabbit if ridden_rabbit!=null else nearest_rabbit(9999.0,true) # команда слышна издалека
	if r==null:return false
	r.stay=not r.stay
	if r.stay:r.home=r.global_position
	host.hint_text="Кролик остаётся здесь ♥ (H — снова следом)" if r.stay else "Кролик снова идёт следом"
	host.hint_t=2.4
	return true

func shrink_rabbit()->bool:
	# G: зелье уменьшения — приручённый кролик падает маленьким,
	# подбираем в сумку (как в Ultima)
	if ridden_rabbit!=null:return false
	var r=nearest_rabbit(6.5,true)
	if r==null:return false
	r.visible=false; r.state="idle"
	r.set_physics_process(false)
	shrunk_rabbits.append(r)
	if host.bag_ui:
		host.bag_ui.amount[7]+=1
		host.bag_ui.save(); host.bag_ui.refresh()
	host.puff(r.global_position+Vector3.UP*.6,true)
	host.hint_text="Кролик уменьшился и лёг в сумку ♥"; host.hint_t=2.4
	return true

func release_bag_rabbit()->bool:
	# кролик из сумки расширяется рядом, уже приручённый и с седлом
	var r=null
	if not shrunk_rabbits.is_empty():
		r=shrunk_rabbits.pop_back()
	else:
		var p:Vector3=hero.global_position+hero.model.basis.z*4.6
		p.y=ground(p.x,p.z)
		if p.y<-1.0:return false
		r=spawn("rabbit",0,p,80,690+creatures.size())
		r.tameable=true; r.girth=1.5; r.marker_color=Color("d9c9a8")
		foes.append(r)
		host.forest.foes.append(r)
	var p2:Vector3=hero.global_position+hero.model.basis.z*4.6
	p2.y=ground(p2.x,p2.z)
	r.global_position=p2; r.home=p2
	r.rotation.y=hero.model.rotation.y
	r.tamed=true; r.visible=true; r.state="idle"; r.wait=.3
	r.set_physics_process(true)
	host.puff(p2+Vector3.UP*.8,true)
	host.hint_text="Кролик расширился! E — в седло"; host.hint_t=2.8
	return true

func _sign(pos:Vector3,text:String,col:Color=Color("fff3d6"))->void:
	var label:=Label3D.new(); label.text=text
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size=.006; label.font_size=44; label.outline_size=10
	label.modulate=col; label.position=pos
	add_child(label)

# ---------- грибная роща ----------
func big_mushroom(pos:Vector3,scale_v:float,cap:Color,seed_value:int)->void:
	var k=Kit.new(); k.begin(seed_value)
	var glow=Kit.new(); glow.begin(seed_value+4)
	k.tube([pos+Vector3.DOWN*.3,pos+Vector3(.18*scale_v,1.5*scale_v,0),pos+Vector3(0,2.6*scale_v,0)],[.55*scale_v,.42*scale_v,.36*scale_v],Color("e0d2b2"),11)
	k.ellipsoid(pos+Vector3(0,2.95*scale_v,0),Vector3(1.55,.62,1.55)*scale_v,cap,17,12)
	k.ellipsoid(pos+Vector3(0,3.30*scale_v,0),Vector3(1.05,.45,1.05)*scale_v,cap.lightened(.14),15,11)
	for i in range(8):
		var a:float=float(i)*2.4+seed_value
		glow.ellipsoid(pos+Vector3(cos(a)*1.05*scale_v,3.42*scale_v,sin(a)*1.05*scale_v),Vector3(.17,.09,.17)*scale_v,Color("c9fff2"),9,7)
	for i in range(4):
		var a2:float=float(i)*1.9
		glow.ellipsoid(pos+Vector3(cos(a2)*.48*scale_v,(1.1+.5*i)*scale_v,sin(a2)*.48*scale_v),Vector3(.07,.07,.07)*scale_v,Color("9ff2dd"),8,6)
	add_child(k.commit())
	add_child(glow.commit(Kit.glow_mat()))

func build_mushroom_grove()->void:
	var gx:=-64.0; var gz:=84.0
	grove_pos=Vector3(gx,ground(gx,gz),gz)
	var caps=[Color("37b8a0"),Color("6a54c8"),Color("d98a3c"),Color("3f8a6e")]
	for i in range(6):
		var a:float=float(i)*TAU/6.0
		var p:=Vector3(gx+cos(a)*rng.randf_range(3.0,9.0),0,gz+sin(a)*rng.randf_range(3.0,9.0))
		p.y=ground(p.x,p.z)
		big_mushroom(p,rng.randf_range(.8,1.5),caps[i%4],1000+i*7)
	counts["glow_mushroom"]=6
	for i in range(8):
		var p2:=Vector3(gx+rng.randf_range(-8,8),0,gz+rng.randf_range(-8,8))
		p2.y=ground(p2.x,p2.z)
		spawn("sprite",i%3,p2,30,1100+i)
	for i in range(2):
		var light:=OmniLight3D.new()
		light.position=grove_pos+Vector3(-4.0+8.0*i,3.4,0)
		light.light_color=Color("54e0c8"); light.light_energy=1.7; light.omni_range=15.0
		light.distance_fade_enabled=true; light.distance_fade_begin=60.0
		add_child(light)
	_sign(grove_pos+Vector3(0,6.2,0),"Грибная роща",Color("8ff2dd"))

# ---------- NPC 14 ----------
func build_npcs()->void:
	# v90: NPC разбросаны по своим местам (дома деревни, грибная роща,
	# пастбище, восток), а не кучкой у спавна; у каждого свой дом и
	# маленький радиус прогулки — в одну точку больше не сходятся.
	var defs=[
		["Учительница света",-58.0,78.0,1],["Ученик мага",-70.0,92.0,5],
		["Кузнец",43.0,20.0,2],["Плотник",-25.0,-32.0,3],["Алхимик",-64.0,70.0,6],
		["Староста",-16.0,26.0,4],["Пекарь",14.0,13.0,0],["Пастушка",22.0,74.0,5],
		["Рыбак",72.0,44.0,3],["Травница",-48.0,34.0,1],["Стражник",20.0,-18.0,4],
	]
	for i in range(defs.size()):
		var p:=Vector3(defs[i][1],0,defs[i][2]); p.y=ground(p.x,p.z)
		var n=spawn("npc",defs[i][3],p,999,1200+i,defs[i][0])
		n.rotation.y=rng.randf()*TAU
		n.wander_radius=2.4
	var city:Vector3=host.vale.towns.CITY
	var city_names=["Торговец","Картограф","Менестрель"]
	var city_spots=[Vector3(-40,0,-32),Vector3(40,0,33),Vector3(-20,0,58)]
	for i in range(3):
		var p2:Vector3=city+city_spots[i]
		p2.y=ground(p2.x,p2.z)
		var cn=spawn("npc",i+2,p2,999,1230+i,city_names[i])
		cn.rotation.y=rng.randf()*TAU
		cn.wander_radius=3.0

# ---------- магические пещеры ----------
func cave_point(j:int,t:float,side:float,up:float=0.0)->Vector3:
	var mouth:Vector3=host.vale.caves.MOUTHS[j]
	var x:float=host.vale.caves.line_x(t,j)+side
	return Vector3(mouth.x+x,mouth.y+1.8-.34*t+up,mouth.z-t) # уровень пола пещеры по floor_at

func build_caves_magic()->void:
	var hues=[Color("37c8e8"),Color("ff9a4d")]
	for j in range(2):
		var hue:Color=hues[j]
		# светящийся ручей вдоль пещеры
		var stream=Kit.new(); stream.begin(2000+j)
		var prev_l:=Vector3.ZERO; var prev_r:=Vector3.ZERO
		for step in range(21):
			var t:float=18.0+step*9.0
			var center:Vector3=cave_point(j,t,3.4,.07)
			var l:Vector3=center+Vector3(-.55,0,0)
			var r:Vector3=center+Vector3(.55,0,0)
			if step>0:
				stream.quad(prev_l,prev_r,r,l,hue.darkened(.18))
			prev_l=l; prev_r=r
		add_child(stream.commit(Kit.alpha_mat()))
		# резонансные кристаллы: пульсируют, рядом эхо магии
		for ci in range(2):
			var t2:float=62.0+ci*58.0
			var base:Vector3=cave_point(j,t2,-3.6,-.2)
			var holder:=Node3D.new(); holder.position=base; add_child(holder)
			var glow=Kit.new(); glow.begin(2100+j*10+ci)
			glow.cone(Vector3.ZERO,Vector3(.3,3.4,.2),.55,hue,6)
			glow.cone(Vector3(.8,0,.4),Vector3(1.3,2.2,.6),.38,hue.lightened(.2),6)
			glow.cone(Vector3(-.7,0,.5),Vector3(-1.2,1.8,.8),.32,hue.darkened(.1),6)
			holder.add_child(glow.commit(Kit.glow_mat()))
			var light:=OmniLight3D.new()
			light.position=Vector3(0,2.0,0); light.light_color=hue
			light.light_energy=2.0; light.omni_range=16.0
			light.distance_fade_enabled=true; light.distance_fade_begin=55.0
			holder.add_child(light)
			resonance.append({"node":holder,"light":light,"pos":base+Vector3.UP*1.6,"phase":rng.randf()*TAU})
		# лунные мотыльки у кристаллов
		for i in range(6):
			var anchor:Vector3=cave_point(j,40.0+i*26.0,-2.0,2.6)
			spawn("moth",j,anchor,10,2200+j*20+i)
		# грибные спрайты и светящиеся грибы в пещере
		for i in range(2):
			var sp:Vector3=cave_point(j,48.0+i*70.0,2.2,0)
			spawn("sprite",(i+j)%3,sp,30,2300+j*10+i)
		var mush_n:int=3 if j==0 else 2
		for i in range(mush_n):
			var mp:Vector3=cave_point(j,34.0+i*52.0,-4.4,-.1)
			big_mushroom(mp,.85,hue.darkened(.25),2400+j*30+i*7)
		counts["glow_mushroom"]=int(counts.get("glow_mushroom",0))+mush_n
		# пещерный дух: дружелюбный, делится светом (лечит рядом)
		var spirit_pos:Vector3=cave_point(j,96.0,0,1.5)
		var spirit=spawn("spirit",j,spirit_pos,999,2500+j,"Дух пещеры")
		spirits.append(spirit)
		# кристальный голем сторожит резонанс: опасен, если трогать
		var golem_pos:Vector3=cave_point(j,70.0,-1.2,0)
		var golem=spawn("golem",j,golem_pos,220,2600+j)
		golem.guard_point=cave_point(j,62.0,-3.6,0)
		golem.girth=.8; golem.marker_color=hue
		foes.append(golem)

# ---------- рыбы 112 ----------
func build_fish()->void:
	var centers=[Vector3(185,-1.6,-5),Vector3(215,-2.2,-42),Vector3(168,-1.2,18),Vector3(232,-2.8,-18)]
	fish_mm=MultiMesh.new()
	fish_mm.transform_format=MultiMesh.TRANSFORM_3D
	fish_mm.mesh=host.vale.flora.bank["fish"]
	fish_mm.instance_count=112
	var inst:=MultiMeshInstance3D.new()
	inst.multimesh=fish_mm
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	for i in range(112):
		var center:Vector3=centers[i/28]
		fish_data.append({"c":center,"r":rng.randf_range(2.5,9.0),"a":rng.randf()*TAU,"s":rng.randf_range(.25,.5)*(1.0 if i%2==0 else -1.0),"y":rng.randf_range(-.7,.7),"scale":rng.randf_range(.8,1.45)})
	update_fish(0.0,true)
	counts["fish"]=112

func update_fish(_dt:float,force:bool=false)->void:
	if fish_mm==null:return
	if not force and hero and hero.global_position.distance_to(Vector3(200,0,-10))>220.0:return
	for i in range(fish_data.size()):
		var d:Dictionary=fish_data[i]
		var a:float=d.a+clock*d.s
		var p:Vector3=d.c+Vector3(cos(a)*d.r,d.y+.25*sin(clock*1.3+i),sin(a)*d.r)
		var dir:=Vector3(-sin(a)*signf(d.s),0,cos(a)*signf(d.s))
		var yaw:float=atan2(-dir.z,dir.x)+.18*sin(clock*7.0+i*1.7)
		fish_mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*d.scale),p))

# ---------- приручение и дары ----------
func nearest_tameable()->Node3D:
	var best:Node3D=null; var best_d:=4.5
	for c in creatures:
		if c.tameable and not c.tamed and c.hp>0:
			var d:float=hero.global_position.distance_to(c.global_position)
			if d<best_d:best_d=d; best=c
	for foe in host.forest.foes:
		if is_instance_valid(foe) and foe.get("blood_kind")=="red" and foe.hp>0 and not foe.has_meta("tamed"):
			var d2:float=hero.global_position.distance_to(foe.global_position)
			if d2<best_d:best_d=d2; best=foe
	return best

func try_tame()->bool:
	var target:Node3D=nearest_tameable()
	if target==null:return false
	var sticks:int=host.bag_ui.amount[5] if host.bag_ui else 0
	if sticks<=0:
		host.hint_text="Для приручения нужна палка в сумке"; host.hint_t=2.2
		return true
	if target.get("blood_kind")=="red": # кабан: состояние follow в его же процессе (v96)
		target.ground_fn=Callable(self,"ground")
		target.tame()
		tamed_boars.append(target)
	else:
		target.tamed=true
		target.aggro_t=0.0
	host.hint_text="Кролик приручён! E — в седло, G — в сумку" if target.get("kind")=="rabbit" else "Приручён! ♥ Он будет ходить за тобой"; host.hint_t=2.6
	host.puff(target.global_position+Vector3.UP*1.0,true)
	return true

func _physics_process(dt:float)->void:
	clock+=dt
	for rig in flower_rigs:
		if hero.global_position.distance_to(rig.group.global_position)<75.0:
			Flowers.update_rig(rig,dt,clock)
	spirit_cd=maxf(0.0,spirit_cd-dt)
	resonance_cd=maxf(0.0,resonance_cd-dt)
	# огоньки школы магии кружат над башней
	for i in range(orbs.size()):
		var a:float=clock*.8+float(i)*TAU/orbs.size()
		orbs[i].global_position=orb_center+Vector3(cos(a)*2.6,.7*sin(clock*1.7+i*2.0),sin(a)*2.6)
	# резонанс кристаллов: пульс света
	for r in resonance:
		var pulse:float=.75+.45*sin(clock*2.1+r.phase)
		r.light.light_energy=2.0*pulse
		r.node.scale=Vector3.ONE*(.97+.05*pulse)
		if resonance_cd<=0.0 and hero.global_position.distance_to(r.pos)<3.2:
			resonance_cd=6.0
			host.hint_text="Кристаллы отозвались эхом магии ✦"; host.hint_t=2.2
			host.puff(r.pos,true)
	# дух пещеры делится светом
	for spirit in spirits:
		if spirit_cd<=0.0 and hero.global_position.distance_to(spirit.global_position)<4.0 and hero.hp>0:
			spirit_cd=45.0
			hero.hp=minf(100.0,hero.hp+18.0)
			host.hint_text="Дух пещеры поделился светом: +18 HP ✦"; host.hint_t=2.6
			host.puff(hero.global_position+Vector3.UP*1.2,true)
	# v96: приручённые кабаны следуют сами (Boar.follow_step, ноги шагают);
	# здесь только чистим список от мёртвых
	tamed_boars=tamed_boars.filter(func(b):return is_instance_valid(b) and b.hp>0)
	update_fish(dt)
