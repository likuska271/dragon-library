extends Node3D
const Pose=preload("res://player/animation/PoseMath.gd")
const Mirror=preload("res://player/animation/Handedness.gd")
var styles=preload("res://player/animation/MotionStyles.gd").new()
var balance=preload("res://player/animation/Balance.gd").new()
var editor=preload("res://ui/Editor.gd").new()
var pouch=preload("res://ui/Bag.gd").new()
var mirror=Mirror.new()
var g
var w
var model
var ap
var cam
var weapon_profile
var editor_open=false
var face_zoom=false
var distance=2.6
var pitch=0.
var yaw=0.
var velocity=Vector3.ZERO
var left_handed=false
var trousers=true
var override_input=false
var weapon_taken=true
var weapon_equipped=true
var bag_open=false
var bag_ground=false
var bag_closing=false
var seated=false
var rising=false
var airtime=0.
var in_jump=false
var cd=0.
var draw=0.
var pending=false
var guard=false
var sheath=Node3D.new()
var ground_blade
var sack=Node3D.new()
var turn_time=0.
var turn_start=0.
var turn_end=0.
var turn_leg=1.
var pace=0.
var crouch=false
var slide_time=0.
var sliding_dir=Vector3.ZERO
var land_time=0.
var last_drop=0.
var grounded_turn=false
var blade_pitch=-.39
var items=["apple","meat","","","tusk","wood_pine","stone"]
func _exit_tree():
	balance.free()
func setup(life):
	g=life
	w=g.w
	cam=g.cam
	weapon_profile=g.profile
	model=g.heroes[0][0]
	ap=g.heroes[0][1]
	balance.actor=self
	styles.setup(self)
	editor.climber=self
	add_child(editor)
	pouch.climber=self
	add_child(pouch)
	add_child(sheath)
	add_child(sack)
	ground_blade=weapon_profile.make_model()
	add_child(ground_blade)
	ground_blade.hide()
	for i in [0,1]:
		var h=g.heroes[i]
		preload("res://player/animation/RunClip.gd").merge(h[1],h[2])
	build_leather()
	model.rotation.y=PI+w.eye.rotation.y
	g.bag.apple=5
	g.bag.meat=4
func build_leather():
	var f=w.flora
	f.start()
	var length_v=weapon_profile.tip
	var width=maxf(.046,weapon_profile.width*.33)
	var last=[]
	for row in [[.15,1.],[.23,1.],[length_v*.86,.74],[length_v,.31],[length_v+.044,.018]]:
		var ring=[]
		for j in 16:ring.append(Vector3(cos(j*PI/8.)*width*row[1],row[0],sin(j*PI/8.)*.029*row[1]))
		if last:
			for j in 16:
				var c=Color("683725") if j%8 else Color("b4743b")
				f.tri(last[j-1],last[j],ring[j],c)
				f.tri(last[j-1],ring[j],ring[j-1],c)
		last=ring
	for h in [.15,.19,.33,length_v*.857]:
		var r=.76 if h>.5 else 1.05
		for i in 16:
			var a=i*PI/8.
			var b=a+PI/8.
			f.rod(Vector3(width*cos(a),0,.03*sin(a))*r+Vector3.UP*h,Vector3(width*cos(b),0,.03*sin(b))*r+Vector3.UP*h,.008,.008,Color("d4a557"),5)
	g.fa.part(sheath,"leather")
	f.start()
	f.clump(Vector3(0,.165,0),Vector3(.228,.177,.169),Color("834931"),14,8,.052)
	for j in 13:
		var a=j*TAU/13.
		f.limb([Vector3(.18*cos(a),.22,.13*sin(a)),Vector3(.09*cos(a),.31,.08*sin(a)),Vector3(.132*cos(a),.377,.094*sin(a))],[.043,.021,.036],Color("aa6940"))
	f.rod(Vector3(-.12,.315,.044),Vector3(.16,.27,.15),.012,.013,Color("d49546"))
	g.fa.part(sack,"travelbag")
	sack.hide()
func set_gender(id):
	var rot=model.rotation.y
	var pos=model.position
	g.who=1 if id==1 else 0
	model=g.heroes[g.who][0]
	ap=g.heroes[g.who][1]
	model.rotation.y=rot
	model.position=pos
	var sk=g.heroes[g.who][2]
	editor.body=sk.get_node("mesh_0_007")
	editor.hair_node=sk.get_node("Hair")
	editor.outfit=sk.get_node("Outfit")
	editor.eyes_node=sk.get_node("Starlight_008")
	editor.hair_node.set_surface_override_material(0,editor.hair_mat)
	mirror=Mirror.new()
	balance.finger_grip.clear()
func choose_hand(left):
	left_handed=left
func mirrored():return left_handed
func ray(a,b):
	var floor_y=g.surface(a,model.position.y)
	if floor_y>maxf(a.y,b.y) or floor_y<minf(a.y,b.y):return {}
	return {"position":Vector3(a.x,floor_y,a.z),"normal":Vector3.UP}
func equip_weapon(on):
	weapon_equipped=on
	store()
func set_trousers(on):
	trousers=on
	cloth(model,on)
	pouch.refresh()
func drop_weapon():
	equip_weapon(false)
	weapon_taken=false
	var ob=weapon_profile.make_model()
	g.add_child(ob)
	ob.position=model.position+model.basis.z*.85
	ob.position.y=g.surface(ob.position,model.position.y)+weapon_profile.rest_height()+.035
	ob.rotation.z=PI*.5
	g.drops.append(["sunsteel",ob,0.])
func drop_food(id):
	var p=model.position+model.basis.z*1.1
	p.y=g.surface(p,model.position.y)
	g.pickup("wood_pine" if id=="stick" else id,p)
func store():
	guard=false
	cd=0.
	pending=false
	draw=0.
	g.attack=-1.
func locked():return editor_open or seated or rising
func toggle_bag():
	if seated:
		rising=true
		seated=false
		bag_closing=bag_open
		if bag_open:
			for j in [0,1,4,5,6]:
				g.bag[items[j]]=pouch.amount[j]
				if pouch.amount[j]==0:g.bag.erase(items[j])
			pouch.hide_bag()
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		bag_open=false
		ap.play("StandUp",.15)
	elif not rising:start_seat(true)
func start_seat(open):
	store()
	slide_time=0.
	crouch=false
	seated=true
	bag_open=open
	bag_ground=false
	velocity=Vector3.ZERO
	ap.play("SitDown",.14)
	if open:
		for j in [0,1,4,5,6]:pouch.amount[j]=int(g.bag.get(items[j],0))
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func event(e):
	var pressed=e is InputEventKey and e.pressed and not e.echo
	if editor_open:
		if pressed and e.keycode==KEY_ESCAPE:editor.close_editor()
		return true
	if seated or rising:
		if seated and pressed and e.keycode in [KEY_ESCAPE,KEY_B,KEY_C,KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE]:toggle_bag()
		return true
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT and not e.pressed:guard=false
	if g.panel.visible or w.fly or w.rider.flying or w.water.diving or w.water.swimming:return false
	if pressed:
		if e.keycode==KEY_CTRL and pace>4. and not in_jump and slide_time<=0. and g.attack<0:
			slide_time=.86
			sliding_dir=model.basis.z
			store()
			ap.play("Slide",.1)
			return true
		if e.alt_pressed and e.keycode>=KEY_1 and e.keycode<=KEY_6:
			styles.choose(self,e.keycode)
			return true
		if e.keycode in [KEY_V,KEY_B,KEY_C] and absf(w.dy)<.1 and g.attack<0:
			if e.keycode==KEY_V:
				store()
				editor.open_editor()
			else:start_seat(e.keycode==KEY_B)
			return true
		if e.keycode==KEY_Z:
			cd=0. if cd>0 else 5.
			return true
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT and not e.shift_pressed:
		guard=e.pressed
		return true
	return false
func request_hit():
	if g.attack>=0 or slide_time>0.:return
	pending=true
	cd=5.
func advance_draw(dt):
	if g.stick or not weapon_equipped or slide_time>0.:
		draw=0.
		cd=0.
	else:
		cd=5. if pending or guard or g.attack>=0. else maxf(0.,cd-dt)
		draw=move_toward(draw,1. if cd>0. else 0.,dt/.42)
	if pending and (draw>=1. or not weapon_equipped):
		pending=false
		g.attack=0.
		g.hit=false
		g.combo=(g.combo+1)%3
		ap.play(weapon_profile.swing_clips[g.combo] if weapon_equipped else ("PunchR" if g.combo%2 else "PunchL"),.085)
func ground_motion(axis,dt):
	var target=axis.limit_length()
	var run=w.key(KEY_SHIFT)>0
	crouch=w.key(KEY_CTRL)>0 and not in_jump
	if slide_time>0.:
		slide_time=maxf(0.,slide_time-dt)
		velocity=sliding_dir*6.8*smoothstep(0.,.86,slide_time)
		return velocity
	var speed=(1.34 if crouch else (6.8 if run else 2.14))*g.speed()
	if target.length_squared()>.001:
		var delta=absf(wrapf(atan2(target.x,target.z)-model.rotation.y,-PI,PI))
		speed*=clampf(1.-delta/PI*.82,.18,1.)
	if not in_jump and not guard and not pending and g.attack<0 and not target.is_zero_approx():
		var angle=wrapf(atan2(target.x,target.z)-model.rotation.y,-PI,PI)
		if absf(angle)>.83:
			velocity=velocity.move_toward(Vector3.ZERO,dt*38.)
			if velocity.length()<.23:
				velocity=Vector3.ZERO
				grounded_turn=true
				turn_end=atan2(target.x,target.z) if turn_time<=0 else turn_end
			return velocity
	velocity=velocity.move_toward(target*speed,dt*(22. if not target.is_zero_approx() else 31.))
	return velocity
func orient(dt,delta):
	var aim=guard or pending or g.attack>=0
	var target=model.rotation.y
	if grounded_turn:target=turn_end
	elif aim:target=w.eye.rotation.y+PI
	elif delta.length_squared()>.00001:target=atan2(delta.x,delta.z)
	var change=wrapf(target-model.rotation.y,-PI,PI)
	if pace>.18 or in_jump:
		turn_time=0.
		model.rotation.y+=clampf(change,-dt*8.,dt*8.)
	elif turn_time>0. or absf(change)>.085:
		if turn_time<=0:
			turn_start=model.rotation.y
			turn_end=turn_start+clampf(change,-1.26,1.26)
			turn_leg=sign(change)
		turn_time+=dt
		model.rotation.y=lerpf(turn_start,turn_end,smoothstep(0.,.26,turn_time))
		if turn_time>=.26:turn_time=0.
	grounded_turn=false
func step_feet(sk):
	if turn_time<=0:return
	for side in ["L","R"]:
		var first=(side=="L")== (turn_leg>0.)
		var t=clampf(turn_time/.13-(0. if first else 1.),0.,1.)
		var angle=lerpf(turn_start,turn_end,smoothstep(0.,1.,t))-model.rotation.y
		var foot=Pose.gp(sk,"Foot."+side)
		var rot=Basis(Vector3.UP,angle)
		Pose.ik(sk,"Thigh."+side,"Shin."+side,"Foot."+side,rot*foot.origin+Vector3.UP*.096*sin(PI*t),Vector3(0,0,1))
		Pose.set_basis(sk,"Foot."+side,rot*foot.basis)
static func cloth(root,on):
	var m=root.get_node("Char/Skeleton3D/mesh_0_007")
	# The original body ends at the waist and at both leg openings.
	# Retain all seam rings for the fitted underlayer.
	for i in [1,2,3]:
		var layer=null
		if not on:
			layer=ShaderMaterial.new()
			layer.shader=preload("res://player/Lining.gdshader")
			layer.set_shader_parameter("cloth_color",Color(["453854","332b43","826058"][i-1]))
		if on and m.get_surface_override_material(i)!=null and not (m.get_surface_override_material(i) is ShaderMaterial and m.get_surface_override_material(i).shader==preload("res://player/Lining.gdshader")):
			pass
		else:
			m.set_surface_override_material(i,layer)
	root.get_node("Char/Skeleton3D/Outfit").visible=on
func belt(sk):
	var hips=Pose.gp(sk,"Hips")
	var side=1. if left_handed else -1.
	var anchor=Pose.gp(sk,"Wrap06" if left_handed else "Wrap18").origin
	var dir=Vector3(.1*side,-.17 if crouch or seated or rising else -.66,-.74).normalized()
	var x=Vector3.RIGHT.slide(dir).normalized()
	return sk.global_transform*Transform3D(Basis(x,dir,x.cross(dir)),anchor+Vector3(side*.074,.085,.089))
func outfit_tick(dt,hero,aquatic):
	var sk=hero[2]
	var sword=hero[3]
	var view=model.visible and weapon_equipped and not editor_open
	var parked=bag_ground and (bag_open or bag_closing)
	ground_blade.visible=view and parked
	sheath.visible=view and not parked
	sword.visible=sheath.visible
	sack.visible=parked
	if parked:
		sack.position=model.position+model.basis*Vector3(.31,.01,.56)
		ground_blade.position=model.position+model.basis*Vector3(-.57,weapon_profile.rest_height()+.053,.52)
		ground_blade.basis=model.basis*Basis(Vector3.RIGHT,PI*.5)
	var mount=weapon_profile.attachment()
	if not aquatic and not locked():
		if draw>0. or g.stick:
			var amount=1. if g.stick else smoothstep(0.,.42,draw)
			var raw=Pose.gp(sk,"Hand.R").origin
			var speed=clampf(pace/5.,0.,1.)
			var swing=clampf(raw.z,-.39,.51)
			var target=Vector3(-.303-.028*speed,.966+.012*speed+.12*swing,.097+.17*speed+.49*swing)
			if guard:target=Vector3(-.283,1.176,.364)
			if g.stick:target=Vector3(-.406,1.09,.5)
			var pitch_goal=clampf(-.39+.29*speed+1.19*swing,-.72,.54)
			if guard:pitch_goal=.84
			if g.stick:pitch_goal=-.11
			blade_pitch=lerpf(blade_pitch,pitch_goal,1.-exp(-dt*13.))
			var carry=1. if g.attack<0. else 1.-smoothstep(0.,.21,g.attack)*(1.-smoothstep(1.05,1.25,g.attack))
			var draw_pose=Vector3(-.314,1.03,.134).lerp(Vector3(-.464,1.258,.37),smoothstep(.0,.63,draw))
			if crouch:target.y=Pose.gp(sk,"Hips").origin.y+.06
			if not g.stick:target=draw_pose.lerp(target,smoothstep(.57,1.,draw))
			Pose.ik(sk,"UpperArm.R","Forearm.R","Hand.R",raw.lerp(target,carry*amount),Vector3(-.85,-.37,-.61))
			var blade=Vector3(-.25,sin(blade_pitch),cos(blade_pitch)).normalized()
			var along=(Pose.gp(sk,"Hand.R").origin-Pose.gp(sk,"Forearm.R").origin).normalized()
			var y=Vector3(0,-cos(blade_pitch),sin(blade_pitch)).lerp(along,.37).slide(blade).normalized()
			var hand=Pose.gp(sk,"Hand.R").basis.orthonormalized().slerp(Basis(-blade,y,(-blade).cross(y)),carry*amount)
			balance.share_twist(sk,"R",hand,amount*carry)
			Pose.set_basis(sk,"Hand.R",hand)
			if balance.finger_grip.is_empty():balance.build_finger_grip(sk,sk.find_bone("Hand.R"))
			var grip=Pose.gp(sk,"Hand.R")
			for key in balance.finger_grip:
				var idx=sk.find_bone(key)
				var pose=sk.get_bone_global_pose(idx)
				sk.set_bone_global_pose(idx,pose.interpolate_with(grip*balance.finger_grip[key],amount))
			if left_handed:
				mirror.apply(sk)
				mount=Mirror.mount(sk,weapon_profile)
	var hold=sk.global_transform*Pose.gp(sk,"Hand.L" if left_handed else "Hand.R")*mount
	var dock=belt(sk)
	sheath.global_transform=dock
	var slide=dock
	slide.origin-=dock.basis.y*.419*smoothstep(0.,.56,draw)
	var u=smoothstep(.36,1.,draw)
	sword.global_transform=hold if draw>=1. else (dock if draw<=0. else slide.interpolate_with(hold,u))
	g.rod.global_transform=hold
func locked_tick(dt):
	if editor_open:
		var focus=model.position+Vector3.UP*(1.71 if face_zoom else 1.03)
		var rot=Basis(Vector3.UP,yaw)
		cam.position=focus+rot*Vector3(0,pitch,distance)
		cam.look_at(focus)
		cam.h_offset=.148 if face_zoom else .46
		if not face_zoom and ap.current_animation!="Idle":ap.play("Idle",.15)
		ap.advance(dt)
		return
	ap.speed_scale=.73 if rising else .9
	ap.advance(dt)
	if ap.current_animation in ["SitDown","Seated","Rummage","StandUp"]:
		balance.frame=model.global_transform
		var sk=model.get_node("Char/Skeleton3D")
		if rising:preload("res://player/animation/BagRise.gd").pose(balance,sk,ap.current_animation_position)
		else:preload("res://player/animation/Seat.gd").pose(balance,sk,ap.current_animation,ap.current_animation_position)
	if not ap.is_playing():
		if rising:
			rising=false
			bag_closing=false
			bag_ground=false
			ap.play("Idle",.16)
		else:
			if bag_open and not bag_ground:
				bag_ground=true
				pouch.show_bag()
			ap.play("Rummage" if bag_open else "Seated",.14)
func locomotion(dt,delta):
	var sk=model.get_node("Char/Skeleton3D")
	pace=delta.length()/maxf(dt,.001)
	if last_drop< -3. and absf(w.dy)<.01:land_time=.21
	last_drop=w.dy
	land_time=maxf(0.,land_time-dt)
	in_jump=absf(w.dy)>1.
	if in_jump:
		if airtime==0.:styles.airborne_id=styles.jump_id
		airtime+=dt
	else:airtime=0.
	orient(dt,delta)
	advance_draw(dt)
func animate(dt):
	var sk=model.get_node("Char/Skeleton3D")
	if g.attack<0.:
		var anim="Idle"
		if pace>.18:anim="Walk"
		if pace>=3.55:anim="RunBurst" if styles.run_id==2 else "Run"
		if crouch:anim="Sneak" if pace>.18 else "Crouch"
		if slide_time>0.:anim="Slide"
		if land_time>0.:anim="Land"
		if w.dy>1.:anim="Jump"
		elif w.dy< -2.:anim="Fall"
		if ap.current_animation!=anim:ap.play(anim,.14)
		if anim=="Slide":ap.speed_scale=ap.current_animation_length/.86
		if anim=="Walk":ap.speed_scale=clampf(pace*ap.get_animation(anim).length/1.38,.42,1.72)
		if anim in ["Run","RunBurst"]:ap.speed_scale=clampf(pace/5.9,.76,1.42)
	ap.advance(dt)
	styles.pose(balance,sk,ap.current_animation,dt)
	step_feet(sk)
	if weapon_equipped:g.pose_weapon(sk,w.eye.rotation.x,g.attack)
