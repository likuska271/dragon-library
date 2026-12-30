extends CharacterBody3D
const Profile=preload("res://weapons/WeaponProfile.gd")
@export var weapon_profile:Profile=preload("res://weapons/sunsteel/Sunsteel.tres")
const WALK_SPEED=2.14
const WALK_CYCLE_DISTANCE=1.38
const UP=Vector3.UP
const SPAWN=Vector3(3.97,.18,16) # тропа горного леса, лицом к арке
var spawn_override=Vector3.INF # v82: спавн на карте Vale задаёт ValeGame
@onready var model=$Boy
@onready var ap:AnimationPlayer=$Boy/AnimationPlayer
@onready var cam:Camera3D=$"../Camera"
var eyes=null
var sliding=false
var crouched=false
var duck_last=false
var force_duck=false
var slide_t=0.
var slide_dir=Vector3.ZERO
var glide=0.
var slide_start_speed=0.
var slide_vel=Vector3.ZERO # v92: вектор скольжения по плоскости склона/ветки
var support_normal=Vector3.UP # v92: нормаль ветки (ValeGame считает по support)
var slope_sliding=false # v92: скользим по склону/ветке — до самого низа
var slide_air_t=0.
var camera_drop=0.
var stand_shape:CapsuleShape3D
var stage=0
var climbing=false
var timer=0.0
var hang=Vector3.ZERO
var finish=Vector3.ZERO
var start=Vector3.ZERO
var facing=Vector3.FORWARD
var yaw=0.0
var pitch=.042
var distance=5.6
var focus=Vector3(0,1.66,2)
var cam_dist=5.6
var jump_buf=0.0
var grace=0.0
var in_jump=false
var reaction=0.0
var cooldown=0.0
var land=0.0
var blink=2.3
var last_motion=0.0
var override_input=false
var drive=Vector3.ZERO
var fast=false
var climb_track
var path_clip:Animation
var start_time=0.
var footsteps=preload("res://audio/Footsteps.gd").new()
var sound=AudioStreamPlayer.new()
var wind=AudioStreamPlayer.new()
var step_time=0.
var sound_on=true
var bounce=0.0
const STEP=preload("res://audio/Step.wav")
const THUD=preload("res://audio/Thud.wav")
var elapsed=0.0
var impacts=0
var steps=0.0
var run_power=0.0
var run_mix=0.0
var momentum=0.0
var braking=0.0
var was_sprint=false
var weapon_taken=false
var swimming=false # v94: в воде долины, клипы WaterMotion из Vale v8
var over_water=false # v84: под героем глубокая вода — ныряние
var dive_t=0.0 # v94: остаток клипа Dive при падении в глубокую воду
var dive_done=false # v94: нырок уже сыгран в этом заходе в воду
var kick_t=-1.0 # v85: пинок трупа (F/J), 0..1 за 0.74 c
var rabbit_ride=null # v87: кролик, на котором сидим
var on_branch=false # v90: стоим на ветке (support) — это пол: можно прыгать, не бежит нонстоп
var rabbit_mount_t=-1.0 # v87: запрыгивание в седло 0..1
var kick_struck=false
var trail=preload("res://weapons/WeaponTrail.gd").new() # световой след клинка Клода
const Mirror=preload("res://player/animation/Handedness.gd")
var left_handed=false
func mirrored():
 return left_handed and (weapon_equipped or (pickup_phase in [1,2] and pickup_food.is_empty() and not weapon_taken))
func hand_sign():
 return -1. if mirrored() else 1.
func choose_hand(left):
 if left_handed==left:return
 left_handed=left
 var sk=$Boy/Char/Skeleton3D
 grip_mount=Mirror.mount(sk,weapon_profile) if left else weapon_profile.attachment()
 attach_weapon()
 held_weapon.reset_physics_interpolation()
 balance.reset_contact()
 trail.points.clear()
 transfer_weapon()
 ground_weapon.reset_physics_interpolation()
var weapon_equipped=false
var sheathed=true # меч в ножнах, не всегда в руке (v59)
var draw_t=0.0 # 0 в ножнах .. 1 в руке
var combat_cd=0.0 # после боя КД, потом меч обратно в ножны
var pending_attack=false
var scabbard:Node3D
var foot_ao:Array=[] # AO contact shadow под стопами
var scabbard_sword:Node3D
var held_weapon:Node3D
var sitting=false
var bag_open=false
var editor_open=false
var chat_open=false
var gender=0 # 0 мальчик, 1 девочка
var face_zoom=false
var crafting=false
var craft_phase=0.0
var craft_fade=0.0 # 1->0 плавный переход крафт -> сидение C
var craft_drill
var craft_tip=Vector3.ZERO
var craft_hand_l=Vector3.ZERO
var craft_hand_r=Vector3.ZERO
var craft_weapon_ground=false
var dead=false
var death_t=0.0
var death_fx
const DEATH_FALL=1.60 # падение на колени и мягкий перекат на бок
const DEATH_COUNT=5.0 # счётчик: свечение и исчезновение
var boy_anims={}
var girl_anims={}
var hair_sway=Vector3.ZERO
var hair_vel=Vector3.ZERO
var hair_tip=Vector3.ZERO
var hair_tip_vel=Vector3.ZERO
var hair_turn=0.0
var hair_turn_vel=0.0
var hair_prev_yaw=0.0
var cloth_sway=Vector3.ZERO
var cloth_vel=Vector3.ZERO
var bag_phase=0.0
var action_t=0.0
var action_next=""
var melee=preload("res://weapons/Melee.gd").new()
var takeoff=0.
var compression=0.
var hit_power=1.0
var pickup_pending=-1.0
var pickup_phase=0
var approach=false
var pickup_turn=0.
var pickup_target=Vector3.ZERO
var pickup_weapon:Node3D
var action_speed=1.0
func build_speed(running,dt):
 if running:
  steps+=dt*2.*1.04/.583333
 else:steps=0.
 run_power=move_toward(run_power,1. if steps>=3. else 0.,dt/(.69 if running else .34))
 run_mix=smoothstep(0.,1.,run_power)
 balance.burst=run_mix
 if ap.current_animation in ["Run","RunBurst"]:ap.speed_scale=1.+run_mix*.18
 elif not climbing and action_t<=0:ap.speed_scale=1.

var styles=preload("res://player/animation/MotionStyles.gd").new()
var balance=preload("res://player/animation/Balance.gd").new()
const SWORD=preload("res://weapons/sunsteel/SwordAttack.gd")
const PICKUP=preload("res://player/animation/Pickup.gd")
const RUNCLIP=preload("res://player/animation/RunClip.gd")
var attack_t=0.0
var lean_velocity=0.0
var assist={}
var assist_t=0.
var assist_count=0
var thrust=0.0
var foot_wall=false
var last_plant=false
var thrust_index=0
func bank(speed,omega,dt):
 var goal=clamp(-omega*.038,-.135,.135)*smoothstep(2.85,4.7,speed)
 lean_velocity+=(goal-balance.angle)*240.*dt-lean_velocity*23.*dt
 balance.angle=clamp(balance.angle+lean_velocity*dt,-.14,.14)
func _ready():
 # v90 физика склона при ходьбе: не скользим вниз, скорость по склону
 # постоянная, снап вниз длиннее — ноги держатся за рельеф.
 # v92: а вот подкат (Ctrl) по склону/веткам — наоборот, настоящее
 # скольжение до самого низа (на время подката эти флаги выключаем)
 floor_stop_on_slope=true
 floor_constant_speed=true
 floor_snap_length=.38
 floor_max_angle=deg_to_rad(52.0)
 styles.setup(self)
 weapon_profile=weapon_profile.duplicate()
 if weapon_profile.mesh==null:weapon_profile.mesh=preload("res://weapons/sunsteel/Sunsteel.res") # v44: при загрузке сцены меш профиля терялся, мечи были невидимы
 weapon_profile.measure()
 $Capsule.shape=$Capsule.shape.duplicate()
 stand_shape=$Capsule.shape.duplicate()
 $Boy/Char/Skeleton3D.add_child(balance)
 cam.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 RUNCLIP.merge(ap,$Boy/Char/Skeleton3D)
 # v70: Sprint_loop убран, бег прежний (Run/RunBurst как до v69)
 for name in ["RockIdle","Idle","Walk","Run","RunBurst","Fall","Crouch","Sneak"]:
  ap.get_animation(name).loop_mode=Animation.LOOP_LINEAR
 for clip_name in ["Slide","SlideRight"]:
  soften_slide(ap.get_animation(clip_name))
 var jump=ap.get_animation("Jump")
 var climb=ap.get_animation("ClimbUp")
 var id=jump.find_track("Char/Skeleton3D:Hips",Animation.TYPE_POSITION_3D)
 for i in jump.track_get_key_count(id):
  var v=jump.track_get_key_value(id,i)
  v.y=.889
  jump.track_set_key_value(id,i,v)
 climb_track=climb.find_track("Char/Skeleton3D:Hips",Animation.TYPE_POSITION_3D)
 path_clip=climb.duplicate()
 for j in climb.track_get_key_count(climb_track):
  climb.track_set_key_value(climb_track,j,Vector3(0,.89,0))
 add_child(wind)
 wind.stream=preload("res://audio/Wind.wav")
 wind.volume_db=-6
 wind.finished.connect(wind.play)
 if DisplayServer.get_name()!="headless":wind.play()
 add_child(sound)
 add_child(footsteps)
 var brace=ap.get_animation("Land").duplicate()
 var pose=JSON.parse_string(FileAccess.get_file_as_string("res://player/animation/brace.json"))
 for key in pose:
  var path=NodePath("Char/Skeleton3D:"+key)
  var old=brace.find_track(path,Animation.TYPE_ROTATION_3D)
  if old>=0:brace.remove_track(old)
  var track=brace.add_track(Animation.TYPE_ROTATION_3D)
  brace.track_set_path(track,path)
  for j in 16:
   var a=pose[key][j]
   brace.rotation_track_insert_key(track,brace.length*j/15.0,Quaternion(a[0],a[1],a[2],a[3]).normalized())
 ap.get_animation_library("").add_animation("Brace",brace)
 ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
 for move in SWORD.SWINGS:
  ap.get_animation_library("").add_animation(move,SWORD.build(ap,$Boy/Char/Skeleton3D,SWORD.SWINGS[move]))
 $Boy/Char/Skeleton3D.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
 eyes=$Boy/Char/Skeleton3D/Starlight_008
 ap.get_animation_library("").add_animation(PICKUP.NAME,PICKUP.build(ap,$Boy/Char/Skeleton3D))
 balance.actor=self
 # v94: настоящие клипы плавания из Vale v8 (WaterMotion лежал в
 # player/animation с v86, но install никто не вызывал — плавание
 # было процедурной позой). Ставим ДО дублирования boy/girl ниже,
 # чтобы Swim/TreadWater/Submerged/Dive были у обоих героев.
 preload("res://player/animation/WaterMotion.gd").install(ap,$Boy/Char/Skeleton3D,ap.get_animation_library(""))
 # Отдельный дублированный набор анимаций девочки: её позы и
 # будущие анимации правятся отдельно, мальчик не трогается.
 var lib=ap.get_animation_library("")
 for anim_name in lib.get_animation_list():
  boy_anims[anim_name]=lib.get_animation(anim_name)
  girl_anims[anim_name]=lib.get_animation(anim_name).duplicate()
 ap.play("Idle")
 build_held_weapon()
 build_foot_ao()
 add_child(trail)
 trail.climber=self
 var bag_ui=get_parent().get_node_or_null("BagUI")
 if bag_ui:bag_ui.climber=self
 camera_update(1)
var ledge_rest=preload("res://weapons/LedgeRest.gd").new()
var grip_mount=Transform3D.IDENTITY
func scabbard_transform():
 var sk=$Boy/Char/Skeleton3D
 var hips=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hips"))
 var side=1.0 if left_handed else -1.0
 # меч заткнут за верёвку пояса: крепление — кость Wrap на боку
 # (Wrap06 слева / Wrap18 справа, кольцо верёвки вокруг талии у всех)
 var wrap_bone="Wrap18" if side>0 else "Wrap06"
 var wi=sk.find_bone(wrap_bone)
 var rope_pos=hips.origin+hips.basis*Vector3(side*.205,.093,.004)
 if wi>=0:rope_pos=(sk.global_transform*sk.get_bone_global_pose(wi)).origin
 var basis=hips.basis*Basis(Vector3.RIGHT,deg_to_rad(148.)) # клинок вниз-назад вдоль бедра, рукоять над верёвкой
 var origin=rope_pos+hips.basis*Vector3(side*.030,-.020,.012)
 return Transform3D(basis,origin)
func attach_weapon():
 var sk=$Boy/Char/Skeleton3D
 var gripped=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hand.L" if left_handed else "Hand.R"))*grip_mount
 if scabbard:scabbard.global_transform=scabbard_transform()
 if draw_t>=1.0:
  held_weapon.global_transform=gripped # в бою меч в руке, в том числе на подъёме
 elif draw_t>0.0:
  var u=smoothstep(0.,1.,draw_t)
  var from=scabbard_transform()
  var mid=from.interpolate_with(gripped,u)
  mid.origin+=UP*sin(PI*u)*.16 # дуга доставания из ножен
  held_weapon.global_transform=mid
func build_held_weapon():
 held_weapon=weapon_profile.make_model()
 held_weapon.top_level=true
 held_weapon.visible=false
 $Boy/Char/Skeleton3D.add_child(held_weapon)
 grip_mount=weapon_profile.attachment()
 $Boy/Char/Skeleton3D.skeleton_updated.connect(attach_weapon)
 $Boy/Char/Skeleton3D.skeleton_updated.connect(func():
  if attack_t>0:melee.sample(self,$Boy/Char/Skeleton3D))
 # меч просто заткнут за верёвку пояса, без ножен: настоящий меч,
 # рукоять над верёвкой, клинок вдоль бедра; маленькая обмотка у гарды
 scabbard=Node3D.new();scabbard.top_level=true;scabbard.visible=false
 $Boy/Char/Skeleton3D.add_child(scabbard)
 scabbard_sword=weapon_profile.make_model();scabbard.add_child(scabbard_sword)
 var lmat=StandardMaterial3D.new();lmat.albedo_color=Color("8a5a34");lmat.roughness=.75
 for wy in [.015,.045]:
  var wrap=MeshInstance3D.new();var wt=TorusMesh.new()
  wt.inner_radius=.030;wt.outer_radius=.041;wt.rings=16;wt.ring_segments=7;wrap.mesh=wt
  wrap.material_override=lmat;wrap.rotation.x=PI/2;wrap.scale=Vector3(1,1,.62)
  wrap.position.y=wy;scabbard.add_child(wrap)
 var knot=MeshInstance3D.new();var km=SphereMesh.new();km.radius=.018;km.height=.036
 km.radial_segments=12;km.rings=7;knot.mesh=km;knot.material_override=lmat
 knot.scale=Vector3(1.25,.85,.9);knot.position=Vector3(.038,.03,0);scabbard.add_child(knot)
 ground_weapon=weapon_profile.make_model()
 ground_weapon.visible=false
 model.add_child(ground_weapon)
 ground_weapon.position=Vector3(-.44-weapon_profile.width,weapon_profile.rest_height(),-.14)
 ground_weapon.basis=Basis(UP,-.52)*Basis(Vector3.RIGHT,PI/2)
 parked=ground_weapon.transform
 $Boy/Char/Skeleton3D.skeleton_updated.connect(transfer_weapon)
var parked=Transform3D.IDENTITY
func transfer_weapon():
 if not bag_ground or not weapon_equipped:return
 var rest=Mirror.FLIP*parked*Mirror.FLIP if left_handed else parked
 # v71: меч рядом (сумка/костёр) лежит на земле под собой: на склоне
 # земля сбоку выше ног героя, и клинок тонул в ней
 var world=get_parent()
 if world and world.get("forest"):
  var wp=model.global_transform*rest.origin
  var want=world.forest.surface_h(wp.x,wp.z)+weapon_profile.rest_height()
  rest.origin.y+=want-wp.y
 var u=0.
 if bag_open and action_t>0:u=smoothstep(.025,.24,action_t*action_speed)
 if bag_closing:u=1.-smoothstep(.82,1.066,action_t*action_speed)
 if u>.001:
  var from_hand=model.global_transform.affine_inverse()*held_weapon.global_transform
  ground_weapon.transform=rest.interpolate_with(from_hand,u)
 else:ground_weapon.transform=rest
var ground_weapon
var bag_ground=false
var bag_closing=false
var close_requested=false
var trousers=true
var pickup_food={}
var hp=100.
var stamina=100.
var tired=false
var hit_cd=0.
var dodge_t=0.
var dodge_dir=Vector3.ZERO
var dodge_roll=-1. # тест: >=0 — фиксированный бросок уворота
const DODGE_TIME=.44
var stagger=0.
var fast_jump=false
var airtime=0.
var dust_cd=0.
var attack_name=""
var attack_length=0.
var aiming=false
var edge_point=Vector3.ZERO
func sync_weapon():
 held_weapon.visible=weapon_equipped and not bag_ground and draw_t>0.0
 ground_weapon.visible=weapon_equipped and bag_ground
 if scabbard:
  scabbard.visible=weapon_equipped and not bag_ground
  scabbard_sword.visible=draw_t<=0.0 # заткнут за верёвку, пока не достали
 balance.weapon_equipped=held_weapon.visible
func set_trousers(on):
 trousers=on
 cloth(model,on)
 get_parent().bag_ui.refresh()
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
func skills(): return get_parent().get_node_or_null("Skills")
func dodge_chance():
 # Ловкость: шанс увернуться крошечный даже на максимуме (12% при 100,
 # ~0.6% на стартовых 5), при 0 — ноль.
 var sk=skills()
 var ag=sk.value("agility") if sk else 0.
 return .12*pow(clampf(ag,0.,100.)/100.,.8)
func try_dodge(dir):
 if dead or bag_open or bag_closing or sitting or crafting or sliding:return false
 var roll=dodge_roll if dodge_roll>=0. else randf()
 if roll>=dodge_chance():return false
 # отскок вбок от линии удара и чуть назад, сторона — куда свободнее:
 # пробуем обе, выбираем без стены
 var away=dir.slide(UP).normalized()
 if away.is_zero_approx():away=facing
 var side=Vector3.UP.cross(away).normalized()
 var best=side
 for cand in [side,-side]:
  var probe=global_position+UP*.8
  if ray(probe,probe+(cand+away*.35).normalized()*1.5).is_empty():
   best=cand;break
 dodge_dir=(best+away*.35).normalized()
 dodge_t=DODGE_TIME
 hit_cd=1.0
 reaction=DODGE_TIME
 stagger=0.
 attack_t=0.;queued=false;guard_time=0.
 velocity=dodge_dir*5.6
 velocity.y=0.
 ap.speed_scale=1.
 ap.play("Jump",.05,1.55)
 var sk=skills()
 if sk:
  sk.announce("Увернулся!")
  sk.train("agility",1.,true)
 play_sound(THUD,-14)
 get_parent().puff(position)
 return true
func shove(dir,power:=1.7,dmg:=18.): # обычный удар: совсем чуть-чуть, на шаг; большой отлёт только от кабана на скорости; dmg — кабан вблизи/на чарже бьёт больнее (v68)
 if hit_cd>0 or climbing:return
 if try_dodge(dir):return
 hit_cd=1.2
 # Стойкость: входящий урон меньше от процента, рост от полученных ударов
 var sk=skills()
 var tough=sk.value("toughness") if sk else 0.
 hp-=dmg*(1.-0.005*tough)
 if sk:sk.train("toughness",1.4)
 if hp<=0:
  die()
  return
 if bag_open:close_bag_now(false)
 bag_ground=false
 bag_closing=false
 sync_weapon()
 sitting=false
 pickup_phase=0
 pickup_pending=-1
 action_t=0.
 action_next=""
 attack_t=0.
 guard_time=0.
 queued=false
 takeoff=0.
 compression=0.
 aim_pitch=0.
 sliding=false
 reaction=.49 if power>3. else .30
 stagger=reaction
 jump_buf=0.
 velocity=dir*power
 model.rotation.y=atan2(-dir.x,-dir.z)
 facing=-dir
 ap.speed_scale=1.
 ap.play("Brace",.065,.84)
 play_sound(THUD,-9)  # толчок: мягче
 get_parent().puff(position)
 if power>3.:
  # дымка как при падении: пыль по пути отлёта
  for delay in [.12,.24,.38]:
   get_tree().create_timer(delay).timeout.connect(func():if is_inside_tree():get_parent().puff(position))
func die():
 if dead:return
 dead=true;death_t=0.;hp=0.;stamina=0.
 if bag_open:close_bag_now(false)
 bag_closing=false;sitting=false;crafting=false
 pickup_phase=0;pickup_pending=-1;action_t=0.;action_next=""
 attack_t=0.;queued=false;guard_time=0.;takeoff=0.;compression=0.
 sliding=false;climbing=false;reaction=0.;stagger=0.;dodge_t=0.;jump_buf=0.;aiming=false
 velocity=Vector3.ZERO
 ap.speed_scale=1.;ap.play("Idle",.18)
 play_sound(THUD,-11)
 var w=get_parent()
 if w and w.has_method("on_player_death"):w.on_player_death()
 build_death_fx()
func respawn():
 dead=false;death_t=0.
 set_body_transparency(0.)
 if death_fx and is_instance_valid(death_fx):death_fx.queue_free();death_fx=null
 reset(true) # сумка и скиллы не трогаются
 hp=100.;stamina=100.;tired=false
 var w=get_parent()
 if w:
  w.burning=0.;w.burn_time=0.
  w.puff(global_position+UP*.8,true)
  w.hint_text="Ты возродился ✦";w.hint_t=2.5
  if w.has_method("on_player_respawn"):w.on_player_respawn()
func set_body_transparency(v):
 var stack=[model]
 while not stack.is_empty():
  var n=stack.pop_back()
  if n is MeshInstance3D:n.transparency=v
  for c in n.get_children():stack.append(c)
func build_death_fx():
 if death_fx and is_instance_valid(death_fx):death_fx.queue_free()
 death_fx=Node3D.new();death_fx.name="DeathGlow";death_fx.position=Vector3(0,.22,0)
 model.add_child(death_fx)
 var fx=CPUParticles3D.new();fx.name="Sparkles";fx.amount=110;fx.lifetime=1.7
 fx.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE;fx.emission_sphere_radius=.52
 fx.direction=Vector3.UP;fx.spread=38;fx.initial_velocity_min=.32;fx.initial_velocity_max=.85
 fx.gravity=Vector3.UP*.30;fx.scale_amount_min=.45;fx.scale_amount_max=1.15
 fx.fixed_fps=30
 var mesh=SphereMesh.new();mesh.radius=.035;mesh.height=.09;mesh.radial_segments=8;mesh.rings=4
 var mat=StandardMaterial3D.new();mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 mat.vertex_color_use_as_albedo=true;mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mesh.material=mat
 fx.mesh=mesh
 fx.color_ramp=Gradient.new()
 fx.color_ramp.colors=PackedColorArray([Color("9be8ff"),Color("b78cff"),Color("7a4dff00")])
 death_fx.add_child(fx)
 var lamp=OmniLight3D.new();lamp.name="GlowLamp";lamp.position.y=.35
 lamp.light_color=Color("8fd8ff");lamp.light_energy=0.;lamp.omni_range=3.6
 death_fx.add_child(lamp)
func update_death_fx():
 if not death_fx or not is_instance_valid(death_fx):return
 var glow=smoothstep(1.15,DEATH_FALL+.7,death_t)
 var fade=smoothstep(DEATH_FALL+1.25,DEATH_FALL+DEATH_COUNT-.15,death_t) # труп сначала виден, потом мягко исчезает
 set_body_transparency(fade*.97)
 var fx=death_fx.get_node_or_null("Sparkles")
 if fx:
  fx.emitting=glow>0. and fade<.985
 var lamp=death_fx.get_node_or_null("GlowLamp")
 if lamp:lamp.light_energy=(2.3*glow*(1.-fade*.35))*(1.+.18*sin(death_t*5.))
func busy():
 return dead or takeoff>0 or bag_open or bag_closing or sitting or climbing or sliding or action_t>0 or pickup_phase>0 or reaction>0 or attack_t>0 or not is_on_floor()
func mouse_forward()->Vector3:
 return Vector3(0,0,-1).rotated(UP,yaw)
func choose_weapon_slot(key):
 # v84: цифры — оружие. 1 кулаки, 2 меч, 3-0 пустые слоты.
 # Анимация/стили бега и прыжка не трогаем — остались наши нормальные.
 var slot=key-KEY_1+1 if key!=KEY_0 else 10
 if slot==1:
  equip_weapon(false); weapon_hint("1 · Кулаки")
 elif slot==2:
  if weapon_taken:
   equip_weapon(true); weapon_hint("2 · Меч")
  else:
   weapon_hint("2 · Меч — сначала подбери меч (E)")
 else:
  weapon_hint("%d · Слот оружия пуст"%slot)
func weapon_hint(text:String):
 styles.hint.text=text; styles.hint.show(); styles.hint.modulate.a=1.
 if styles.fade:styles.fade.kill()
 styles.fade=styles.hint.create_tween()
 styles.fade.tween_interval(1.6)
 styles.fade.tween_property(styles.hint,"modulate:a",0.,.42)
func equip_weapon(on:bool):
 weapon_equipped=on and weapon_taken
 sync_weapon()
 var bag_ui=get_parent().get_node_or_null("BagUI")
 if bag_ui:bag_ui.refresh()
func drop_weapon():
 weapon_taken=false; equip_weapon(false)
 var sw=get_parent().get_node_or_null("WorldWeapon")
 if sw and sw.visible:
  for wi in range(2,9):
   var alt=get_parent().get_node_or_null("WorldWeapon"+str(wi))
   if alt and not alt.visible:sw=alt;break
 if sw:
  var f=model.basis.z; f.y=0; f=f.normalized()
  var at=global_position+f*1.0
  # v71: меч на поверхность меша в точке падения и по склону, а не на
  # высоте ног героя — на подъёме он уходил под землю
  var world=get_parent()
  var gt=world.ground_transform(at.x,at.z,f,weapon_profile.rest_height(),global_position.y)
  gt.basis=gt.basis*Basis(Vector3.RIGHT,PI/2)
  sw.global_transform=gt
  sw.visible=true
func drop_food(id:String):
 get_parent().drop_food(id,global_position+model.basis.z*1.0)
func set_gender(g:int):
 if g==gender and not boy_anims.is_empty():return
 gender=g
 var lib=ap.get_animation_library("")
 var cur=ap.current_animation
 var pos=ap.current_animation_position
 for anim_name in boy_anims:
  if lib.has_animation(anim_name):lib.remove_animation(anim_name)
  lib.add_animation(anim_name,girl_anims[anim_name] if g==1 else boy_anims[anim_name])
 if cur!="" and lib.has_animation(cur):
  ap.play(cur);ap.seek(pos,true)
func play_action(name:String,next:String="",speed:float=1.0):
 if name=="StandUp":speed=.70 # вставание как в v20
 elif name=="SitDown" and bag_open:speed=.86
 elif name==PICKUP.NAME:speed=1.36
 ap.speed_scale=speed
 ap.play(name,.22 if name=="StandUp" else (.115 if name==PICKUP.NAME else .18))
 action_t=ap.get_animation(name).length/speed
 action_next=next
 action_speed=speed
func face_point(p:Vector3):
 var to=p-global_position; to.y=0
 if to.length()>.01:model.rotation.y=atan2(to.x,to.z); facing=model.basis.z
func try_pickup():
 if busy():return
 var loot=null
 # v72: вернули лутание кабанов на E (потерялось при смене карты в v64:
 # loot никто не заполнял) — ближайшая туша кабана в радиусе
 var world=get_parent()
 if world.get("forest") and world.forest.built:
  for foe in world.forest.foes:
   if is_instance_valid(foe) and foe.hp<=0 and foe.get("blood_kind")=="red":
    if position.distance_to(foe.position)<2.9 and (loot==null or position.distance_to(foe.position)<position.distance_to(loot.position)):
     loot=foe
 pickup_food={}
 for d in get_parent().dropped:
  if is_instance_valid(d.node) and position.distance_to(d.node.position)<1.8 and (pickup_food.is_empty() or position.distance_to(d.node.position)<position.distance_to(pickup_food.node.position)):
   pickup_food=d
 if loot!=null:pickup_food={"id":"corpse","node":loot}
 pickup_weapon=null
 if not weapon_taken:
  for wi in range(1,9):
   var sw=get_parent().get_node_or_null("WorldWeapon" if wi==1 else "WorldWeapon"+str(wi))
   if sw and sw.visible and position.distance_to(sw.position)<=2.2 and (pickup_weapon==null or position.distance_to(sw.position)<position.distance_to(pickup_weapon.position)):pickup_weapon=sw
 # ближайший предмет побеждает: меч рядом не перекрывается палкой в стороне
 if pickup_weapon and pickup_food.get("id","")!="corpse" and (pickup_food.is_empty() or position.distance_to(pickup_weapon.position)<=position.distance_to(pickup_food.node.position)): # туша кабана важнее меча на земле рядом
  pickup_food={};pickup_target=pickup_weapon.position
 elif not pickup_food.is_empty():pickup_target=pickup_food.node.position
 else:return
 var distance=(pickup_target-global_position).slide(UP).length()
 approach=distance>.84 and pickup_food.get("id","")!="corpse"
 pickup_phase=1
 pickup_pending=.31 if not approach else .25+(distance-.68)/WALK_SPEED
 pickup_turn=0.
 play_clip("Idle",.09)
 ap.speed_scale=1.
 velocity.x=0; velocity.z=0
var guard_time=0.
var attack_rate=1.
var queued=false
var rest_t=0.
var next_rock=10.
var rocking=false
func rest_reset():
 rest_t=0.
 next_rock=10.
 rocking=false
func rest_tick(dt):
 rest_t+=dt
 if not rocking and rest_t>=next_rock:
  rocking=true
  rest_t=0.
 elif rocking and rest_t>=ap.get_animation("RockIdle").length*2:
  rocking=false
  rest_t=0.
  next_rock=randf_range(5.,15.)
 play_clip("RockIdle" if rocking else "Idle",.28)
var aim_pitch=0.
func try_attack():
 if attack_t>0 and attack_t/attack_rate<.19:
  queued=true
  return
 var cost=weapon_profile.attack_cost if weapon_equipped else 7.
 if busy() or stamina<cost:return
 if weapon_equipped and draw_t<1.0:
  pending_attack=true;combat_cd=5.0;return # сначала достать меч из ножен
 melee.begin()
 stamina-=cost
 attack_name=weapon_profile.swing_clips[randi()%weapon_profile.swing_clips.size()] if weapon_equipped else ["PunchL","PunchR"].pick_random()
 attack_length=ap.get_animation(attack_name).length
 attack_rate=1.33 if weapon_equipped else 1.12
 attack_t=attack_length
 guard_time=2.;combat_cd=5.0
 hit_power=1.35 if weapon_equipped else 1.0
func toggle_sit():
 if crafting or dead:return
 if busy() and not (sitting and not bag_open and action_t<=0):return
 if sitting:
  sitting=false; play_action("StandUp")
  if craft_weapon_ground and bag_ground:
   # встал от костра — меч с земли обратно в руку
   craft_weapon_ground=false;bag_ground=false;sync_weapon()
 else:
  sitting=true; velocity.x=0; velocity.z=0; play_action("SitDown","Seated")
func close_bag_now(stand:bool=true):
 if not bag_open:return
 bag_open=false; sitting=false
 bag_closing=stand
 close_requested=false
 jump_buf=0.
 if not stand:
  bag_ground=false
  sync_weapon()
 var bag_ui=get_parent().get_node_or_null("BagUI")
 if bag_ui:bag_ui.hide_bag()
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 if stand:play_action("StandUp")
func toggle_bag():
 if crafting or dead or climbing or sliding or bag_closing:return
 var bag_ui=get_parent().get_node_or_null("BagUI")
 if bag_open:
  if action_t>0:close_requested=true
  else:close_bag_now(true)
 elif not busy():
  jump_buf=0.
  momentum=0.
  braking=0.
  yaw=model.rotation.y-PI
  pitch=-.25
  bag_open=true; sitting=true; bag_phase=0.0
  velocity.x=0; velocity.z=0
  Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  play_action("SitDown","Rummage")
  if bag_ui:bag_ui.show_bag()
func _unhandled_input(e):
 if dead:return
 if editor_open or chat_open:return
 if bag_closing:return
 if bag_open and (e is InputEventMouseMotion or e is InputEventMouseButton):return
 if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  yaw-=e.relative.x*.003
  pitch=clamp(pitch-e.relative.y*.0026,-1.02,.58)
 if e is InputEventMouseButton and e.pressed:
  if e.button_index==MOUSE_BUTTON_LEFT and not bag_open:
   Input.mouse_mode=Input.MOUSE_MODE_CAPTURED; try_attack()
  if e.button_index==MOUSE_BUTTON_WHEEL_UP:distance=max(2.4,distance-.4)
  if e.button_index==MOUSE_BUTTON_WHEEL_DOWN:distance=min(8.0,distance+.4)
 if e is InputEventKey and e.pressed and not e.echo:
  match e.physical_keycode:
   KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_0:
    if not bag_open:choose_weapon_slot(e.physical_keycode)
   KEY_ESCAPE:
    if bag_open:toggle_bag()
    else:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
   KEY_B:toggle_bag()
   KEY_C:toggle_sit()
   KEY_E:try_pickup()
   KEY_F,KEY_J:start_kick()
   KEY_SPACE:
    if bag_open:toggle_bag()
    elif action_t<=0 and pickup_phase==0 and not sitting and reaction<=0 and attack_t<=0 and land<=0:jump_buf=.19
   KEY_W,KEY_A,KEY_S,KEY_D:
    if bag_open:toggle_bag()
   KEY_M:
    if get_parent().has_method("toggle_map"):get_parent().toggle_map()
    else:
     sound_on=not sound_on
     wind.stream_paused=not sound_on
   KEY_N:
    sound_on=not sound_on
    wind.stream_paused=not sound_on
   KEY_R:reset(false)
   KEY_U:get_parent().go_wild()
   KEY_T:reset(true)
   KEY_Y:
    reset(true)
    global_position=SPAWN if spawn_override==Vector3.INF else spawn_override
    focus=global_position+UP*1.62
    reset_physics_interpolation()
func set_height(h):
 $Capsule.shape.height=h
 $Capsule.position.y=h*.5
func headroom(h):
 var query=PhysicsShapeQueryParameters3D.new()
 var probe=SphereShape3D.new()
 probe.radius=.365
 query.shape=probe
 query.collision_mask=1
 query.transform=Transform3D(Basis.IDENTITY,position+UP*(h-.365+.012))
 return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
func soften_slide(clip):
 # Soften velocity changes while retaining the two asymmetric starting poses.
 for i in clip.get_track_count():
  var kind=clip.track_get_type(i)
  if kind!=Animation.TYPE_POSITION_3D and kind!=Animation.TYPE_ROTATION_3D:continue
  var n=clip.track_get_key_count(i)
  if n<4:continue
  var samples=[]
  for j in n:samples.append(clip.track_get_key_value(i,j))
  for j in range(1,n-1):
   var v=samples[j]
   if kind==Animation.TYPE_POSITION_3D:v=v*.6+.2*(samples[j-1]+samples[j+1])
   else:v=v.slerp(samples[j-1].slerp(samples[j+1],.5),.4).normalized()
   clip.track_set_key_value(i,j,v)
  clip.track_set_interpolation_type(i,Animation.INTERPOLATION_CUBIC)
var slide_hold=false
var slide_hit=false
func slope_normal():
 # нормаль поверхности под ногами: ветка (аналитическая) или пол
 if on_branch and support_normal.y<.999:return support_normal.normalized()
 if is_on_floor():return get_floor_normal()
 if on_branch:return support_normal.normalized()
 return UP
func downhill_dir(n):
 # направление самого крутого спуска в плоскости поверхности
 var d=Vector3.DOWN-n*Vector3.DOWN.dot(n)
 return d.normalized() if d.length()>.001 else Vector3.ZERO
func begin_slide():
 slide_hold=false
 slide_hit=false
 sliding=true
 slide_t=0.
 slide_air_t=0.
 slope_sliding=false
 var flat=velocity.slide(UP)
 slide_dir=flat.normalized()
 slide_start_speed=flat.length()+.65
 var n=slope_normal()
 var down=downhill_dir(n)
 if flat.length()<2.2 and down!=Vector3.ZERO and n.angle_to(UP)>.24:
  # с места на крутом склоне/ветке: подкат сразу вниз по склону
  slide_dir=down.slide(UP).normalized()
  slide_start_speed=maxf(slide_start_speed,2.6)
 glide=slide_start_speed
 slide_vel=slide_dir*glide
 # v92: на время скольжения склон не держит героя (v90 флаги — для ходьбы)
 floor_stop_on_slope=false
 floor_constant_speed=false
 steps=0.
 run_power=0.
 run_mix=0.
 jump_buf=0.
 ap.speed_scale=1.
 var sk=$Boy/Char/Skeleton3D
 ap.play("Slide" if SWORD.gp(sk,"Foot.L").origin.z>SWORD.gp(sk,"Foot.R").origin.z else "SlideRight",.155,1.0)
 model.rotation.z=0.
 play_sound(STEP,-9)
func end_slide(duck,keep_velocity=false):
 sliding=false
 slope_sliding=false
 slide_air_t=0.
 floor_stop_on_slope=true
 floor_constant_speed=true
 model.rotation.z=0.
 if keep_velocity:
  velocity=slide_vel
  set_height(2.12 if headroom(2.12) else 1.92)
  crouched=$Capsule.shape.height<2.
  return
 crouched=duck or not headroom(2.12)
 set_height(1.55 if crouched else 2.12)
 ap.speed_scale=1.
 ap.play("Crouch" if crouched else "Idle",.22)
func slide_frame(dt,duck,steer=Vector3.ZERO):
 bank(0.,0.,dt)
 balance.burst=move_toward(balance.burst,0.,dt*9.)
 # Space — выпрыгнуть из скольжения, скорость склона сохраняется
 if jump_buf>0.:
  jump_buf=0.
  var v=slide_vel
  end_slide(duck,true)
  velocity=v+UP*6.4
  in_jump=true
  grace=0.
  ap.speed_scale=1.
  ap.play("Jump",.1,.96)
  return
 var n=slope_normal()
 var slope_angle=n.angle_to(UP)
 var down=downhill_dir(n)
 var on_surface=is_on_floor() or on_branch
 slope_sliding=on_surface and slope_angle>.19 # круче ~11 градусов
 # руление: A/D/W/S поворачивают скольжение, если поворачиваться
 # нормально — доскользишь по ветке/склону до самого низа
 var flat_vel=slide_vel.slide(UP)
 var speed=flat_vel.length()
 if steer.length()>.1 and speed>.4:
  var cur=atan2(flat_vel.x,flat_vel.z)
  var want=atan2(steer.x,steer.z)
  var turn_rate=3.2 if on_branch else 2.1
  var turn=clampf(wrapf(want-cur,-PI,PI),-turn_rate*dt,turn_rate*dt)
  slide_vel=slide_vel.rotated(UP,turn)
  if steer.normalized().dot(flat_vel.normalized())<-.45:
   slide_vel*=maxf(0.,1.-2.6*dt) # ввод назад — тормозить
 # физика склона: гравитация вдоль поверхности минус трение;
 # на ровном трение прежнее — подкат конечный, как раньше
 var friction=(1.35+speed*.09) if slope_sliding else (slide_start_speed*.63+slide_t*1.6)
 if on_surface or slide_air_t<.05:
  var accel_vec=down*(23.*sin(slope_angle)*.92)
  if on_branch and slide_vel.length()>.5:
   # ветка — узкий цилиндр: боковая гравитация сбрасывала бы героя
   # при любом смещении от оси; вдоль ветки ускоряемся полностью,
   # вбок — приглушённо, руление успевает держать на ветке
   var along_v=slide_vel.normalized()
   var par=along_v*accel_vec.dot(along_v)
   accel_vec=par+(accel_vec-par)*.35
  slide_vel+=accel_vec*dt
  var sp=slide_vel.length()
  if sp>.001:slide_vel*=maxf(0.,sp-friction*dt)/sp
 else:
  slide_vel.y-=23.*dt # сорвался с ветки/края — летим с импульсом
 var max_speed=9.5 if on_branch else 12.5
 if slide_vel.length()>max_speed:slide_vel=slide_vel.normalized()*max_speed
 # скорость — в плоскости поверхности, плюс прижим для снапа
 if on_surface:
  var along=slide_vel-n*slide_vel.dot(n)
  if along.length()>.001:slide_vel=along.normalized()*slide_vel.length()
 velocity=slide_vel-n*1.4 if on_surface else slide_vel
 var blocked=slide_t>=.8 and not slope_sliding and not headroom(1.92)
 if blocked:
  if not slide_hold:ap.pause()
  slide_hold=true
 else:
  if slide_hold:ap.play()
  slide_hold=false
  # на склоне поза скольжения держится, пока склон не закончится
  var target_scale=.14 if slope_sliding and slide_t>=.5 else (1.36 if slide_hit and slide_t<.81 else 1.)
  ap.speed_scale=move_toward(ap.speed_scale,target_scale,dt*3.)
  slide_t+=dt*ap.speed_scale
  if slope_sliding:slide_t=minf(slide_t,.58)
 var h=lerp(2.12,1.92,smoothstep(.03,.24,slide_t))
 h=lerp(h,1.48,smoothstep(.24,.47,slide_t))
 h=lerp(h,1.92,smoothstep(.90,1.22,slide_t))
 set_height(h)
 move_and_slide()
 collide_monsters()
 glide=slide_vel.slide(UP).length()
 if glide>.1:slide_dir=slide_vel.slide(UP).normalized()
 # герой смотрит по направлению скольжения (руление видно телом)
 model.rotation.y=lerp_angle(model.rotation.y,atan2(slide_dir.x,slide_dir.z),1.-exp(-dt*7.))
 facing=slide_dir
 # дымка пыли при скольжении (ночью тёмная — через puff)
 dust_cd-=dt
 if glide>1.2 and dust_cd<=0.:
  dust_cd=.07
  get_parent().puff(position-slide_dir*.25+UP*.05,false,false,false,2.3,.55)
 if is_on_wall():
  var wn=get_wall_normal()
  if wn.dot(slide_dir)<-.55:
   # лоб в стену: удар, скорость гасится
   if not slide_hit and slide_t<.77 and headroom(1.92):
    slide_hit=true
    play_sound(THUD,-14)
   slide_vel*=.22
   glide=slide_vel.slide(UP).length()
  else:
   slide_vel=slide_vel.slide(wn) # касательно — скользим вдоль стены/ствола
 if not is_on_floor() and not on_branch:
  # гребень/стык фасеток склона: склон прямо под ногами — не срываемся
  var below=ray(global_position+UP*.25,global_position-UP*1.35)
  if not below.is_empty() and below.normal.angle_to(UP)>.19:
   slide_air_t=0.
  else:
   slide_air_t+=dt
  if slide_air_t>.35:
   end_slide(duck,true) # улетел с ветки/склона — дальше падение с импульсом
   return
 else:
  slide_air_t=0.
 update_altitude()
 # конец: склон закончился и подкат доехал / скорость сошла на нет.
 # Пока склон/ветка продолжается — скольжение не заканчивается по таймеру.
 if not slope_sliding and (slide_t>=1.29 or (slide_t>.45 and glide<.7)):
  end_slide(duck)
func reset(_full):
 dead=false;death_t=0.
 set_body_transparency(0.)
 step_over.cancel()
 rest_reset()
 balance.reset_contact()
 if bag_open:close_bag_now(false)
 bag_closing=false
 bag_ground=false
 sync_weapon()
 sitting=false
 pickup_phase=0
 pickup_pending=-1
 attack_t=0.
 guard_time=0.
 queued=false
 takeoff=0.
 compression=0.
 aim_pitch=0.
 action_t=0.
 action_next=""
 land=0.
 braking=0.
 momentum=0.
 stagger=0.
 fast_jump=false
 sliding=false
 crouched=false
 camera_drop=0.
 set_height(2.12)
 stage=0
 global_position=SPAWN if spawn_override==Vector3.INF else spawn_override
 model.position=Vector3.ZERO
 velocity=Vector3.ZERO
 climbing=false
 in_jump=false
 reaction=0
 cooldown=0
 land=0
 grace=0
 jump_buf=0
 yaw=0
 pitch=-.12 if stage else .05
 focus=global_position+UP*1.6
 model.rotation.y=PI; model.rotation.z=0.
 facing=Vector3.FORWARD
 steps=0.
 run_power=0.
 run_mix=0.
 balance.burst=0.
 balance.angle=0.
 lean_velocity=0.
 assist.clear()
 reset_physics_interpolation()
 ap.speed_scale=1.
 ap.play("Idle",0)
func ray(a,b):
 var q=PhysicsRayQueryParameters3D.create(a,b,1)
 return get_world_3d().direct_space_state.intersect_ray(q)
func free_at(p):
 var q=PhysicsShapeQueryParameters3D.new()
 q.shape=stand_shape
 q.transform=Transform3D(Basis.IDENTITY,p+UP*1.09)
 q.collision_mask=1
 return get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func run_clip():
 # Обычный бег — наш v20, быстрый (burst) — ремейк микс верхом как в v24.
 return "RunBurst" if run_mix>.5 else "Run"
func play_clip(n,fade=.14,speed=1.0):
 if ap.current_animation!=n:ap.play(n,fade,speed)
 elif n not in ["Run","RunBurst"]:ap.speed_scale=speed
func water_anim(dt):
 # v94: клипы WaterMotion из Vale v8, выбор как в его Life.gd:
 # падение в глубокую воду — Dive (Fall отменяется), под водой —
 # Submerged, гребём — Swim, покой на поверхности — TreadWater.
 if dive_t>0.:
  dive_t-=dt
  if ap.current_animation!="Dive":
   ap.speed_scale=1.
   ap.play("Dive",.12)
  return
 if not dive_done and velocity.y<-2. and global_position.y>.15:
  dive_done=true
  dive_t=ap.get_animation("Dive").length
  ap.speed_scale=1.
  ap.play("Dive",.12)
  return
 var moving=velocity.slide(UP).length()
 if global_position.y<-.34:play_clip("Submerged",.23,.54)
 elif moving>.4:play_clip("Swim",.23,clamp(.75+moving*.14,.8,1.39))
 else:play_clip("TreadWater",.23,1.)
func face(d,dt):
 if d.length_squared()<.01:return
 var target=atan2(d.x,d.z)
 var diff=wrapf(target-model.rotation.y,-PI,PI)
 model.rotation.y+=clamp(diff,-dt*7.5,dt*7.5)
 facing=model.basis.z
# Only bridge real gaps. A flat path or an ordinary step never pulls the player forward.
func jump_target(d):
 var gap=false
 var gap_at=0.
 for i in range(1,9):
  var p=global_position+d*(.18*i)
  var floor_hit=ray(p+UP*.19,p-UP*.48)
  if floor_hit.is_empty() and ray(p+UP*3.1,p-UP*.48).is_empty():
   gap=true
   gap_at=.18*i
   break
 if not gap:return {}
 for index in range(1,21):
  var reach=gap_at+.17*index
  if reach>3.7:break
  var ahead=global_position+d*reach
  var deck=ray(ahead+UP*1.07,ahead-UP*.85)
  if deck.is_empty() or deck.normal.y<.92:continue
  var drop=deck.position.y-global_position.y
  if drop>.79:break
  var landing=deck.position+d*.55
  var ground=ray(landing+UP*.18,landing-UP*.24)
  if ground.is_empty() or ground.normal.y<.92 or not free_at(ground.position):break
  var air_time=(7.15+sqrt(51.1225-46.*drop))/23.
  var launch=(reach+.57)/(air_time-.028)
  if launch>6.05:break
  return {"dir":d,"point":landing,"speed":clamp(launch,2.85,6.05)}
 for height in [.47,1.16,1.95]:
  var a=global_position+UP*height
  var hit=ray(a,a+d*3.86)
  if hit.is_empty() or abs(hit.normal.y)>.2 or hit.normal.dot(d)>-.63:continue
  var distance_to_wall=a.distance_to(hit.position)
  if distance_to_wall<1.05:continue
  var p=hit.position-hit.normal.slide(UP).normalized()*.19
  p.y=global_position.y
  var surface=ray(p+UP*2.99,p-UP*.26)
  if surface.is_empty() or surface.normal.y<.92:continue
  var dy=surface.position.y-global_position.y
  if dy>2.86 or dy<.48:continue
  var reach_t=(7.15+sqrt(max(0.,51.1225-46.*(dy-1.83))))/23.
  var needed=(distance_to_wall-.49)/max(.29,reach_t-.035)
  if needed>6.05:continue
  if not free_at(surface.position+d*.42):continue
  return {"dir":d,"point":hit.position,"speed":clamp(needed,3.8,6.05)}
 return {}
func try_grab(d):
 if d.length_squared()<.9:return false
 var a=global_position+UP*.53
 var wall=ray(a,a+d*.74)
 if wall.is_empty() or abs(wall.normal.y)>.15:return false
 var out=wall.normal.slide(UP).normalized()
 if out.dot(d)>-.66:return false
 var front=wall.position
 var from=front-out*.18+UP*1.36
 var top=ray(from,from-UP*1.42)
 if top.is_empty() or top.normal.y<.92:return false
 var h=top.position.y-global_position.y
 if h<.54 or h>1.86:return false
 var edge=Vector3(front.x,top.position.y,front.z)
 var across=UP.cross(out)
 for side in [-.36,.36]:
  var check=edge+across*side-out*.16
  var lip=ray(check+UP*.14,check-UP*.18)
  if lip.is_empty() or abs(lip.position.y-edge.y)>.075:return false
 var goal=edge-out*.53+UP*.016
 if not free_at(goal) or not free_at(edge-out*.08) or not free_at(edge+out*.4):return false
 var below=ray(goal+UP*.1,goal-UP*.19)
 if below.is_empty() or below.normal.y<.92:return false
 var feet=ray(edge+out*.39+UP*.06,edge+out*.39-UP*1.87)
 var base=edge+out*.31-UP*1.8
 # Is there rock under the trailing foot or just an overhanging lip?
 var shoe=edge+out*.4-UP*1.07-across*.15*hand_sign()
 var contact=ray(shoe,shoe-out*.62)
 foot_wall=not contact.is_empty() and contact.normal.dot(out)>.74
 thrust=0.
 last_plant=false
 thrust_index=0
 start=global_position
 finish=goal
 edge_point=edge
 hang=base
 timer=0.0
 if not feet.is_empty() and edge.y-feet.position.y<1.74:
  timer=clamp(.51+(1.35-(edge.y-feet.position.y))*.48,.31,.83)
 facing=-out
 velocity=Vector3.ZERO
 climbing=true
 in_jump=false
 jump_buf=0
 start_time=timer
 if weapon_equipped:ledge_rest.begin(self)
 ap.play("ClimbUp",.13,1.0)
 ap.seek(timer,true)
 return true
func climb_move(dt):
 model.position=-facing*(.09+.13*pow(sin(PI*clampf((timer-start_time)/.22,0,1)),2))
 var prev=timer
 if prev>=.33 and thrust_index==0 and foot_wall:
  thrust=1.88
  thrust_index=1
 if prev>=.81 and thrust_index==1 and foot_wall:
  thrust=1.35
  thrust_index=2
 if not last_plant and prev>=1.395:
  last_plant=true
  var shoe=finish-facing*.26+UP.cross(facing)*.14*hand_sign()
  var support=ray(shoe+UP*.19,shoe-UP*.19)
  if not support.is_empty() and support.normal.y>.84:thrust=2.15
 thrust=max(0.,thrust-6.3*dt)
 var rate=1.04+thrust*.25
 ap.speed_scale=rate
 timer=min(2.,timer+dt*rate)
 if weapon_equipped:ledge_rest.update(self)
 if (prev<.31 and timer>=.31) or (prev<1.40 and timer>=1.40):play_footstep(true,-12)
 var clip=path_clip
 var local=clip.position_track_interpolate(climb_track,timer)
 var target=hang+UP*(local.y-.89)+facing*local.z+UP.cross(facing)*local.x*hand_sign()
 var blend=smoothstep(1.91,2.,timer)
 target=target.lerp(finish,blend)
 var weight=1-exp(-dt*28)
 var u=smoothstep(0.,.21,timer-start_time)
 global_position=start.lerp(target,u)
 model.rotation.y=lerp_angle(model.rotation.y,atan2(facing.x,facing.z),weight)

 if timer>=2.0:
  ap.speed_scale=1.
  global_position=finish
  model.position=Vector3.ZERO
  climbing=false
  velocity=Vector3.ZERO
  ap.play("Idle",.12)
  play_footstep(true,-15)
  update_altitude()
func update_altitude():
 var path=get_parent().route
 for i in range(stage+1,path.size()):
  var p=path[i]
  if abs(position.y-p[1])<.12 and abs(position.x-p[0])<p[3]*.5 and abs(position.z-p[2]+2.5)<2.7:
   stage=i
func play_footstep(stone,db):
 if sound_on:footsteps.step(stone,db)
func play_sound(stream,db):
 if sound_on and DisplayServer.get_name()!="headless":
  sound.stream=stream
  sound.volume_db=db
  sound.pitch_scale=randf_range(.9,1.08)
  sound.play()
@export_range(1.1, 3.0, .05) var fall_clearance:float=1.30
@export_range(.1, .4, .01) var fall_blend:float=.23
func long_drop():
 # Probe below the feet and along the predicted path to avoid flaring over a narrow gap.
 var origin=global_position+UP*.08
 var reach=UP*(fall_clearance+.08)
 if not ray(origin,origin-reach).is_empty():return false
 var planar=velocity.slide(UP)
 if planar.length_squared()>.04:
  var flight=(velocity.y+sqrt(velocity.y*velocity.y+46.*fall_clearance))/23.
  for fraction in [.5,1.]:
   var ahead=origin+planar*flight*fraction
   if not ray(ahead,ahead-reach).is_empty():return false
 return true
var step_over=preload("res://player/animation/StepOver.gd").new()
func _physics_process(dt):
 if dead:
  death_t+=dt
  velocity=Vector3.ZERO
  # перекат на бок всем телом вокруг ног, труп лежит спокойно
  var fall_e=smoothstep(.75,1.60,death_t)
  fall_e=fall_e*fall_e*(3.-2.*fall_e)
  model.rotation.z=1.42*fall_e
  model.position.y=.16*fall_e
  update_death_fx()
  if death_t>=DEATH_FALL+DEATH_COUNT:respawn()
  return
 if hp<=0:
  die()
  return
 step_over.tick(self,dt)
 if not sliding and not floor_stop_on_slope:
  floor_stop_on_slope=true; floor_constant_speed=true
 hit_cd=max(0.,hit_cd-dt)
 dodge_t=max(0.,dodge_t-dt)
 stagger=max(0.,stagger-dt)
 dust_cd-=dt
 attack_t=max(0.,attack_t-dt*attack_rate)
 # ножны: боевая стойка/атака достаёт меч, после боя КД 5 с — обратно
 if weapon_equipped and not bag_ground:
  if aiming or attack_t>0 or pending_attack:combat_cd=maxf(combat_cd,5.0)
  var want=1.0 if combat_cd>0.0 else 0.0
  if combat_cd>0.0 and attack_t<=0.0 and not aiming and not pending_attack:combat_cd=maxf(0.0,combat_cd-dt)
  var nd=move_toward(draw_t,want,dt/.42)
  if nd!=draw_t:draw_t=nd;sync_weapon()
  if pending_attack and draw_t>=1.0:
   pending_attack=false;try_attack()
 aim_pitch=lerpf(aim_pitch,clampf(-pitch*1.12,-.68,.97)*smoothstep(0.,.39,attack_t) if attack_t>0 else 0.,1.-exp(-dt*21.))
 if queued and attack_t<=0:
  queued=false
  try_attack()
 if busy() or velocity.slide(UP).length()>.29 or aiming or crouched or braking>0:rest_reset()
 if bag_open or bag_closing:
  jump_buf=0.
  var down=bag_open and (action_t<=0 or action_t*action_speed<.24)
  var up=bag_closing and action_t*action_speed<.82
  if (down and not bag_ground) or (up and bag_ground):
   bag_ground=down
   sync_weapon()
   get_parent().bag_fx(position+model.basis.z*.17+UP*.23)
 if bag_closing and action_t<=0:bag_closing=false
 if close_requested and action_t<=0:close_bag_now()
 if action_t>0:
  action_t-=dt
  if action_t<=0 and action_next!="":
   var nxt=action_next; action_next=""
   if nxt in ["Seated","Rummage"]:
    ap.speed_scale=1.
    ap.play(nxt,.22); ap.get_animation(nxt).loop_mode=Animation.LOOP_LINEAR
   else:play_action(nxt)
 if pickup_pending>=0:
  pickup_pending-=dt
  if pickup_phase==1: # плавный поворот к мечу, не рывком
   var to=pickup_target-global_position; to.y=0
   if to.length()>.01:
    var target=atan2(to.x,to.z)+hand_sign()*.49*(1.-smoothstep(.68,1.05,to.length()) if approach else 1.)
    var change=clampf(wrapf(target-model.rotation.y,-PI,PI),-dt*9.,dt*9.)
    model.rotation.y+=change
    pickup_turn+=absf(change)
    facing=model.basis.z
  if pickup_pending<0:
   if pickup_phase==1:
    # один клип Pickup: правая рука, глубокий присед и наклон,
    # подъём в стойку внутри клипа — второго приседа нет
    pickup_phase=2; play_action(PICKUP.NAME)
    pickup_pending=PICKUP.GRAB_TIME/action_speed
   elif pickup_phase==2:
    pickup_phase=3; pickup_pending=(PICKUP.LENGTH-PICKUP.GRAB_TIME)/action_speed
    if pickup_food.is_empty():
     weapon_taken=true; equip_weapon(true)
     if pickup_weapon:pickup_weapon.visible=false;pickup_weapon=null
    else:
     get_parent().collect(pickup_food)
     pickup_food={}
   elif pickup_phase==3:
    pickup_phase=0
 step_time-=dt
 bounce=move_toward(bounce,0.,dt*1.6)
 elapsed+=dt
 blink-=dt
 if blink<-.17:blink=randf_range(2.1,5.1)
 # у девочки меш глаз без blend shape, моргание спамило ошибками
 if eyes and gender==0 and eyes.get_blend_shape_count()>0:eyes.set_blend_shape_value(0,max(0.,1.-abs(blink+.08)/.08))
 if climbing:
  build_speed(false,dt)
  bank(0.,0.,dt)
  climb_move(dt)
  return
 var d=Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).normalized().rotated(UP,yaw)
 aiming=Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or attack_t>0
 var sprint=Input.is_physical_key_pressed(KEY_SHIFT) and action_t<=0 and not bag_open and not sitting
 if override_input:
  d=drive
  sprint=fast
 var locked=editor_open or chat_open or action_t>0 or bag_open or bag_closing or sitting or pickup_phase>0
 if locked:
  d=Vector3.ZERO
  sprint=false
  aiming=false
  jump_buf=0.
 if attack_t<=0.:guard_time=maxf(0.,guard_time-dt)
 if locked or (sprint and attack_t<=0 and not d.is_zero_approx()) or not is_on_floor() or crouched or sliding or reaction>0:guard_time=0.
 if guard_time>0.:aiming=true
 if aiming:sprint=false
 if stamina<=0:tired=true
 if stamina>24:tired=false
 if tired:sprint=false
 if sprint and d.length()>.1:stamina=max(0.,stamina-dt*6.)
 elif attack_t<=0:stamina=min(100.,stamina+dt*13.)
 var floor_before=is_on_floor() or on_branch
 var duck=force_duck if override_input else Input.is_physical_key_pressed(KEY_CTRL)
 if locked or attack_t>0 or takeoff>0:duck=false
 var pressed=duck and not duck_last
 duck_last=duck
 var slope_steep=floor_before and slope_normal().angle_to(UP)>.24
 if pressed and not locked and attack_t<=0 and floor_before and not crouched and reaction<=0 and not sliding and (velocity.slide(UP).length()>=3.65 or slope_steep):
  begin_slide()
 if sliding:
  slide_frame(dt,duck,d)
  return
 if floor_before and reaction<=0:
  crouched=duck or (crouched and not headroom(2.12))
  if crouched and jump_buf>0 and headroom(2.12):crouched=false
  set_height(1.55 if crouched else 2.12)
 if crouched:
  sprint=false
  jump_buf=0.

 if floor_before:grace=.115
 else:grace=max(0.,grace-dt)
 jump_buf=max(0.,jump_buf-dt)
 reaction=max(0.,reaction-dt)
 cooldown=max(0.,cooldown-dt)
 land=max(0.,land-dt)
 if locked or reaction>0. or attack_t>0. or sliding:
  takeoff=0.
 if jump_buf>0 and grace>0 and not locked and reaction<=0 and attack_t<=0 and takeoff<=0:
  takeoff=.067 if velocity.slide(UP).length()>3.6 else .101
  jump_buf=0.
 var launch=false
 if takeoff>0.:
  jump_buf=0.
  takeoff=maxf(0.,takeoff-dt)
  compression=move_toward(compression,1.,dt*18.)
  launch=takeoff<=.001 or not floor_before
 else:compression=move_toward(compression,0.,dt*13.)
 if launch:
  takeoff=0.
  styles.airborne_id=styles.jump_id
  fast_jump=run_mix>.68 and velocity.slide(UP).length()>5.7
  airtime=0.
  get_parent().puff(position)
  velocity.y=7.15
  jump_buf=0
  reaction=0
  land=0
  grace=0
  ap.speed_scale=1.
  in_jump=true
  assist.clear()
  assist_t=0.
  var toward=facing if d.is_zero_approx() else d
  for turn in [0.,-.16,.16,-.33,.33]:
   assist=jump_target(toward.rotated(UP,turn))
   if not assist.is_empty():
    assist_count+=1
    break
  ap.play("Jump",.215 if fast_jump else .085,.94 if fast_jump else .99)
 if not floor_before or in_jump:velocity.y=max(-23.,velocity.y-23.*dt)
 if in_jump:airtime+=dt
 if not (in_jump and fast_jump):build_speed((sprint or momentum>.34) and not d.is_zero_approx() and floor_before and not in_jump and reaction<=0 and ap.current_animation in ["Run","RunBurst"] and velocity.slide(UP).length()>3.6,dt)
 if sprint and not d.is_zero_approx():momentum=1.0
 elif momentum>0. and not d.is_zero_approx():momentum=max(0.,momentum-dt)
 else:momentum=0.
 if locked or aiming or crouched or tired:momentum=0.;braking=0.
 if not locked and not aiming and floor_before and not in_jump and was_sprint and not sprint and d.is_zero_approx() and velocity.slide(UP).length()>3.6:braking=.59; ap.play("Land",.05,.55)
 was_sprint=sprint
 braking=max(0.,braking-dt)
 var speed=4.95+1.85*run_mix if (sprint or momentum>0.) else WALK_SPEED
 if not sprint and momentum>0.:speed=lerpf(WALK_SPEED,speed,smoothstep(0.,.39,momentum))
 if aiming:speed=2.18
 if in_jump and fast_jump:speed=6.8
 if crouched:speed=1.05
 if floor_before and not in_jump and run_mix>.67 and dust_cd<=0 and d.length()>.1:
  get_parent().puff(position-facing*.21)
  dust_cd=.182
 var old_yaw=model.rotation.y
 var horizontal=velocity.slide(UP)
 if pickup_phase==1:
  var to=(pickup_target-global_position).slide(UP)
  horizontal=Vector3.ZERO
  if approach and to.length()>.68 and facing.dot(to.normalized())>.86:
   var step_speed=minf(WALK_SPEED,(to.length()-.68)/dt)
   horizontal=to.normalized()*step_speed
   if test_move(global_transform,horizontal*dt):
    horizontal=Vector3.ZERO
    approach=false
   else:
    play_clip("Walk",.075)
    ap.speed_scale=step_speed*ap.get_animation("Walk").length/WALK_CYCLE_DISTANCE
  if horizontal.is_zero_approx():
   play_clip("Idle",.08)
   ap.speed_scale=1.
   if approach and to.length()<=.681:pickup_pending=minf(pickup_pending,.065)
 elif locked or land>0:
  horizontal=Vector3.ZERO
 elif reaction>0:
  horizontal=horizontal.move_toward(Vector3.ZERO,dt*6.8)
 else:
  var accel=21. if floor_before else 11.
  if d.is_zero_approx():accel=(8. if braking>0. else 24.) if floor_before else 5.
  if floor_before and not aiming and not d.is_zero_approx():
   var turn_diff=abs(wrapf(atan2(d.x,d.z)-model.rotation.y,-PI,PI))
   speed*=clamp(1.-turn_diff/PI*.75,.25,1.)
  horizontal=horizontal.move_toward(d*speed,accel*dt)
  if aiming:face(mouse_forward(),dt*2.2)
  else:face(d,dt)
 if in_jump and not assist.is_empty():
  assist_t+=dt
  var to=(assist.point-global_position).slide(UP)
  if assist_t>.78 or (not d.is_zero_approx() and d.dot(assist.dir)<.36):
   assist.clear()
  elif to.dot(assist.dir)>.18:
   horizontal=to.normalized()*assist.speed
 bank(horizontal.length() if floor_before and reaction<=0 else 0.,wrapf(model.rotation.y-old_yaw,-PI,PI)/dt,dt)
 velocity.x=horizontal.x
 velocity.z=horizontal.z
 var fall=velocity.y
 if in_jump and velocity.y> -7.5:
  var dir=facing if d.is_zero_approx() else d
  if not assist.is_empty() and try_grab(assist.dir):return
  if try_grab(dir):return
  for turn in [-.27,.27]:
   if try_grab(dir.rotated(UP,turn)):return
 if floor_before and not locked and not in_jump and not crouched and reaction<=0 and land<=0:
  # Медленный подход/с места: фактическая скорость у уступа обнуляется
  # столкновением, а разгон даёт лишь 21*dt=0.35/кадр — порог .5 недостижим
  # и probe никогда не повторялся. При нажатом вводе пробуем по намерению.
  var step_v=horizontal
  if step_v.length()<=.5 and not d.is_zero_approx():step_v=d*speed
  if step_v.length()>.05:step_over.probe(self,step_v,dt)
 if step_over.hold(self):velocity.y=maxf(velocity.y,0.)
 move_and_slide()
 collide_monsters()
 step_over.after_move(self,dt)
 floor_snap_length=.38
 if is_on_wall() and reaction<=0 and not locked:
  var n=get_wall_normal().slide(UP).normalized()
  var shin=global_position+UP*.34
  var barrier=ray(shin,shin-n*.56)
  if -horizontal.dot(n)>3.25 and cooldown<=0 and not in_jump and not barrier.is_empty() and abs(barrier.normal.y)<.48:
   impacts+=1
   play_sound(THUD,lerpf(-13.,-8.,smoothstep(3.25,7.,-horizontal.dot(n))))  # стена: по силе удара
   bounce=.14
   model.rotation.y=atan2(-n.x,-n.z)
   reaction=.39
   cooldown=.8
   velocity.x=n.x*1.05
   velocity.z=n.z*1.05
   ap.speed_scale=1.
   ap.play("Brace",.065,.81)
 if not swimming:
  dive_t=0.
  dive_done=false
 if swimming or (over_water and velocity.y<0. and global_position.y<2.5):
  # v94: в воде только клипы WaterMotion — Walk/Run/Idle/Fall
  # плавание не перебивают, пока swimming
  swimming=true
  in_jump=false
  water_anim(dt)
 elif is_on_floor() or on_branch:
  update_altitude()
  if not floor_before and fall< -3. and reaction<=0 and not locked and not swimming:
   get_parent().puff(position)
   bounce=clamp(-fall*.011,0.,.17)
   play_sound(THUD,lerpf(-17.,-10.,smoothstep(3.,14.,-fall)))  # приземление: по высоте падения
   land=.0 if fast_jump and fall> -9. and d.length()>.1 else .185
   ap.speed_scale=1.
   if fall < -10.0:land=.30
   if land>0:
    velocity.x=0.
    velocity.z=0.
    ap.play("Land",.067,1.0 if fall < -10.0 else 1.2)
   else:ap.play(run_clip(),.185,1.04)
   fast_jump=false
  in_jump=false
  if reaction<=0 and land<=0 and not locked:
   var moving=velocity.slide(UP).length()
   if ap.current_animation=="Walk" and (moving<.3 or moving>=3.6 or crouched):ap.speed_scale=1.
   if moving>.6 and step_time<=0:
    # громкость плавно растёт со скоростью, без скачка на границе бега
    play_footstep(stage>0 or position.y>.4,-23. if crouched else lerpf(-16.,-12.5,smoothstep(.6,6.8,moving)))
    step_time=(.49 if crouched else WALK_CYCLE_DISTANCE/(2.*WALK_SPEED)) if moving<3.6 else .28/(1.+run_mix*.18)
   if crouched:play_clip("Sneak" if moving>.23 else "Crouch",.17,1.18 if moving>.23 else .72) # крадётся быстрее (v59)
   elif braking>0:play_clip("Land",.08,.7)
   elif moving<.3:
    if aiming:play_clip("Idle",.18)
    else:rest_tick(dt)
   elif moving<3.6:
    if ap.current_animation in ["Run","RunBurst"]:
     # The left thigh peaks about one eighth of a cycle later in Walk.
     var phase=fposmod(ap.current_animation_position/ap.current_animation_length+.125,1.)
     ap.play("Walk",.29)
     ap.seek(phase*ap.get_animation("Walk").length)
    else:play_clip("Walk",.13,1.)
    ap.speed_scale=clamp(moving*ap.get_animation("Walk").length/WALK_CYCLE_DISTANCE,.42,1.72)
   else:play_clip(run_clip(),.17,1.04)
 elif fall < -2.35 and reaction<=0 and (ap.current_animation=="Fall" or long_drop()):
  if ap.current_animation!="Fall":
   ap.speed_scale=1.
   ap.play("Fall",fall_blend)
  ap.speed_scale=lerp(.83,1.14,smoothstep(1.,16.,-fall))
 if position.y<-3.2 and spawn_override==Vector3.INF:reset(false)
func camera_update(dt):
 var drop=.38 if crouched else 0.
 if sliding:drop=.53*smoothstep(.0,.47,slide_t)*(1.-smoothstep(.85,1.34,slide_t))
 camera_drop=lerp(camera_drop,drop,1.-exp(-dt*7.))
 # root_offset: камера поднимается на уступ тем же smoothstep-ом, что и тело
 var center=get_global_transform_interpolated().origin+UP*(1.62-camera_drop+step_over.root_offset)
 focus=focus.lerp(center,1.-exp(-dt*12.))
 center=focus-UP*bounce*.48
 var back=Vector3(0,-sin(pitch),cos(pitch)).rotated(UP,yaw)
 var safe=distance
 for dx in [-.14,0,.14]:
  var pos=focus+Vector3.RIGHT.rotated(UP,yaw)*dx
  var hit=ray(pos,pos+back*distance)
  if not hit.is_empty():safe=min(safe,max(.24,pos.distance_to(hit.position)-.2))
 cam_dist=min(safe,lerp(cam_dist,safe,1-exp(-dt*6.)))
 cam.global_position=focus+back*cam_dist
 cam.look_at(center)
func build_foot_ao():
 # AO contact shadow под стопами: плотное мягкое пятно под каждой
 # стопой и пальцами, герой не парит над землёй
 var sh=Shader.new()
 # v70: лёгкое мягкое затемнение, не грубые две палки — шире пятно,
 # плавный спад к краям, прозрачнее
 sh.code="""shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float strength=0.36;
void fragment(){
 vec2 q=UV-vec2(.5,.46);
 float r=length(q*vec2(1.35,.95))*2.0;
 float toes=smoothstep(.34,.0,length((UV-vec2(.5,.20))*vec2(2.2,1.5)));
 ALBEDO=vec3(.07,.09,.07);
 ALPHA=clamp(pow(clamp(1.-r,0.,1.),2.4)*strength+toes*.16*strength,0.,.42);
}"""
 for side in ["L","R"]:
  var mi=MeshInstance3D.new()
  var pm=PlaneMesh.new(); pm.size=Vector2(.46,.56); mi.mesh=pm
  var m=ShaderMaterial.new(); m.shader=sh.duplicate(); mi.material_override=m
  mi.top_level=true; mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(mi); foot_ao.append([mi,side,m])
func update_foot_ao():
 if foot_ao.is_empty():return
 var sk=model.get_node_or_null("Char/Skeleton3D")
 if sk==null:return
 for entry in foot_ao:
  var mi:MeshInstance3D=entry[0]
  var bi=sk.find_bone("Foot."+entry[1])
  if bi<0:mi.visible=false;continue
  var fp=(sk.global_transform*sk.get_bone_global_pose(bi)).origin
  # v70: тень привязана к самой ноге — центр между пяткой и пальцами,
  # поворот по направлению стопы (в боевой стойке ноги раздвинуты и
  # развёрнуты, тень едет за каждой ногой, а не по корпусу)
  var center=fp; var fwd=facing
  var ti=sk.find_bone("Toe."+entry[1])
  if ti>=0:
   var tp=(sk.global_transform*sk.get_bone_global_pose(ti)).origin
   var toe_dir=(tp-fp).slide(UP)
   if toe_dir.length()>.03:
    fwd=toe_dir.normalized()
    center=fp+toe_dir*.45
  var hit=ray(center+UP*.55,center-UP*1.6)
  if hit.is_empty():mi.visible=false;continue
  mi.visible=true
  var gy:float=hit.position.y
  var hgt=clampf(fp.y-gy,0.,1.2)
  mi.global_position=Vector3(center.x,gy+.015,center.z)
  mi.rotation.y=atan2(fwd.x,fwd.z)
  var sc=1.0+hgt*.55
  mi.scale=Vector3(sc,1,sc)
  entry[2].set_shader_parameter("strength",.38*exp(-hgt*1.5)+.05)
const HEAD_SCALE:=0.93 # головы чуточку совсем меньше (v64)
func _process(dt):
 camera_update(dt)
 # v94: плавание — клипы WaterMotion (горизонталь тела внутри
 # клипа), процедурной позы и наклона model.rotation.x=-1.12
 # больше нет, чтобы не двоилось. Вне воды наклон нулевой.
 # Клип держит глаза на локальной высоте 1.73 (в Vale v8 origin
 # героя был feet=eye-1.73), а у нас origin в воде у поверхности
 # y~0.05 — без сдвига модели вниз тело парило бы над водой.
 model.rotation.x=lerp_angle(model.rotation.x,0.,1.-exp(-dt*5.))
 if not climbing and not dead:
  var sink=-1.5*smoothstep(2.5,.35,global_position.y) if swimming else 0.
  model.position.y=lerp(model.position.y,sink,1.-exp(-dt*5.))
 if kick_t>=0.0:
  kick_t+=dt/0.74
  if kick_t>=1.0:kick_t=-1.0
  # позу ставит Balance в modifier callback, иначе клип её перебивает
 # v70: AO обновляем после всех _process (Balance IK боевой стойки
 # раздвигает ноги уже после Climber) — иначе тени оставались
 # как в обычной стойке
 call_deferred("update_foot_ao")
 var sk=model.get_node_or_null("Char/Skeleton3D")
 if sk:
  var hi=sk.find_bone("Head")
  if hi>=0:sk.set_bone_pose_scale(hi,Vector3.ONE*HEAD_SCALE)
 hair_physics(dt)

func start_kick()->bool:
 # v85: пинок ногой (трупы пинаются на F/J) — анимация
 # персонажа обязательна, труба без замаха не улетает
 if dead or sitting or swimming or bag_open or editor_open or chat_open:return false
 if kick_t>=0.0 or attack_t>0.0 or pickup_phase!=0 or reaction>0.0:return false
 kick_t=0.0
 kick_struck=false
 return true
func kick_pose():
 # Поза пинка из SkyCliff_Kick_v8 (RiderGear.kick_pose, прочитана
 # и адаптирована): замах, удар ногой через IK к цели впереди,
 # корпус доворачивается, руки в противоход. Контакт на ~0.33 c.
 var sk=model.get_node_or_null("Char/Skeleton3D")
 if not sk or kick_t<0.0:return
 var POSE=preload("res://player/animation/PoseMath.gd")
 var t=kick_t*0.74
 var weight=smoothstep(0.0,0.2,t)*(1.0-smoothstep(0.48,0.74,t))
 var wind=smoothstep(0.04,0.21,t)*(1.0-smoothstep(0.21,0.33,t))
 var strike=smoothstep(0.21,0.36,t)*(1.0-smoothstep(0.39,0.61,t))
 var back=smoothstep(0.39,0.54,t)*(1.0-smoothstep(0.54,0.72,t))
 var left=POSE.gp(sk,"Foot.L")
 var right=POSE.gp(sk,"Foot.R")
 var hip=sk.find_bone("Hips")
 sk.set_bone_pose_position(hip,sk.get_bone_pose_position(hip)+Vector3(0.095*weight,-0.055*weight,0.057*strike))
 POSE.turn(sk,"Hips",12.0*strike-8.0*wind,0.0)
 POSE.turn(sk,"Spine",13.0*wind-20.0*strike,9.0*wind-12.0*strike)
 POSE.turn(sk,"Chest",4.0*wind-7.0*strike,3.0*wind)
 POSE.turn(sk,"Head",0.0,12.0*weight)
 POSE.turn(sk,"UpperArm.L",0.0,26.0*wind-36.0*strike)
 POSE.turn(sk,"UpperArm.R",0.0,-23.0*wind+27.0*strike)
 var goal=right.origin+Vector3(0.054*strike,0.18*wind+0.284*strike+0.147*back,-0.239*wind+0.785*strike+0.09*back)
 POSE.ik(sk,"Thigh.L","Shin.L","Foot.L",left.origin,Vector3(0.16,0,1))
 POSE.set_basis(sk,"Foot.L",left.basis)
 POSE.ik(sk,"Thigh.R","Shin.R","Foot.R",goal,Vector3(-0.15,0,1))
 POSE.set_basis(sk,"Foot.R",Basis(Vector3.RIGHT,0.65*wind-0.24*strike+0.23*back)*right.basis)
func rabbit_pose(bal,sk)->void:
 # v87: сидим верхом — держимся руками за основание ушей кролика,
 # ноги разведены по бокам в стремена. Поверх клипа Seated.
 if rabbit_ride==null or not is_instance_valid(rabbit_ride):return
 var POSE=preload("res://player/animation/PoseMath.gd")
 var weight=1.0
 if rabbit_mount_t>=0.0:weight=smoothstep(.30,.85,rabbit_mount_t)
 var inv:Transform3D=sk.global_transform.affine_inverse()
 for side in ["L","R"]:
  var sx:float=1.0 if side=="L" else -1.0
  var ear_world:Vector3=rabbit_ride.global_transform*Vector3(sx*.28,2.95,1.45)
  bal.arm(sk,side,inv*ear_world,weight,Vector3(sx*.55,-.75,-.35))
  var stirrup_world:Vector3=rabbit_ride.global_transform*Vector3(sx*.95,1.45,.10)
  var foot_goal:Vector3=inv*stirrup_world
  var foot_basis=POSE.gp(sk,"Foot."+side).basis
  POSE.ik(sk,"Thigh."+side,"Shin."+side,"Foot."+side,foot_goal,Vector3(sx*.85,.15,.55))
  POSE.set_basis(sk,"Foot."+side,foot_basis)
 POSE.turn(sk,"Spine",0.0,7.0*weight) # v90: сидим прямее, не заваливаемся назад
 POSE.turn(sk,"Chest",0.0,5.0*weight)
 POSE.turn(sk,"Head",0.0,-3.0*weight)

func collide_monsters():
 # v85: сквозь монстров больше не ходим. У врагов нет физических
 # тел (аналитические), поэтому после move_and_slide выталкиваем
 # героя из горизонтального круга каждого живого монстра.
 var host=get_parent()
 if host==null:return
 var f=host.get("forest")
 if f==null:return
 for foe in f.foes:
  if not is_instance_valid(foe):continue
  var hp=foe.get("hp")
  if hp!=null and float(hp)<=0.0:continue # труп не стена, лут на E
  if foe.get("tamed")==true and foe.get("kind")!="rabbit":continue # v90: сквозь кролика не ходим, он большой
  var fp:Vector3=foe.global_position
  if absf(fp.y-global_position.y)>1.7:continue # летающие над головой
  var r=0.45
  var path:String=foe.get_script().resource_path if foe.get_script() else ""
  if path.ends_with("Ent.gd"):r=1.15
  elif path.ends_with("Boar.gd"):r=0.75
  elif path.ends_with("Skeleton.gd"):r=0.50
  var g=foe.get("girth")
  if g!=null:r=maxf(r,float(g))
  var d=Vector2(global_position.x-fp.x,global_position.z-fp.z)
  var min_d=r+0.34
  var len=d.length()
  if len<min_d:
   if len<0.001:d=Vector2(sin(yaw),cos(yaw));len=1.0
   var push=d/len*min_d
   global_position.x=fp.x+push.x
   global_position.z=fp.z+push.y
   var n=Vector3(push.x,0,push.y).normalized()
   var into=velocity.dot(n)
   if into<0.0:velocity-=n*into

func hair_physics(dt):
 if dt<=0.:return
 # v33: основание/середина намертво (вес в COLOR_0.r меша), самые
 # кончики едва заметно отстают: sway максимум 8 мм, поворот 5 мм.
 # Posed-коллизии нет — она размазывала пряди (bind vs поза).
 var local=model.basis.inverse()*velocity
 var turn=wrapf(model.rotation.y-hair_prev_yaw,-PI,PI)/maxf(dt,.001)
 hair_prev_yaw=model.rotation.y
 var target=Vector3(tanh(-local.x*.16)*.004,
  clampf(-velocity.y*.0015,-.003,.004),
  tanh(-local.z*.16)*.004)
 hair_vel+=(target-hair_sway)*11.*dt-hair_vel*6.0*dt
 hair_sway+=hair_vel*dt
 hair_sway=hair_sway.limit_length(.006)
 hair_tip_vel+=(hair_sway*1.35-hair_tip)*5.*dt-hair_tip_vel*4.6*dt
 hair_tip+=hair_tip_vel*dt
 hair_tip=hair_tip.limit_length(.008)
 var turn_target=clampf(-turn*.004,-.005,.005)
 hair_turn_vel+=(turn_target-hair_turn)*8.*dt-hair_turn_vel*5.5*dt
 hair_turn+=hair_turn_vel*dt
 hair_turn=clampf(hair_turn,-.005,.005)
 var hair=model.get_node_or_null("Char/Skeleton3D/Hair")
 var skel=model.get_node_or_null("Char/Skeleton3D")
 if hair:
  var m=hair.get_surface_override_material(0)
  if m is ShaderMaterial:
   m.set_shader_parameter("sway",hair_sway)
   m.set_shader_parameter("sway_tip",hair_tip)
   m.set_shader_parameter("turn_lag",hair_turn)
 # ткань полотенчиков: отстаёт сильнее волос, болтается как ткань
 var cloth_target=Vector3(clampf(-local.x*.016,-.04,.04)+clampf(turn*.014,-.03,.03),
  clampf(-velocity.y*.010,-.035,.045),
  clampf(-local.z*.016,-.04,.04))
 cloth_vel+=(cloth_target-cloth_sway)*13.*dt-cloth_vel*6.*dt
 cloth_sway+=cloth_vel*dt
 cloth_sway=cloth_sway.limit_length(.028)
 var outfit=model.get_node_or_null("Char/Skeleton3D/Outfit")
 if outfit:
  for i in outfit.mesh.get_surface_count():
   var om=outfit.get_surface_override_material(i)
   if om is ShaderMaterial:
    om.set_shader_parameter("sway",cloth_sway)
func busy_except_attack():
 return dead or bag_open or bag_closing or sitting or climbing or sliding or action_t>0 or pickup_phase>0 or reaction>0
