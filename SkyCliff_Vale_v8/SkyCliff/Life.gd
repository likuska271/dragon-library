extends Node3D
const Swing=preload("res://weapons/sunsteel/SwordAttack.gd")
const Organic=preload("res://Organic.gd")
const SCHOOL=Vector3(-1520,46,285)
const WOOD=Vector2(-385,-20)
const profskill={"smith":"smithing","carpenter":"carpentry","tailor":"tailoring","alchemist":"alchemy","cook":"cooking","jeweler":"jewelry","scribe":"scribing","tamer":"taming","fisher":"fishing","bard":"music","thief":"lockpicking"}
var w
var fa=preload("res://Fauna.gd").new()
var rng=RandomNumberGenerator.new()
var profile=preload("res://weapons/sunsteel/Sunsteel.tres")
var heroes=[]
var gear=preload("res://RiderGear.gd").new()
var who=0
var cam=Camera3D.new()
var third=true
var attack=-1.
var combo=0
var hit=false
var hp=100.
var mana=100.
var panel=PanelContainer.new()
var info=Label.new()
var line=Label.new()
var data
var bag={}
var levels={}
var buffs={}
var page="bag"
var choice=0
var options=[]
var stations={}
var drops=[]
var npcs=[]
var mobs=[]
var fog=[]
var near=null
var flash=""
var timer=0.
var previous=Vector3.ZERO
var orb
var garden
var focus=100.
var exhausted=false
var dragon_energy=100.
var missile_delay=0.
var learned=false
var equipment={}
var placing=""
var light_time=0.
var next_note=0.
func setup(world):
	w=world
	rng.seed=7391
	fa.rng.seed=7391
	fa.f=w.flora
	Organic.flora=w.flora
	data=JSON.parse_string(FileAccess.get_file_as_string("res://data.json"))
	for s in data.s:levels[s.id]=0.
	profile.measure()
	for file in ["Boy","Girl"]:
		var n=load("res://player/"+file+".glb").instantiate()
		add_child(n)
		var ap=n.get_node("AnimationPlayer")
		var sk=n.get_node("Char/Skeleton3D")
		var lib=ap.get_animation_library("").duplicate()
		ap.remove_animation_library("")
		ap.add_animation_library("",lib)
		for a in Swing.SWINGS:lib.add_animation(a,Swing.build(ap,sk,Swing.SWINGS[a]))
		preload("res://player/animation/WaterMotion.gd").install(ap,sk,lib)
		var blade=profile.make_model()
		add_child(blade)
		heroes.append([n,ap,sk,blade])
		ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		ap.play("Idle")
		ap.advance(0)
	add_child(cam)
	cam.far=4000
	cam.near=.07
	orb=ball(self,Vector3.ZERO,Vector3.ONE*.065,"ffe79c",true)
	var layer=CanvasLayer.new()
	add_child(layer)
	layer.add_child(line)
	line.position=Vector2(24,640)
	line.add_theme_constant_override("outline_size",6)
	line.add_theme_font_size_override("font_size",18)
	layer.add_child(panel)
	panel.position=Vector2(200,88)
	panel.custom_minimum_size=Vector2(880,525)
	var style=StyleBoxFlat.new()
	style.bg_color=Color("10252cea")
	style.border_color=Color("c99e61")
	style.set_border_width_all(2)
	style.set_corner_radius_all(15)
	style.content_margin_left=30
	style.content_margin_top=20
	style.content_margin_right=30
	panel.add_theme_stylebox_override("panel",style)
	panel.add_child(info)
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size",18)
	panel.hide()
	make_rod()
	add_child(gear)
	gear.setup(self)
	gaze(w.rider.body,"dragon",Vector3(.475,2.52,-3.02),Vector3(.186,.103,.119),2.18)
	build_city()
	populate()
	for m in mobs:eyes(m)
	treetops()
	for j in 8:
		var n=fa.kite(self)
		var p=w.isles.center(j)+Vector3.BACK*3.
		p.y=w.isles.top(j,p)
		spawn("kite",p,n)
		mobs.back().isle=j
		gaze(n.get_child(1),"kite",Vector3(.214,.046,.207),Vector3(.103,.04,.055),.79)
	note("B · сумка    K · навыки    R · рецепты    G · герой    V · редактор   F7 · камера    L · свет    ЛКМ · меч",12.)
func at(x,z):
	return Vector3(x,w.ground(x,z),z)
func ball(root,p,size,c,glow=false):
	var m=MeshInstance3D.new()
	m.mesh=SphereMesh.new()
	m.mesh.radial_segments=14
	m.mesh.rings=7
	m.scale=size*2.
	m.position=p
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(c)
	if glow:
		mat.emission_enabled=true
		mat.emission=Color(c)
		mat.emission_energy_multiplier=1.6
	m.material_override=mat
	root.add_child(m)
	return m
func label(root,p,title):
	var l=Label3D.new()
	l.text=title
	l.position=p
	l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size=42
	l.pixel_size=.005
	l.outline_size=9
	l.modulate=Color("ffebbf")
	l.visibility_range_end=19.
	root.add_child(l)
func group(p):
	var n=Node3D.new()
	add_child(n)
	n.position=p
	return n
func box(n,x,y,z,a,b,c,col,rot=0.):
	return w.box(n,Vector3(x,y,z),Vector3(a,b,c),col,rot)
func npc(p,i,title,walk=0.):
	var n=load("res://player/"+("Boy" if i%2 else "Girl")+".glb").instantiate()
	add_child(n)
	n.position=p
	var sk=n.get_node("Char/Skeleton3D")
	var ap=n.get_node("AnimationPlayer")
	var col=["934031","32766b","c69349","64538d","546c91","754338"][i%6]
	for m in sk.get_children():
		if m.name in ["Hair","Outfit"]:
			for j in m.mesh.get_surface_count():
				var mat=m.mesh.surface_get_material(j)
				if mat is StandardMaterial3D:
					mat=mat.duplicate()
					mat.albedo_color=Color(col if m.name=="Outfit" else ["392722","be7839","efd7a7","453354"][i%4])
					m.set_surface_override_material(j,mat)
	var chest=BoneAttachment3D.new()
	sk.add_child(chest)
	chest.bone_name="Chest"
	box(chest,0,.026,-.175,.057,.52,.034,"68422f",.59)
	ball(chest,Vector3(0,.026,-.202),Vector3(.051,.051,.023),"d59a50")
	if i in [0,1,2,4,13]:box(chest,0,-.092,-.168,.32,.49,.032,"6d4836")
	if i in [3,5,6,15]:ball(chest,Vector3(0,.131,-.18),Vector3(.05,.074,.03),col,true)
	var head=BoneAttachment3D.new()
	sk.add_child(head)
	head.bone_name="Head"
	for side in [-1,1]:
		for j in 3:
			ball(head,Vector3(side*(.091+j*.017),.107-.009*j,-.171+.011*j),Vector3(.009,.013,.008),col,true)
	if i%3==0:
		ball(head,Vector3(0,.428,.14),Vector3(.145,.145,.145),"57332a")
	elif i%3==1:
		for side in [-1,1]:
			for j in 7:ball(head,Vector3(.186*side,.23-.063*j,.067+.026*sin(j)),Vector3(.054,.064,.052),"78452b")
	else:
		ball(head,Vector3(0,.344,0),Vector3(.32,.048,.31),col)
		ball(head,Vector3(0,.406,0),Vector3(.237,.156,.23),col)
	n.scale=Vector3(.95+.036*(i%4),.94+.034*(i%5),1.)
	label(n,Vector3.UP*2.35,title)
	ap.play("Walk" if walk else "Idle")
	npcs.append([n,ap,p,walk,i])
func build_city():
	for i in 11:
		var id=data.p.keys()[i]
		var side=1 if i%2 else -1
		var p=w.towns.CITY+Vector3(side*5.35,.04,-17.+(i/2)*6.5)
		stations[id]=p
		var n=group(p)
		n.rotation.y=PI/2.
		label(n,Vector3.UP*2.46,data.p[id])
		box(n,0,.91,0,2.4,.15,1.08,"915835")
		for s in [-1,1]:
			for t in [-1,1]:box(n,s,.44,t*.39,.115,.9,.13,"593724")
		for j in 6:
			var x=-.93+j*.36
			match id:
				"smith":
					box(n,x,1.056,.13,.29,.15,.41,"707785")
					box(n,x,1.19,-.24,.15,.4,.15,"393747")
				"tailor":
					box(n,x,1.09,.12,.32,.21,.64,["9b673b","663327","dda47a"][j%3])
					box(n,x,1.76,side*.54,.4,.96+.23*sin(j),.068,"925433",.11*cos(j))
				"carpenter":box(n,0,1.04+j*.096,.14*sin(j),1.9,.09,.63,"c28a57")
				"scribe","bard","thief":
					box(n,x,1.22,0,.25,.49+.09*sin(j),.54,["884330","246054","b89051"][j%3],.09)
				_:
					var hue=["e4ac52","ad5552","4f9983","83ccec","d887ae","9960bb"][j]
					ball(n,Vector3(x,1.14,0),Vector3(.144,.17,.142),hue,id in ["jeweler","alchemist"])
					if id=="alchemist":box(n,x,1.35,0,.087,.16,.085,"e6d4ad")
		npc(p+Vector3(side*1.03,0,1.57),i,data.p[id])
		npcs.back()[0].rotation.y=-side*PI/2.
	for data_sign in [[-6,2,"← Лес и город     ·     Школа света"],[-379,-25,"Роща спор"],[-502,-37,"Грот янтаря"],[-1194,232,"Подземный город"],[49,-274,"Ледяное ущелье"],[86,148,"Гнездо дракона"]]:
		var signpost=group(at(data_sign[0],data_sign[1]))
		box(signpost,0,1,0,.13,2.4,.13,"523b29")
		box(signpost,0,1.87,0,2.78,.44,.17,"976539")
		label(signpost,Vector3(0,2.25,0),data_sign[2])
	var pen=group(stations.tamer+Vector3(0,0,2.15))
	for j in 6:box(pen,j*.53-1.3,.57,0,.12,1.14,.12,"69432b")
	for h in [.36,.91]:box(pen,0,h,0,2.93,.11,.13,"a77343")
	var hall=group(SCHOOL)
	stations.school=SCHOOL
	label(hall,Vector3(0,4.2,-5),"Школа света  ✧  E")
	for j in 12:
		var arc=Node3D.new()
		hall.add_child(arc)
		arc.rotation.y=TAU*j/12.
		box(arc,0,3,5.6,.56,6,.58,"d5c8ac")
		box(arc,0,6,5.6,3.2,.46,.91,"bd945c")
		box(arc,0,7.9,2.9,.28,.3,7.1,"367879").rotation.x=.56
		ball(arc,Vector3(0,5.55,5.56),Vector3.ONE*.19,"54f4e1",true)
		if j in [0,1,11,2,10]:
			for k in 5:
				box(arc,0,.45+k*.49,5.,2.44,.09,.55,"654333")
				for l in 10:box(arc,-1.+l*.22,.68+k*.49,5.,.19,.34+.06*sin(l),.37,["27616b","883f41","a47838"][(l+k)%3])
	ball(hall,Vector3(0,1.44,0),Vector3.ONE*.39,"54f4e1",true)
	npc(SCHOOL+Vector3(1.7,0,0),15,"Наставница света")
func pickup(id,p,special=null):
	var ob=special
	if ob==null:
		ob=group(p)
		if id=="honey":
			for j in 6:
				var r=.24+.11*sin(j*PI/5.)
				ball(ob,Vector3(0,.14*j+.14,0),Vector3(r,.121,r),"cc873a")
			ball(ob,Vector3(0,.43,.344),Vector3(.067,.064,.03),"392419")
		elif id=="fish":
			var fish=MeshInstance3D.new()
			fish.mesh=w.flora.bank.shoal0
			ob.add_child(fish)
			fish.position.y=.23
		elif id=="scale":
			for j in 5:ball(ob,Vector3(.13*j,.09,.16*sin(j)),Vector3(.154,.063,.231),"43a9ab",true)
		elif id.begins_with("wood"):
			for j in 3:box(ob,0,.11+j*.15,0,1.4,.158,.17,"498c99" if id=="wood_magic" else "835339",.08*sin(j))
		elif id.begins_with("herb") or id in ["wheat","straw"]:
			for j in 9:
				var x=.4*sin(j*2.4)
				var h=.37+.12*cos(j*2.)
				box(ob,x,h,.27*cos(j),.027,2*h,.025,"708336",.08*sin(j))
				ball(ob,Vector3(x,2*h,.27*cos(j)),Vector3(.072,.144,.069),{"herb_poison":"b55197","herb_moon":"93caff","herb_heal":"ff7066","herb_mandrake":"c78bea"}.get(id,"d6a554"),id=="herb_moon")
		else:
			var rock=MeshInstance3D.new()
			rock.mesh=w.flora.bank.stone1
			rock.scale=Vector3(.48,.51,.5)
			ob.add_child(rock)
			for j in 7:ball(ob,Vector3(.36*sin(j),.31+.14*cos(j*3),.32*cos(j)),Vector3(.123,.14,.12),{"ore_gold":"ffc451","ore_copper":"c5764c","coal":"24202e","crystal":"62cedf","honey":"ffaf31","fish":"74afb1","scale":"63daba","clay":"b95635","sand":"e9c384"}.get(id,"a4a4b1"),id=="crystal")
	drops.append([id,ob,0.])
func spawn(id,p,n=null):
	if n==null:
		if id in ["ent","skeleton"]:
			n=load("res://actors/skeleton/"+("Ent" if id=="ent" else "Skeleton")+".gd").new()
			add_child(n)
		else:n=fa.beast(self,id)
	n.position=p
	mobs.append({"id":id,"n":n,"base":p,"health":170 if id in ["bear","ent"] else 60,"wait":0.,"awake":false,"phase":rng.randf()*6.,"dead":false})
func populate():
	garden=at(WOOD.x,WOOD.y)
	for i in 81:
		var r=4.+sqrt(i)*4.2
		var p=at(WOOD.x+sin(2.4*i)*r,WOOD.y+cos(2.4*i)*r)
		if w.trail(p.x,p.z)<2.6:continue
		var size_v=rng.randf_range(5.,16.) if i%4==0 else rng.randf_range(.8,1.6)
		var n=fa.mushroom(self,i%4,size_v)
		n.position=p
		if i%4==0:
			var lamp=OmniLight3D.new()
			add_child(lamp)
			lamp.position=p+Vector3.UP*size_v*.57
			lamp.light_color=Color("ba73ff")
			lamp.omni_range=10.
			lamp.distance_fade_enabled=true
			lamp.distance_fade_begin=48.
		elif i%5==1:spawn("mimic",p,n)
		elif i%5==2:spawn("spore",p,n)
		else:pickup("herb_poison",p,n)
	for j in 3:
		var c=w.caves.MOUTHS[j]
		for k in 22:
			var t=9.+k*13.
			var p=c+Vector3(w.caves.line_x(t,j)+3.*cos(k*PI),-.34*t,-t)
			pickup(("ore_gold" if k%4==0 and t>140 else ["coal","crystal","ore_iron","stone"][k%4]),p)
			if k in [3,9,16]:spawn("skeleton",p+Vector3.BACK*2.)
	for i in 12:
		pickup("herb_heal",at(-9+i*1.5,35.+2*sin(i)))
		pickup("wheat",at(-37.+i%4*1.5,15.+(i/4)*1.5))
		pickup("wood_pine",at(-654.+i*2.,203.+sin(i)*5.))
		pickup("wood_oak",at(-886.+i*3.,237.+sin(i)*6.))
		pickup("ore_copper",at(-118.+i*2.,-81.+sin(i)*6.))
		pickup("herb_moon",at(-367.+i*2.,-33.+sin(i)*6.))
		if i%3==0:
			pickup("honey",at(-699.+i*3.,189.))
			pickup("herb_mandrake",at(-1190.+i-5,92.))
		for z in range(0,195):
			var x=84.+i*4.
			if w.ground(x,z)<.15:
				for k in 3:pickup(["clay","sand","fish"][k],at(x,z-2.+k))
				break
	pickup("scale",w.rider.nest+Vector3.LEFT*4.)
	pickup("wood_magic",at(-890,218))
	for i in 6:
		spawn("sheep",at(-26.+i*2.,35.+4.*sin(i)))
		spawn("bird",at(12.+i*1.4,19.+sin(i)))
		spawn("deer",at(-620.+i*6.,178.+7.*sin(i)))
		spawn("boar",at(-83.+i*4.,-38.+sin(i)*6.))
		spawn("wolf",at(-837.+i*6.,225.+sin(i)*12.))
	for k in 3:
		spawn("bear",at(-945.+k*17.,242.+k*16.))
		spawn("ent",at(-876.+k*27.,201.+k*9.))
	npc(at(-34,13),13,"Земледелец",4.)
	npc(at(-24,40),12,"Пастушка",7.)
func note(s,d=3.):
	flash=s
	timer=d
func speed():
	if w.key(KEY_SHIFT)>0 and exhausted:return .42
	return 1.3 if buffs.has("speed_potion") else 1.
func stamina(dt,moving):
	var cap=100.+15.*float(buffs.has("bread"))+5.*float(buffs.has("dried_fish"))
	if w.rider.flying:
		gain("riding",dt*.24)
		dragon_energy=clampf(dragon_energy+dt*(-2. if w.key(KEY_SHIFT)>0 else 4.),0.,100.+20.*float(buffs.has("hearty_feed")))
		if buffs.has("dragon_heal") or buffs.has("baby_food"):dragon_energy=minf(120.,dragon_energy+dt)
	elif moving and w.key(KEY_SHIFT)>0 and not exhausted:
		focus=maxf(0.,focus-4.*dt)
		if focus<=0:exhausted=true
	else:
		focus=minf(cap,focus+10.*dt)
		if focus>25.:exhausted=false
func arrow():
	if missile_delay>0:return
	if not bag.has("arrows") or not (bag.has("short_bow") or bag.has("long_bow") or bag.has("magic_bow")):
		note("Нужны лук и стрелы")
		return
	give("arrows",-1)
	gain("archery",2)
	missile_delay=.64
	var tip=w.eye.position-w.eye.basis.z*.74-Vector3.UP*.15
	var shot=w.box(self,tip,Vector3(.022,.022,.76),"cc9954")
	shot.rotation=w.eye.rotation
	var tw=create_tween()
	tw.tween_property(shot,"position",tip-w.eye.basis.z*26.,.51)
	tw.tween_callback(shot.queue_free)
	strike(26.,48. if bag.has("magic_bow") else 32.,true)
func place(id):
	var p=w.eye.position-Vector3.BACK.rotated(Vector3.UP,w.eye.rotation.y)*(8. if id.begins_with("house") else 3.)
	p.y=w.ground(p.x,p.z)
	if w.caves.current>=0 or w.rider.on_isle>=0 or p.y<=0. or absf(w.eye.position.y-1.73-p.y)>1.5:
		note("Выбери ровное сухое место")
		return
	if id.begins_with("house"):
		w.towns.custom.append([p,w.eye.rotation.y,2 if id=="house_half" else 0])
		w.towns.build(p,w.eye.rotation.y,w.towns.custom.back()[2])
	else:
		var obj=group(p)
		obj.rotation.y=w.eye.rotation.y
		var h=.86 if id=="table" else .48
		var depth=2. if id=="bed" else (.51 if id=="bench" else 1.05)
		box(obj,0,h,0,1.96,.14,depth,"916039")
		for x in [-.84,.84]:
			for z in [-.4,.4]:box(obj,x,h*.5,z*depth,.1,h,.11,"593b2a")
		if id=="bed":box(obj,0,.62,0,1.87,.22,1.9,"a65242")
		if id=="chest":box(obj,0,.28,0,1.81,.5,.92,"855938")
	give(id,-1)
	note("Установлено · "+title(id))
var rod
var offer=null
var offer_left=0.
var stick=false
var lure
var colors={"leaf":"ffdc45","dusk":"a2ffdc","kite":"ed82ff","dragon":"ffca51","sheep":"92ebff","boar":"ff873b","bird":"ffda61","deer":"80ffbf","wolf":"b890ff","bear":"ffd267","mimic":"f780ee","skeleton":"57dfff"}
func gaze(n,id,pos,size,angle):
	for s in [-1,1]:
		var ob=ball(n,Vector3(pos.x*s,pos.y,pos.z),size,colors.get(id,"93f9ef"),true)
		ob.rotation=Vector3(0,s*angle,s*(.29 if id in ["wolf","boar","mimic"] else -.09))
		ob.set_meta("glowing",true)
func eyes(m):
	var n=m.n
	match m.id:
		"skeleton":gaze(n.j.head,m.id,Vector3(.038,.115,.096),Vector3(.025,.013,.012),.4)
		"boar":gaze(n.get_child(1),m.id,Vector3(.24,.026,.26),Vector3(.066,.031,.034),1.)
		"ent","spore","mimic":pass
		_:gaze(n.get_child(1),m.id,Vector3(.155,.037,.14),Vector3(.056,.035,.038),.9)
func make_rod():
	rod=group(Vector3.ZERO)
	w.flora.start()
	w.flora.limb([Vector3.DOWN*.24,Vector3.UP*.43,Vector3(.047,1.06,0),Vector3(.03,1.49,.02)],[.032,.026,.021,.015],Color("c28a4f"),12)
	for k in 8:w.flora.rod(Vector3.UP*(k*.026-.11),Vector3.UP*(k*.026-.089),.039,.039,Color("603621"))
	w.flora.limb([Vector3(.03,1.47,0),Vector3(.04,1.53,.1),Vector3(.04,1.55,.28)],[.016,.013,.012],Color("835234"))
	fa.part(rod,"taming")
	lure=ball(rod,Vector3(.04,1.55,.28),Vector3(.063,.072,.062),"ffb340")
	rod.hide()
func gain(id,amount=1.):
	levels[id]=minf(100.,levels[id]+amount*(1.1 if buffs.has("honey_cake") else 1.))
func give(id,count=1):
	bag[id]=bag.get(id,0)+count
	if bag[id]<=0:bag.erase(id)
func title(id):
	return {"sunsteel":"Солнечная сталь","apple":"Яблоко","tusk":"Бивень кабана"}.get(id,data.r.get(id,data.i.get(id,{})).get("name",str(id)))
func show_menu(id):
	page=id
	options=[]
	choice=0
	if page=="skills":
		for s in data.s:options.append(s.id)
	elif page=="bag":options=bag.keys()
	else:
		for item in data.i.values():
			if page=="all" or item.prof==page:options.append(item.id)
	panel.show()
	draw_menu()
func draw_menu():
	var s="  "+data.stations.get(page,{"skills":"Навыки","bag":"Сумка","all":"Книга ремёсел"}.get(page,page))+"     •     ↑ ↓   выбор     ← →   страница     Enter   действие     Esc   закрыть\n\n"
	if not options:
		info.text=s+"Пока пусто. Подойди к ресурсу и нажми E."
		return
	var current=options[choice]
	for k in range(choice/9*9,mini(choice/9*9+9,options.size())):
		var id=options[k]
		var desc=""
		if page=="skills":desc=data.s[k].name+"    "+str(int(levels[id]))+" / 100"
		elif page=="bag":desc=title(id)+"   × "+str(bag[id])
		else:desc=title(id)+"    ·    "+data.i[id].cat+"    ·    "+str(int(data.i[id].skill))
		s+=("  ▸   " if k==choice else "       ")+desc+"\n"
	s+="\n"
	if page=="skills":s+=data.s[choice].how+"\n"+data.s[choice].gives
	elif current in ["apple","tusk"]:s+=title(current)
	elif data.r.has(current):s+=data.r[current].where+" · "+str(data.r[current].tool)
	else:
		var it=data.i[current]
		s+=data.p[it.prof]+"  ·  "+data.stations[it.prof]+"  ·  навык "+str(int(levels[profskill[it.prof]]))+" / "+str(int(it.skill))+"\n"+it.desc+"\n"
		for pair in it.ings:s+=title(pair[0])+" "+str(bag.get(pair[0],0))+"/"+str(int(pair[1]))+"    "
		if data.b.has(current):s+="\n"+data.b[current].dur+"  "+data.b[current].fx
	info.text=s
func select_item():
	if options.is_empty() or page=="skills":return
	var id=options[choice]
	if page=="bag":
		if id in ["table","bench","bed","chest","house_small","house_half"]:
			place(id)
		elif id=="whistle":
			for m in mobs:
				if m.get("pet",false) and not m.dead:m.n.position=w.eye.position-Vector3.UP*1.73+w.eye.basis.x*2.
			note("Зов питомца")
		elif data.b.has(id):
			var b=data.b[id]
			buffs[id]=b.dur.to_float()*60.
			give(id,-1)
			if id=="heal_potion":hp=minf(100,hp+45)
			if id=="mana_potion":mana=100.
			if id=="antidote":buffs.antidote=600.
			note(b.fx)
		elif id=="taming_stick":
			stick=not stick
			cancel_offer()
			note("Палка в руке · E рядом со зверем" if stick else "Меч в руке")
		elif id in ["heal_scroll","return_scroll","fire_scroll"]:
			if id=="heal_scroll":hp=100.
			if id=="return_scroll":w.visit(1)
			if id=="fire_scroll":strike(7.,64.)
			gain("magic",3)
			give(id,-1)
		elif data.i.has(id):
			equipment[data.i[id].cat]=id
			note("Выбрано · "+title(id))
		elif id=="apple":
			give(id,-1)
			hp=minf(100.,hp+8.)
		elif data.r.has(id):note(data.r[id].where)
		panel.hide()
		return
	var it=data.i[id]
	if id.begins_with("tame_"):
		note("Нужны палка и приманка. Подойди к зверю шагом и нажми E.")
		return
	if stations[it.prof].distance_to(w.eye.position)>4.:
		note("Нужен верстак · "+data.stations[it.prof])
		return
	var skill=profskill[it.prof]
	if levels[skill]<it.skill:
		note("Не хватает навыка · U у мастера для тренировки")
		return
	for pair in it.ings:
		if bag.get(pair[0],0)<pair[1]:
			note("Не хватает · "+title(pair[0]))
			return
	for pair in it.ings:give(pair[0],-int(pair[1]))
	give(id)
	gain(skill,4)
	note("Создано · "+title(id))
	draw_menu()
func cancel_offer():
	if offer!=null:
		offer.fear=5.
		offer=null
		note("Зверь испугался")
func tame(m):
	var req=data.i["tame_"+m.id].skill
	if levels.taming<req:
		note("Дрессировка от "+str(int(req)))
		return
	var food="favorite_treat" if bag.has("favorite_treat") else "bait"
	if not bag.has(food):
		note("Нужна приманка или лакомство")
		return
	if w.key(KEY_SHIFT)>0:return
	give(food,-1)
	offer=m
	offer_left=2. if food=="favorite_treat" or buffs.has("calm_potion") else 4.
	note("Не спугни зверя…")
func interact():
	if offer!=null:return true
	if stick:
		for m in mobs:
			if m.id in ["bird","boar","bear"] and not m.dead and not m.get("pet",false) and m.n.position.distance_to(w.eye.position)<4.:
				tame(m)
				return true
	for m in mobs:
		if m.dead and not m.get("looted",false) and m.n.position.distance_to(w.eye.position)<3.6:
			m.looted=true
			if m.id=="boar":give("tusk")
			var loot={"skeleton":["bone","ore_iron"],"ent":["wood_magic","wood_oak"],"mimic":["herb_poison"],"wolf":["leather","bone"],"bird":["feather","meat"],"sheep":["wool","meat"],"bear":["leather_thick","meat"],"boar":["leather_thick","meat"]}.get(m.id,["leather","meat"])
			for item in loot:give(item,2)
			gain("hunting",4)
			note(title(loot[0])+" +2")
			return true
	for m in mobs:
		if m.id=="sheep" and not m.dead and m.n.position.distance_to(w.eye.position)<3. and w.clock>=m.get("shear",0.):
			m.shear=w.clock+90.
			give("wool",2)
			gain("farming",3)
			note("Собрана шерсть")
			return true
	if near is Array:
		var id=near[0]
		if id=="sunsteel":
			gear.weapon_taken=true
			gear.equip_weapon(true)
			near[1].queue_free()
			drops.erase(near)
			near=null
			return true
		var skill="mining"
		if id.begins_with("wood"):skill="lumber"
		if id.begins_with("herb"):skill="herbalism"
		if id=="fish":skill="fishing"
		if id in ["wheat","honey","wool","feather"]:skill="farming"
		if id=="wheat":give("straw",2)
		give(id,2 if levels[skill]<50 else 4)
		gain(skill,3)
		near[2]=80.
		near[1].hide()
		note("+ "+title(id))
		near=null
		return true
	if near=="school":
		learned=true
		gain("light",5)
		gain("magic",4)
		mana=100.
		note("Изучен свет · L   |   M · лечение   |   Q · огонь")
		return true
	if near!=null:
		show_menu(near)
		return true
	return false
func travel(p):
	w.water.reset()
	w.rider.reset(w)
	w.caves.current=-1
	w.fly=false
	w.dy=0.
	w.eye.position=p+Vector3.UP*1.73
	w.eye.rotation=Vector3.ZERO
func event(e):
	if w==null:return false
	if gear.event(e):return true
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_J,KEY_Y] and not panel.visible:
		if carried!=null:
			impulse(carried,12.)
			carried=null
			return true
		for m in mobs:
			if m.dead and m.sleep<=0 and m.n.position.distance_to(w.eye.position)<3.8:
				if e.keycode==KEY_J:impulse(m,6.)
				else:carried=m
				break
		return true
	if panel.visible:
		if e is InputEventKey and e.pressed:
			match e.keycode:
				KEY_ESCAPE,KEY_B,KEY_I,KEY_R,KEY_K:panel.hide()
				KEY_ENTER,KEY_E:select_item()
				KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT:
					if options.size():
						choice=posmod(choice+{KEY_UP:-1,KEY_DOWN:1,KEY_LEFT:-9,KEY_RIGHT:9}[e.keycode],options.size())
						draw_menu()
		return true
	if (w.water.diving or w.water.swimming) and e is InputEventMouseButton:return true
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:
		cancel_offer()
		arrow()
		return true
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and not w.fly and not w.rider.flying:
		if stick:
			cancel_offer()
			stick=false
		elif attack<0.:gear.request_hit()
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_I:show_menu("bag")
			KEY_K:show_menu("skills")
			KEY_R:show_menu("all")
			KEY_F7:third=not third
			KEY_G:
				gear.editor.state.gender=1-who
				gear.editor.apply_all()
				gear.editor.save_state()
				attack=-1.
			KEY_F3:travel(w.caves.MOUTHS[2]+Vector3.BACK*14.)
			KEY_F4:travel(garden)
			KEY_F5:travel(SCHOOL+Vector3.BACK*2.)
			KEY_F8,KEY_F9:
				var id="leaf" if e.keycode==KEY_F8 else "dusk"
				for creature in canopy:
					if creature.id==id:
						var pos=creature.route[0]
						travel(pos)
						w.eye.look_at(creature.base+Vector3.UP*.6)
						note("Светлая роща" if id=="leaf" else "Сумеречная роща")
						break
			KEY_F6:
				travel(at(198.,121.))
				note("Пробел ×2 · нырок в бухту",6.)
			KEY_E:return interact()
			KEY_U:
				if near is String and profskill.has(near):
					gain(profskill[near],5.)
					note("Тренировка · "+data.p[near]+" "+str(int(levels[profskill[near]])))
			KEY_L:
				if light_time>0:light_time=0.
				elif mana>=8:
					mana-=8.
					light_time=30.+levels.light+60.*float(learned)
					gain("light",2.)
					gain("magic")
			KEY_Q,KEY_M:
				if learned and mana>=18:
					mana-=18
					if e.keycode==KEY_M:
						hp=minf(100.,hp+30.)
						gain("healing",2)
					else:strike(9.,42.+levels.magic*.25)
					gain("magic")
			KEY_X:
				cancel_offer()
				stick=not stick and bag.has("taming_stick")
			_:return false
		return true
	return false
var stains=[]
var carried=null
var fluids={"leaf":"c9db37","dusk":"70edb0","spore":"31caff","mimic":"43c9ff","ent":"ff9b20","skeleton":"afe52b","kite":"bd51ff"}
var blood_mesh=SphereMesh.new()
func splash(p,id,ground,heavy=false):
	var tint=Color(fluids.get(id,"a5112e"))
	var mat=StandardMaterial3D.new()
	mat.albedo_color=tint
	mat.roughness=.21
	if fluids.has(id):
		mat.emission_enabled=true
		mat.emission=tint
		mat.emission_energy_multiplier=.58
	blood_mesh.radial_segments=7
	blood_mesh.rings=4
	for j in (46 if heavy else 23):
		var drop=MeshInstance3D.new()
		drop.mesh=blood_mesh
		drop.material_override=mat
		add_child(drop)
		drop.position=p
		var v=Vector3(rng.randf_range(-3.,3.),rng.randf_range(.2,4.7),rng.randf_range(-3.,3.))
		var r=rng.randf_range(.045,.126)
		var t=(v.y+sqrt(v.y*v.y+20.*maxf(.05,p.y-ground)))/10.
		var keep=j%4==0
		var motion=func(u):
			if not is_instance_valid(drop):return
			drop.position=p+v*u-Vector3.UP*5.*u*u
			drop.scale=Vector3(r,r*1.52,r)
		var tw=drop.create_tween()
		tw.tween_method(motion,0.,minf(1.35,t),minf(1.35,t))
		if keep and t<1.35:
			var dest=p+v*t
			dest.y=surface(dest,ground)+.024
			tw.tween_property(drop,"position",dest,.05)
			tw.parallel().tween_property(drop,"scale",Vector3(r*3.4,.022,r*2.7),.16)
			stains.append(drop)
		else:tw.tween_callback(drop.queue_free)
	while stains.size()>150:stains.pop_front().queue_free()
func surface(p,base):
	if absf(p.x+865.)<250 and absf(p.z-226.)<205 and base>45.:return w.grove.support(p.x,p.z,base+1.,w.ground(p.x,p.z))
	if w.caves.current>=0:
		var c=w.caves.MOUTHS[w.caves.current]
		return c.y+.34*(p.z-c.z)
	if base>185.:
		var i=w.isles.active_at(p)
		if i>=0:return w.isles.top(i,p)
	return w.ground(p.x,p.z)
func hurt(dmg,id=""):
	if hp<=0:return
	splash(w.eye.position-Vector3.UP*.65,"hero",w.eye.position.y-1.73)
	hp-=dmg*(.75 if buffs.has("defense_potion") else 1.)
	gain("defense")
	if hp<=0:
		cancel_offer()
		carried=null
		hp=100.
		w.visit(1)
		note("Ты очнулась у дома")
func die(m):
	m.dead=true
	var n=m.n
	m.vel=Vector3.ZERO
	m.spin=Vector3.ZERO
	m.sleep=1.6
	m.rest=.0
	m.pivots=[]
	for ob in n.find_children("*","MeshInstance3D",true,false):
		if ob.has_meta("glowing"):ob.hide()
	if m.id in ["ent","skeleton"]:
		n.hp=0
		n.die()
		if m.id=="ent":
			for limb in n.arms:m.pivots.append([limb[0],limb[0].rotation,0.,0.])
	else:
		var tw=create_tween()
		var fall=1. if sin(m.phase)>0 else -1.
		var radius={"bear":.56,"boar":.421,"bird":.12,"deer":.31,"sheep":.4,"mimic":.44,"spore":.45,"kite":.51}.get(m.id,.34)
		m.rest=radius
		var floor_y=surface(n.position,m.base.y)
		tw.tween_property(n,"rotation:z",fall*.26,.16)
		tw.parallel().tween_property(n,"position:y",floor_y+.04,.2)
		tw.tween_property(n,"rotation:z",fall*1.66,.47).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(n,"position:y",floor_y+radius,.46)
		tw.tween_property(n,"rotation:z",fall*1.49,.21)
		for j in range(1,n.get_child_count()):
			var part=n.get_child(j)
			var angle=Vector3(.32 if j==1 else (-.66 if j%2 else .57),.22*sin(j),0)
			create_tween().tween_property(part,"rotation",angle,.62)
			m.pivots.append([part,angle,0.,0.])
func impulse(m,strength):
	m.vel=-w.eye.basis.z*strength+Vector3.UP*3.3
	m.spin=Vector3(2.,3.,5.)
	m.sleep=0.
	for joint in m.pivots:joint[3]=rng.randf_range(-9.,9.)
func rag(m,dt):
	var n=m.n
	if m.sleep>0.:
		m.sleep-=dt
		return
	if carried==m:
		m.vel=(w.eye.position-w.eye.basis.z*2.63-n.position)*8.
	elif m.vel.length_squared()<.0001 and m.spin.length_squared()<.001:return
	else:m.vel.y-=18.*dt
	n.position+=m.vel*dt
	n.rotation+=m.spin*dt
	var floor_y=surface(n.position,m.base.y)+m.rest
	if n.position.y<=floor_y:
		n.position.y=floor_y
		if m.vel.y< -2.:
			m.vel.y*=-.29
			for joint in m.pivots:joint[3]+=rng.randf_range(-5.,5.)
		else:m.vel.y=0.
		m.vel*=exp(-dt*5.)
		m.spin*=exp(-dt*7.)
		n.rotation.x=lerp_angle(n.rotation.x,-1.42 if m.id=="ent" else .0,dt*7.)
		n.rotation.z=lerp_angle(n.rotation.z,0. if m.id in ["ent","skeleton"] else (1.51 if sin(n.rotation.z)>=0 else -1.51),dt*8.)
	for joint in m.pivots:
		joint[3]+=(-joint[2]*34.-joint[3]*4.5+m.spin.z*1.1)*dt
		joint[2]=clampf(joint[2]+joint[3]*dt,-.87,.87)
		joint[0].rotation=joint[1]+Vector3(joint[2],.24*joint[2],0)
func strike(reach,dmg,ranged=false):
	buffs.erase("invis_potion")
	var best=null
	var dist=reach
	for m in mobs:
		if m.dead or (m.id=="mimic" and not m.awake):continue
		var diff=m.n.position+Vector3.UP*(1.9 if m.id=="ent" else .72)-w.eye.position
		if diff.length()<dist and (diff.normalized().dot(-w.eye.basis.z)>(.989-.012*float(buffs.has("grilled_fish"))-.02*float(buffs.has("accuracy_potion")) if ranged else .37) or diff.length()<1.5):
			best=m
			dist=diff.length()
	if best==null:return
	var m=best
	var n=m.n
	var power=dmg*(1.1 if buffs.has("grilled_meat") else 1.)*(1.25 if buffs.has("strength_potion") else 1.)+float(buffs.has("weapon_oil"))*9.+float(buffs.has("poison"))*7.
	if buffs.has("accuracy_potion") and rng.randf()<.25:power*=1.5
	if buffs.has("poison"):m.venom=4.
	m.health-=power
	m.fear=3.
	if not ranged:gain("melee",1.5)
	splash(n.position+Vector3.UP*(1.6 if m.id=="ent" else .68),m.id,n.position.y,m.health<=0)
	if m.health<=0 and m.id=="spore":poison(m)
	elif m.health<=0:die(m)
	elif m.id in ["skeleton","ent"]:n.flinch()
	else:
		var t=create_tween()
		t.tween_property(n,"rotation:x",-.24,.08)
		t.tween_property(n,"rotation:x",0.,.21)
func poison(m):
	var cloud=group(m.n.position)
	for j in 17:
		var puff=ball(cloud,Vector3(rng.randf_range(-1.,1.),rng.randf(),rng.randf_range(-1.,1.)),Vector3.ONE*rng.randf_range(.42,1.),"7adb39")
		var mat=puff.material_override
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a=.115
		mat.proximity_fade_enabled=true
		mat.proximity_fade_distance=.5
		create_tween().tween_property(mat,"albedo_color:a",0.,6.)
	fog.append([cloud,6.,0.])
	splash(m.n.position+Vector3.UP*.64,m.id,m.n.position.y,true)
	die(m)
func wander(m,dt,p):
	var n=m.n
	var id=m.id
	if m.dead:
		rag(m,dt)
		return
	if m.get("venom",0.)>0:
		m.venom-=dt
		m.health-=dt*4.
		if m.health<=0:
			splash(n.position+Vector3.UP*.6,id,n.position.y,true)
			die(m)
			return
	var diff=p-n.position
	var d=diff.length()
	var t=w.clock+m.phase*5.
	m.wait-=dt
	m.fear=maxf(0.,m.get("fear",0.)-dt)
	if id=="kite":
		var u=fposmod(t,38.)
		var h=smoothstep(7.,12.,u)*(1.-smoothstep(33.,38.,u))
		var a=TAU*maxf(0.,u-7.)/13.
		var r=w.isles.DATA[m.isle].w*.89
		var target=m.base+Vector3(sin(a)*r,9.+sin(a*2.)*3.,cos(a)*r)*h
		if d<11. and h>.6 and not w.rider.flying:
			target=target.lerp(p,.89)
			if d<2.8 and m.wait<0:
				hurt(11)
				m.wait=2.
		var delta=target-n.position
		if delta.length()>.01:n.rotation.y=lerp_angle(n.rotation.y,atan2(delta.x,delta.z),minf(1.,dt*6.))
		n.position=n.position.move_toward(target,dt*32.)
		for j in 2:
			var wing=n.get_child(2+j)
			wing.rotation.z=(-1 if j==0 else 1)*lerpf(.18,sin(t*4.8)*.46,h)
			wing.rotation.y=(-1 if j==0 else 1)*1.37*(1.-h)
		n.get_child(1).rotation.y=sin(t)*.5*(1.-h)
		return
	if d>90.:return
	if id in ["leaf","dusk"]:
		leap(m,dt,p)
		return
	if id=="spore":
		if d<2.:poison(m)
		return
	if id=="mimic" and not m.awake:
		if d>3.2:return
		m.awake=true
		fa.reveal(n)
		gaze(n.get_child(0),"mimic",Vector3(.19,.835,.695),Vector3(.085,.04,.075),.3)
		m.wait=.65
	if id=="mimic":n.get_child(0).position.y=.35+.095*sin(t*7.)
	var rigged=id in ["skeleton","ent"]
	var pet=m.get("pet",false)
	var peaceful=stick and id in ["boar","bear","bird"] and w.key(KEY_SHIFT)==0 and m.fear<=0.
	var chase=not pet and not peaceful and not buffs.has("invis_potion") and id in ["skeleton","ent","wolf","bear","boar","mimic"] and d<(5. if id=="boar" else 9.)
	if rigged:
		n.swing-=dt
		n.wait-=dt
		if not n.awake:
			if not chase:
				if id=="skeleton":n.j.head.rotation.y=sin(t*.72)*.43
				return
			n.awaken()
		if n.wait>0:return
	var cycle=fposmod(t,24.)
	var graze=cycle<6. and id in ["deer","sheep","boar","bird"]
	var rest=cycle>18. and id in ["wolf","sheep","bear"]
	var pace=2.8 if id=="wolf" else 1.26
	var heading=Vector3(cos(t*.55),0,sin(t*.55))
	var moving=cycle>=6. and cycle<14.
	if m.fear>0 and not chase:
		heading=-diff
		moving=true
		pace=4.
	elif chase or pet:
		heading=diff
		var reach=2.8 if id=="ent" else 1.6
		moving=d>(2.65 if pet else reach)
		pace=2.2 if rigged else 3.45
		if not moving and not pet and m.wait<=0:
			m.wait=1.85
			if rigged:n.attack()
			else:
				var tw=create_tween()
				tw.tween_property(n,"rotation:x",-.31,.16)
				tw.tween_property(n,"rotation:x",.23,.12)
				tw.tween_property(n,"rotation:x",0.,.27)
			m.pending=.32
	elif n.position.distance_to(m.base)>5.:
		heading=m.base-n.position
		moving=true
	if m.get("pending",0.)>0.:
		m.pending-=dt
		if m.pending<=0. and d<3.35:hurt(16 if id in ["bear","ent"] else 8)
	if offer==m:
		moving=false
		heading=diff
	if moving or chase or offer==m:n.rotation.y=lerp_angle(n.rotation.y,atan2(heading.x,heading.z),minf(1.,dt*5.))
	if moving:
		var next=n.position+Vector3(heading.x,0,heading.z).normalized()*pace*dt
		next.y=m.base.y+(next.z-m.base.z)*.34 if id=="skeleton" else w.ground(next.x,next.z)
		if absf(next.y-n.position.y)<1. and next.y>0. or id=="skeleton":n.position=next
	if rigged:
		n.move(dt,moving)
		return
	if id=="mimic":return
	var head=n.get_child(1)
	var bend=0.
	if graze and not moving:bend={"deer":1.15,"sheep":1.23,"boar":.68,"bird":1.14}[id]+.12*sin(t*(11. if id=="bird" else 4.))
	if offer==m:bend=.27
	var sleep_amt=clampf((cycle-18.)*2.,0.,1.)*clampf(24.-cycle,0.,1.) if rest and not moving else 0.
	var lower={"deer":.99,"sheep":.4,"bird":.38,"boar":.04}.get(id,0.) if graze and not moving else .0
	n.get_child(0).position.y=lerpf(n.get_child(0).position.y,-.32*sleep_amt,dt*6.)
	if not m.has("head_y"):m.head_y=head.position.y
	head.position.y=lerpf(head.position.y,m.head_y-lower-.41*sleep_amt+.018*sin(t*3.),dt*6.)
	head.rotation.x=lerpf(head.rotation.x,bend+sleep_amt*.4,dt*6.)
	head.rotation.y=sin(t*1.29)*(.1 if moving else .57)
	head.rotation.z=.16*sin(t*18.) if cycle>15. and cycle<16. else .03*cos(t)
	for j in range(2,n.get_child_count()):
		var foot=n.get_child(j)
		var target=sin(t*pace*4.6+PI*int(j in [2,5]))*.41 if moving else sleep_amt*(1.21 if j%2 else -1.21)
		foot.rotation.x=lerpf(foot.rotation.x,target,dt*10.)
		if not foot.has_meta("height"):foot.set_meta("height",foot.position.y)
		foot.position.y=foot.get_meta("height")-.32*sleep_amt
func tick(dt):
	missile_delay-=dt
	var p=w.eye.position
	var feet=p-Vector3.UP*1.73
	timer-=dt
	light_time=maxf(0.,light_time-dt)
	w.caves.lit=light_time>0
	orb.visible=w.caves.lit
	orb.position=p-w.eye.basis.z*.98+w.eye.basis.x*.49+Vector3.UP*(.33+.073*sin(w.clock*3.))
	w.caves.lamp.position=orb.position
	w.caves.lamp.omni_range=13.+levels.light*.066
	if w.caves.current>=0:
		w.sun.light_energy=.026
		if w.caves.pit and p.y<w.caves.MOUTHS[w.caves.current].y-31.:
			hurt(55 if buffs.has("fire_resist") else 125)
			if w.caves.current>=0:travel(w.caves.MOUTHS[w.caves.current]+Vector3.BACK*6.)
			return
	for k in buffs.keys():
		buffs[k]-=dt
		if buffs[k]<=0:buffs.erase(k)
	mana=minf(100.,mana+dt*(2.25 if buffs.has("mana_potion") else 1.5))
	hp=minf(110. if buffs.has("meat_pie") else 100.,hp+dt*(2. if buffs.has("heal_potion") else .23)*(1.25 if buffs.has("fish_soup") else 1.))
	if offer!=null:
		if offer.dead or offer.n.position.distance_to(p)>4.4 or w.key(KEY_SHIFT)>0 or not stick:cancel_offer()
		else:
			offer_left-=dt
			if offer_left<=0:
				offer.pet=true
				offer=null
				gain("taming",8)
				note("Зверь приручён и следует за тобой")
	near=null
	var prompt=""
	var closest=3.35
	for id in stations:
		var d=stations[id].distance_to(p)
		if d<closest:
			near=id
			closest=d
			prompt="E · "+data.stations.get(id,"Школа света")+"   U · тренировка"
	for node in drops:
		node[2]-=dt
		node[1].visible=node[2]<=0. and (node[0]!="herb_moon" or w.dusk>.55)
		if not node[1].visible:continue
		var d=node[1].position.distance_to(p)
		if d<closest:
			near=node
			closest=d
			prompt="E · "+title(node[0])
	for m in mobs:
		wander(m,dt,feet)
		if m.id=="sheep" and not m.dead and m.n.position.distance_to(p)<3. and w.clock>=m.get("shear",0.):prompt="E · собрать шерсть"
		if m.dead and m.n.position.distance_to(p)<3.6:prompt="E · добыча   J · пнуть   Y · взять / бросить"
	for a in fog.duplicate():
		a[1]-=dt
		a[2]-=dt
		a[0].scale=Vector3.ONE*(1.+(6.-a[1])*.34)
		if a[2]<0 and a[0].position.distance_to(feet)<3.4 and not buffs.has("antidote"):
			hurt(6)
			a[2]=1.
		if a[1]<0:
			a[0].queue_free()
			fog.erase(a)
	for a in npcs:
		var n=a[0]
		n.visible=n.position.distance_to(p)<84.
		a[1].active=n.visible
		if not n.visible:continue
		var t=w.clock+a[4]*1.3
		var anim="Idle"
		if a[3]>0:
			var x=a[2].x+a[3]*sin(t*.32)
			n.position=at(x,a[2].z)
			n.rotation.y=sign(cos(t*.32))*PI*.5
			anim="Walk" if absf(cos(t*.32))>.32 else "Feed"
		elif fposmod(t,9.)<2.1:anim="Rummage"
		if a[1].current_animation!=anim:a[1].play(anim,.23)
	var aquatic=w.water.diving or w.water.swimming
	cam.h_offset=0.
	var use_cam=(third or gear.locked()) and not w.fly and not w.rider.flying
	if not w.rider.flying:
		if use_cam:
			cam.current=true
			cam.rotation=w.eye.rotation
			cam.position=p+w.eye.basis.z*(2.95 if w.caves.current>=0 else 4.25)+Vector3.UP*.43
			if w.caves.current>=0:
				var origin=w.caves.MOUTHS[w.caves.current]
				var local_z=origin.z-cam.position.z
				var center_x=origin.x+w.caves.line_x(local_z,w.caves.current)
				if absf(p.x-center_x)<5.:
					cam.position.x=clampf(cam.position.x,center_x-4.9,center_x+4.9)
				cam.position.y=clampf(cam.position.y,origin.y-.34*local_z+.49,origin.y-.34*local_z+6.)
			if w.caves.current<0 and w.rider.on_isle<0:cam.position.y=maxf(cam.position.y,w.ground(cam.position.x,cam.position.z)+.38)
			if aquatic:
				if p.y>.0:cam.position.y=maxf(.69,cam.position.y)
				elif p.y<-.64:cam.position.y=minf(-.22,cam.position.y)
				cam.look_at(p-Vector3.UP*.32)
			else:cam.look_at(p-Vector3.UP*.36-w.eye.basis.z)
		else:w.eye.current=true
	for i in 2:
		var h=heroes[i]
		h[0].visible=use_cam and i==who
		h[3].visible=h[0].visible and not stick and not aquatic
	rod.visible=stick and use_cam and not aquatic and not gear.locked()
	lure.visible=offer!=null or bag.has("bait") or bag.has("favorite_treat")
	var hero=heroes[who]
	var ap=hero[1]
	var sk=hero[2]
	hero[0].position=feet
	var delta=(p-previous).slide(Vector3.UP)
	previous=p
	if gear.model!=hero[0]:
		gear.model=hero[0]
		gear.ap=ap
	if delta.length()>1.4:
		delta=Vector3.ZERO
		gear.velocity=Vector3.ZERO
		hero[0].rotation.y=w.eye.rotation.y+PI
	stamina(dt,delta.length()>.002)
	ap.speed_scale=1.
	if gear.locked():
		gear.locked_tick(dt)
		gear.outfit_tick(dt,hero,false)
		line.visible=false
		return
	if aquatic:
		gear.slide_time=0.
		gear.crouch=false
		hero[0].rotation.y=w.water.yaw+PI
		gear.store()
		gear.velocity=Vector3.ZERO
		var water_clip="TreadWater"
		if w.water.diving:water_clip="Dive"
		elif w.water.stroke or p.y<-.34:
			water_clip="Submerged" if p.y<-.34 else "Swim"
			ap.speed_scale=1.+.39*w.key(KEY_SHIFT) if w.water.stroke else .54
		if ap.current_animation!=water_clip:
			ap.play(water_clip,.12 if water_clip=="Dive" else .23)
			if water_clip=="Dive":ap.seek(maxf(0.,w.water.elapsed-dt),true)
		if prompt=="":prompt="Space ×2 · нырок    Ctrl · глубже    Space · вверх"
		ap.advance(dt)
	else:
		gear.locomotion(dt,delta)
		if attack>=0.:
			attack+=dt
			if attack>=(profile.hit_time if gear.weapon_equipped else .23) and not hit:
				hit=true
				strike(profile.attack_reach()+.36 if gear.weapon_equipped else 1.68,profile.damage if gear.weapon_equipped else 14)
			if attack>=(Swing.LENGTH if gear.weapon_equipped else ap.current_animation_length):attack=-1.
		gear.animate(dt)
	gear.outfit_tick(dt,hero,aquatic)
	line.visible=not w.rider.flying
	line.text="♥ %d   ✦ %d   ◆ %d   %s    %s\n%s"%[hp,mana,focus,("Нырок" if w.water.diving else "Плавание") if aquatic else ("Палка" if stick else ("Меч" if gear.weapon_equipped else "Кулаки")),prompt,flash if timer>0 else "B · сумка   I · вещи    K · навыки    R · рецепты    L · свет    V · редактор   F7 · камера"]
func pose_weapon(sk,pitch,elapsed):
	if elapsed>=0:
		var weight=smoothstep(.04,.37,elapsed)*(1.-smoothstep(.76,1.21,elapsed))
		var lean=-clampf(pitch,-1.,.88)*weight
		Swing.turn(sk,"Spine",0.,rad_to_deg(lean*.24))
		Swing.turn(sk,"Chest",0.,rad_to_deg(lean*.33))
		Swing.turn(sk,"UpperArm.R",0.,rad_to_deg(lean*.43))
var push=Vector3.ZERO
var canopy=[]
const SPACE_BETWEEN=3.65
func home_side(id,p):
	return p.x>w.grove.CENTER.x+2. if id=="dusk" else p.x<w.grove.CENTER.x-2.
func clear_jump(m,landing):
	if not home_side(m.id,landing):return false
	var a=m.n.position.slide(Vector3.UP)
	var b=landing.slide(Vector3.UP)
	if a.distance_to(b)<.15:return false
	for other in canopy:
		if other.n==m.n:continue
		var point=other.n.position.slide(Vector3.UP)
		if other.dead and absf(m.n.position.y-other.n.position.y)>5.:continue
		if point.distance_to(Geometry3D.get_closest_point_to_segment(point,a,b))<SPACE_BETWEEN:return false
		if other.hop!=null and not other.dead:
			var pair=Geometry3D.get_closest_points_between_segments(a,b,other.hop[0].slide(Vector3.UP),other.hop[1].slide(Vector3.UP))
			if pair[0].distance_to(pair[1])<SPACE_BETWEEN:return false
	return true
func treetops():
	var j=0
	for seats in w.grove.perches:
		var positions=[]
		for seat in seats:
			var pos=seat
			pos.y=w.grove.support(pos.x,pos.z,pos.y,0.)
			positions.append(pos)
		var nid=fa.nest(self)
		nid.position=positions[1]
		for k in 2:
			var night=positions[2].x>w.grove.CENTER.x
			var n=fa.branchling(self,night)
			var id="dusk" if night else "leaf"
			spawn(id,positions[k*3+1],n)
			var m=mobs.back()
			canopy.append(m)
			m.route=positions.duplicate()
			m.hop=null
			m.wait=rng.randf_range(1.,4.)
			m.cool=0.
			m.index=k*3+1
			m.home=m.index
			gaze(n.get_child(1),id,Vector3(.137,.012,.16),Vector3(.058,.041,.046),.83)
		j+=1
	# Link separate boughs around the same tree.
	for m in mobs:
		if m.id not in ["leaf","dusk"]:continue
		for route in w.grove.perches:
			for v in route:
				if home_side(m.id,v) and v.distance_to(m.base)<16. and v.distance_to(m.base)>3. and not m.route.has(v):m.route.append(v)
func leap(m,dt,feet):
	var n=m.n
	var t=w.clock+m.phase
	m.cool-=dt
	n.get_child(1).rotation.y=.5*sin(t*1.92)
	n.get_child(6).rotation.y=.34*sin(t*1.46)
	if m.hop==null:
		if m.wait>0:
			n.get_child(0).position.y=.016*sin(t*3.)
			return
		var distance=n.position.distance_to(feet)
		var attack_now=distance<9.5 and absf(n.position.y-feet.y)<3.9 and m.cool<=0 and not w.fly and not buffs.has("invis_potion")
		var landing
		if attack_now and clear_jump(m,feet):
			landing=feet
			m.cool=5.
		else:
			attack_now=false
			var choices=[]
			for j in m.route.size():
				var d=m.route[j].distance_to(n.position)
				if d>1.8 and d<12.5 and clear_jump(m,m.route[j]):choices.append(j)
			if choices.is_empty():
				m.wait=rng.randf_range(.42,1.05)
				return
			m.index=choices[rng.randi_range(0,choices.size()-1)]
			landing=m.route[m.index]
		var vec=landing-n.position
		n.rotation.y=atan2(vec.x,vec.z)
		m.hop=[n.position,landing,-.32,clampf(vec.length()*.088,.46,1.1),attack_now]
	var h=m.hop
	h[2]+=dt
	var u=clampf(h[2]/h[3],0.,1.)
	n.get_child(0).position.y=-.14*sin(PI*clampf((h[2]+.32)/.32,0.,1.))
	n.position=h[0].lerp(h[1],u)+Vector3.UP*(4.*u*(1.-u)*(1.36 if h[4] else 2.3))
	n.rotation.x=-.44*sin(u*TAU)
	for j in range(2,6):n.get_child(j).rotation.x=(1. if j%2==0 else -1.)*sin(u*PI)*1.1
	if u>=1.:
		if h[4]:
			if n.position.distance_to(feet)<1.53:
				var dir=(h[1]-h[0]).normalized()
				push=Vector3(dir.x,0,dir.z).normalized()*17.
				w.dy=4.
				hurt(14 if m.id=="dusk" else 10)
			m.hop=[n.position,h[0],-.12,.66,false]
		else:
			m.hop=null
			m.wait=rng.randf_range(1.7,5.6)

func craft_campfire(owner):
	var point=owner.model.position+owner.model.basis.z*1.5
	point.y=surface(point,owner.model.position.y)
	var n=group(point)
	for j in 9:
		var stone=MeshInstance3D.new()
		stone.mesh=w.flora.bank.stone1
		stone.position=Vector3(.44*sin(TAU*j/9.),.05,.44*cos(TAU*j/9.))
		stone.scale=Vector3.ONE*.142
		n.add_child(stone)
	for k in 4:
		box(n,0,.12,0,.78,.12,.13,"73462b").rotation.y=k*.81
		ball(n,Vector3(.13*cos(k*2),.27,.13*sin(k*2)),Vector3(.105,.18+k*.04,.12),"ff9d3e",true)
	var lamp=OmniLight3D.new()
	n.add_child(lamp)
	lamp.position.y=.6
	lamp.light_color=Color("ff993b")
	lamp.omni_range=7.
	lamp.light_energy=2.
