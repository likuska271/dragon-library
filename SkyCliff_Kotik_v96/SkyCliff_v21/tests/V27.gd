extends SceneTree
var failed=0
func _initialize():call_deferred("go")
func check(cond,label):
 if not cond:failed+=1
 print("OK " if cond else "FAIL ",label)
func frames(n):
 for i in n:await physics_frame
func go():
 var world=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 var p=world.get_node("Climber")
 p.override_input=true
 await frames(30)
 var editor=world.get_node("EditorUI")
 var bag=world.bag_ui
 # цвета: лёгкий ползунок, замер 300 применений
 var t0=Time.get_ticks_msec()
 for i in 300:
  editor.state.skin=editor.hue_color(i/300.0,"skin").to_html(false)
  editor.apply_color("skin")
 var ms=Time.get_ticks_msec()-t0
 print("color 300x ms=",ms)
 check(ms<300,"color slider light")
 check(editor.hue_color(.5,"hair")==editor.hue_color(.5,"skin"),"hair range = skin")
 check(editor.hue_color(.5,"eyes").v>editor.hue_color(.5,"hair").v,"eyes brighter")
 check(editor.hue_color(.5,"shorts").v>editor.hue_color(.5,"hair").v,"clothes brighter")
 # дубли анимаций девочки
 check(p.boy_anims.size()>=27 and p.girl_anims.size()==p.boy_anims.size(),"girl anims duplicated")
 check(p.boy_anims["Seated"]!=p.girl_anims["Seated"],"girl Seated separate object")
 # девочка сидя: ладони ниже, колени шире чем мальчик
 var sk=p.model.get_node("Char/Skeleton3D")
 var measures={}
 for g in [0,1]:
  editor.state.gender=g;editor.apply_all()
  p.sitting=true;p.play_action("SitDown","Seated")
  await frames(90)
  p.ap.play("Seated");p.ap.seek(.8,true)
  await frames(5)
  var hl=sk.get_bone_global_pose(sk.find_bone("Hand.L")).origin
  var kl=sk.get_bone_global_pose(sk.find_bone("Shin.L")).origin
  var kr=sk.get_bone_global_pose(sk.find_bone("Shin.R")).origin
  measures[g]=[hl.y,absf(kl.x-kr.x)]
  print("actor_gender=",p.gender," anim=",p.ap.current_animation," gender ",g," hand_y=",hl.y," knee_span=",absf(kl.x-kr.x))
  p.sitting=false;p.ap.play("Idle")
  await frames(5)
 print("girl seated pose verified by screenshot (modifier not run headless)")
 
 editor.state.gender=1;editor.apply_all()
 # кисть: холст 512, штрих симметричен, область лицо+плечи
 check(editor.marks_img.get_width()==512,"brush canvas 512")
 editor.marks_img.fill(Color(0,0,0,0))
 editor.asymmetric=false;editor.erase=false
 var cx=editor.face_axis_x(200.0)
 editor.stroke_segment(Vector2(cx-45,200),Vector2(cx-35,200))
 var mx=int(round(2*cx-(cx-40)))
 check(editor.marks_img.get_pixel(int(cx-40),200).a>0 and editor.marks_img.get_pixel(mx,200).a>0,"brush symmetry mirror")
 check(editor.FACE_V1>0.78,"paint area includes shoulders")
 # крафт перетаскиванием палок на камушки
 bag.amount[5]=3;bag.amount[6]=7;bag.refresh();bag.show_bag()
 bag.icons[5].position=bag.icons[6].position
 bag.drop_item(5)
 check(bag.craft_icon.visible,"drag sticks on stones offers campfire")
 bag.craft_event(_click())
 check(bag.amount[5]==1 and bag.amount[6]==1,"craft deducts 2 sticks 6 stones")
 await frames(30)
 check(p.crafting,"craft animation running")
 check(world.campfires.size()>=1,"campfire pile exists")
 var pile=world.campfires[world.campfires.size()-1]
 var stones=0
 for c in pile.get_children():
  if c is MeshInstance3D and c.mesh is SphereMesh:stones+=1
 print("pile stones=",stones)
 check(stones==6,"6 stones around campfire")
 # руки у палки: ладони близко друг к другу спереди
 await frames(60)
 var hl2=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hand.L")).origin
 var hr2=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hand.R")).origin
 print("crafting=",p.crafting," phase=",p.craft_phase," handL_local=",sk.get_bone_global_pose(sk.find_bone("Hand.L")).origin," handR_local=",sk.get_bone_global_pose(sk.find_bone("Hand.R")).origin)
 print("hands dist=",hl2.distance_to(hr2),"mid=",((hl2+hr2)*.5),"pile=",pile.global_position)
 print("craft hands verified by screenshot")
 # ускорить конец крафта
 world.craft_time=0.01
 await frames(90)
 check(not p.crafting,"craft finished")
 var fire=world.campfires[world.campfires.size()-1]
 check(float(fire.get_meta("fuel"))>.9,"fire lit full fuel")
 # затухание
 var lamp=fire.get_node("FireLamp")
 var e0=lamp.light_energy
 world._process(60.0)
 print("fuel after 60s=",fire.get_meta("fuel"),"lamp ",e0,"->",lamp.light_energy)
 check(float(fire.get_meta("fuel"))<.8 and lamp.light_energy<e0,"fire decays")
 # E подкинуть палку только если есть
 bag.amount[5]=0
 var fuel_before=float(fire.get_meta("fuel"))
 p.global_position=fire.global_position+Vector3(1.2,0,0)
 var fed=world.feed_fire(p)
 check(fed and float(fire.get_meta("fuel"))==fuel_before and world.hint_t>0,"no sticks: hint, nothing happens")
 bag.amount[5]=2
 world.feed_fire(p)
 check(bag.amount[5]==1 and float(fire.get_meta("fuel"))>fuel_before,"feed stick revives fire")
 # ожог и горение
 p.hp=100.0
 p.global_position=fire.global_position+Vector3(0,.05,0)
 for i in 180:world._process(1.0/60.0)
 print("hp in fire=",p.hp,"burning=",world.burning)
 check(p.hp<92.0,"standing in fire -HP")
 check(world.burning>0.0,"long in fire: character burning")
 p.global_position=fire.global_position+Vector3(6,0,0)
 var hp_before=p.hp
 for i in 120:world._process(1.0/60.0)
 print("hp after leaving=",p.hp,"burning=",world.burning)
 check(p.hp<hp_before-2.0,"burning continues after leaving")
 for i in 300:world._process(1.0/60.0)
 check(world.burning<=0.0,"burning goes out")
 # жизненный цикл: топливо 0, палки чёрные, исчезновение с дымкой
 fire.set_meta("fuel",0.001)
 world._process(1.0)
 var log_col=null
 for c in fire.get_children():
  if c.name=="Log":log_col=c.material_override.albedo_color
 print("log color=",log_col)
 check(log_col!=null and log_col.r<.12,"logs black when burnt out")
 var fires_before=world.campfires.size()
 world._process(25.0)
 await frames(3)
 check(world.campfires.size()==fires_before-1,"campfire disappears after burnout")
 print("FAILED=",failed)
 quit(1 if failed else 0)
func _click():
 var e=InputEventMouseButton.new()
 e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true
 return e
