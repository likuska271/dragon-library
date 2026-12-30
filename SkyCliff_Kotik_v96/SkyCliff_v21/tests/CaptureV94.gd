extends SceneTree
# v94: плавание — настоящие клипы WaterMotion из Vale v8.
# Клипы установлены у мальчика и девочки, в покое TreadWater,
# при движении Swim, под водой Submerged, падение в глубокую
# воду — Dive вместо Fall, после выхода из воды не Swim и
# наклон модели нулевой (процедурной позы больше нет).
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func shot(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v94")
	root.get_texture().get_image().save_png("/tmp/v94/"+name+".png")
	print("shot ",name)
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=1
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	for i in 25:await physics_frame
	# клипы установлены install-ом до дублирования boy/girl
	for clip in ["Swim","TreadWater","Submerged","Dive"]:
		check(hero.ap.has_animation(clip),"boy clip "+clip)
		check(hero.boy_anims.has(clip) and hero.girl_anims.has(clip),"boy+girl anims "+clip)
	hero.set_gender(1)
	for clip in ["Swim","TreadWater","Submerged","Dive"]:
		check(hero.ap.has_animation(clip),"girl clip "+clip)
	hero.set_gender(0)
	# глубокая вода долины (точка из CaptureV84)
	check(w.vale.ground(198,7)<-1.16,"deep water spot ground=%.2f"%w.vale.ground(198,7))
	# покой на поверхности — TreadWater, модель без наклона -1.12
	hero.global_position=Vector3(198,0.05,7)
	hero.velocity=Vector3.ZERO
	hero.drive=Vector3.ZERO; hero.fast=false
	hero.reset_physics_interpolation()
	for i in 40:await physics_frame
	print("tread pos=",hero.global_position," anim=",hero.ap.current_animation," swim=",hero.swimming)
	check(hero.swimming,"swimming at surface")
	check(hero.ap.current_animation=="TreadWater","tread water anim=%s"%hero.ap.current_animation)
	check(absf(hero.model.rotation.x)<.05,"no procedural tilt rot.x=%.3f"%hero.model.rotation.x)
	check(hero.model.position.y<-1.3,"model sunk to water y=%.2f"%hero.model.position.y)
	# движение в воде — Swim, локомоция не перебивает
	hero.drive=Vector3(0,0,-1)
	var saw_swim:=false
	var saw_locomotion:=false
	for i in 90:
		await physics_frame
		if hero.ap.current_animation=="Swim":saw_swim=true
		if hero.ap.current_animation in ["Walk","Run","RunBurst","Idle"]:saw_locomotion=true
	print("swim pos=",hero.global_position," anim=",hero.ap.current_animation," vel=",hero.velocity)
	check(saw_swim,"swim anim while moving")
	check(not saw_locomotion,"locomotion does not override swim")
	check(hero.ap.current_animation=="Swim","still Swim anim=%s"%hero.ap.current_animation)
	hero.drive=Vector3.ZERO
	# реально под водой — Submerged
	hero.global_position=Vector3(198,-0.6,7)
	hero.velocity=Vector3.ZERO
	var saw_submerged:=false
	for i in 30:
		await physics_frame
		hero.global_position.y=-0.6
		hero.velocity.y=0.0
		if hero.ap.current_animation=="Submerged":saw_submerged=true
	print("submerged anim=",hero.ap.current_animation," y=",hero.global_position.y)
	check(saw_submerged,"submerged anim under water")
	# падение в глубокую воду — Dive, Fall отменён
	hero.global_position=Vector3(198,6.0,7)
	hero.velocity=Vector3(0,-8,0)
	hero.drive=Vector3.ZERO
	hero.reset_physics_interpolation()
	hero.ap.speed_scale=1.0
	hero.ap.play("Fall")
	var saw_dive:=false
	var fall_after_swim:=false
	for i in 200:
		await physics_frame
		if hero.ap.current_animation=="Dive":saw_dive=true
		if hero.swimming and hero.ap.current_animation=="Fall":fall_after_swim=true
	print("dive pos=",hero.global_position," anim=",hero.ap.current_animation)
	check(saw_dive,"dive anim on falling into deep water")
	check(not fall_after_swim,"fall cancelled by dive")
	check(hero.ap.current_animation in ["TreadWater","Swim"],"after dive tread/swim anim=%s"%hero.ap.current_animation)
	# выход из воды — обычная анимация, не Swim, наклон нулевой
	hero.global_position=Vector3(0,w.vale.ground(0,54)+.15,54)
	hero.velocity=Vector3.ZERO
	hero.drive=Vector3.ZERO
	hero.reset_physics_interpolation()
	for i in 50:await physics_frame
	print("exit pos=",hero.global_position," anim=",hero.ap.current_animation," swim=",hero.swimming)
	check(not hero.swimming,"not swimming on land")
	check(hero.ap.current_animation not in ["Swim","TreadWater","Submerged","Dive"],"land anim=%s"%hero.ap.current_animation)
	check(absf(hero.model.rotation.x)<.05,"land tilt zero rot.x=%.3f"%hero.model.rotation.x)
	check(absf(hero.model.position.y)<.05,"land model offset zero y=%.2f"%hero.model.position.y)
	# рендер-кадры плавания крупно: сбоку Swim, спереди-сбоку
	# TreadWater, середина Dive, лицо крупно в Swim
	var cam=w.get_node("Camera")
	hero.global_position=Vector3(198,0.05,7)
	hero.velocity=Vector3.ZERO
	hero.model.rotation.y=0.6
	w.vale.eye.position=hero.global_position+Vector3.UP*1.73
	w.vale.last=Vector2i(999,999); w.vale.refresh()
	for i in 20:await physics_frame
	w.set_process(false); hero.set_process(false)
	w.set_physics_process(false); hero.set_physics_process(false)
	var fwd:=Vector3(sin(hero.model.rotation.y),0,cos(hero.model.rotation.y))
	var side:=Vector3(fwd.z,0,-fwd.x)
	hero.ap.speed_scale=1.0
	hero.ap.play("Swim"); hero.ap.seek(.45,true)
	cam.global_position=hero.global_position+side*4.6+fwd*.6+Vector3(0,1.7,0)
	cam.look_at(hero.global_position+Vector3(0,.85,0))
	await shot("swim-side")
	hero.ap.play("Swim"); hero.ap.seek(1.05,true)
	cam.global_position=hero.global_position+fwd*3.4+side*2.6+Vector3(0,1.9,0)
	cam.look_at(hero.global_position+Vector3(0,.95,0))
	await shot("swim-face")
	hero.ap.play("TreadWater"); hero.ap.seek(.7,true)
	cam.global_position=hero.global_position+fwd*3.8+side*2.4+Vector3(0,1.8,0)
	cam.look_at(hero.global_position+Vector3(0,.95,0))
	await shot("tread-water")
	hero.ap.play("Dive"); hero.ap.seek(.62,true)
	cam.global_position=hero.global_position+side*4.8+Vector3(0,2.0,0)
	cam.look_at(hero.global_position+Vector3(0,.8,0))
	await shot("dive-mid")
	print("FAILURES ",failures)
	quit(failures)
