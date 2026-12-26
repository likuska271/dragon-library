extends Node3D
var wings=ShaderMaterial.new()
var body=Node3D.new()
var saddle=MeshInstance3D.new()
var flying=false
var on_isle=-1
var parked=-1
var phase=0.
var blend=1.
var velocity=Vector3.ZERO
var nest=Vector3(99,85,164)
var cam=Camera3D.new()
var isles
var hint=Label.new()
var message=""
var time_left=0.
const HEADING=-.586
func build(w):
	isles=w.isles
	nest.y=w.ground(nest.x,nest.z)
	w.add_child(cam)
	cam.fov=65
	cam.far=4000
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.position=Vector2(70,642)
	hint.size=Vector2(1140,56)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size",19)
	hint.add_theme_constant_override("outline_size",6)
	hint.add_theme_color_override("font_outline_color",Color(.025,.055,.09,.9))
	w.add_child(hint)
	add_child(body)
	var f=w.flora
	f.rng.seed=1234
	var sea=Color("164754")
	var back=Color("22687b")
	var gold=Color("deb361")
	var horn=Color("f6ddab")
	var ink=Color("091e2c")
	f.start()
	f.clump(Vector3(0,1.31,0),Vector3(.88,.81,1.65),sea,20,12,.028)
	f.clump(Vector3(0,1.12,-.49),Vector3(.78,.68,1.26),gold,18,10,.018)
	f.limb([Vector3(0,1.41,-.49),Vector3(0,1.58,-1.34),Vector3(0,2.2,-1.97),Vector3(0,2.35,-2.61)],[.79,.61,.41,.42],back,16)
	f.clump(Vector3(0,2.42,-2.71),Vector3(.6,.52,.73),sea,20,12,.028)
	f.clump(Vector3(0,2.29,-3.22),Vector3(.47,.31,.52),back,16,10,.025)
	f.clump(Vector3(0,2.1,-3.16),Vector3(.43,.17,.55),gold,16,8,.018)
	f.limb([Vector3(0,1.36,.8),Vector3(0,1.21,1.88),Vector3(.18,.92,3.),Vector3(.45,.66,4.2),Vector3(.12,.79,5.6),Vector3(-.25,1.16,6.4)],[.61,.48,.33,.23,.107,.022],sea,12)
	for i in 12:
		var t=i/11.
		var a=Vector3(.36*sin(t*4.),1.84-t*.97,1.12+4.28*t)
		f.rod(a-Vector3.UP*.13,a+Vector3(0,.39-.25*t,.39),.16-.08*t,.012,gold,7)
	for s in [-1,1]:
		var eye=Vector3(s*.475,2.52,-3.02)
		f.clump(eye,Vector3(.117,.14,.164),Color("ffb735"),12,8,.01)
		f.clump(eye+Vector3(.083*s,0,-.076),Vector3(.047,.115,.045),ink,10,7,.01)
		f.clump(Vector3(s*.23,2.44,-3.61),Vector3(.075,.052,.061),ink,8,6,.01)
		f.limb([Vector3(.32*s,2.7,-2.68),Vector3(.51*s,2.99,-2.34),Vector3(.62*s,3.15,-1.98),Vector3(.71*s,3.49,-1.69)],[.19,.137,.085,.008],horn,10)
		for j in 3:
			var a=Vector3(.41*s,2.48-.14*j,-2.65)
			f.rod(a,a+Vector3(.56*s,.36-.16*j,.71),.18,.007,gold,9)
		for j in [-1,1]:
			var p=Vector3(.57*s,1.35,j*.91)
			var q=Vector3(.86*s,.78,j*1.14+.24)
			var foot=Vector3(.76*s,.18,j*1.17-.26)
			f.limb([p,q,foot],[.37,.25,.16],back,10)
			f.clump(foot,Vector3(.28,.18,.4),sea,10,7,.04)
			for k in range(-1,2):
				var toe=foot+Vector3(k*.154,0,-.26)
				f.rod(toe,toe-Vector3(0,.11,.29),.088,.009,horn,6)
		f.limb([Vector3(.7*s,1.24,-.78),Vector3(.84*s,1.61,-.3),Vector3(.43*s,2.,-.32),Vector3(0,2.08,-.32)],[.08,.074,.071,.08],gold,6)
	f.clump(Vector3(0,2.,.18),Vector3(.61,.19,.68),Color("5e3020"),12,7,.03)
	f.clump(Vector3(0,2.19,.64),Vector3(.54,.32,.13),Color("794831"),12,6,.03)
	var torso=MeshInstance3D.new()
	f.st.set_material(f.solid)
	torso.mesh=f.st.commit()
	body.add_child(torso)
	# Hooded traveller visible only in the chase view.
	f.start()
	var cloak=Color("973732")
	var leather=Color("3b2521")
	f.clump(Vector3(0,2.59,.01),Vector3(.32,.54,.27),leather,15,9,.013)
	f.clump(Vector3(0,3.27,-.16),Vector3(.277,.32,.28),cloak,16,10,.016)
	f.clump(Vector3(0,3.26,-.32),Vector3(.213,.201,.158),ink,14,9,.01)
	f.clump(Vector3(0,3.01,-.08),Vector3(.39,.103,.31),gold,14,8,.016)
	for s in [-1,1]:
		f.limb([Vector3(s*.23,2.89,0),Vector3(s*.46,2.59,-.23),Vector3(s*.33,2.34,-.64)],[.137,.115,.084],leather,8)
		f.limb([Vector3(s*.21,2.25,.18),Vector3(s*.64,2.,-.24),Vector3(s*.86,1.52,-.03)],[.19,.166,.11],ink,9)
		f.clump(Vector3(s*.86,1.49,-.13),Vector3(.122,.129,.224),leather,9,6,.02)
	var previous=[]
	for j in 12:
		var t=j/11.
		var row=[]
		for k in 13:
			var u=(k-6.)/6.
			row.append(Vector3(u*(.32+.22*t),2.97-.84*t+.054*cos(u*12.)-.085*u*u,.18+1.38*t-.12*u*u))
		if j:
			for k in range(1,13):
				var color=gold if k in [1,12] or j==10 else cloak
				f.tri(previous[k-1],previous[k],row[k],color)
				f.tri(previous[k-1],row[k],row[k-1],color)
		previous=row
	f.st.set_material(f.solid)
	saddle.mesh=f.st.commit()
	body.add_child(saddle)
	wings.shader=preload("res://pinion.gdshader")
	f.start()
	for s in [-1,1]:
		var wrist=Vector3(s*3.79,1.95,-1.61)
		var root=Vector3(s*.41,1.64,-.56)
		var tips=[Vector3(s*7.84,1.66,-1.71),Vector3(s*6.92,1.32,.37),Vector3(s*5.61,1.28,1.81),Vector3(s*3.83,1.32,2.45),Vector3(s*2.,1.24,2.51),Vector3(s*.41,1.28,1.32),root]
		f.limb([root,Vector3(s*1.9,1.79,-.26),wrist],[.3,.22,.15],back,10)
		for i in tips.size()-1:
			var prev=[]
			for row in 13:
				var t=row/12.
				var points=[]
				for j in 9:
					var v=j/8.
					var p=wrist.lerp(tips[i].lerp(tips[i+1],v),t)
					p+=Vector3(0,.28*sin(PI*t),0)+(wrist-p)*(.145*t*sin(v*PI))
					var c=Color("1a5162").lerp(Color("20abb0"),.4*t+.45*sin(v*PI))
					if row>=11:c=gold if row==11 else ink
					points.append([p,c])
				if row:
					for k in range(1,9):
						for v in [prev[k-1],prev[k],points[k],prev[k-1],points[k],points[k-1]]:f.pt(v[0],v[1],Vector3.UP)
				prev=points
			f.limb([wrist,wrist.lerp(tips[i],.5)+Vector3.UP*.28,tips[i]],[.118,.071,.012],sea,7)
	var fins=MeshInstance3D.new()
	f.st.set_material(wings)
	fins.mesh=f.st.commit()
	fins.extra_cull_margin=6.
	body.add_child(fins)
	reset(w)

func reset(w):
	w.eye.current=true
	flying=false
	parked=-1
	on_isle=-1
	position=nest
	rotation.y=HEADING
	velocity=Vector3.ZERO
	time_left=0.
	blend=1.
	wings.set_shader_parameter("fold",1.)

func notify_player(msg):
	message=msg
	time_left=2.3

func toggle(w):
	if not flying:
		if w.fly or w.wet or position.distance_to(w.eye.position)>6. or on_isle!=parked:return
		flying=true
		w.dy=0.
		w.fly=false
		w.eye.position=position+Vector3.UP*5.
		w.eye.rotation=Vector3(.05,rotation.y,0)
		cam.current=true
		on_isle=-1
		velocity=Vector3.ZERO
		position=w.eye.position
		time_left=0.
		return
	var i=isles.active_at(position)
	var floor_y=nest.y
	var site=nest
	if i>=0:
		if isles.fraction(i,position)>.73:
			notify_player("Подлети ближе к центру острова")
			return
		site=position
		floor_y=isles.top(i,position)
		for t in isles.trunks:
			if Vector2(position.x-t[0].x,position.z-t[0].z).length()<3.:
				notify_player("Для посадки нужна свободная поляна")
				return
	elif Vector2(position.x-nest.x,position.z-nest.z).length()>13.:
		notify_player("Посадка доступна на полянах островов и на родном утёсе")
		return
	if position.y-floor_y>14. or position.y<floor_y:
		notify_player("Снизься до 14 м над поляной")
		return
	flying=false
	on_isle=i
	parked=i
	position=Vector3(site.x,floor_y,site.z)
	w.eye.position=position+Vector3.RIGHT.rotated(Vector3.UP,rotation.y)*3.3
	w.eye.position.y=(isles.top(i,w.eye.position) if i>=0 else w.ground(w.eye.position.x,w.eye.position.z))+1.73
	w.eye.look_at(position+Vector3.UP*1.6)
	w.eye.current=true
	w.dy=0.
	velocity=Vector3.ZERO
	time_left=0.

func ride(w,dt):
	var yaw=w.eye.rotation.y
	var move=Vector3(w.key(KEY_D)-w.key(KEY_A),w.key(KEY_SPACE)-w.key(KEY_CTRL),w.key(KEY_S)-w.key(KEY_W))
	var speed=lerpf(23.,57.,w.key(KEY_SHIFT))
	var wish=move.rotated(Vector3.UP,yaw).limit_length()*speed
	velocity=velocity.lerp(wish,1.-exp(-5.4*dt))
	var next=position+velocity*dt
	next.y=clampf(next.y,maxf(w.ground(next.x,next.z)+5.,5.),620.)
	var id=isles.active_at(next,2.)
	if id>=0:
		var level=isles.top(id,next)+2.4
		if position.y<level-1.6 and next.y<level:
			if next.y>isles.DATA[id].y-isles.DATA[id].w*2.-5. and position.y<=isles.DATA[id].y-isles.DATA[id].w*2.-5. and isles.active_at(position,2.)>=0:
				next.y=position.y
				notify_player("Вылети из-под скалы и набери высоту")
			elif next.y>isles.DATA[id].y-isles.DATA[id].w*2.-5.:
				next.x=position.x
				next.z=position.z
				if isles.active_at(position,2.)>=0:
					next.y=position.y
					notify_player("Вылети из-под скалы и набери высоту")
		else:next.y=maxf(next.y,level)
	if Vector2(next.x-nest.x,next.z-nest.z).length()>1090.:
		next.x=position.x
		next.z=position.z
		notify_player("Край архипелага")
	position=next
	w.eye.position=next
	rotation.y=yaw
	body.rotation.z=lerp_angle(body.rotation.z,-move.x*.21,dt*4.)
	body.rotation.x=lerp_angle(body.rotation.x,velocity.y*.006,dt*4.)
	cam.rotation=Vector3(clampf(w.eye.rotation.x-.18,-1.08,.92),yaw,0)
	cam.position=position+Vector3.UP*2.7+cam.basis.z*11.7
	w.ocean.position=Vector3(next.x,0,next.z)
	w.wet=false
	var closest=-1
	var dist=Vector2(next.x-nest.x,next.z-nest.z).length()
	for j in isles.DATA.size():
		var delta=isles.center(j)-next
		var m=Vector2(delta.x,delta.z).length()
		if m<dist:closest=j;dist=m
	var target=nest if closest<0 else isles.center(closest)
	var name_tag="Утёс" if closest<0 else "Остров %d"%(closest+1)
	var dh=next.y-target.y
	var action="E   посадка" if dh>=0. and dh<14. and dist<(13. if closest<0 else isles.DATA[closest].w*.65) else "Space ↑    Ctrl ↓    Shift ускорение"
	var home=(nest-next).rotated(Vector3.UP,-yaw)
	var angle=atan2(home.x,-home.z)
	var arrow=["↑","↗","→","↘","↓","↙","←","↖"][posmod(roundi(angle*4./PI),8)]
	hint.text="%s   ·   %.0f м по горизонтали   ·   высота над уровнем площадки %+.0f м\n%s       Домой %s  %.0f м"%[name_tag,dist,dh,action,arrow,Vector2(home.x,home.z).length()]

func animate(w,dt):
	saddle.visible=flying
	phase+=dt*(4.4 if flying else 1.4)
	blend=move_toward(blend,0. if flying else 1.,dt*1.75)
	wings.set_shader_parameter("beat",phase)
	wings.set_shader_parameter("fold",blend)
	body.position.y=sin(phase)*(.17 if flying else .025)
	if not flying:
		body.rotation=Vector3.ZERO
		hint.text=""
		if w.eye.position.distance_to(position)<6. and not w.fly:hint.text="E   в седло     •     Space   набрать высоту"
		elif on_isle>=0:hint.text="Остров %d    ·    до дракона %.0f м"%[on_isle+1,w.eye.position.distance_to(position)]
	time_left-=dt
	if time_left>0.:hint.text=message
