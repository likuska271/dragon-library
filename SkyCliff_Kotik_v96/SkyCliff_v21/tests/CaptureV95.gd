extends SceneTree
# v95: кролик в покое — стоячая rest-поза (rabbit_idle), ноги под
# телом, дыхание только грудью ±0.8%, тело не раздувается.
# Шаг/скачок/глаза/седло сохранены.
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func _initialize()->void:call_deferred("go")
func go()->void:
	var rabbit=load("res://actors/v83/Creature.gd").new()
	rabbit.kind="rabbit"; rabbit.variant=0
	rabbit.name_text="Большой кролик"
	root.add_child(rabbit)
	await process_frame
	var ap=rabbit.rabbit_ap
	var sk=rabbit.rabbit_sk
	check(ap!=null and ap.has_animation("rabbit_idle"),"rabbit_idle clip exists")
	check(ap.has_animation("horse_Walk") and ap.has_animation("horse_Jump_Canter"),"walk+hop clips kept")
	check(rabbit.rabbit_eyes.size()==2,"glowing eyes 2")
	check(rabbit.rabbit_back!=null,"saddle back point kept")
	# покой: ждём конец бленда в стоячую позу
	rabbit.state="idle"; rabbit.walking=false
	for i in 90:
		rabbit.clock+=1.0/60.0
		rabbit.animate(1.0/60.0,5.0)
		await process_frame
	check(rabbit.rabbit_anim=="idle" and ap.current_animation=="rabbit_idle","idle pose anim=%s"%ap.current_animation)
	var err:=0.0
	for t in ["rearToe.L","rearToe.R","frontToe.L","frontToe.R"]:
		var bi=sk.find_bone(t)
		err+=sk.get_bone_global_pose(bi).origin.distance_to(sk.get_bone_global_rest(bi).origin)
	check(err<.04,"feet under body, toe err vs rest=%.3f"%err)
	# дыхание: тело не масштабируется, грудь ходит совсем чуть-чуть
	var body_min:=9.0; var body_max:=-9.0
	var chest_min:=9.0; var chest_max:=-9.0
	for i in 240:
		rabbit.clock+=1.0/60.0
		rabbit.animate(1.0/60.0,5.0)
		await process_frame
		body_min=minf(body_min,rabbit.body.scale.x); body_max=maxf(body_max,rabbit.body.scale.x)
		var cs:float=sk.get_bone_pose_scale(rabbit.rabbit_chest_bone).x
		chest_min=minf(chest_min,cs); chest_max=maxf(chest_max,cs)
	check(body_max-body_min<.001,"body not inflated, scale range=%.4f"%(body_max-body_min))
	check(chest_max-chest_min>.004 and chest_max-chest_min<.02,"chest breathing subtle range=%.4f"%(chest_max-chest_min))
	# шаг следом: horse_Walk с начала клипа
	rabbit.walking=true; rabbit.state="walk"
	rabbit.animate(.016,5.0)
	check(rabbit.rabbit_anim=="walk" and ap.current_animation=="horse_Walk","walk anim=%s"%ap.current_animation)
	check(ap.current_animation_position<.1,"walk starts at clip start pos=%.3f"%ap.current_animation_position)
	# скачок
	rabbit.walking=false; rabbit.state="hop"; rabbit.leap_t=.3; rabbit.leap_dur=.8
	rabbit.animate(.016,5.0)
	check(rabbit.rabbit_anim=="hop" and ap.current_animation=="horse_Jump_Canter","hop anim=%s"%ap.current_animation)
	# обратно в покой — снова стоячая поза
	rabbit.state="idle"
	for i in 90:
		rabbit.clock+=1.0/60.0
		rabbit.animate(1.0/60.0,5.0)
		await process_frame
	check(ap.current_animation=="rabbit_idle","back to idle pose anim=%s"%ap.current_animation)
	var err2:=0.0
	for t in ["rearToe.L","rearToe.R","frontToe.L","frontToe.R"]:
		var bi=sk.find_bone(t)
		err2+=sk.get_bone_global_pose(bi).origin.distance_to(sk.get_bone_global_rest(bi).origin)
	check(err2<.04,"feet under body again err=%.3f"%err2)
	print("FAILURES ",failures)
	quit(1 if failures>0 else 0)
