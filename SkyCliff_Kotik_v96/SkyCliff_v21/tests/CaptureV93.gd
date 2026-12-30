extends SceneTree
# v93: кролик откачен на v89 (лёгкая модель, родной риг, голубые
# глаза), шаг следом, покой=дыхание, шаг с начала клипа.
# База — проверки v92:
# NPC разбросаны по местам и не сходятся в кучу, курочкам ножки
# шагают, кабан не картонный (ноги рысью/галопом), скачки сглажены.
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func shot(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v93")
	root.get_texture().get_image().save_png("/tmp/v93/"+name+".png")
	print("shot ",name)
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=1
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	Engine.time_scale=4.0
	for i in 25:await physics_frame
	var life=w.life
	# зайцев на карте нет
	var rabbits:=0
	for c in life.creatures:
		if c.kind=="rabbit":rabbits+=1
	check(rabbits==0,"no rabbits on map n=%d"%rabbits)
	check(int(life.counts.get("rabbit",-1))==0,"rabbit count 0")
	# NPC: 14, разбросаны, на земле, маленький радиус прогулки
	var npcs:Array=[]
	for c in life.creatures:
		if c.kind=="npc":npcs.append(c)
	check(npcs.size()==14,"npc 14 n=%d"%npcs.size())
	var min_pair:=999.0
	var on_ground:=0
	for i in range(npcs.size()):
		var a=npcs[i]
		if a.global_position.y>0.5 and a.global_position.y<60.0:on_ground+=1
		check(a.wander_radius<=3.0,"npc %s wander_radius %.1f"%[a.name_text,a.wander_radius])
		for j in range(i+1,npcs.size()):
			var b=npcs[j]
			var d:float=Vector2(a.global_position.x-b.global_position.x,a.global_position.z-b.global_position.z).length()
			if d<min_pair:min_pair=d
	check(on_ground==14,"npc on ground n=%d"%on_ground)
	check(min_pair>8.0,"npc scattered min_pair=%.1f"%min_pair)
	# курочки: ножки отделены и шагают в противофазе
	var chickens:Array=[]
	for c in life.creatures:
		if c.kind=="chicken":chickens.append(c)
	check(chickens.size()==6,"chickens 6 n=%d"%chickens.size())
	var ch=chickens[0]
	check(ch.legs.size()==2,"chicken legs 2 n=%d"%ch.legs.size())
	hero.global_position=ch.global_position+Vector3(6,0,0)
	hero.global_position.y=w.vale.ground(hero.global_position.x,hero.global_position.z)+.15
	ch.state="wander"; ch.wait=99.0
	var leg_min:=[9.0,9.0]; var leg_max:=[-9.0,-9.0]
	for i in 90:
		await physics_frame
		ch.state="wander"; ch.wait=99.0
		for li in 2:
			var r:float=ch.legs[li].rotation.x
			leg_min[li]=minf(leg_min[li],r); leg_max[li]=maxf(leg_max[li],r)
	check(leg_max[0]-leg_min[0]>.7,"chicken leg0 steps range=%.2f"%(leg_max[0]-leg_min[0]))
	check(leg_max[1]-leg_min[1]>.7,"chicken leg1 steps range=%.2f"%(leg_max[1]-leg_min[1]))
	# кабан: 4 ноги с мешами, рысь и галоп
	var boars:Array=[]
	for f in w.forest.foes:
		if f.get("feet")!=null and f.get("charge_dir")!=null:boars.append(f)
	check(boars.size()>=6,"boars n=%d"%boars.size())
	var boar=boars[0]
	check(boar.feet.size()==4,"boar feet 4")
	var feet_meshes:=0
	for foot in boar.feet:
		feet_meshes+=foot.find_children("*","MeshInstance3D",true,false).size()
	check(feet_meshes>=4,"boar leg meshes n=%d"%feet_meshes)
	hero.global_position=boar.global_position+Vector3(30,0,0)
	hero.global_position.y=w.vale.ground(hero.global_position.x,hero.global_position.z)+.15
	boar.state="chase"; boar.speed=3.0
	var trot_range:=0.0
	var prev:float=boar.feet[0].rotation.x
	for i in 60:
		await physics_frame
		boar.state="chase"; boar.speed=3.0
		trot_range=maxf(trot_range,absf(boar.feet[0].rotation.x-prev))
		prev=boar.feet[0].rotation.x
	check(absf(boar.feet[0].rotation.x)+absf(boar.feet[2].rotation.x)>.05 or trot_range>.01,"boar legs trot move")
	# v92: глаза кабана на морде, не в ушах (было (±.19,.72,.62) — в ушах)
	check(boar.eyes.size()==2,"boar glowing eyes 2 n=%d"%boar.eyes.size())
	for eye in boar.eyes:
		var ep:Vector3=eye.position
		check(absf(absf(ep.x)-.12)<.01 and ep.y<.66 and ep.z>.70,"boar eye on face pos=%s"%str(ep))
	# тяжёлый кролик из сумки: модель, анимации, глаза, скачки сглажены
	var bag=w.bag_ui
	check(bag.amount[7]>=1,"bag rabbit x%d"%bag.amount[7])
	hero.global_position=Vector3(0,w.vale.ground(0,54)+.15,54)
	for i in 10:await physics_frame
	bag.use_rabbit()
	var pet=life.nearest_rabbit(9.0,true)
	check(pet!=null,"bag rabbit released")
	if pet:
		check(pet.rabbit_ap!=null and pet.rabbit_ap.has_animation("horse_Jump_Canter"),"light rabbit jump anim")
		var tris:=0
		for mi in pet.body.find_children("*","MeshInstance3D",true,false):
			if mi.mesh:
				for si in mi.mesh.get_surface_count():
					var arr=mi.mesh.surface_get_arrays(si)
					tris+=(arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size())/3
		check(tris>10000 and tris<30000,"light rabbit tris=%d"%tris)
		check(pet.rabbit_eyes.size()==2,"rabbit glowing eyes 2")
		# сквозь кролика не ходим: герой внутри круга выталкивается
		hero.global_position=pet.global_position+Vector3(.3,0,0)
		hero.collide_monsters()
		var push_d:float=Vector2(hero.global_position.x-pet.global_position.x,hero.global_position.z-pet.global_position.z).length()
		check(push_d>1.7,"hero pushed out of rabbit d=%.2f"%push_d)
		# H оставаться: кролик не идёт следом
		check(life.toggle_rabbit_stay() and pet.stay,"rabbit stay on")
		var stay_pos:Vector3=pet.global_position
		hero.global_position=pet.global_position+Vector3(25,0,0)
		hero.global_position.y=w.vale.ground(hero.global_position.x,hero.global_position.z)+.15
		for i in 90:await physics_frame
		check(pet.global_position.distance_to(stay_pos)<.6,"rabbit stays put d=%.2f"%pet.global_position.distance_to(stay_pos))
		check(life.toggle_rabbit_stay() and not pet.stay,"rabbit stay off")
		# v93: покой — только дыхание: клип шага стоит на начальном
		# кадре (speed 0), бока ходят от дыхания
		hero.global_position=pet.global_position+Vector3(2.5,0,0)
		hero.global_position.y=w.vale.ground(hero.global_position.x,hero.global_position.z)+.15
		var scale_min:=9.0; var scale_max:=-9.0
		for i in 120:
			await physics_frame
			scale_min=minf(scale_min,pet.body.scale.x); scale_max=maxf(scale_max,pet.body.scale.x)
		check(pet.rabbit_anim=="idle","rabbit idle breathing anim=%s"%pet.rabbit_anim)
		check(pet.rabbit_ap.speed_scale==0.0,"idle clip paused speed=%.2f"%pet.rabbit_ap.speed_scale)
		check(pet.rabbit_ap.current_animation_position<.05,"idle at clip start pos=%.3f"%pet.rabbit_ap.current_animation_position)
		check(scale_max-scale_min>.015,"breathing scale range=%.3f"%(scale_max-scale_min))
		# v93: шаг следом на средней дистанции — идёт шагом с начала
		# анимации шага, не скачет
		hero.global_position=pet.global_position+Vector3(7,0,0)
		hero.global_position.y=w.vale.ground(hero.global_position.x,hero.global_position.z)+.15
		var follow_start:Vector3=pet.global_position
		var saw_walk:=false; var walk_start_pos:=-1.0; var follow_max_y:=0.0
		for i in 90:
			await physics_frame
			if pet.rabbit_anim=="walk" and not saw_walk:
				saw_walk=true; walk_start_pos=pet.rabbit_ap.current_animation_position
			follow_max_y=maxf(follow_max_y,pet.global_position.y-w.vale.ground(pet.global_position.x,pet.global_position.z))
		check(saw_walk,"rabbit follow step anim walk")
		check(walk_start_pos>=0.0 and walk_start_pos<.35,"step starts at clip beginning pos=%.3f"%walk_start_pos)
		check(pet.global_position.distance_to(follow_start)>1.0,"rabbit walked after hero dist=%.2f"%pet.global_position.distance_to(follow_start))
		check(follow_max_y<.8,"follow step no hops max_y=%.2f"%follow_max_y)
		hero.global_position=pet.global_position+Vector3(3,0,0)
		hero.global_position.y=w.vale.ground(hero.global_position.x,hero.global_position.z)+.15
		for i in 10:await physics_frame
		check(life.try_ride_rabbit(),"mount light rabbit")
		Engine.time_scale=1.0
		for i in 60:await physics_frame
		# v92: посадка немножко назад (z=1.18, до v90), не вперёд 1.36
		var seat_local:Vector3=pet.global_transform.affine_inverse()*pet.back_point()
		print("seat local ",seat_local)
		check(seat_local.z>.75 and seat_local.z<1.32,"seat back z=%.2f"%seat_local.z)
		# ходьба без Shift: идёт шагом, не скачет
		hero.drive=Vector3(0,0,-1); hero.fast=false
		var walk_start:Vector3=pet.global_position
		var walk_max_y:=0.0
		for i in 180:
			await physics_frame
			walk_max_y=maxf(walk_max_y,pet.global_position.y-w.vale.ground(pet.global_position.x,pet.global_position.z))
		var walked:float=pet.global_position.distance_to(walk_start)
		check(walked>3.0 and walked<10.0,"rabbit walks dist=%.2f"%walked)
		check(walk_max_y<.8,"rabbit walk no hops max_y=%.2f"%walk_max_y)
		# Shift — скакать
		hero.fast=true
		var start:Vector3=pet.global_position
		var max_step:=0.0
		var last:Vector3=pet.global_position
		for i in 240:
			await physics_frame
			max_step=maxf(max_step,pet.global_position.distance_to(last))
			last=pet.global_position
		var rode:float=pet.global_position.distance_to(start)
		check(rode>9.0,"ridden hops dist=%.2f"%rode)
		check(max_step<1.2,"hops smooth max_step=%.2f"%max_step)
		hero.drive=Vector3.ZERO; hero.fast=false
		check(life.try_ride_rabbit(),"dismount")
	# v92: скольжение по склону до низа с рулением (не таймер 1.29 c)
	Engine.time_scale=1.0
	var best_slope:=Vector3.ZERO; var best_grad:=Vector2.ZERO; var best_score:=0.0
	for gx in range(-260,261,8):
		for gz in range(-160,261,8):
			var gy0:float=w.vale.ground(gx,gz)
			if gy0<0.5:continue
			var grad:=Vector2(w.vale.ground(gx+3,gz)-w.vale.ground(gx-3,gz),w.vale.ground(gx,gz+3)-w.vale.ground(gx,gz-3))/6.0
			var gl:float=grad.length()
			if gl>.34 and gl<.58 and Vector2(gx,gz).length()<240.0 and gl>best_score:
				# склон должен продолжаться вниз ещё метров 25
				var dn:Vector2=-grad.normalized()
				if w.vale.ground(gx+dn.x*25.0,gz+dn.y*25.0)<gy0-6.0:
					best_score=gl; best_slope=Vector3(gx,gy0,gz); best_grad=grad
	print("slope at ",best_slope," grad ",best_grad)
	check(best_score>.34,"slope found grad=%.2f"%best_score)
	if best_score>.34:
		var dn2:Vector2=-best_grad.normalized()
		var downhill:=Vector3(dn2.x,0,dn2.y)
		hero.global_position=best_slope+Vector3.UP*.25
		hero.velocity=Vector3.ZERO
		hero.drive=Vector3.ZERO; hero.fast=false
		hero.reset_physics_interpolation()
		for i in 25:await physics_frame
		print("slope settle pos=",hero.global_position," on_floor=",hero.is_on_floor()," normal=",hero.slope_normal())
		hero.drive=downhill
		hero.velocity=downhill*5.0
		hero.begin_slide()
		var slide_start:Vector3=hero.global_position
		var slide_time:=0.0; var max_glide:=0.0
		for i in 300:
			await physics_frame
			hero.drive=downhill
			if hero.sliding:
				slide_time+=1.0/60.0
				max_glide=maxf(max_glide,hero.glide)
		var travelled:float=Vector2(hero.global_position.x-slide_start.x,hero.global_position.z-slide_start.z).length()
		var dropped:float=slide_start.y-hero.global_position.y
		print("slope slide time=%.2f travelled=%.1f dropped=%.1f max_glide=%.1f sliding=%s"%[slide_time,travelled,dropped,max_glide,str(hero.sliding)])
		check(slide_time>1.6,"slope slide lasts %.2fs"%slide_time)
		check(travelled>10.0,"slope slide travelled %.1fm"%travelled)
		check(dropped>3.0,"slope slide dropped %.1fm"%dropped)
		check(max_glide>5.5,"slope slide keeps speed glide=%.1f"%max_glide)
		if hero.sliding:hero.end_slide(false)
	# v92: скольжение по ветке исполина до низа
	var seg=null; var seg_score:=0.0; var seg_dir:=Vector3.ZERO; var seg_start:=Vector3.ZERO
	for cell in w.vale.grove.segments:
		for item in w.vale.grove.segments[cell]:
			var ab:Vector2=item[1]
			var dh:float=absf(float(item[3])-float(item[2]))
			if ab.length()<2.0 or dh<.7 or maxf(float(item[2]),float(item[3]))<45.0 or maxf(float(item[2]),float(item[3]))>72.0:continue
			var top_first:bool=float(item[2])>float(item[3])
			var dir2:Vector2=ab.normalized()*(1.0 if top_first else -1.0)
			var start2:Vector2=item[0]+ab*(.1 if top_first else .9)
			var gy0:float=w.vale.ground(start2.x,start2.y)
			var sup0:float=w.vale.grove.support(start2.x,start2.y,999.0,gy0)
			if sup0<gy0+8.0:continue
			var seg_top:float=lerpf(float(item[2]),float(item[3]),.1 if top_first else .9)+lerpf(float(item[4]),float(item[5]),.1 if top_first else .9)
			if absf(sup0-seg_top)>1.6:continue # support от чужой ветки сверху
			var e2:=0.7
			var ggx:float=(w.vale.grove.support(start2.x+e2,start2.y,sup0+2.0,gy0)-w.vale.grove.support(start2.x-e2,start2.y,sup0+2.0,gy0))/(2.0*e2)
			var ggz:float=(w.vale.grove.support(start2.x,start2.y+e2,sup0+2.0,gy0)-w.vale.grove.support(start2.x,start2.y-e2,sup0+2.0,gy0))/(2.0*e2)
			var tilt:float=Vector2(ggx,ggz).length()
			if tilt<.16 or tilt>.7:continue
			# ветка должна продолжать спускаться ещё ~18 м (к провису)
			var ahead2:Vector2=start2+dir2*18.0
			var gy_ahead:float=w.vale.ground(ahead2.x,ahead2.y)
			var sup_ahead:float=w.vale.grove.support(ahead2.x,ahead2.y,999.0,gy_ahead)
			var drop_ahead:float=sup0-sup_ahead
			var cont:=true
			for dist_a in [6.0,12.0]:
				var pa:Vector2=start2+dir2*dist_a
				var gya:float=w.vale.ground(pa.x,pa.y)
				if w.vale.grove.support(pa.x,pa.y,999.0,gya)<gya+8.0:cont=false
			if cont and sup_ahead>gy_ahead+8.0 and drop_ahead>2.5 and drop_ahead<14.0 and drop_ahead>seg_score:
				seg_score=drop_ahead; seg=item
				seg_dir=Vector3(dir2.x,0,dir2.y)
				seg_start=Vector3(start2.x,sup0,start2.y)
	print("branch seg ",seg)
	check(seg!=null,"branch segment found dh=%.1f"%seg_score)
	if seg!=null:
		var bdir:Vector3=seg_dir
		hero.global_position=seg_start+Vector3.UP*.1
		hero.velocity=Vector3.ZERO
		hero.drive=Vector3.ZERO; hero.fast=false
		hero.reset_physics_interpolation()
		for i in 15:await physics_frame
		print("branch start pos=",hero.global_position," on_branch=",hero.on_branch," normal=",hero.support_normal)
		hero.drive=bdir
		hero.velocity=bdir*4.5
		hero.begin_slide()
		var bstart:Vector3=hero.global_position
		var btime:=0.0; var bmax_glide:=0.0
		for i in 170: # до дна провиса ветки, дальше она идёт вверх к дереву
			await physics_frame
			# руление как игрок: вдоль оси ближайшей ветки + возврат к её оси
			var hp2:=Vector2(hero.global_position.x,hero.global_position.z)
			var best_seg=null; var best_d:=1e9
			for cx in range(-1,2):
				for cz in range(-1,2):
					var cell2:=Vector2i(floori(hp2.x/12.0)+cx,floori(hp2.y/12.0)+cz)
					for item2 in w.vale.grove.segments.get(cell2,[]):
						var ab3:Vector2=item2[1]
						var tt:float=clampf((hp2-item2[0]).dot(ab3)/ab3.length_squared(),0.0,1.0)
						var dd:float=hp2.distance_to(item2[0]+ab3*tt)
						var top3:float=lerpf(float(item2[2]),float(item2[3]),tt)+lerpf(float(item2[4]),float(item2[5]),tt)
						if dd<best_d and absf(top3-hero.global_position.y)<4.0:
							best_d=dd; best_seg=[item2,tt]
			if best_seg!=null:
				var it3=best_seg[0]; var tt3:float=best_seg[1]
				var axis2:Vector2=it3[1].normalized()
				if float(it3[3])>float(it3[2]):axis2=-axis2 # ось вниз по ветке
				var center2:Vector2=it3[0]+it3[1]*tt3
				var steer2:Vector2=(axis2+(center2-hp2)*.35).normalized()
				hero.drive=Vector3(steer2.x,0,steer2.y)
			else:
				hero.drive=bdir
			if hero.sliding:
				btime+=1.0/60.0
				bmax_glide=maxf(bmax_glide,hero.glide)
		var btravel:float=Vector2(hero.global_position.x-bstart.x,hero.global_position.z-bstart.z).length()
		var bdrop:float=bstart.y-hero.global_position.y
		print("branch slide time=%.2f travelled=%.1f dropped=%.1f max_glide=%.1f end=%s sliding=%s"%[btime,btravel,bdrop,bmax_glide,str(hero.global_position),str(hero.sliding)])
		check(btime>1.5,"branch slide lasts %.2fs"%btime)
		check(btravel>10.0,"branch slide travelled %.1fm"%btravel)
		check(bdrop>2.5 and bdrop<14.0,"branch slide dropped %.1fm"%bdrop)
		if hero.sliding:hero.end_slide(false)
	# ветка — пол: можно прыгать (регрессия v90)
	hero.on_branch=true
	hero.velocity=Vector3.ZERO
	hero.jump_buf=.2
	var branch_y:float=hero.global_position.y
	var jumped:=false
	for i in 40:
		await physics_frame
		hero.on_branch=true
		if hero.velocity.y>3.0 or hero.global_position.y>branch_y+.4:jumped=true
	check(jumped,"jump from branch")
	hero.on_branch=false
	# рендеры: деревня без зайцев/NPC по местам, курочка, кабан
	var cam=w.get_node("Camera")
	w.set_process(false); hero.set_process(false)
	hero.global_position=Vector3(0,w.vale.ground(0,54)+.15,54)
	cam.global_position=Vector3(-6,w.vale.ground(-6,44)+7.0,42)
	cam.look_at(Vector3(16,w.vale.ground(16,68)+2.0,68))
	await shot("village-no-rabbits")
	hero.global_position=ch.global_position+Vector3(3,0,3)
	cam.global_position=ch.global_position+Vector3(2.2,1.4,2.6)
	cam.look_at(ch.global_position+Vector3.UP*.35)
	await shot("chicken-legs")
	cam.global_position=boar.global_position+Vector3(3.4,1.8,3.4)
	cam.look_at(boar.global_position+Vector3.UP*.6)
	await shot("boar-legs")
	print("FAILURES ",failures)
	quit(failures)
