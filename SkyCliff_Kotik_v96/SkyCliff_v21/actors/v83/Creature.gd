extends Node3D
# v83: все новые существа долины одним скриптом — веткохваты, летающие
# стражи островов, мирные и хищные звери, грибные спрайты, NPC,
# пещерные мотыльки/голем/дух. Тела цельные (MeshKit), ноги/крылья/
# хвост — отдельные узлы с анимацией, не комбинация шариков.
const Kit=preload("res://actors/v83/MeshKit.gd")
const FaunaScript=preload("res://world/vale/Fauna.gd")
static var shared_fauna=null # v86: готовые модели v8 (Fauna), кэш общий
var kind:="sheep"
var variant:=0
var hero
var host
var hp:=40
var max_hp:=40
var blood_kind:="crimson" # красная кровь, но лут не бивни кабана
var girth:=.35
var marker_color:=Color("ff9766")
var tameable:=false
var tamed:=false
var name_text:=""
var home:=Vector3.ZERO
var wander_radius:=7.0 # v90: у NPC маленький — не сходятся в кучу
var perches:Array=[]
var perch_i:=0
var guard_point:=Vector3.ZERO
var circle_center:=Vector3.ZERO
var circle_radius:=24.0
var circle_height:=12.0
var state:="idle"
var clock:=0.0
var wait:=2.0
var cool:=0.0
var phase:=0.0
var leap_from:=Vector3.ZERO
var leap_to:=Vector3.ZERO
var leap_t:=0.0
var leap_dur:=1.0
var leap_arc:=2.0
var struck:=false
var wander:=Vector3.ZERO
var aggro_t:=0.0
var bar:Label3D
var name_label:Label3D
var body:Node3D
var legs:Array=[]
var wings:Array=[]
var ears:Array=[]
var head_node:Node3D
var saddle_node:Node3D
var npc_ap:AnimationPlayer
var rabbit_ap:AnimationPlayer
var rabbit_sk:Skeleton3D
var rabbit_eyes:Array=[]
var rabbit_eye_rest:Array=[]
var rabbit_neck_bone:int=-1
var rabbit_chest_bone:int=-1 # v95: дыхание только грудью, не всем телом
var rabbit_head_rest:=Vector3.ZERO
var rabbit_back:Node3D # точка спины (кость spine2), герой привязан к ней
var ridden:=false
var stay:=false # v90: команда «оставаться» (H) — кролик ждёт на месте
var walking:=false
var rabbit_anim:="" # v93: idle=дыхание, walk=шаг с начала клипа, hop=прыжок
var ride_big:=false
var mount_from:=Vector3.ZERO
var mount_t:=-1.0
var tail_node:Node3D
var rng:=RandomNumberGenerator.new()
var seed_value:=1

func _ready()->void:
	rng.seed=seed_value*7919+13
	phase=rng.randf()*TAU
	home=global_position
	if guard_point==Vector3.ZERO:guard_point=home
	body=Node3D.new(); add_child(body)
	build()
	bar=Label3D.new(); bar.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	bar.pixel_size=.005; bar.font_size=40; bar.outline_size=10
	bar.modulate=Color("ffd7b0"); bar.visible=false
	bar.position=Vector3.UP*{"flyer":1.7,"golem":3.0,"bear":2.1,"chicken":1.0,"vetkohvat":1.55,"rabbit":5.1}.get(kind,1.9); add_child(bar)
	if name_text!="":
		name_label=Label3D.new(); name_label.text=name_text
		name_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		name_label.pixel_size=.0042; name_label.font_size=36; name_label.outline_size=9
		name_label.modulate=Color("fff3d6"); name_label.position=Vector3.UP*(4.9 if kind=="rabbit" else 2.15)
		add_child(name_label)
	wait=rng.randf_range(2.0,7.0)

func ground_y(x:float,z:float)->float:
	return host.vale.ground(x,z) if host else global_position.y

func hero_point()->Vector3:
	if host and host.riding:return host.vale.eye.position
	return hero.global_position+Vector3.UP*1.15 if hero else global_position

func hurt(amount)->void:
	if hp<=0 or kind in ["npc","sprite","moth","spirit"]:return
	hp=maxi(0,hp-int(round(amount)))
	bar.visible=hp>0; bar.text="♥ %d"%hp
	aggro_t=8.0
	if body:body.rotation.x=-.18
	if hp==0:die()
	elif kind=="vetkohvat" and state=="idle":
		start_leap(perches[(perch_i+1)%perches.size()] if perches.size()>1 else home,"leap")
	elif kind=="rabbit" and not ridden:
		var away:Vector3=global_position-hero.global_position; away.y=0.0
		if away.length()<.1:away=Vector3(sin(rotation.y),0,cos(rotation.y))
		hop_to(global_position+away.normalized()*11.0,.6,2.2)
	elif kind=="flyer" and state=="perch":
		state="circle"; clock=0.0

func die()->void:
	state="dead"; bar.visible=false
	if name_label:name_label.visible=false
	var t:=create_tween().set_parallel()
	t.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(body,"rotation:z",1.5,.55)
	t.tween_property(body,"position:y",.18,.55)
	if host and kind in ["sheep","chicken","deer","wolf","bear","vetkohvat","flyer","rabbit"]:
		host.drop_food("meat",global_position)

func face_toward(p:Vector3,dt:float,rate:float=7.0)->void:
	var d:Vector3=p-global_position; d.y=0.0
	if d.length()>.05:
		rotation.y=lerp_angle(rotation.y,atan2(d.x,d.z),1.0-exp(-dt*rate))

func start_leap(to:Vector3,next_state:String)->void:
	leap_from=global_position; leap_to=to; leap_t=0.0
	var dist:float=leap_from.distance_to(to)
	leap_dur=clampf(dist/13.0,.55,2.1)
	leap_arc=clampf(dist*.32,1.1,8.0)
	if next_state=="dive":leap_arc=clampf(dist*.14,.5,3.0)
	state=next_state; struck=false

func leap_step(dt:float)->bool:
	leap_t+=dt/leap_dur
	var t:float=clampf(leap_t,0.0,1.0)
	# v90: скачки сглажены — горизонтальное движение с мягким
	# разгоном/торможением, а не линейным рывком от кадра к кадру
	var e:float=lerpf(t,t*t*(3.0-2.0*t),.55) if state=="hop" else t
	var p:Vector3=leap_from.lerp(leap_to,e)
	p.y+=sin(t*PI)*leap_arc
	face_toward(leap_to,dt,10.0)
	global_position=p
	if body:body.rotation.x=lerpf(-.35,.30,t)
	return leap_t>=1.0

func _physics_process(dt:float)->void:
	if hp<=0 or hero==null:return
	clock+=dt; cool=maxf(0.0,cool-dt); aggro_t=maxf(0.0,aggro_t-dt)
	var hero_d:float=global_position.distance_to(hero_point())
	if name_label:name_label.visible=hero_d<(48.0 if kind=="rabbit" else 20.0)
	# далеко — спим, FPS не тратим (кроме кружащих стражей у островов)
	if hero_d>130.0 and not ridden and state not in ["leap","dive","return"]:
		return
	match kind:
		"vetkohvat":tick_vetkohvat(dt,hero_d)
		"flyer":tick_flyer(dt,hero_d)
		"wolf","bear","golem":tick_predator(dt,hero_d)
		"sheep","chicken","deer":tick_peaceful(dt,hero_d)
		"rabbit":tick_rabbit(dt,hero_d)
		"sprite":tick_sprite(dt,hero_d)
		"npc":tick_npc(dt,hero_d)
		"moth":tick_moth(dt)
		"spirit":tick_spirit(dt,hero_d)
	animate(dt,hero_d)

func animate(dt:float,hero_d:float)->void:
	if body==null:return
	var moving:float=1.0 if state in ["leap","dive","return","circle","chase","flee","follow","wander","hop"] else 0.25
	phase+=dt*(3.0+5.0*moving)
	if state not in ["leap","dive","return","hop"]:
		body.rotation.x=lerpf(body.rotation.x,0.0,1.0-exp(-dt*6.0))
	body.position.y=.02*sin(phase*2.0)*moving
	for i in range(legs.size()):
		var leg:Node3D=legs[i]
		var off:float=[0.0,PI,PI,0.0][i%4]
		var amp:float=.55*moving if state in ["chase","flee","follow","wander"] else (.35 if state in ["leap","dive"] else .04)
		leg.rotation.x=sin(phase+off)*amp
	if tail_node:tail_node.rotation.y=.28*sin(phase*.7)
	for i in range(ears.size()):
		var ear:Node3D=ears[i]
		var side_e:float=-1.0 if i==0 else 1.0
		# уши раздвинуты в стороны, верхом — ещё шире
		var spread:float=.52 if ridden else .20
		if kind=="rabbit" and state=="hop":
			var t_h:float=clampf(leap_t,0.0,1.0)
			ear.rotation.x=lerpf(.55,-.75,t_h)+.18*sin(t_h*PI)
			ear.rotation.z=side_e*-(spread+.30*sin(t_h*PI))
		else:
			ear.rotation.x=lerpf(ear.rotation.x,.06*sin(clock*1.7+i*2.1),1.0-exp(-dt*5.0))
			var flick:float=maxf(0.0,sin(clock*.9+phase*2.0+i*2.6))
			ear.rotation.z=lerpf(ear.rotation.z,side_e*-spread,1.0-exp(-dt*6.0))+side_e*-.20*sin(clock*17.0+i*3.0)*flick*flick*flick
	if kind=="rabbit":
		if rabbit_ap:
			if state=="hop":
				if rabbit_anim!="hop":
					rabbit_anim="hop"; rabbit_ap.play("horse_Jump_Canter",.08)
				rabbit_ap.speed_scale=rabbit_ap.get_animation("horse_Jump_Canter").length/maxf(leap_dur,.2)
			elif walking:
				# v93: шаг начинается с начала анимации шага
				if rabbit_anim!="walk":
					rabbit_anim="walk"; rabbit_ap.play("horse_Walk",.18); rabbit_ap.seek(0.0,true)
				rabbit_ap.speed_scale=1.0
			else:
				# v95: покой — стоячая rest-поза отдельным клипом
				# rabbit_idle (ноги ровно под телом). Раньше стоял
				# первый кадр horse_Walk — это середина шага, ноги
				# были размётаны во все стороны (вердикт Anzhelika).
				if rabbit_anim!="idle":
					rabbit_anim="idle"; rabbit_ap.play("rabbit_idle",.30)
				rabbit_ap.speed_scale=1.0
		var hop_t:float=clampf(leap_t,0.0,1.0)
		var hop_w:float=sin(hop_t*PI) if state=="hop" else 0.0
		for i in range(legs.size()):
			var leg_r:Node3D=legs[i]
			# передние поджаты в полёте, задние выпрямлены толчком
			leg_r.rotation.x=(-.95*hop_w+.25*sin(hop_t*TAU)) if i<2 else (1.05*hop_w-.30*sin(hop_t*TAU))
		# squash-and-stretch: вытянулся в полёте, присел при посадке
		var squash:float=0.0
		if state=="hop":squash=.10*hop_w-.16*smoothstep(.82,1.0,hop_t)
		# v95: дыхание — совсем лёгкое и только грудью (кость
		# chest, ±0.8% по ширине). Раньше breathe масштабировал
		# всё тело ±3% — кролик заметно раздувался целиком.
		body.scale=Vector3(1.0-squash*.55,1.0-squash*.8,1.0+squash)
		if rabbit_sk and rabbit_chest_bone>=0:
			var breathe:float=.008*sin(clock*1.6+phase) if rabbit_anim=="idle" else 0.0
			rabbit_sk.set_bone_pose_scale(rabbit_chest_bone,Vector3(1.0+breathe,1.0,1.0))
		if saddle_node:saddle_node.rotation.x=.05*sin(hop_t*TAU) if state=="hop" else .012*sin(clock*2.6+phase)
		if head_node:
			# нос дёргается короткими сериями, голова пасётся/осматривается
			var twitch:float=maxf(0.0,sin(clock*1.35+phase*3.0))
			head_node.position.z=.72+.012*sin(clock*22.0)*twitch*twitch
			head_node.position.y=.94+.02*sin(clock*2.6+phase)-(.16*maxf(0.0,sin(clock*.42+phase)) if state=="idle" and not ridden else 0.0)
			head_node.rotation.y=.28*sin(clock*.7+phase) if state=="idle" and not ridden else 0.0
			head_node.rotation.x=-.18*hop_w
		if tail_node:tail_node.rotation.y=.45*sin(clock*5.2+phase)*(1.0 if state=="idle" else .4)
	if kind=="chicken":
		# v90: ножки шагают (противофаза), тело лишь чуть качается;
		# в покое одна ножка гребёт землю, клюёт телом как раньше
		var step_f:float=2.6 if state=="flee" else 1.7
		var step_a:float=.85 if state=="flee" else .62
		for i in range(legs.size()):
			var leg:Node3D=legs[i]
			if state in ["wander","follow","flee"]:
				var a:float=phase*step_f+float(i)*PI
				leg.rotation.x=sin(a)*step_a
				leg.position.y=(.32+.015*float(variant%3))-(.62*(.34+.015*float(variant%3)))+maxf(0.0,cos(a))*(.035 if state=="flee" else .022)
			elif i==0:
				# гребёт землю: быстрые короткие взмахи назад сериями
				var burst:float=pow(maxf(0.0,sin(clock*.8+phase*2.0)),3.0)
				leg.rotation.x=-.75*burst*maxf(0.0,sin(clock*13.0))
				leg.position.y=(.32+.015*float(variant%3))-(.62*(.34+.015*float(variant%3)))
			else:
				leg.rotation.x=lerpf(leg.rotation.x,0.0,1.0-exp(-dt*8.0))
		if state=="flee":
			body.position.y=absf(sin(phase*2.2))*.07
			body.rotation.x=.16+.06*sin(phase*2.2)
			body.rotation.z=.05*sin(phase*2.2)
		elif state in ["wander","follow"]:
			body.position.y=absf(sin(phase*1.7))*.02
			body.rotation.x=.05*sin(phase*1.7)
			body.rotation.z=.04*sin(phase*1.7)
		else:
			var peck:float=pow(maxf(0.0,sin(clock*1.9+phase*2.0)),6.0)
			body.rotation.x=.55*peck
			body.position.y=-.05*peck+.008*sin(clock*3.1+phase)
			body.rotation.z=0.0
	for i in range(wings.size()):
		var w:Node3D=wings[i]
		var side:float=1.0 if i==0 else -1.0
		var flap:float=0.0
		if kind=="flyer":flap=(.12+.5*sin(phase*1.15)) if state!="perch" else .95
		elif kind=="moth":flap=.25+.85*sin(clock*26.0)
		elif kind=="chicken":flap=.9 if state!="flee" else .2+.6*sin(clock*22.0)
		w.rotation.z=side*flap

# --- веткохват: гнёзда/ветки, прыжки между деревьями, налёт на героя ---
func tick_vetkohvat(dt:float,hero_d:float)->void:
	var hpnt:Vector3=hero_point()
	var flat_d:float=Vector2(hpnt.x-global_position.x,hpnt.z-global_position.z).length()
	match state:
		"idle":
			face_toward(hpnt if flat_d<26.0 else global_position+Vector3(sin(phase*.3),0,cos(phase*.3)),dt,3.0)
			wait-=dt
			# мобы только когда герой на ветвях: на земле веткохваты не налетают
			var can_attack:bool=not tamed and cool<=0.0 and not (host and host.riding) and flat_d<25.0 and hpnt.y>global_position.y-48.0 and hero.hp>0 and host and host.hero_on_branches()
			if can_attack and (flat_d<17.0 or aggro_t>0.0):
				# телеграф: присел, смотрит на героя
				state="aim"; clock=0.0
			elif wait<=0.0 and perches.size()>1:
				perch_i=(perch_i+1+rng.randi_range(0,perches.size()-2))%perches.size()
				start_leap(perches[perch_i],"leap")
				wait=rng.randf_range(6.0,15.0)
		"aim":
			face_toward(hpnt,dt,9.0)
			if body:body.position.y=-.12*minf(1.0,clock*3.0)
			if clock>.55:
				var target:Vector3=hero.global_position+Vector3.UP*.95+hero.velocity*.22
				start_leap(target,"dive")
		"dive":
			leap_to=leap_to.lerp(hero.global_position+Vector3.UP*.95,dt*2.2)
			if leap_step(dt):
				if not struck and global_position.distance_to(hero.global_position+Vector3.UP*1.0)<2.1:
					struck=true
					var dir:Vector3=(hero.global_position-global_position); dir.y=0.0
					if dir.length()<.1:dir=Vector3(sin(rotation.y),0,cos(rotation.y))
					hero.shove(dir.normalized(),3.4,13.0) # удар + попытка скинуть
					if host:host.hint_text="Веткохват налетел сверху!"; host.hint_t=1.6
				cool=rng.randf_range(3.0,5.0)
				start_leap(perches[perch_i],"return")
		"leap","return":
			if leap_step(dt):
				global_position=leap_to; state="idle"; clock=0.0
				if body:body.rotation.x=0.0
				wait=maxf(wait,rng.randf_range(2.5,6.0))

# --- летающий страж острова: кружит, сидит в гнезде, налёт ---
func tick_flyer(dt:float,hero_d:float)->void:
	var target:Vector3=hero_point()
	var island_d:float=Vector2(target.x-circle_center.x,target.z-circle_center.z).length()
	var threat:bool=not tamed and cool<=0.0 and hero.hp>0 and island_d<circle_radius+34.0 and target.y>circle_center.y-30.0 and hero_d<62.0
	match state:
		"circle","idle":
			state="circle"
			var a:float=clock*.16+phase
			var p:=Vector3(circle_center.x+cos(a)*circle_radius,circle_center.y+circle_height+2.2*sin(clock*.5+phase),circle_center.z+sin(a)*circle_radius)
			var prev:Vector3=global_position
			global_position=global_position.lerp(p,1.0-exp(-dt*1.6))
			face_toward(global_position+(global_position-prev)*4.0,dt,4.0)
			wait-=dt
			if threat and clock>2.0:
				state="aim"; clock=0.0
			elif wait<=0.0 and perches.size()>0 and island_d>circle_radius+40.0:
				start_leap(perches[0],"land"); wait=rng.randf_range(9.0,16.0)
		"land":
			if leap_step(dt):global_position=leap_to; state="perch"; clock=0.0
		"perch":
			face_toward(target if hero_d<50.0 else global_position+Vector3(sin(phase),0,cos(phase)),dt,2.5)
			wait-=dt
			if threat or wait<=0.0:
				state="circle"; clock=0.0; wait=rng.randf_range(14.0,26.0)
		"aim":
			face_toward(target,dt,6.0)
			if clock>.6:start_leap(target,"dive")
		"dive":
			leap_to=leap_to.lerp(hero_point(),dt*2.6)
			if leap_step(dt):
				if not struck and global_position.distance_to(hero_point())<3.2:
					struck=true
					var dir:Vector3=(hero_point()-global_position)
					if host and host.riding:
						# толчок дракона в воздухе + урон, посадку не ломаем
						host.vale.rider.velocity+=dir.normalized()*13.0+Vector3.DOWN*3.0
						hero.hp=maxi(1,hero.hp-9)
						host.hint_text="Страж острова ударил по дракону!"; host.hint_t=1.8
					else:
						dir.y=0.0
						hero.shove(dir.normalized(),4.4,16.0)
						if host:host.hint_text="Летающий страж сбил с ног!"; host.hint_t=1.6
				cool=rng.randf_range(4.0,6.5)
				var a2:float=atan2(global_position.z-circle_center.z,global_position.x-circle_center.x)
				start_leap(Vector3(circle_center.x+cos(a2)*circle_radius,circle_center.y+circle_height,circle_center.z+sin(a2)*circle_radius),"return")
		"return":
			if leap_step(dt):state="circle"; clock=0.0

func tick_predator(dt:float,hero_d:float)->void:
	var speed:float=4.6 if kind=="wolf" else (3.4 if kind=="bear" else 2.2)
	var aggro_r:float=16.0 if kind=="wolf" else (13.0 if kind=="bear" else 9.0)
	var reach:float=1.9 if kind=="wolf" else 2.5
	var dmg:float=12.0 if kind=="wolf" else (22.0 if kind=="bear" else 20.0)
	if tamed:
		follow_hero(dt,speed); return
	var guard_d:float=hero.global_position.distance_to(guard_point)
	var angry:bool=hero.hp>0 and (aggro_t>0.0 or (hero_d<aggro_r and (kind!="golem" or guard_d<10.0)))
	if angry and hero_d<55.0:
		state="chase"
		face_toward(hero.global_position,dt,6.0)
		if hero_d>reach:
			move_ground(dt,speed)
		elif cool<=0.0:
			cool=1.7; state="attack"
			var dir:Vector3=hero.global_position-global_position; dir.y=0.0
			hero.shove(dir.normalized(),2.6 if kind=="wolf" else 3.6,dmg)
			if body:body.rotation.x=.3
	else:
		wander_home(dt,speed*.35)

func follow_hero(dt:float,speed:float)->void:
	var d:float=global_position.distance_to(hero.global_position)
	if d>2.6:
		state="follow"; face_toward(hero.global_position,dt,6.0)
		move_ground(dt,minf(speed*1.25,d*1.4))
	else:
		state="idle"; face_toward(hero.global_position,dt,3.0)

func move_ground(dt:float,speed:float)->void:
	var dir:=Vector3(sin(rotation.y),0,cos(rotation.y))
	var p:Vector3=global_position+dir*speed*dt
	p.y=ground_y(p.x,p.z)
	# не уходим в воду/обрыв за героем
	if p.y>-1.0:global_position=p

func wander_home(dt:float,speed:float)->void:
	wait-=dt
	if wait<=0.0:
		wait=rng.randf_range(3.0,8.0)
		var a:float=rng.randf()*TAU
		wander=home+Vector3(cos(a)*rng.randf_range(.6,wander_radius),0,sin(a)*rng.randf_range(.6,wander_radius))
		state="wander" if rng.randf()<.7 else "idle"
	if state=="wander":
		var d:Vector3=wander-global_position; d.y=0.0
		if d.length()<.5:state="idle"
		else:
			face_toward(wander,dt,4.0)
			move_ground(dt,speed)

func tick_peaceful(dt:float,hero_d:float)->void:
	if tamed:
		follow_hero(dt,3.6 if kind!="chicken" else 3.0); return
	var flee_r:float=7.0 if kind=="deer" else 4.0
	if hero_d<flee_r and hero.hp>0:
		state="flee"
		var away:Vector3=global_position-hero.global_position; away.y=0.0
		face_toward(global_position+away,dt,8.0)
		move_ground(dt,5.2 if kind=="deer" else 2.6)
		home=global_position # убежали — новый дом рядом, не бегут через всю долину
	else:
		wander_home(dt,.8 if kind!="chicken" else 1.1)

# --- большой кролик: быстрые длинные прыжки, седло ---
func surface_top(x:float,z:float)->float:
	# верх корня/ветки исполина над аналитической землёй (иначе
	# кролик приземлялся ВНУТРЬ корня — скриншот 2026-12-26)
	var gy:float=ground_y(x,z)
	if host and host.vale and absf(x+865.0)<260.0 and absf(z-226.0)<215.0:
		return host.vale.grove.support(x,z,999.0,gy)
	return gy

func trunk_circles(at:Vector3)->Array:
	# [центр Vector2, радиус с телом кролика] стволы, сквозь которые нельзя
	var out:Array=[]
	if host==null or host.vale==null:return out
	var vale=host.vale
	if absf(at.x+865.0)<270.0 and absf(at.z-226.0)<225.0:
		for t in vale.grove.trunks:
			out.append([Vector2(t.x,t.z),t.y*1.25+1.35])
	var cell:=Vector2i(floori(at.x/vale.TILE),floori(at.z/vale.TILE))
	for dx in [-1,0,1]:
		for dz in [-1,0,1]:
			var c:=cell+Vector2i(dx,dz)
			if vale.tiles.has(c):
				for t in vale.tiles[c].get_meta("trunks",[]):
					out.append([Vector2(t.x,t.z),t.y+1.15])
	if host.life:
		for t in host.life.climb_trees:
			out.append([Vector2(t[0],t[1]),float(t[2])+1.15])
	return out

func hop_to(to:Vector3,dur:float,arc:float)->void:
	# v88: прыжок не сквозь дерево: путь упирается в ствол — прыжок
	# укорачивается до ствола; корень выше дуги — тоже стоп/короче;
	# приземление на верх корня, а не внутрь него.
	var from:Vector3=global_position
	var a:=Vector2(from.x,from.z)
	var b:=Vector2(to.x,to.z)
	var ab:Vector2=b-a
	if ab.length()<.05:return
	var frac:=1.0
	for c in trunk_circles(to):
		var center:Vector2=c[0]; var rad:float=c[1]
		if a.distance_to(center)<rad:continue # уже внутри — даём выпрыгнуть
		var rel:Vector2=a-center
		var qa:float=ab.dot(ab); var qb:float=2.0*rel.dot(ab)
		var qc:float=rel.dot(rel)-rad*rad
		var disc:float=qb*qb-4.0*qa*qc
		if disc<0.0:continue
		var t_hit:float=(-qb-sqrt(disc))/(2.0*qa)
		if t_hit>0.0 and t_hit<frac:frac=t_hit
	# корни/ветки выше дуги прыжка по пути
	for iter in 6:
		var blocked:=-1.0
		for si in range(1,9):
			var t:float=frac*float(si)/8.0
			var px:float=lerpf(from.x,to.x,t); var pz:float=lerpf(from.z,to.z,t)
			var top:float=surface_top(px,pz)
			var gy:float=ground_y(px,pz)
			var y_at:float=lerpf(from.y,ground_y(to.x,to.z),t)+sin(t*PI)*arc
			if top>gy+1.0 and top>y_at+.75:
				blocked=t; break
		if blocked<0.0:break
		frac=blocked-.10
		if frac<.18:break
	if frac<.18:
		state="idle"; wait=.22 # упёрся в дерево — стоим, не лезем внутрь
		return
	var target:Vector3=from+(to-from)*frac
	if frac<1.0:target-=Vector3(ab.x,0,ab.y).normalized()*.35
	target.y=surface_top(target.x,target.z)
	if target.y<-1.0:return # в воду не прыгаем
	start_leap(target,"hop")
	leap_dur=maxf(.3,dur*frac); leap_arc=arc

func rabbit_walk_step(dt:float,target:Vector3,speed:float)->bool:
	# v93: шаг кролика — идёт шагом (horse_Walk на полной скорости),
	# а не скачет: для следования за хозяином на средней дистанции
	# и коротких переходов. Стволы не проходит, землю держит.
	var dir:Vector3=target-global_position; dir.y=0.0
	if dir.length()<.05:
		walking=false; return false
	walking=true
	state="walk"
	face_toward(target,dt,6.0)
	var facing_w:=Vector3(sin(rotation.y),0,cos(rotation.y))
	var next_p:Vector3=global_position+facing_w.lerp(dir.normalized(),.5).normalized()*speed*dt
	for c in trunk_circles(next_p):
		if Vector2(next_p.x,next_p.z).distance_to(c[0])<float(c[1])*.82:
			return true # упёрся в ствол — стоит, не лезет внутрь
	next_p.y=surface_top(next_p.x,next_p.z)
	if next_p.y>-1.0:global_position=next_p
	return true

func tick_rabbit(dt:float,hero_d:float)->void:
	if ridden:
		tick_rabbit_ridden(dt)
		return
	if state=="hop":
		if leap_step(dt):
			global_position=leap_to; state="idle"; clock=0.0
			wait=rng.randf_range(.12,.7) if tamed else rng.randf_range(.25,1.6)
		return
	wait-=dt
	walking=false
	if tamed:
		if stay:
			# остаётся на месте, дышит и смотрит на героя
			state="idle"
			face_toward(hero.global_position,dt,2.5)
			return
		# приручённый: рядом идёт шагом следом (v93), издалека
		# догоняет прыжками, совсем рядом стоит и дышит
		var d:float=global_position.distance_to(hero.global_position)
		if d>9.0 and wait<=0.0:
			var dir:Vector3=hero.global_position-global_position; dir.y=0.0
			var dist:float=clampf(d-3.6,4.5,11.0)
			hop_to(global_position+dir.normalized()*dist,clampf(dist/13.0,.38,.8),clampf(dist*.26,1.2,2.6))
		elif d>3.4:
			rabbit_walk_step(dt,hero.global_position,2.6)
		else:
			state="idle"
			face_toward(hero.global_position,dt,3.5)
		return
	# дикий: пасётся прыжками по лугу, от героя убегает большими прыжками
	if hero_d<5.5 and hero.hp>0 and wait<=0.0:
		var away:Vector3=global_position-hero.global_position; away.y=0.0
		if away.length()<.1:away=Vector3(sin(rotation.y),0,cos(rotation.y))
		var side_v:Vector3=away.normalized().rotated(Vector3.UP,rng.randf_range(-.5,.5))
		# v89: территория луга — дикий заяц не уходит на полянку у деревни,
		# home не дрейфует за убеганием
		var flee:Vector3=global_position+side_v*11.0
		var rel:=Vector2(flee.x-home.x,flee.z-home.z)
		if rel.length()>10.0:
			rel=rel.normalized()*10.0
			flee=Vector3(home.x+rel.x,flee.y,home.z+rel.y)
		hop_to(flee,.6,2.2)
	elif wait<=0.0:
		var a:float=rng.randf()*TAU
		var rad:float=rng.randf_range(2.0,8.0)
		var target:Vector3=home+Vector3(cos(a)*rad,0,sin(a)*rad)
		var dist2:float=Vector2(target.x-global_position.x,target.z-global_position.z).length()
		if dist2>2.2:
			hop_to(target,clampf(dist2/12.0,.4,.85),clampf(dist2*.25,1.2,2.4))
		else:
			wait=rng.randf_range(.4,1.4)

func tick_rabbit_ridden(dt:float)->void:
	# запрыгивание в седло: дуга сбоку на спину, руки тянутся к ушам
	if mount_t>=0.0:
		mount_t+=dt/.58
		var t:float=clampf(mount_t,0.0,1.0)
		var e:float=t*t*(3.0-2.0*t) # мягкая посадка в седло, без рывка назад
		var saddle:Vector3=back_point()
		var p:Vector3=mount_from.lerp(saddle,e)
		p.y+=sin(e*PI)*1.35
		hero.global_position=p
		hero.velocity=Vector3.ZERO
		hero.model.rotation.y=lerp_angle(hero.model.rotation.y,rotation.y,1.0-exp(-dt*9.0))
		hero.facing=Vector3(sin(rotation.y),0,cos(rotation.y))
		hero.focus=hero.global_position+Vector3.UP*1.62
		hero.rabbit_mount_t=t
		if mount_t>=1.0:
			mount_t=-1.0; hero.rabbit_mount_t=-1.0
			hero.ap.speed_scale=1.0
			hero.ap.play("Seated",.16)
			hero.ap.get_animation("Seated").loop_mode=Animation.LOOP_LINEAR
			if host:host.puff(global_position+Vector3.UP*1.1,true)
		return
	# герой сидит в седле: клеим его к спине каждый кадр
	if state=="hop":
		if leap_step(dt):
			global_position=leap_to; state="idle"; clock=0.0
			ride_big=false
	else:
		var input_v:=Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
		if hero.override_input:input_v=hero.drive
		walking=false
		if not input_v.is_zero_approx():
			var dir:Vector3=input_v.normalized().rotated(Vector3.UP,hero.yaw)
			face_toward(global_position+dir*4.0,dt,10.0)
			var sprint:bool=Input.is_physical_key_pressed(KEY_SHIFT) or hero.fast
			var big:bool=Input.is_physical_key_pressed(KEY_SPACE)
			if not sprint and not big:
				# v90: обычная ходьба — идёт шагом (horse_Walk), не скачет;
				# Shift — скакать большими прыжками, Space — большой прыжок
				walking=true
				state="walk"
				var facing_w:=Vector3(sin(rotation.y),0,cos(rotation.y))
				var next_p:Vector3=global_position+facing_w.lerp(dir,.5).normalized()*2.3*dt
				var blocked:=false
				for c in trunk_circles(next_p):
					if Vector2(next_p.x,next_p.z).distance_to(c[0])<float(c[1])*.82:
						blocked=true; break
				if not blocked:
					next_p.y=surface_top(next_p.x,next_p.z)
					if next_p.y>-1.0:global_position=next_p
			else:
				var dist:float=11.5 if big else 8.0
				var dur:float=.72 if big else .46
				var arc:float=4.0 if big else 2.4
				ride_big=big
				var facing_v:=Vector3(sin(rotation.y),0,cos(rotation.y))
				hop_to(global_position+facing_v.lerp(dir,.55).normalized()*dist,dur,arc)
		elif state=="walk":
			state="idle"
	# герой привязан к точке спины зайца (кость spine2): едет с
	# покачиванием седла в анимации, наклоняется с телом в прыжке
	hero.global_position=back_point() # v90: без reset каждый кадр — интерполяция сглаживает скачки на мониторе
	hero.velocity=Vector3.ZERO
	hero.model.rotation.y=rotation.y
	hero.model.rotation.x=body.rotation.x*.7 if body else 0.0
	hero.facing=Vector3(sin(rotation.y),0,cos(rotation.y))
	hero.focus=hero.global_position+Vector3.UP*1.62

func tick_sprite(dt:float,hero_d:float)->void:
	# грибной спрайт: прыгает вокруг дома, дружелюбно подходит к герою
	wait-=dt
	if wait<=0.0:
		wait=rng.randf_range(1.2,3.2)
		if hero_d<9.0 and rng.randf()<.6:
			wander=hero.global_position+Vector3(rng.randf_range(-2,2),0,rng.randf_range(-2,2))
		else:
			var a:float=rng.randf()*TAU
			wander=home+Vector3(cos(a)*rng.randf_range(.5,4.5),0,sin(a)*rng.randf_range(.5,4.5))
		wander.y=ground_y(wander.x,wander.z) if absf(wander.y-home.y)<30.0 else home.y
		if kind=="sprite" and home.y>40.0:wander.y=home.y # пещерный пол не аналитический
		start_leap(wander,"hop")
	if state=="hop":
		leap_arc=.45
		if leap_step(dt):global_position=leap_to; state="idle"

func tick_npc(dt:float,hero_d:float)->void:
	# походка не скользит: Walk в движении со скоростью шага, Idle на месте
	if hero_d<4.5:
		state="idle"; face_toward(hero.global_position,dt,5.0)
	else:
		wander_home(dt,.75)
	if npc_ap:
		if state=="wander":
			if npc_ap.current_animation!="Walk":npc_ap.play("Walk",.22)
			npc_ap.speed_scale=.62
		else:
			if npc_ap.current_animation!="Idle":npc_ap.play("Idle",.25)
			npc_ap.speed_scale=1.0

func tick_moth(dt:float)->void:
	var a:float=clock*.9+phase
	var p:Vector3=home+Vector3(cos(a)*1.6,.5+.45*sin(clock*2.3+phase),sin(a*1.3)*1.6)
	var prev:Vector3=global_position
	global_position=global_position.lerp(p,1.0-exp(-dt*3.0))
	face_toward(global_position+(global_position-prev)*5.0,dt,8.0)
	state="circle"

func tick_spirit(dt:float,hero_d:float)->void:
	state="idle"
	var target:Vector3=home+Vector3.UP*(.25*sin(clock*1.4+phase))
	if hero_d<10.0:target=target.lerp(hero.global_position+Vector3.UP*1.7,.35)
	global_position=global_position.lerp(target,1.0-exp(-dt*1.8))
	face_toward(hero.global_position,dt,3.0)

# ===================== МОДЕЛИ =====================
func _leg(parent:Node3D,hip:Vector3,upper:Vector3,lower:Vector3,paw_col:Color,col:Color,r:float,claws:bool=false)->void:
	var leg:=Node3D.new(); leg.position=hip; parent.add_child(leg)
	var k=Kit.new(); k.begin(seed_value+legs.size())
	k.tube([Vector3.ZERO,upper,lower],[r*1.25,r*.8,r*.62],col,8)
	k.ellipsoid(lower+Vector3(0,-.02,.07),Vector3(r*.95,r*.55,r*1.7),paw_col,10,7)
	if claws:
		for s in [-1.0,0.0,1.0]:
			k.cone(lower+Vector3(s*r*.55,-.03,r*1.9),lower+Vector3(s*r*.7,-.07,r*3.4),r*.30,Color("e8dcc0"),6)
	leg.add_child(k.commit())
	legs.append(leg)

func _eye(k,glow,center:Vector3,r:float,iris:Color)->void:
	k.ellipsoid(center,Vector3(r*1.25,r*1.35,r*.8),Color("1c1410"),12,9)
	glow.ellipsoid(center+Vector3(0,0,r*.42),Vector3(r*.82,r*.95,r*.55),iris,12,9)
	k.ellipsoid(center+Vector3(0,0,r*.78),Vector3(r*.30,r*.62,r*.30),Color("0a0a0c"),10,8)

static func fauna(flora=null):
	if shared_fauna==null:
		shared_fauna=FaunaScript.new()
		shared_fauna.rng.seed=7391
	if flora:shared_fauna.f=flora
	return shared_fauna

func build()->void:
	# v87: животных как в v8 НЕ надо — наши звери v83 (MeshKit),
	# NPC остаются Boy/Girl.glb, кролик новый.
	match kind:
		"vetkohvat":build_vetkohvat()
		"flyer":build_flyer()
		"wolf":build_wolf()
		"bear":build_bear()
		"sheep":build_sheep()
		"deer":build_deer()
		"chicken":build_chicken()
		"rabbit":build_rabbit_glb()
		"golem":build_golem()
		"sprite":build_sprite()
		"npc":build_npc_glb()
		"moth":build_moth()
		"spirit":build_spirit()

func build_rabbit_glb()->void:
	# v87: кролик — её Meshy-модель с седлом (glb, анимации прыжка
	# и ходьбы внутри), v88 масштаб x3 от v87: длина ~5.7 м, уши ~4.5 м.
	# Глаза светятся: эмиссивные сферы поверх глаз модели, следуют
	# за костью шеи/головы каждый кадр (animate).
	var n=load("res://actors/rabbit/MeshyRabbit.glb").instantiate()
	body.add_child(n)
	n.scale=Vector3.ONE*(5.76+.27*float(variant%3))
	rabbit_ap=n.find_child("AnimationPlayer",true,false)
	rabbit_sk=n.find_child("Skeleton3D",true,false)
	if rabbit_ap:
		for a in rabbit_ap.get_animation_list():
			rabbit_ap.get_animation(a).loop_mode=Animation.LOOP_LINEAR
		rabbit_ap.play("horse_Walk")
		rabbit_ap.speed_scale=.3
	if rabbit_sk:rabbit_neck_bone=rabbit_sk.find_bone("neck1")
	if rabbit_sk:rabbit_chest_bone=rabbit_sk.find_bone("chest")
	# v95: клип покоя rabbit_idle = rest-поза рига (ноги ровно под
	# телом, симметрично). В horse_Walk стоячего кадра нет вообще —
	# все кадры середина шага, поэтому покой первым кадром шага
	# давал ноги во все стороны.
	if rabbit_ap and rabbit_sk and not rabbit_ap.has_animation("rabbit_idle"):
		var idle_clip:=Animation.new()
		idle_clip.length=.5
		idle_clip.loop_mode=Animation.LOOP_LINEAR
		for bi in rabbit_sk.get_bone_count():
			var rest_t:Transform3D=rabbit_sk.get_bone_rest(bi)
			var path:=NodePath(rabbit_sk.name+":%s"%rabbit_sk.get_bone_name(bi))
			# путь трека — от корня AnimationPlayer (модель glb)
			var rel:String=String(rabbit_ap.get_node(rabbit_ap.root_node).get_path_to(rabbit_sk))
			path=NodePath(rel+":"+rabbit_sk.get_bone_name(bi))
			var rt:int=idle_clip.add_track(Animation.TYPE_ROTATION_3D)
			idle_clip.track_set_path(rt,path)
			idle_clip.rotation_track_insert_key(rt,0.0,rest_t.basis.get_rotation_quaternion())
			idle_clip.rotation_track_insert_key(rt,.5,rest_t.basis.get_rotation_quaternion())
			var pt:int=idle_clip.add_track(Animation.TYPE_POSITION_3D)
			idle_clip.track_set_path(pt,path)
			idle_clip.position_track_insert_key(pt,0.0,rest_t.origin)
			idle_clip.position_track_insert_key(pt,.5,rest_t.origin)
		rabbit_ap.get_animation_library("").add_animation("rabbit_idle",idle_clip)
	# v93: кролик откачен на v89 (лёгкая модель 22,6 тыс. тр. с
	# родным ригом): глаза голубые светящиеся, как были в v89,
	# сферы на кости шеи едут за головой в анимации прыжка.
	var eye_mat:=StandardMaterial3D.new()
	eye_mat.albedo_color=Color("bfe9ff")
	eye_mat.emission_enabled=true
	eye_mat.emission=Color("59c8ff")
	eye_mat.emission_energy_multiplier=3.2
	eye_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var sc:float=5.76+.27*float(variant%3)
	for sx in [-1.0,1.0]:
		var eye:=MeshInstance3D.new()
		var sm:=SphereMesh.new()
		sm.radius=.12; sm.height=.24
		sm.radial_segments=14; sm.rings=10
		eye.mesh=sm
		eye.material_override=eye_mat
		var eye_body:=Vector3(sx*.345,2.70,1.80)
		if rabbit_sk and rabbit_neck_bone>=0:
			var attach:=BoneAttachment3D.new()
			rabbit_sk.add_child(attach)
			attach.bone_name="neck1"
			attach.add_child(eye)
			var eye_skel:=Vector3(eye_body.x/sc,eye_body.y/sc-.378,eye_body.z/sc)
			eye.position=rabbit_sk.get_bone_global_rest(rabbit_neck_bone).affine_inverse()*eye_skel
			eye.scale=Vector3(.55,1.0,1.0)/sc
		else:
			eye.position=eye_body
			eye.scale=Vector3(.55,1.0,1.0)
			body.add_child(eye)
		rabbit_eyes.append(eye)
		rabbit_eye_rest.append(eye_body)
	# v88: точка спины зайца — герой привязан именно к ней, а не к
	# фиксированному смещению: седло качается с анимацией прыжка,
	# герой едет вместе со спиной.
	if rabbit_sk and rabbit_sk.find_bone("spine2")>=0:
		var back_attach:=BoneAttachment3D.new()
		rabbit_sk.add_child(back_attach)
		back_attach.bone_name="spine2"
		rabbit_back=Node3D.new()
		back_attach.add_child(rabbit_back)
		var seat_skel:=Vector3(0.0,2.70/sc-.378,1.18/sc) # v92: посадка немножко назад, как до v90 — там седло и поза были лучше (v90 сдвинул вперёд зря)
		rabbit_back.position=rabbit_sk.get_bone_global_rest(rabbit_sk.find_bone("spine2")).affine_inverse()*seat_skel

func back_point()->Vector3:
	if rabbit_back and is_instance_valid(rabbit_back):
		return rabbit_back.global_position
	return global_position+Vector3(sin(rotation.y),0,cos(rotation.y))*1.18+Vector3.UP*2.70

func build_npc_glb()->void:
	# v86: NPC — готовые Boy/Girl.glb как в v8 Life.npc, перекраска наряда/волос
	var n=load("res://player/"+("Boy" if variant%2 else "Girl")+".glb").instantiate()
	body.add_child(n)
	var sk=n.get_node("Char/Skeleton3D")
	var ap=n.get_node("AnimationPlayer")
	npc_ap=ap
	var col=["934031","32766b","c69349","64538d","546c91","754338"][variant%6]
	for m in sk.get_children():
		if m.name in ["Hair","Outfit"]:
			for j in m.mesh.get_surface_count():
				var mat=m.mesh.surface_get_material(j)
				if mat is StandardMaterial3D:
					mat=mat.duplicate()
					mat.albedo_color=Color(col if m.name=="Outfit" else ["392722","be7839","efd7a7","453354"][variant%4])
					m.set_surface_override_material(j,mat)
	n.scale=Vector3(.95+.036*(variant%4),.94+.034*(variant%5),1.)
	if ap.has_animation("Idle"):ap.play("Idle")

func build_vetkohvat()->void:
	var leaf_kind:bool=variant==0
	var base:Color=Color("5d7a35") if leaf_kind else Color("232b3d")
	var dark:Color=Color("42582a") if leaf_kind else Color("161c2a")
	var belly:Color=Color("d9c491") if leaf_kind else Color("3d4a63")
	var accent:Color=Color("c97b2d") if leaf_kind else Color("37e0c8")
	var k=Kit.new(); k.begin(seed_value)
	var glow=Kit.new(); glow.begin(seed_value+5)
	# цельное кошачье тело: круп, спина, грудь перекрываются
	k.ellipsoid(Vector3(0,.55,-.28),Vector3(.30,.28,.42),base,16,12)
	k.ellipsoid(Vector3(0,.60,.08),Vector3(.27,.27,.40),base,16,12)
	k.ellipsoid(Vector3(0,.52,.38),Vector3(.25,.25,.30),base,14,11)
	k.ellipsoid(Vector3(0,.40,.02),Vector3(.22,.20,.46),belly,14,10)
	# шея и голова с мордой
	k.tube([Vector3(0,.58,.48),Vector3(0,.68,.68)],[.19,.16],base,10)
	k.ellipsoid(Vector3(0,.74,.80),Vector3(.21,.20,.24),base,16,12)
	k.tube([Vector3(0,.68,.94),Vector3(0,.63,1.10)],[.13,.075],dark,10)
	k.ellipsoid(Vector3(0,.65,1.12),Vector3(.055,.04,.05),Color("2a1c14"),10,8)
	# уши с кисточками
	for s in [-1.0,1.0]:
		k.cone(Vector3(s*.13,.88,.74),Vector3(s*.20,1.16,.66),.075,dark,8)
		k.cone(Vector3(s*.20,1.12,.66),Vector3(s*.23,1.26,.62),.028,accent,6)
		_eye(k,glow,Vector3(s*.115,.78,.97),.052 if leaf_kind else .068,Color("ffb735") if leaf_kind else Color("4df2dd"))
	# спина: листовая чешуя или светящиеся иглы
	for i in range(9):
		var t:float=float(i)/8.0
		var z:float=lerpf(.55,-.62,t)
		var y:float=.86-.10*sin(t*PI)-.06*t
		if leaf_kind:
			var col:Color=Color("7d9b3a") if i%2==0 else Color("c97b2d")
			k.leaf(Vector3(0,y,z),Vector3(0,.55,-1),.34,col)
			k.leaf(Vector3(-.17,y-.10,z),Vector3(-.7,.35,-1),.27,col.darkened(.12))
			k.leaf(Vector3(.17,y-.10,z),Vector3(.7,.35,-1),.27,col.darkened(.12))
		else:
			k.cone(Vector3(0,y-.06,z),Vector3(0,y+.30,z-.16),.045,dark,7)
			glow.ellipsoid(Vector3(0,y+.30,z-.16),Vector3(.030,.045,.030),accent,8,6)
			for s in [-1.0,1.0]:
				glow.ellipsoid(Vector3(s*(.16+.05*sin(i*2.1)),y-.16,z+.05),Vector3(.026,.026,.026),accent,8,6)
	if not leaf_kind:
		for i in range(7):
			glow.ellipsoid(Vector3(.24*sin(i*1.9),.62+.14*cos(i*1.3),lerpf(.4,-.55,float(i)/6.0)),Vector3(.024,.024,.024),accent,8,6)
	body.add_child(k.commit())
	body.add_child(glow.commit(Kit.glow_mat()))
	# лапы с когтями: передние прямые, задние согнутые
	_leg(body,Vector3(-.17,.48,.40),Vector3(-.02,-.26,.03),Vector3(-.02,-.47,.05),dark,base,.075,true)
	_leg(body,Vector3(.17,.48,.40),Vector3(.02,-.26,.03),Vector3(.02,-.47,.05),dark,base,.075,true)
	_leg(body,Vector3(-.20,.52,-.42),Vector3(-.05,-.24,.14),Vector3(-.03,-.50,-.02),dark,base,.09,true)
	_leg(body,Vector3(.20,.52,-.42),Vector3(.05,-.24,.14),Vector3(.03,-.50,-.02),dark,base,.09,true)
	# хвост: у листовидного веточка с листьями, у сумеречного закрученный
	tail_node=Node3D.new(); tail_node.position=Vector3(0,.58,-.66); body.add_child(tail_node)
	var tk=Kit.new(); tk.begin(seed_value+9)
	var tg=Kit.new(); tg.begin(seed_value+10)
	if leaf_kind:
		tk.tube([Vector3.ZERO,Vector3(.10,.16,-.42),Vector3(-.06,.34,-.82),Vector3(.08,.52,-1.18)],[.075,.055,.038,.02],dark,8)
		for i in range(5):
			var p:=Vector3(.06*sin(i*2.2),.18+.09*i,-.45-.17*i)
			tk.leaf(p,Vector3(.6 if i%2==0 else -.6,.5,-1),.24,Color("7d9b3a") if i%2==0 else Color("c97b2d"))
	else:
		var pts:Array=[]; var rads:Array=[]
		for i in range(13):
			var t:float=float(i)/12.0
			var a:float=t*PI*1.55
			pts.append(Vector3(.34*sin(a)*t,.10+.42*t,-.55*t-.30*sin(a)*t))
			rads.append(lerpf(.07,.018,t))
			if i%2==0:tg.ellipsoid(pts[i]+Vector3(0,.05,0),Vector3(.024,.024,.024),accent,8,6)
		tk.tube(pts,rads,dark,8)
	tail_node.add_child(tk.commit())
	tail_node.add_child(tg.commit(Kit.glow_mat()))

func build_flyer()->void:
	var blood:bool=variant==1
	var base:Color=Color("3a2b33") if blood else Color("5a6b7d")
	var dark:Color=Color("241a20") if blood else Color("3d4c5e")
	var light:Color=Color("6e3a30") if blood else Color("d8dde2")
	var accent:Color=Color("ff7a3c") if blood else Color("54e0d0")
	var k=Kit.new(); k.begin(seed_value)
	var glow=Kit.new(); glow.begin(seed_value+5)
	k.ellipsoid(Vector3(0,0,-.25),Vector3(.52,.48,.85),base,16,12)
	k.ellipsoid(Vector3(0,.08,.45),Vector3(.46,.44,.55),base,16,12)
	k.ellipsoid(Vector3(0,-.22,.25),Vector3(.38,.32,.62),light.darkened(.15),14,10)
	# орлиная голова, клюв, гребень
	k.tube([Vector3(0,.22,.80),Vector3(0,.48,1.08)],[.30,.24],light,11)
	k.ellipsoid(Vector3(0,.58,1.22),Vector3(.27,.26,.32),light,16,12)
	k.cone(Vector3(0,.52,1.46),Vector3(0,.34,1.86),.13,Color("d98a2b") if not blood else Color("c9b8a0"),9)
	for i in range(5):
		k.cone(Vector3(0,.78,.98+.05*i),Vector3(0,1.05,.78-.09*i),.05,dark,7)
	for s in [-1.0,1.0]:
		_eye(k,glow,Vector3(s*.17,.64,1.40),.055,accent)
		# передние лапы с когтями под грудью
		k.tube([Vector3(s*.30,-.35,.55),Vector3(s*.36,-.72,.62)],[.13,.09],light.darkened(.1),9)
		for c in [-1.0,0.0,1.0]:
			k.cone(Vector3(s*.36+c*.07,-.74,.66),Vector3(s*.36+c*.11,-.92,.88),.035,Color("2a2018"),6)
		# задние звериные лапы
		k.tube([Vector3(s*.38,-.28,-.72),Vector3(s*.46,-.66,-.55),Vector3(s*.44,-.88,-.78)],[.17,.11,.09],dark,9)
	# руны/угли по спине
	for i in range(7):
		glow.ellipsoid(Vector3(.30*sin(i*2.4),.44,lerpf(.55,-.95,float(i)/6.0)),Vector3(.045,.045,.045),accent,8,6)
	body.add_child(k.commit())
	body.add_child(glow.commit(Kit.glow_mat()))
	# хвост веером перьев
	tail_node=Node3D.new(); tail_node.position=Vector3(0,.05,-1.02); body.add_child(tail_node)
	var tk=Kit.new(); tk.begin(seed_value+9)
	for i in range(-3,4):
		tk.leaf(Vector3(float(i)*.13,0,-.45),Vector3(float(i)*.22,.12,-1),.95,dark.lightened(.06*absf(float(i))))
	tail_node.add_child(tk.commit())
	# крылья: плечо, предплечье, перья-пальцы и мембрана
	for s in [-1.0,1.0]:
		var wing:=Node3D.new(); wing.position=Vector3(s*.42,.34,.28); body.add_child(wing)
		var wk=Kit.new(); wk.begin(seed_value+int(s))
		var shoulder:=Vector3(s*1.05,.28,-.05)
		var wrist:=Vector3(s*2.05,.34,-.42)
		wk.tube([Vector3.ZERO,shoulder,wrist],[.17,.12,.07],dark,9)
		var edge:Array=[Vector3(s*.15,-.05,-.85)]
		for i in range(7):
			var t:float=float(i)/6.0
			var root_p:Vector3=shoulder.lerp(wrist,t)
			var tip:Vector3=root_p+Vector3(s*(.55+.75*t),-.06,-1.05+.55*t)
			wk.leaf(root_p.lerp(tip,.5),tip-root_p,root_p.distance_to(tip)*.92,base.darkened(.08*t))
			edge.append(tip)
		wk.fan(Vector3(s*.1,0,-.1),edge,base.darkened(.18))
		wing.add_child(wk.commit())
		wings.append(wing)
	bar_y(1.6)

func bar_y(y:float)->void:
	# bar создаётся после build в _ready; высоту задаём через meta
	set_meta("bar_y",y)

func build_wolf()->void:
	var base:=Color("6b6f78"); var dark:=Color("454a54"); var light:=Color("c9ccd2")
	var k=Kit.new(); k.begin(seed_value)
	k.ellipsoid(Vector3(0,.62,-.22),Vector3(.27,.28,.46),base,15,11)
	k.ellipsoid(Vector3(0,.66,.28),Vector3(.25,.27,.36),base,15,11)
	k.ellipsoid(Vector3(0,.50,.02),Vector3(.21,.19,.48),light,13,10)
	k.tube([Vector3(0,.72,.52),Vector3(0,.86,.74)],[.18,.15],base,10)
	k.ellipsoid(Vector3(0,.90,.84),Vector3(.18,.17,.22),base,14,11)
	k.tube([Vector3(0,.84,.98),Vector3(0,.80,1.20)],[.11,.065],dark,9)
	k.ellipsoid(Vector3(0,.82,1.22),Vector3(.05,.04,.045),Color("17130f"),9,7)
	for s in [-1.0,1.0]:
		k.cone(Vector3(s*.10,1.02,.76),Vector3(s*.14,1.26,.70),.06,dark,7)
		k.ellipsoid(Vector3(s*.095,.94,1.00),Vector3(.035,.04,.03),Color("d98a2b"),10,8)
		k.ellipsoid(Vector3(s*.095,.94,1.03),Vector3(.016,.024,.016),Color("0a0a0c"),8,6)
	for i in range(6):
		k.cone(Vector3(0,.92-.03*i,.45-.17*i),Vector3(0,1.06-.03*i,.32-.17*i),.05,dark,6)
	body.add_child(k.commit())
	_leg(body,Vector3(-.15,.52,.38),Vector3(0,-.26,0),Vector3(0,-.50,.02),dark,base,.065)
	_leg(body,Vector3(.15,.52,.38),Vector3(0,-.26,0),Vector3(0,-.50,.02),dark,base,.065)
	_leg(body,Vector3(-.17,.54,-.48),Vector3(-.02,-.24,.12),Vector3(0,-.52,-.02),dark,base,.075)
	_leg(body,Vector3(.17,.54,-.48),Vector3(.02,-.24,.12),Vector3(0,-.52,-.02),dark,base,.075)
	tail_node=Node3D.new(); tail_node.position=Vector3(0,.68,-.66); body.add_child(tail_node)
	var tk=Kit.new(); tk.begin(seed_value+3)
	tk.tube([Vector3.ZERO,Vector3(0,-.08,-.34),Vector3(0,.02,-.62)],[.09,.10,.05],dark,8)
	tail_node.add_child(tk.commit())

func build_bear()->void:
	var base:=Color("5d4430"); var dark:=Color("3e2c1e"); var light:=Color("8a6a4a")
	var k=Kit.new(); k.begin(seed_value)
	k.ellipsoid(Vector3(0,.86,-.30),Vector3(.52,.52,.68),base,17,13)
	k.ellipsoid(Vector3(0,.92,.38),Vector3(.48,.50,.52),base,17,13)
	k.ellipsoid(Vector3(0,1.22,.30),Vector3(.40,.34,.42),base.lightened(.05),15,11) # горб
	k.ellipsoid(Vector3(0,.66,.05),Vector3(.40,.36,.66),light.darkened(.1),14,11)
	k.tube([Vector3(0,.98,.72),Vector3(0,1.10,.98)],[.30,.26],base,11)
	k.ellipsoid(Vector3(0,1.14,1.10),Vector3(.27,.25,.30),base,16,12)
	k.tube([Vector3(0,1.04,1.30),Vector3(0,1.00,1.52)],[.16,.11],light,10)
	k.ellipsoid(Vector3(0,1.06,1.55),Vector3(.07,.055,.05),Color("17130f"),10,8)
	for s in [-1.0,1.0]:
		k.ellipsoid(Vector3(s*.19,1.34,1.02),Vector3(.10,.10,.06),dark,11,9)
		k.ellipsoid(Vector3(s*.13,1.20,1.33),Vector3(.038,.042,.032),Color("2a1a0e"),10,8)
	body.add_child(k.commit())
	_leg(body,Vector3(-.32,.66,.48),Vector3(0,-.34,0),Vector3(0,-.64,.04),dark,base,.14,true)
	_leg(body,Vector3(.32,.66,.48),Vector3(0,-.34,0),Vector3(0,-.64,.04),dark,base,.14,true)
	_leg(body,Vector3(-.36,.70,-.62),Vector3(-.03,-.34,.10),Vector3(0,-.68,0),dark,base,.16,true)
	_leg(body,Vector3(.36,.70,-.62),Vector3(.03,-.34,.10),Vector3(0,-.68,0),dark,base,.16,true)
	tail_node=Node3D.new(); tail_node.position=Vector3(0,.92,-.96); body.add_child(tail_node)
	var tk=Kit.new(); tk.begin(seed_value+3)
	tk.ellipsoid(Vector3(0,0,-.08),Vector3(.13,.13,.13),dark,10,8)
	tail_node.add_child(tk.commit())

func build_golem()->void:
	var rock:=Color("4a4f5c"); var dark:=Color("333845")
	var hue:Color=Color("37c8e8") if variant==0 else Color("ff9a4d")
	var k=Kit.new(); k.begin(seed_value)
	var glow=Kit.new(); glow.begin(seed_value+5)
	k.ellipsoid(Vector3(0,1.35,0),Vector3(.62,.72,.48),rock,13,10,0,0,.06)
	k.ellipsoid(Vector3(0,1.95,.05),Vector3(.46,.34,.40),dark,12,9,0,0,.05)
	k.ellipsoid(Vector3(0,2.38,.08),Vector3(.30,.27,.30),rock,12,10,0,0,.04)
	k.ellipsoid(Vector3(0,2.22,.30),Vector3(.20,.13,.14),dark,10,8)
	for s in [-1.0,1.0]:
		glow.ellipsoid(Vector3(s*.12,2.44,.34),Vector3(.05,.05,.04),hue,9,7)
		k.tube([Vector3(s*.58,1.95,0),Vector3(s*.92,1.30,.08),Vector3(s*.88,.62,.16)],[.24,.19,.23],rock,9)
		k.ellipsoid(Vector3(s*.88,.48,.20),Vector3(.24,.20,.26),dark,11,9)
		for c in [-1.0,0.0,1.0]:
			glow.cone(Vector3(s*.88+c*.11,.36,.34),Vector3(s*.88+c*.14,.12,.52),.045,hue,6)
		k.tube([Vector3(s*.30,.78,0),Vector3(s*.36,.38,.04),Vector3(s*.38,.06,.10)],[.26,.21,.24],dark,9)
	for i in range(6):
		var a:float=float(i)*1.13
		glow.cone(Vector3(.34*sin(a),2.05+.18*cos(a*2.0),-.30),Vector3(.44*sin(a),2.62+.22*cos(a),-.52),.09,hue,6)
	glow.ellipsoid(Vector3(0,1.55,.44),Vector3(.13,.17,.07),hue,11,9)
	body.add_child(k.commit())
	body.add_child(glow.commit(Kit.glow_mat()))

func build_sheep()->void:
	var wool:=Color("f2ead6"); var face:=Color("4a3a30")
	var k=Kit.new(); k.begin(seed_value)
	k.ellipsoid(Vector3(0,.58,-.05),Vector3(.36,.34,.52),wool,14,11,0,0,.05)
	for i in range(9):
		var a:float=float(i)*2.4
		k.ellipsoid(Vector3(.26*sin(a),.72+.16*cos(a*1.7),-.38+.11*i),Vector3(.20,.18,.20),wool.lightened(.04*sin(i*3.0)),11,9,0,0,.06)
	k.tube([Vector3(0,.62,.42),Vector3(0,.74,.60)],[.14,.11],face,9)
	k.ellipsoid(Vector3(0,.78,.70),Vector3(.13,.14,.18),face,13,10)
	k.ellipsoid(Vector3(0,.96,.62),Vector3(.15,.11,.15),wool,11,9,0,0,.06)
	for s in [-1.0,1.0]:
		k.ellipsoid(Vector3(s*.16,.82,.62),Vector3(.11,.045,.07),face,10,8,s*.5)
		k.ellipsoid(Vector3(s*.07,.82,.85),Vector3(.028,.032,.024),Color("17130f"),9,7)
	body.add_child(k.commit())
	_leg(body,Vector3(-.16,.42,.30),Vector3(0,-.20,0),Vector3(0,-.40,.01),face,face,.05)
	_leg(body,Vector3(.16,.42,.30),Vector3(0,-.20,0),Vector3(0,-.40,.01),face,face,.05)
	_leg(body,Vector3(-.17,.42,-.38),Vector3(0,-.20,.03),Vector3(0,-.40,0),face,face,.055)
	_leg(body,Vector3(.17,.42,-.38),Vector3(0,-.20,.03),Vector3(0,-.40,0),face,face,.055)

func build_chicken()->void:
	# v90: курочка — её Meshy-модель, но ножки отделены шейдером
	# (SplitMesh) на пивотах в бёдрах и реально шагают в противофазе,
	# гребут землю в покое и мельтешат при бегстве. Тело качается
	# только чуть-чуть в такт шагам, а не вместо ног.
	var sc:float=.34+.015*float(variant%3)
	var pos_y:float=.32+.015*float(variant%3)
	var SplitMesh=preload("res://actors/v83/SplitMesh.gd")
	var parts:Array=[{"pivot":Vector3.ZERO,"mode":0,"cut":-0.66}]
	for sx in [-1.0,1.0]:
		parts.append({"pivot":Vector3(sx*.20*sc,pos_y-.62*sc,.02*sc),"mode":1,"cut":-0.58,"x_sign":sx})
	var pivots:Array=SplitMesh.build(body,"res://actors/chicken/MeshyChicken.glb",sc,Vector3(0,pos_y,0),parts)
	legs=[pivots[1],pivots[2]]
	# v91: глаза светятся
	var eye_mat:=StandardMaterial3D.new()
	eye_mat.albedo_color=Color("fff2c4"); eye_mat.emission_enabled=true
	eye_mat.emission=Color("ffb52e"); eye_mat.emission_energy_multiplier=12.0
	eye_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; eye_mat.disable_fog=true
	for sx in [-1.0,1.0]:
		var eye:=MeshInstance3D.new(); var sm:=SphereMesh.new()
		sm.radius=.018; sm.height=.036; sm.radial_segments=12; sm.rings=8
		eye.mesh=sm; eye.material_override=eye_mat
		eye.position=Vector3(sx*.055,.52,.20); eye.scale=Vector3(.6,1,1)
		var glow:=OmniLight3D.new()
		glow.light_color=Color("ffb52e"); glow.light_energy=.08
		glow.omni_range=.5; glow.omni_attenuation=1.6; glow.shadow_enabled=false
		eye.add_child(glow); body.add_child(eye)

func build_deer()->void:
	var base:=Color("9a6b42"); var dark:=Color("6e4a2c"); var light:=Color("e3d3b4")
	var k=Kit.new(); k.begin(seed_value)
	k.ellipsoid(Vector3(0,.98,-.18),Vector3(.30,.32,.52),base,15,11)
	k.ellipsoid(Vector3(0,1.02,.30),Vector3(.27,.30,.34),base,15,11)
	k.ellipsoid(Vector3(0,.84,.02),Vector3(.23,.22,.50),light.darkened(.08),13,10)
	for i in range(7):
		k.ellipsoid(Vector3(.24*sin(i*2.7),1.12+.10*cos(i*1.9),-.45+.13*i),Vector3(.05,.035,.06),light,8,6)
	k.tube([Vector3(0,1.12,.52),Vector3(0,1.44,.72)],[.17,.125],base,10)
	k.ellipsoid(Vector3(0,1.56,.82),Vector3(.145,.16,.21),base,14,11)
	k.tube([Vector3(0,1.50,.97),Vector3(0,1.46,1.14)],[.085,.055],dark,9)
	k.ellipsoid(Vector3(0,1.48,1.16),Vector3(.045,.04,.04),Color("241610"),9,7)
	for s in [-1.0,1.0]:
		k.ellipsoid(Vector3(s*.17,1.64,.74),Vector3(.13,.045,.08),dark,10,8,s*.6)
		k.ellipsoid(Vector3(s*.085,1.60,.97),Vector3(.032,.038,.028),Color("241610"),9,7)
		if variant%2==0: # рога у половины
			var pts:Array=[Vector3(s*.08,1.70,.76),Vector3(s*.20,1.98,.68),Vector3(s*.30,2.24,.78)]
			k.tube(pts,[.035,.026,.012],Color("cbb894"),7)
			k.tube([pts[1],Vector3(s*.34,2.10,.92)],[.020,.008],Color("cbb894"),6)
			k.tube([Vector3(s*.14,1.86,.72),Vector3(s*.10,2.08,.88)],[.018,.007],Color("cbb894"),6)
	body.add_child(k.commit())
	_leg(body,Vector3(-.16,.80,.38),Vector3(0,-.38,.02),Vector3(0,-.78,.03),dark,base,.06)
	_leg(body,Vector3(.16,.80,.38),Vector3(0,-.38,.02),Vector3(0,-.78,.03),dark,base,.06)
	_leg(body,Vector3(-.18,.82,-.50),Vector3(-.02,-.36,.14),Vector3(0,-.80,-.02),dark,base,.07)
	_leg(body,Vector3(.18,.82,-.50),Vector3(.02,-.36,.14),Vector3(0,-.80,-.02),dark,base,.07)
	tail_node=Node3D.new(); tail_node.position=Vector3(0,1.10,-.68); body.add_child(tail_node)
	var tk=Kit.new(); tk.begin(seed_value+3)
	tk.tube([Vector3.ZERO,Vector3(0,-.16,-.10)],[.06,.045],light,8)
	tail_node.add_child(tk.commit())

func build_sprite()->void:
	var cap:Color=[Color("37c8b0"),Color("7a5fd0"),Color("e08a3c")][variant%3]
	var k=Kit.new(); k.begin(seed_value)
	var glow=Kit.new(); glow.begin(seed_value+5)
	k.ellipsoid(Vector3(0,.34,0),Vector3(.20,.30,.19),Color("e8dcc2"),14,11)
	k.ellipsoid(Vector3(0,.20,.05),Vector3(.16,.16,.15),Color("f4ead2"),12,10)
	k.ellipsoid(Vector3(0,.66,0),Vector3(.42,.20,.42),cap,16,11)
	k.ellipsoid(Vector3(0,.76,0),Vector3(.30,.15,.30),cap.lightened(.12),14,10)
	for i in range(7):
		var a:float=float(i)*2.4
		glow.ellipsoid(Vector3(.28*sin(a),.80+.05*cos(i*2.0),.28*cos(a)),Vector3(.045,.03,.045),Color("bffff0"),9,7)
	for s in [-1.0,1.0]:
		k.ellipsoid(Vector3(s*.085,.46,.165),Vector3(.035,.05,.028),Color("241c14"),10,8)
		glow.ellipsoid(Vector3(s*.085,.475,.19),Vector3(.014,.02,.012),Color("ffffff"),8,6)
		k.tube([Vector3(s*.18,.36,.02),Vector3(s*.30,.22,.10)],[.045,.035],Color("e8dcc2"),8)
		k.ellipsoid(Vector3(s*.11,.045,.07),Vector3(.075,.045,.11),cap.darkened(.2),10,8)
	k.ellipsoid(Vector3(0,.36,.185),Vector3(.035,.02,.02),Color("a06a4a"),9,7)
	body.add_child(k.commit())
	body.add_child(glow.commit(Kit.glow_mat()))

func build_npc()->void:
	var robe:Color=[Color("7a4a63"),Color("3f6b5a"),Color("8a5a2b"),Color("46586e"),Color("7d3b32"),Color("5d6b35"),Color("6b4a7d")][variant%7]
	var skin:=Color("e0b48f")
	var hair:Color=[Color("3a2a1c"),Color("8a8a8a"),Color("c9a24d"),Color("5d3a22")][variant%4]
	var k=Kit.new(); k.begin(seed_value)
	# платье/роба цельной трубой, торс, голова без носа (как наши герои)
	k.tube([Vector3(0,.06,0),Vector3(0,.55,0),Vector3(0,.95,0)],[.34,.26,.20],robe,13)
	k.ellipsoid(Vector3(0,1.12,0),Vector3(.23,.30,.17),robe,14,11)
	k.ellipsoid(Vector3(0,1.02,.10),Vector3(.17,.20,.12),robe.lightened(.15),12,10)
	k.tube([Vector3(0,.88,0),Vector3(0,.90,0)],[.215,.215],Color("c9a24d"),13) # пояс
	k.tube([Vector3(0,1.34,0),Vector3(0,1.46,0)],[.075,.07],skin,9)
	k.ellipsoid(Vector3(0,1.62,0),Vector3(.155,.175,.16),skin,16,13)
	k.ellipsoid(Vector3(0,1.70,-.045),Vector3(.165,.15,.165),hair,15,12)
	k.tube([Vector3(0,1.72,-.13),Vector3(0,1.28,-.20)],[.11,.07],hair,9) # волосы по спине
	for s in [-1.0,1.0]:
		k.ellipsoid(Vector3(s*.058,1.64,.145),Vector3(.024,.034,.02),Color("241c14"),9,7)
		k.tube([Vector3(s*.22,1.28,0),Vector3(s*.34,.96,.06),Vector3(s*.30,.68,.12)],[.075,.06,.05],robe,9)
		k.ellipsoid(Vector3(s*.30,.63,.13),Vector3(.05,.07,.05),skin,10,8)
	k.ellipsoid(Vector3(0,1.53,.15),Vector3(.04,.016,.02),Color("a05a4a"),9,7)
	if variant%7==1: # шляпа мага/учителя
		k.ellipsoid(Vector3(0,1.80,0),Vector3(.30,.035,.30),robe.darkened(.15),16,8)
		k.cone(Vector3(0,1.80,0),Vector3(.05,2.28,-.04),.17,robe.darkened(.05),12)
	elif variant%7==2: # платок
		k.ellipsoid(Vector3(0,1.74,-.02),Vector3(.175,.13,.175),Color("c9a24d"),14,10)
	body.add_child(k.commit())

func build_moth()->void:
	var k=Kit.new(); k.begin(seed_value)
	var glow=Kit.new(); glow.begin(seed_value+5)
	k.ellipsoid(Vector3(0,0,0),Vector3(.07,.07,.16),Color("d8e6f0"),12,9)
	k.ellipsoid(Vector3(0,.02,.16),Vector3(.06,.06,.06),Color("b8cadd"),11,9)
	for s in [-1.0,1.0]:
		glow.ellipsoid(Vector3(s*.04,.04,.20),Vector3(.022,.028,.02),Color("9ff2ff"),8,6)
		k.tube([Vector3(s*.03,.07,.18),Vector3(s*.10,.16,.24)],[.012,.006],Color("8aa2b8"),6)
		glow.ellipsoid(Vector3(s*.10,.17,.24),Vector3(.02,.02,.02),Color("c9f6ff"),8,6)
	glow.ellipsoid(Vector3(0,-.03,-.14),Vector3(.045,.045,.07),Color("7ae0ff"),10,8)
	body.add_child(k.commit())
	body.add_child(glow.commit(Kit.glow_mat()))
	for s in [-1.0,1.0]:
		var wing:=Node3D.new(); wing.position=Vector3(s*.05,.05,.05); body.add_child(wing)
		var wk=Kit.new(); wk.begin(seed_value+int(s))
		wk.leaf(Vector3(s*.20,0,-.05),Vector3(s*1,.15,-.35),.52,Color("cfe8f4"))
		wk.leaf(Vector3(s*.15,0,-.18),Vector3(s*.8,.1,-.8),.38,Color("a8cfe0"))
		wing.add_child(wk.commit(Kit.alpha_mat()))
		wings.append(wing)

func build_spirit()->void:
	var k=Kit.new(); k.begin(seed_value)
	var glow=Kit.new(); glow.begin(seed_value+5)
	k.ellipsoid(Vector3(0,.15,0),Vector3(.30,.42,.28),Color("bfe8f2"),16,13)
	k.tube([Vector3(0,-.15,0),Vector3(.06,-.55,-.05),Vector3(-.04,-.90,-.02)],[.22,.12,.03],Color("9fd4e8"),11)
	k.ellipsoid(Vector3(0,.52,.04),Vector3(.21,.22,.20),Color("e6f6fa"),15,12)
	for s in [-1.0,1.0]:
		glow.ellipsoid(Vector3(s*.08,.56,.20),Vector3(.038,.055,.03),Color("54e0ff"),10,8)
		k.tube([Vector3(s*.26,.25,0),Vector3(s*.44,-.05,.10)],[.07,.035],Color("bfe8f2"),8)
	glow.ellipsoid(Vector3(0,.12,.24),Vector3(.09,.12,.05),Color("aef4ff"),12,10)
	for i in range(5):
		var a:float=float(i)*TAU/5.0
		glow.ellipsoid(Vector3(.38*sin(a),.35+.22*cos(a*2.0),.38*cos(a)),Vector3(.035,.035,.035),Color("c9f6ff"),8,6)
	body.add_child(k.commit(Kit.alpha_mat()))
	body.add_child(glow.commit(Kit.glow_mat()))
