extends Node3D
var route
var meadow_material=ShaderMaterial.new()
var points=[]
var hud:Label
var status:Label
var hp_fill:Panel
var hp_label:Label
var stamina_fill:Panel
var elapsed=0.0
var level=1.
var announce=0.
var env=Environment.new()
var sun=DirectionalLight3D.new()
var fill=DirectionalLight3D.new()
var sky_mat:ShaderMaterial
var cycle
var forest
var flag_lamps=[]
func lighting():
 # базовые энергии даёт суточный цикл (старт = v46), F7/F8/F9 — множитель level
 sun.light_energy=(cycle.sun_energy if cycle else .84)*level
 fill.light_energy=(cycle.fill_energy if cycle else .24)*level
 env.ambient_light_energy=(cycle.ambient_energy if cycle else .245)*level

var dummy:Node3D
var dummy_swing:Node3D
var recoil_at=-10.0
var recoil_power=1.0
var bag3d:Node3D
var mote_mm:MultiMeshInstance3D
var hud_cache=""; var status_cache=""
var bag_ui
const DUMMY_POS=Vector3(1.9,0.52,11.5) # манекен у края тропы новой карты, y номинальная — точная земля в build_dummy
var dummy_pos=DUMMY_POS # фактическая позиция на земле (v68)
const WEAPON_POS=Vector3(3.97,0.1,14.2)
func part(parent:Node,pos:Vector3,size:Vector3,col:String,shape:int=0,solid:bool=false)->MeshInstance3D:
 var mi=MeshInstance3D.new()
 match shape:
  1:
   var sm=SphereMesh.new(); sm.radius=.5; sm.height=1.0; sm.radial_segments=24; sm.rings=12; mi.mesh=sm
  2:
   var cm=CylinderMesh.new(); cm.top_radius=.5; cm.bottom_radius=.5; cm.height=1.0; cm.radial_segments=24; mi.mesh=cm
  3:
   var cap=CapsuleMesh.new(); cap.radius=.5; cap.height=1.0; cap.radial_segments=16; mi.mesh=cap
  _:
   var bm=BoxMesh.new(); bm.size=Vector3.ONE; mi.mesh=bm
 mi.position=pos; mi.scale=size
 var mat=StandardMaterial3D.new(); mat.albedo_color=Color(col); mat.roughness=.75
 mi.material_override=mat
 parent.add_child(mi)
 if solid:
  var body=StaticBody3D.new(); body.position=pos
  var cs=CollisionShape3D.new(); var bs=BoxShape3D.new(); bs.size=size; cs.shape=bs
  body.add_child(cs); parent.add_child(body)
 return mi
func build_dummy():
 # Манекен-мишень точь-в-точь по DragonStudio build_dummy (main.gd):
 # основание и столб с коллизией, верх качается от ударов (recoil).
 var oak="8A5A33"
 # v68: манекен стоял на фиксированной y=0.05, а земля новой карты тут
 # ~0.5-0.96 — был всажен в землю по пояс. Ставим на рельеф, на ровное
 # место у края тропы (раньше ещё и на крутом склоне).
 dummy_pos=Vector3(DUMMY_POS.x,forest.surface_h(DUMMY_POS.x,DUMMY_POS.z),DUMMY_POS.z)
 part(self,dummy_pos+Vector3.UP*.045,Vector3(1.12,.09,1.12),oak,2,true)
 part(self,dummy_pos+Vector3.UP*.76,Vector3(.55,1.55,.52),oak,0,true)
 dummy=Node3D.new(); dummy.name="Dummy"; dummy.position=dummy_pos
 dummy.rotation.y=PI/2 # мишень +Z смотрит на героя у спавна
 add_child(dummy)
 dummy_swing=Node3D.new(); dummy.add_child(dummy_swing)
 part(dummy_swing,Vector3(0,.91,0),Vector3(.68,.52,.58),"9F593B",3)
 part(dummy_swing,Vector3(0,1.17,0),Vector3(1.84,.155,.18),oak)
 part(dummy_swing,Vector3(0,1.72,0),Vector3(.54,.56,.54),"F5BE66",1)
 part(dummy_swing,Vector3(0,1.82,0),Vector3(.56,.065,.56),"8F3E33",2)
 for i in [-1,1]:
  part(dummy_swing,Vector3(float(i)*.115,1.69,.257),Vector3(.048,.067,.028),"35243B",1)
  part(dummy_swing,Vector3(float(i)*.82,1.17,0),Vector3(.32,.33,.34),"8F3E33",1)
 for i in 5:
  var w=.68-float(i)*.132
  part(dummy_swing,Vector3(0,1.04,.365+float(i)*.032),Vector3(w,w,.055),"9A4A3A" if i%2==0 else "E8D9B0",1)
var dropped=[]
var resource_respawns=[] # {id,pos,t} камушки/палочки по миру
const RESPAWN_SECONDS={"stick":60.0,"stone":90.0}
var campfires=[]
var craft_time=10.0
var burn_time=0.0
var burning=0.0
var burn_fx
var death_rect:ColorRect
var death_label:Label
var death_count:Label
const FIRE_SAFE_DIST=0.82 # сидение у костра: дальше радиуса ожога 0.55
var hint_t=0.0
var hint_text=""
func ground_transform(x:float,z:float,forward:Vector3,lift:float,ref_y:float=-9999.0)->Transform3D:
 # Предмет на земле под собой (v71): точная поверхность видимого меша
 # террейна, наклон по склону. Луч вниз дополнительно ловит мостик/
 # камень/арку под предметом, если он брошен на них (ref_y — высота
 # ног героя): попадание заметно выше ref_y — это ствол/стена над
 # предметом, его игнорируем и берём террейн.
 var sy:float=forest.surface_h(x,z)
 var up:Vector3=forest.surface_normal(x,z)
 if ref_y>-9000.0 and is_inside_tree():
  var from:=Vector3(x,maxf(ref_y,sy)+2.0,z)
  var q:=PhysicsRayQueryParameters3D.create(from,Vector3(x,minf(sy,ref_y)-1.5,z),1)
  var hit:Dictionary=get_world_3d().direct_space_state.intersect_ray(q)
  if not hit.is_empty() and (hit.position.y<=ref_y+0.75 or absf(hit.position.y-sy)<0.05):
   sy=hit.position.y; up=hit.normal
 var fwd:=forward-up*forward.dot(up)
 if fwd.length()<0.001:fwd=Vector3(0,0,1)-up*up.z
 fwd=fwd.normalized()
 var side:=up.cross(fwd).normalized()
 var basis:=Basis(side,up,side.cross(up).normalized())
 return Transform3D(basis,Vector3(x,sy,z)+up*lift)
func drop_food(id:String,pos:Vector3,respawn_home=false):
 # v71: y вызывающего НЕ доверяем — раньше сюда приходила высота ног
 # героя (предмет в метре впереди на склоне уходил под землю), высота
 # центра кольца чита или аналитическая ground_h (под видимым мешем).
 # Ставим на точную поверхность меша и наклоняем по склону.
 var n=Node3D.new(); n.name="Drop_"+id; add_child(n)
 var lift=.08
 if id=="tusk":
  var tusk=MeshInstance3D.new()
  tusk.mesh=preload("res://actors/boar/Tusk.res")
  tusk.rotation.x=PI*.5
  n.add_child(tusk)
  lift=.09
 elif id=="stick":
  var st=MeshInstance3D.new(); var cm=CylinderMesh.new()
  cm.top_radius=.022; cm.bottom_radius=.04; cm.height=.8; cm.radial_segments=10
  st.mesh=cm; var bm=StandardMaterial3D.new(); bm.albedo_color=Color("7a5230"); bm.roughness=.95; st.material_override=bm
  st.rotation_degrees=Vector3(90,randf()*180,0); n.add_child(st)
  var tw=MeshInstance3D.new(); var cm2=CylinderMesh.new()
  cm2.top_radius=.01; cm2.bottom_radius=.022; cm2.height=.3; cm2.radial_segments=8
  tw.mesh=cm2; tw.material_override=bm; tw.position=Vector3(.1,.03,.08); tw.rotation_degrees=Vector3(70,30,40); n.add_child(tw)
  lift=.045 # радиус палки .04: лежит на поверхности, не в ней
 elif id=="stone":
  # один большой меш камушка вместо двух (v29)
  var st2=part(n,Vector3(0,0,0),Vector3(.27,.19,.22),"8d8578",1)
  st2.rotation.y=randf()*TAU
  lift=.10 # полувысота .095: раньше .07 — низ камушка был под землёй
 elif id=="apple":
  part(n,Vector3(0,0,0),Vector3(.2,.2,.2),"E34337",1)
  part(n,Vector3(0,.13,0),Vector3(.03,.08,.03),"664124",2)
  lift=.105
 else:
  part(n,Vector3(0,0,0),Vector3(.32,.15,.24),"C5453C",3)
  part(n,Vector3(.05,.07,0),Vector3(.1,.04,.08),"FFF1BE")
  lift=.08
 n.transform=ground_transform(pos.x,pos.z,Vector3(0,0,1),lift,pos.y)
 n.set_meta("drop",true)
 for mi in n.find_children("*","MeshInstance3D",true,false):mi.visibility_range_end=45.0
 dropped.append({"id":id,"node":n,"home":pos if respawn_home else null})
func collect(d):
 if d.get("id","")=="corpse":
  # v72: лут кабана — 2 бивня в сумку, туша исчезает с красным эффектом
  var corpse=d.node
  bag_ui.amount[bag_ui.IDS.find("tusk")]+=2
  bag_ui.save()
  bag_ui.refresh()
  if is_instance_valid(corpse):
   puff(corpse.global_position+Vector3.UP*.35,true)
   if forest and corpse in forest.foes:forest.foes.erase(corpse)
   corpse.queue_free()
  hint_text="Бивни кабана +2";hint_t=2.2
  return
 if d not in dropped:return
 bag_ui.amount[bag_ui.IDS.find(d.id)]+=1
 bag_ui.save()
 bag_ui.refresh()
 # у камушков и палочек по миру время респауна на том же месте
 if d.get("home")!=null and RESPAWN_SECONDS.has(d.id):
  resource_respawns.append({"id":d.id,"pos":d.home,"t":RESPAWN_SECONDS[d.id]})
 d.node.queue_free()
 dropped.erase(d)
func tick_resource_respawns(dt):
 for i in range(resource_respawns.size()-1,-1,-1):
  resource_respawns[i].t-=dt
  if resource_respawns[i].t<=0.0:
   var r=resource_respawns[i]
   resource_respawns.remove_at(i)
   drop_food(r.id,r.pos,true)
func hit_dummy(power:float):
 recoil_at=elapsed; recoil_power=power
func build_weapon():
 # три меча на земле прямо перед спауном, заметно в ряд: всем хватит, E как первый
 var spots=[[Vector3(2.7,0.08,14.9),35],[Vector3(3.97,0.08,14.2),-15],[Vector3(5.2,0.08,14.9),80]]
 for i in spots.size():
  var sword=$Climber.weapon_profile.make_model()
  sword.name="WorldWeapon" if i==0 else "WorldWeapon"+str(i+1)
  # v68: мечи лежали на фиксированной y=0.08 под рельефом (~0.35) —
  # герой оставался без меча. v71: кладём на точную поверхность меша
  # (не аналитическую ground_h) и наклоняем клинок по склону.
  var sp:Vector3=spots[i][0]
  var yaw:=deg_to_rad(float(spots[i][1]))
  var blade_dir:=Vector3(sin(yaw),0,cos(yaw))
  var gt:=ground_transform(sp.x,sp.z,blade_dir,$Climber.weapon_profile.rest_height(),sp.y)
  gt.basis=gt.basis*Basis(Vector3.RIGHT,PI/2) # клинок плашмя по склону
  sword.transform=gt
  add_child(sword)
func blood_fx(at,dir=Vector3.UP,kind="red"):
 # kind: red — кровь кабанов, amber — янтарная жижа энтов; скелеты не кровят
 if kind=="none":return
 var q=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.5,at+Vector3.DOWN*3,1)
 var h=get_world_3d().direct_space_state.intersect_ray(q)
 var gy=h.position.y if not h.is_empty() else at.y-1.0
 var fx=preload("res://weapons/Blood.gd").new();fx.name="Blood"
 add_child(fx);fx.burst(at,dir,gy,kind)
func bag_fx(at):
 # единый эффект открытия/закрытия сумки на всех локациях (v59):
 # фиксированные параметры, без тумана локации и зависимости от FPS
 puff(at,true,false,true)
func puff(at,magic=false,red=false,uniform=false,size_mul=1.0,alpha_mul=1.0):
 var fx=CPUParticles3D.new()
 var mesh=SphereMesh.new()
 mesh.radius=.055
 mesh.height=.11
 mesh.radial_segments=7
 mesh.rings=4
 var mat=StandardMaterial3D.new()
 mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 mat.vertex_color_use_as_albedo=true
 mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 if uniform:mat.disable_fog=true
 mesh.material=mat
 fx.mesh=mesh
 fx.amount=37 if magic else 13
 fx.lifetime=(.44 if magic else .32)*(1.0+.45*(size_mul-1.0))
 if size_mul>1.0:
  fx.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
  fx.emission_sphere_radius=.17*size_mul # облачко, а не одна точка
 fx.one_shot=true
 fx.explosiveness=.92
 fx.direction=Vector3.UP
 fx.spread=82
 fx.initial_velocity_min=.35
 fx.initial_velocity_max=1.52 if magic else .95
 fx.gravity=Vector3.DOWN*1.35
 fx.scale_amount_min=.21*size_mul
 fx.scale_amount_max=(.67 if magic else 1.35)*size_mul
 fx.color_ramp=Gradient.new()
 if magic:
  fx.color_ramp.colors=PackedColorArray([Color("fff6cb"),Color("68f8ff00")])
 else:
  # пыль зависит от времени суток, но ночью НЕ чёрная: пол яркости .46,
  # холодный сине-серый оттенок, в темноте не светится
  var dl=clampf(((cycle.sun_energy if cycle else .84)+(cycle.ambient_energy if cycle else .22)*2.2)/1.15,.46,1.0)
  var tint=(cycle.ambient_color if cycle else Color("c4ccfa")).lerp(Color.WHITE,.72)
  var base=Color("debb87").lerp(Color("9aa3b8"),1.0-dl)
  var c0=base*tint*dl;c0.a=(.30*dl+.10)*alpha_mul
  var c1=Color("fadaad").lerp(Color("aeb6c9"),1.0-dl)*tint*dl;c1.a=0
  fx.color_ramp.colors=PackedColorArray([c0,c1])
 if red:
  fx.name="TuskGlow"
  fx.amount=104
  fx.lifetime=.65
  fx.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
  fx.emission_sphere_radius=.49
  fx.scale_amount_max=1.54
  fx.color_ramp=Gradient.new()
  fx.color_ramp.colors=PackedColorArray([Color("ff4937"),Color("fa0014"),Color("a4001400")])
  fx.color_ramp.offsets=PackedFloat32Array([0.,.42,1.])
 if uniform:
  fx.fixed_fps=60
  fx.local_coords=false
  fx.draw_order=CPUParticles3D.DRAW_ORDER_INDEX
 fx.position=at+Vector3.UP*.07
 fx.finished.connect(fx.queue_free)
 add_child(fx)
 fx.emitting=true
 if magic:
  var lamp=OmniLight3D.new()
  fx.add_child(lamp)
  lamp.light_color=Color("ff0814") if red else Color("78eaff")
  lamp.omni_range=2.85 if red else 1.6
  lamp.light_energy=6. if red else 3.
  lamp.create_tween().tween_property(lamp,"light_energy",0.,.32)
func vessel(root:Node,rows:Array,colors:Array,power:float)->void:
 # vessel() точь-в-точь из camp.gd DragonStudio
 var mesh:=ArrayMesh.new(); var st:=SurfaceTool.new()
 for j in rows.size()-1:
  st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for i in 48:
   for pair in [[0,0],[1,0],[1,1],[0,0],[1,1],[0,1]]:
    var a:float=TAU*(i+pair[0])/48; var r:Vector3=rows[j+pair[1]]
    st.add_vertex(Vector3(signf(cos(a))*pow(absf(cos(a)),power)*r.x,r.y,signf(sin(a))*pow(absf(sin(a)),power)*r.z))
  st.generate_normals(); st.index()
  var m:=StandardMaterial3D.new(); m.albedo_color=Color(colors[j]); m.roughness=.75
  m.cull_mode=BaseMaterial3D.CULL_DISABLED; st.set_material(m); st.commit(mesh)
 var obj:=MeshInstance3D.new(); obj.mesh=mesh; root.add_child(obj)
func build_bag3d():
 # сумка в руках сидящего чара — геометрия и цвета camp.gd setup()
 bag3d=Node3D.new(); bag3d.name="Bag3D"; bag3d.visible=false; add_child(bag3d)
 vessel(bag3d,[Vector3(.155,.012,.09),Vector3(.192,.055,.116),Vector3(.189,.248,.111),Vector3(.181,.285,.104),Vector3(.159,.287,.084),Vector3(.151,.054,.072),Vector3(0,.05,0)],["835543","D9AB82","9B6446","EAB86B","684033","513127"],.56)
 for sd in [-1,1]:
  part(bag3d,Vector3(.194*sd,.118,0),Vector3(.085,.18,.176),"BD8D61")
  part(bag3d,Vector3(.199*sd,.16,0),Vector3(.08,.064,.186),"795048")
  part(bag3d,Vector3(.103*sd,.157,.109),Vector3(.032,.223,.017),"84533E")
  part(bag3d,Vector3(.103*sd,.19,.124),Vector3(.044,.045,.02),"FFCD6A").rotation.z=PI/4
 part(bag3d,Vector3(0,.127,.108),Vector3(.162,.143,.054),"B78457")
 part(bag3d,Vector3(0,.14,.14),Vector3(.063,.063,.017),"F5C571").rotation.z=PI/4
 part(bag3d,Vector3(0,.14,.151),Vector3(.039,.039,.012),"1D8686").rotation.z=PI/4
func scatter_stones():
 for i in 24:
  var z=18.0-i*2.1; var x=forest.path_x(z)+(2.6 if i%2 else -2.6)
  drop_food("stone",Vector3(x,forest.ground_h(x,z),z),true)
func scatter_sticks():
 for i in 20:
  var z=17.0-i*2.4; var x=forest.path_x(z)+(-3.1 if i%2 else 3.1)
  drop_food("stick",Vector3(x,forest.ground_h(x,z),z),true)
func make_stick_model()->MeshInstance3D:
 var st=MeshInstance3D.new(); var cm=CylinderMesh.new()
 cm.top_radius=.022; cm.bottom_radius=.04; cm.height=.8; cm.radial_segments=10
 st.mesh=cm; var bm=StandardMaterial3D.new(); bm.albedo_color=Color("7a5230"); bm.roughness=.95; st.material_override=bm
 return st
func build_campfire(pos:Vector3,lit=true)->Node3D:
 var fire=Node3D.new(); fire.name="Campfire"; add_child(fire)
 # v71: костёр на поверхности меша и по склону, а не на высоте ног героя
 fire.transform=ground_transform(pos.x,pos.z,Vector3(0,0,1),.015,pos.y)
 # ровно 6 камушков кольцом
 for i in 6:
  var a=i/6.*TAU
  var stone=part(fire,Vector3(sin(a)*.48,.07,cos(a)*.48),Vector3(.24,.16,.2),"8d8578",1)
  stone.rotation.y=a
 # 2 палки крест-накрест лежат плоско на земле под буром
 for i in 2:
  var a=i/2.*TAU+.4
  var log=make_stick_model(); log.name="Log"
  log.position=Vector3(sin(a)*.05,.07+i*.045,cos(a)*.05)
  log.basis=(Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,PI/2)).scaled(Vector3(.9,.6,.9))
  fire.add_child(log)
 # хворост шалашиком /\ вверх: низы наружу на земле, верхи сходятся
 # в центре (было \/ концами вверх наружу)
 for i in 5:
  var a=i/5.*TAU+.3
  var twig=make_stick_model(); twig.name="Log"
  twig.position=Vector3(sin(a)*.16,.14,cos(a)*.16)
  twig.basis=(Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,-.95)).scaled(Vector3(.8,.55,.8))
  fire.add_child(twig)
 fire.set_meta("fuel",1.0 if lit else 0.0)
 if lit:
  var lamp=OmniLight3D.new(); lamp.name="FireLamp"; lamp.position.y=.45; lamp.light_color=Color("ff9a3c"); lamp.light_energy=2.6; lamp.omni_range=6.
  fire.add_child(lamp)
  for cfg in [[46,.75,"ff7a1e",.5],[30,1.1,"ffb84d",.32]]:
   var fx=CPUParticles3D.new(); fx.name="Flame"; fx.amount=cfg[0]; fx.lifetime=cfg[1]; fx.emitting=true
   fx.direction=Vector3.UP; fx.spread=16; fx.initial_velocity_min=.7; fx.initial_velocity_max=1.5
   fx.gravity=Vector3.UP*.6; fx.scale_amount_min=.5; fx.scale_amount_max=1.1
   var mesh=SphereMesh.new(); mesh.radius=cfg[3]*.22; mesh.height=cfg[3]*.55; mesh.radial_segments=10; mesh.rings=6
   var mat=StandardMaterial3D.new(); mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
   mat.vertex_color_use_as_albedo=true; mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; mesh.material=mat
   fx.mesh=mesh; fx.position.y=.12
   fx.color_ramp=Gradient.new(); fx.color_ramp.colors=PackedColorArray([Color(cfg[2]),Color("ff3c0000")])
   fire.add_child(fx)
  var smoke=CPUParticles3D.new(); smoke.amount=18; smoke.lifetime=2.6; smoke.emitting=true
  smoke.direction=Vector3.UP; smoke.spread=10; smoke.initial_velocity_min=.5; smoke.initial_velocity_max=.9
  smoke.gravity=Vector3.UP*.25; smoke.scale_amount_min=1.2; smoke.scale_amount_max=2.4
  var smesh=SphereMesh.new(); smesh.radius=.09; smesh.height=.18; smesh.radial_segments=10; smesh.rings=6
  var smat=StandardMaterial3D.new(); smat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
  smat.vertex_color_use_as_albedo=true; smat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; smesh.material=smat
  smoke.mesh=smesh; smoke.position.y=.65
  smoke.color_ramp=Gradient.new(); smoke.color_ramp.colors=PackedColorArray([Color(.45,.45,.5,.4),Color(.6,.6,.65,0)])
  fire.add_child(smoke)
 campfires.append(fire)
 return fire
func feed_fire(climber)->bool:
 # E рядом с костром: подкинуть палочку из сумки, огонь оживает
 for fire in campfires:
  if not is_instance_valid(fire):continue
  if climber.global_position.distance_to(fire.global_position)>2.4:continue
  if bag_ui==null or bag_ui.amount[5]<=0:
   hint_text="Нет палок в рюкзаке";hint_t=2.0
   return true # рядом с костром, но подкинуть нечего
  bag_ui.amount[5]-=1;bag_ui.save();bag_ui.refresh()
  fire.set_meta("fuel",minf(1.0,float(fire.get_meta("fuel",0.0))+.45))
  puff(fire.global_position+Vector3.UP*.4,true)
  return true
 return false
func craft_campfire(climber):
 # сумка исчезает с магическим светом, чар сидит лицом к кучке,
 # палка вертикально между ладоней крутится трением ~10 сек,
 # руки держат её всё время, потом огонь и сидение на C
 puff(climber.global_position+Vector3.UP*.8,true)
 if climber.bag_open:climber.close_bag_now(false)
 climber.velocity=Vector3.ZERO
 var f=climber.model.global_basis.z; f.y=0; f=f.normalized()
 # кучка на безопасном расстоянии: сидение после костра не в огне
 var pos=climber.global_position+f*FIRE_SAFE_DIST # y героя — ориентир луча в build_campfire
 var pile=build_campfire(pos,false)
 pos.y=pile.global_position.y # v71: фактическая земля под кучкой
 # бур: вертикальная палка, кончик в дровах у ближнего края кольца,
 # верх между ладоней; ставит её Balance по ладоням каждый кадр
 var drill=make_drill_model()
 add_child(drill)
 climber.craft_tip=pos-f*.38+Vector3.UP*.10
 climber.crafting=true;climber.craft_phase=0.0;climber.craft_drill=drill
 # меч на время костра кладётся рядом на землю, как при сумке,
 # а не остаётся в руках; встанет — возьмёт обратно (toggle_sit)
 if climber.weapon_equipped:
  climber.bag_ground=true
  climber.craft_weapon_ground=true
  climber.sync_weapon()
 climber.sitting=true
 climber.play_action("SitDown","Seated") # Seated зациклится, поза не замрёт
 var t=0.
 while t<craft_time and climber.crafting and not climber.dead:
  await get_tree().process_frame
  var dt=get_process_delta_time(); t+=dt
  climber.craft_phase=t
 if is_instance_valid(drill):drill.queue_free()
 var finished=climber.crafting and not climber.dead
 climber.crafting=false;climber.craft_drill=null
 if not finished:
  return pile # умер/прервал: кучка осталась незажжённой
 pile.queue_free()
 campfires.erase(pile)
 var fire=build_campfire(pos,true)
 puff(pos+Vector3.UP*.4,true)
 # v33: не встаёт и не садится заново — остаётся сидеть, поза
 # крафта плавно затухает в сидение C (craft_fade в Balance)
 climber.sitting=true
 climber.craft_fade=1.0
 climber.action_t=0.0;climber.action_next=""
 climber.ap.speed_scale=1.
 climber.ap.play("Seated",.6);climber.ap.get_animation("Seated").loop_mode=Animation.LOOP_LINEAR
 return fire
func make_drill_model()->Node3D:
 var drill=Node3D.new(); drill.name="Drill"
 var shaft=MeshInstance3D.new()
 var cm=CylinderMesh.new()
 cm.top_radius=.020; cm.bottom_radius=.030; cm.height=.52; cm.radial_segments=10
 shaft.mesh=cm
 var bm=StandardMaterial3D.new(); bm.albedo_color=Color("8a5f36"); bm.roughness=.95
 shaft.material_override=bm
 drill.add_child(shaft)
 # сучок сбоку у верха: видно, как бур крутится между ладоней
 var nub=MeshInstance3D.new()
 var nm=CylinderMesh.new()
 nm.top_radius=.008; nm.bottom_radius=.014; nm.height=.13; nm.radial_segments=8
 nub.mesh=nm; nub.material_override=bm
 nub.position=Vector3(.055,.15,0); nub.rotation.z=1.15
 drill.add_child(nub)
 var knob=MeshInstance3D.new()
 var km=SphereMesh.new(); km.radius=.032; km.height=.064; km.radial_segments=10; km.rings=6
 knob.mesh=km; knob.material_override=bm; knob.position.y=.27
 drill.add_child(knob)
 return drill
func on_player_death():
 burning=0.0;burn_time=0.0;hint_t=0.0
func on_player_respawn():
 if death_rect:death_rect.color.a=0.0
 if death_label:death_label.visible=false
 if death_count:death_count.visible=false
func build_burn_fx()->Node3D:
 # огонь горения там, где касался костёр: ноги, колени, шортики и
 # полотенчики спереди/сзади/сбоку, а не одна точка между ног
 var root=Node3D.new();root.name="BurnFx"
 var spots=[[Vector3(-.16,.06,.04),10],[Vector3(.16,.06,.04),10],
  [Vector3(-.17,.34,.02),8],[Vector3(.17,.34,.02),8],
  [Vector3(-.18,.52,.06),6],[Vector3(.18,.52,.06),6],
  [Vector3(0,.66,.17),10],[Vector3(0,.66,-.17),10],
  [Vector3(-.25,.60,0),7],[Vector3(.25,.60,0),7]]
 for cfg in spots:
  var fx=CPUParticles3D.new();fx.amount=cfg[1];fx.lifetime=.5
  fx.direction=Vector3.UP;fx.spread=26
  fx.initial_velocity_min=.5;fx.initial_velocity_max=1.0
  fx.gravity=Vector3.UP*.5;fx.scale_amount_min=.4;fx.scale_amount_max=.8
  fx.fixed_fps=30
  var bm2=SphereMesh.new();bm2.radius=.032;bm2.height=.08;bm2.radial_segments=8;bm2.rings=4
  var bmat=StandardMaterial3D.new();bmat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
  bmat.vertex_color_use_as_albedo=true;bmat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  bm2.material=bmat;fx.mesh=bm2
  fx.color_ramp=Gradient.new()
  fx.color_ramp.colors=PackedColorArray([Color("ff8a2a"),Color("ff3c0000")])
  fx.position=cfg[0]
  root.add_child(fx)
 $Climber.model.add_child(root)
 return root
func build_cheat_sheet():
 # v89: чит-лист на F1 (читы, клавиши, спавн предметов в рюкзак)
 var sheet=preload("res://ui/CheatSheet.gd").new()
 sheet.name="CheatSheet"; sheet.climber=$Climber; add_child(sheet)
func build_forest():
 forest=preload("res://world/forest/ForestMap.gd").new()
 forest.name="MountainForest"; forest.hero=$Climber
 add_child(forest); forest.build()
func go_wild(): # U — быстрый переход к каменной арке
 $Climber.reset(false)
 $Climber.global_position=Vector3(forest.arch_x(),forest.ground_h(forest.arch_x(),-13.0)+0.15,-13.0)
 $Climber.reset_physics_interpolation()
func _ready():
 bag_ui=preload("res://ui/Bag.gd").new(); bag_ui.name="BagUI"; bag_ui.climber=$Climber; add_child(bag_ui)
 var editor=preload("res://ui/Editor.gd").new(); editor.name="EditorUI"; editor.climber=$Climber; add_child(editor)
 var skills=preload("res://ui/Skills.gd").new(); skills.name="Skills"; skills.hero=$Climber; add_child(skills)
 var chat=preload("res://ui/Chat.gd").new(); chat.name="ChatUI"; chat.climber=$Climber; add_child(chat)
 build_forest()
 (func(): if not $Climber.override_input: editor.open_editor()).call_deferred()
 build_dummy()
 build_cheat_sheet()
 scatter_sticks()
 scatter_stones()
 build_weapon()
 build_bag3d()
 route=[[0,0,0,1],[0,0,0,1],[0,0,0,1],[0,0,0,1],[0,0,0,1],[0,0,0,1],[0,0,0,1],[0,0,0,1],[0,0,0,1]]
 var sky=Sky.new()
 var sm=ShaderMaterial.new()
 sm.shader=preload("res://world/sky/Sunset.gdshader")
 sm.set_shader_parameter("dusk",preload("res://world/sky/Dusk.jpg"))
 sky_mat=sm
 sky.sky_material=sm
 env.sky=sky
 env.background_mode=Environment.BG_SKY
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("c4ccfa")

 env.ambient_light_sky_contribution=0.0
 env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 env.tonemap_exposure=0.98 # контрастнее, меньше молочного пересвета
 env.fog_enabled=true
 env.fog_density=.006
 env.fog_light_color=Color("e1b5c5")
 env.fog_sky_affect=.07
 env.fog_sun_scatter=.025
 var world=WorldEnvironment.new()
 world.environment=env
 add_child(world)

 add_child(sun)
 sun.look_at(Vector3(.56,-.56,.795))
 sun.light_color=Color("ffcc92")

 sun.shadow_enabled=true
 sun.directional_shadow_max_distance=34 if OS.has_feature("web") else 65
 sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if OS.has_feature("web") else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
 sun.shadow_bias=.045
 sun.shadow_blur=10.0 # v54: действительно мягкие тени, 3.4 давало резкий край
 sun.shadow_opacity=.68 # легче тень — край не режет глаз
 sun.light_angular_distance=6.0
 sun.directional_shadow_blend_splits=true # без резкой границы между сплитами

 add_child(fill)
 fill.look_at(Vector3(.55,-.45,-.66))
 fill.light_color=Color("ffdac2")
 lighting()
 # rim-подсветка героя шейдером (Compatibility: fresnel-оверлей, без Forward+ glow)
 var rim_sh=Shader.new()
 rim_sh.code="shader_type spatial;\nrender_mode blend_add, depth_draw_never, cull_back, unshaded;\nvoid fragment(){float f=pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),2.8);ALBEDO=vec3(1.,.82,.55);ALPHA=f*.26;}"
 var rim_mat=ShaderMaterial.new(); rim_mat.shader=rim_sh
 for mi in $Climber.model.find_children("*","MeshInstance3D",true,false):mi.material_overlay=rim_mat
 cycle=preload("res://world/sky/DayCycle.gd").new()
 cycle.name="DayCycle"; add_child(cycle); cycle.setup(self)
 var layer=CanvasLayer.new()
 add_child(layer)
 hud=label(layer,19)
 hud.position=Vector2(28,22)
 # полоски HP и выносливости вернули в HUD (v66)
 var hp_bg=Panel.new();hp_bg.position=Vector2(28,50);hp_bg.size=Vector2(220,16)
 var hbs=StyleBoxFlat.new();hbs.bg_color=Color(.12,.05,.06,.78);hbs.border_color=Color("c9a24d");hbs.set_border_width_all(1);hbs.set_corner_radius_all(4)
 hp_bg.add_theme_stylebox_override("panel",hbs);layer.add_child(hp_bg)
 hp_fill=Panel.new();hp_fill.position=Vector2(29,51);hp_fill.size=Vector2(218,14)
 var hfs=StyleBoxFlat.new();hfs.bg_color=Color("d94f4f");hfs.set_corner_radius_all(3)
 hp_fill.add_theme_stylebox_override("panel",hfs);layer.add_child(hp_fill)
 hp_label=label(layer,13);hp_label.position=Vector2(34,50);hp_label.text="HP 100"
 var st_bg=Panel.new();st_bg.position=Vector2(28,70);st_bg.size=Vector2(220,12)
 var sbs=StyleBoxFlat.new();sbs.bg_color=Color(.04,.10,.08,.78);sbs.border_color=Color("c9a24d");sbs.set_border_width_all(1);sbs.set_corner_radius_all(4)
 st_bg.add_theme_stylebox_override("panel",sbs);layer.add_child(st_bg)
 stamina_fill=Panel.new();stamina_fill.position=Vector2(29,71);stamina_fill.size=Vector2(218,10)
 var sfs=StyleBoxFlat.new();sfs.bg_color=Color("4fd8a8");sfs.set_corner_radius_all(3)
 stamina_fill.add_theme_stylebox_override("panel",sfs);layer.add_child(stamina_fill)
 status=label(layer,17)
 status.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
 status.position=Vector2(28,get_viewport().get_visible_rect().size.y-52)
 # экран смерти: затемнение, «Ты умер» и счётчик 5 секунд
 var dlayer=CanvasLayer.new();dlayer.layer=10;add_child(dlayer)
 death_rect=ColorRect.new();death_rect.color=Color(.05,.03,.12,0)
 death_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
 death_rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
 dlayer.add_child(death_rect)
 death_label=label(dlayer,44);death_label.text="Ты умер"
 death_label.anchor_left=.5;death_label.anchor_right=.5;death_label.anchor_top=.5;death_label.anchor_bottom=.5
 death_label.offset_left=-110;death_label.offset_right=110;death_label.offset_top=-170;death_label.offset_bottom=-105
 death_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 death_label.visible=false
 death_count=label(dlayer,84);death_count.text="5"
 death_count.anchor_left=.5;death_count.anchor_right=.5;death_count.anchor_top=.5;death_count.anchor_bottom=.5
 death_count.offset_left=-60;death_count.offset_right=60;death_count.offset_top=-100;death_count.offset_bottom=10
 death_count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 death_count.visible=false
func label(parent,size):
 var l=Label.new()
 parent.add_child(l)
 l.add_theme_font_size_override("font_size",size)
 l.add_theme_color_override("font_color",Color("fff1cb"))
 l.add_theme_color_override("font_outline_color",Color(.06,.05,.14,.82))
 l.add_theme_constant_override("outline_size",5)
 return l
func hp_regen_rate(near_fire:bool,sitting:bool)->float:
 # точные цифры пользователя: у костра 3 HP/сек, сидя 1 HP/сек,
 # сидя у костра сумма 4 HP/сек; стоя вдали от костра база 0.25
 if near_fire and sitting:return 4.0
 if near_fire:return 3.0
 if sitting:return 1.0
 return 0.25
func _process(dt):
 tick_resource_respawns(dt)
 var rt=elapsed-recoil_at
 if dummy_swing:
  dummy_swing.rotation.x=deg_to_rad(18.0*recoil_power*sin(16.0*rt)*exp(-5.0*rt)) if rt<.65 else 0.0
 if bag3d:
  bag3d.visible=$Climber.bag_ground
  if bag3d.visible:
   var f=$Climber.model.global_basis.z; f.y=0; f=f.normalized()
   var bp=$Climber.global_position+f*.155
   # v71: сумка на поверхности меша под собой, по склону
   bag3d.global_transform=ground_transform(bp.x,bp.z,f,.005,bp.y)
 # HP: у костра восстанавливается намного быстрее
 var near_fire=false
 for fire in campfires:
  if not is_instance_valid(fire):continue
  # огонь постепенно меньше и затухает со временем
  var fuel=maxf(0.0,float(fire.get_meta("fuel",0.0))-dt/240.0)
  fire.set_meta("fuel",fuel)
  var lamp=fire.get_node_or_null("FireLamp")
  if lamp:lamp.light_energy=2.6*fuel;lamp.omni_range=1.5+4.5*fuel
  for child in fire.get_children():
   if child.name=="Flame":
    child.scale=Vector3.ONE*maxf(.02,fuel)
    child.emitting=fuel>.02
  for child in fire.get_children():
   if child.name=="Log":
    # палки чернеют по мере затухания
    child.material_override.albedo_color=Color("7a5230").lerp(Color("14100c"),1.0-fuel)
  if fuel<=0.0:
   # огня полностью нет, чёрные палки ещё полежат и костёр исчезнет
   var dead=float(fire.get_meta("dead_t",0.0))+dt
   fire.set_meta("dead_t",dead)
   if dead>20.0:
    puff(fire.global_position+Vector3.UP*.25,true) # магическая дымка
    campfires.erase(fire);fire.queue_free();continue
  if fuel>.05 and $Climber.global_position.distance_to(fire.global_position)<3.2:near_fire=true
 # ожог в огне и горение после долгого стояния на костре
 var in_fire=false
 for fire in campfires:
  if is_instance_valid(fire) and float(fire.get_meta("fuel",0.0))>.1 and $Climber.global_position.distance_to(fire.global_position)<.55:
   in_fire=true
 if in_fire:
  burn_time+=dt
  $Climber.hp=maxf(0.0,$Climber.hp-8.0*dt)
  if burn_time>2.5:burning=4.0
 else:
  burn_time=maxf(0.0,burn_time-dt*2.0)
 if $Climber.dead:
  burning=0.0;burn_time=0.0
 if burning>0.0:
  if not in_fire:burning-=dt
  $Climber.hp=maxf(0.0,$Climber.hp-4.0*dt)
  if burn_fx==null or not is_instance_valid(burn_fx):burn_fx=build_burn_fx()
  for fx in burn_fx.get_children():fx.emitting=true
 elif burn_fx and is_instance_valid(burn_fx):
  for fx in burn_fx.get_children():fx.emitting=false
 if $Climber.hp<=0.0 and not $Climber.dead:$Climber.die()
 # экран смерти и счётчик 5 секунд после падения
 if death_rect:
  if $Climber.dead:
   var t=$Climber.death_t
   death_rect.color.a=.38*smoothstep(.8,1.6,t)*(1.-smoothstep(5.9,6.25,t))
   death_label.visible=t>=.9
   var left=$Climber.DEATH_COUNT-maxf(0.0,t-$Climber.DEATH_FALL)
   death_count.visible=t>=$Climber.DEATH_FALL
   death_count.text=str(clampi(int(ceil(left)),1,5))
  elif death_rect.color.a>0.0 or death_label.visible:
   death_rect.color.a=0.0;death_label.visible=false;death_count.visible=false
 if $Climber.hp>0 and $Climber.hp<100 and burning<=0.0 and not in_fire:
  $Climber.hp=minf(100.,$Climber.hp+dt*hp_regen_rate(near_fire,$Climber.sitting))
  if near_fire and randf()<dt*.8:
   var sk=get_node_or_null("Skills")
   if sk:sk.train("recovery",1.2)
 elapsed+=dt
 if mote_mm:
  for i in points.size():
   var p=points[i]; var t=elapsed+p[2]
   var sc=.45+.32*sin(t*2.2)
   mote_mm.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*sc),p[1]+Vector3(.32*sin(t),.27*sin(t*1.5),.34*cos(t*.7))))
 var fog_target:Color=cycle.fog_color if cycle else Color("e1b5c5")
 var amb_target:Color=cycle.ambient_color if cycle else Color("c4ccfa")
 fog_target=fog_target.lerp(Color("6d8577"),.3)
 amb_target=amb_target.lerp(Color("7d968c"),.3)
 env.fog_light_color=env.fog_light_color.lerp(fog_target,dt*2.0)
 env.fog_density=(cycle.fog_density if cycle else .006)*0.85 # v65: туман глубже
 env.fog_sun_scatter=0.0 if cycle and cycle.night_factor>.5 else .025
 env.ambient_light_color=env.ambient_light_color.lerp(amb_target,dt*2.0)
 if hp_fill:
  hp_fill.size.x=218.0*clampf($Climber.hp/100.0,0.0,1.0)
  hp_label.text="HP %d"%int(ceil(maxf($Climber.hp,0.0)))
  stamina_fill.size.x=218.0*clampf($Climber.stamina/100.0,0.0,1.0)
 var hud_new="ГОРНЫЙ ЛЕС    ·    тропа к каменной арке и ручью"
 if hud_new!=hud_cache:hud_cache=hud_new;hud.text=hud_new
 var status_new="WASD движение · Shift бег · Ctrl присед/подкат · Пробел прыжок · E предмет · B сумка · C сесть · ЛКМ удар · Enter чат · R вернуться · F10 Приливная долина"
 if forest and forest.built:
  for foe in forest.foes:
   if is_instance_valid(foe) and foe.hp<=0 and foe.get("blood_kind")=="red" and $Climber.position.distance_to(foe.position)<2.9:
    status_new="E — взять бивни кабана";break
 if $Climber.climbing:status_new="Подтягивание"
 if hint_t>0:
  hint_t-=dt;status_new=hint_text
 announce-=dt
 if announce>0:status_new="Освещение   %d %%      F7  темнее     F8  светлее     F9  сброс" % roundi(level*100)
 if status_new!=status_cache:status_cache=status_new;status.text=status_new
func _unhandled_input(e):
 if e is InputEventKey and e.pressed and e.keycode in [KEY_F7,KEY_F8,KEY_F9]:
  level=1. if e.keycode==KEY_F9 else clamp(level+(.1 if e.keycode==KEY_F8 else -.1),.3,1.9)
  lighting()
  announce=2.3
 if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F10:
  get_tree().change_scene_to_file("res://world/vale/Vale.tscn")
 if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_TAB:
  hud.visible=not hud.visible
  status.visible=hud.visible
