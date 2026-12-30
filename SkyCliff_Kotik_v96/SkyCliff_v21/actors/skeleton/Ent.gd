extends "res://actors/skeleton/Foe.gd"
# Энт-монстр под древние дубы карты (v67): тот же монстр, что был,
# но собран из языка её деревьев — S-ствол с каннелюрами и наростом
# (AncientOak.organic_tube), корни-лапы вместо ног, сучья-руки с
# пальцами-корнями, крона из дубовых кластеров листьев, лианы,
# грибы-полочки, мох. Пока не разбужен — маленький древний дуб:
# руки подняты ветками, глаза закрыты корой.
const AncientOak=preload("res://world/forest/AncientOak.gd")
var bark_m:Material
var bark_plain:Material
var leaf_m:Material
var variant:=0
var blood_kind:="amber" # янтарная жижа вместо крови
var body:=Node3D.new()
var crown:=Node3D.new()
var arms:=[]
var legs:=[]
var eyes:=[]
var mouth_glow:MeshInstance3D
var t:=0.0
var raise:=0.0
var slam_side:=1
var walk_phase:=0.0
var walk_amp:=0.0 # v72: огибающая шага, ноги не дёргаются на старте/стопе
var raise_t:=0.0
var use_baked:=false # v72: кора одним сбуленным мешем на группу
static var _leaf_mesh:ArrayMesh

func _mat(col:String,rough:float=0.95)->StandardMaterial3D:
 var m:=StandardMaterial3D.new(); m.albedo_color=Color(col); m.roughness=rough; return m

func _tube(parent:Node,pts:Array,r0:float,r1:float,radial:int=10,tubular:int=10,flute:float=0.18,seed:int=7)->MeshInstance3D:
 if use_baked:return MeshInstance3D.new() # кора уже в запечённом меше
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 AncientOak.organic_tube(st,pts,func(u:float)->float:return lerpf(r0,r1,pow(u,0.85)),
  radial,tubular,flute,5.0,1.6,2.2,seed+variant*131,0.10)
 st.generate_tangents()
 var mi:=MeshInstance3D.new(); mi.mesh=st.commit(); mi.material_override=bark_m
 parent.add_child(mi); return mi

func _leaf_cluster(parent:Node,pos:Vector3,sc:float,seed:int)->MeshInstance3D:
 if _leaf_mesh==null:_leaf_mesh=AncientOak.leaf_cluster_mesh()
 var mi:=MeshInstance3D.new(); mi.mesh=_leaf_mesh; mi.material_override=leaf_m
 mi.position=pos
 mi.rotation=Vector3(sin(seed*1.7)*0.35,seed*2.39,cos(seed*2.3)*0.35)
 mi.scale=Vector3(sc*1.05,sc*0.85,sc*1.05)
 parent.add_child(mi); return mi

func _ball(parent:Node,pos:Vector3,sc:Vector3,mat:Material)->MeshInstance3D:
 if use_baked and (mat==bark_m or mat==bark_plain):return MeshInstance3D.new()
 var mi:=MeshInstance3D.new(); var sm:=SphereMesh.new()
 sm.radius=0.5; sm.height=1.0; sm.radial_segments=14; sm.rings=8
 mi.mesh=sm; mi.material_override=mat; mi.position=pos; mi.scale=sc
 parent.add_child(mi); return mi

func _baked_part(parent:Node,group:String)->void:
 var mesh:ArrayMesh=AncientOak.baked_mesh("ent%d_%s"%[variant%3,group])
 if mesh==null:return
 var mi:=MeshInstance3D.new(); mi.mesh=mesh; mi.material_override=bark_m
 mi.extra_cull_margin=30.0 # v73: энт не пропадает по AABB части
 parent.add_child(mi)

func build():
 hp=170; max_hp=hp; speed=1.85; wake=6.5; reach=2.0; girth=1.0 # v76: удар ближе, не с трёх метров
 if bark_m==null:bark_m=AncientOak.bark_material()
 bark_plain=bark_m.duplicate(); bark_plain.vertex_color_use_as_albedo=false
 if leaf_m==null:leaf_m=AncientOak.leaf_material()
 # v72: кора энта — boolean union в Blender: торс+голова+рога+зубы
 # одним мешем, каждая рука и нога своим; переходы цельные
 use_baked=AncientOak.baked_mesh("ent%d_body"%[variant%3])!=null
 add_child(body)
 if use_baked:_baked_part(body,"body")
 var rng:=RandomNumberGenerator.new(); rng.seed=4100+variant*977
 var lean:float=[-0.16,0.22,-0.08][variant%3]
 # --- торс: S-ствол древнего дуба, грудь шире, талия уже ---
 _tube(body,[Vector3(0,0.72,0),Vector3(lean*0.4,1.35,0.05),Vector3(-lean*0.5,2.0,-0.03),
  Vector3(lean,2.75,0.08),Vector3(lean*1.5,3.35,0.12)],0.50,0.34,14,16,0.40,11)
 # v77: таз-комель закрывает открытый низ торса и даёт бёдрам гнёзда:
 # нога выходит из тела цельно, а не торчит клином из-под бочки
 _ball(body,Vector3(0,0.90,0.02),Vector3(1.04,0.90,0.94),bark_plain)
 for s in [-1.0,1.0]:
  _ball(body,Vector3(s*0.38,1.02,0),Vector3(0.78,0.84,0.78),bark_plain) # гнездо бедра
 # живот-нарост и грудной нарост спереди
 # --- голова: комель с бровями-корой, дупло-рот, янтарные глаза ---
 var head:=Node3D.new(); head.position=Vector3(lean*1.5,3.42,0.14); body.add_child(head)
 _ball(head,Vector3.ZERO,Vector3(0.86,0.92,0.80),bark_plain)
 _tube(head,[Vector3(-0.34,0.30,0.30),Vector3(-0.12,0.38,0.42),Vector3(0.14,0.38,0.42),Vector3(0.36,0.28,0.28)],
  0.11,0.09,8,8,0.25,23) # надбровная кора
 var dark:=_mat("140f08",1.0)
 var glow:=StandardMaterial3D.new(); glow.albedo_color=Color("ffb020")
 glow.emission_enabled=true; glow.emission=Color("ff8a00"); glow.emission_energy_multiplier=4.5
 for s in [-1.0,1.0]:
  _ball(head,Vector3(s*0.19,0.12,0.31),Vector3(0.24,0.15,0.10),dark) # глазница-дупло, не чёрный диск
  var e:=_ball(head,Vector3(s*0.19,0.11,0.345),Vector3(0.17,0.07,0.09),glow) # v72: глаза глубже и уже, не жёлтые диски
  e.rotation.z=s*-0.35; e.visible=false; eyes.append(e) # злой янтарный прищур
  # рога-сучья из головы
  _ball(head,Vector3(s*0.24,0.34,-0.05),Vector3(0.26,0.26,0.26),bark_plain) # v72: воротник рога
  _tube(head,[Vector3(s*0.24,0.34,-0.05),Vector3(s*0.55,0.78,-0.16),Vector3(s*0.72,1.22,-0.30)],
   0.10,0.025,7,8,0.1,31+int(s))
  _tube(head,[Vector3(s*0.55,0.78,-0.16),Vector3(s*0.88,0.95,-0.05)],0.045,0.012,6,5,0.05,37+int(s))
 _ball(head,Vector3(0,-0.24,0.31),Vector3(0.44,0.28,0.14),dark) # дупло-рот
 var mg:=StandardMaterial3D.new(); mg.albedo_color=Color("ff9a14")
 mg.emission_enabled=true; mg.emission=Color("ff7600"); mg.emission_energy_multiplier=2.2
 mouth_glow=_ball(head,Vector3(0,-0.27,0.36),Vector3(0.28,0.10,0.07),mg)
 mouth_glow.visible=false
 for i in 5: # зубы-корни сверху и снизу
  var x:=-0.18+float(i)*0.09
  _tube(head,[Vector3(x,-0.10,0.43),Vector3(x*1.15,-0.24-(0.05 if i%2==0 else 0.0),0.45)],0.028,0.006,5,3,0.0,41+i)
  _tube(head,[Vector3(x*0.9,-0.40,0.42),Vector3(x,-0.30,0.44)],0.024,0.005,5,3,0.0,51+i)
 _tube(head,[Vector3(-0.26,-0.38,0.30),Vector3(0,-0.50,0.40),Vector3(0.26,-0.38,0.30)],
  0.09,0.07,8,8,0.2,61) # челюсть-корень
 # борода из лиан
 var vine_m:=AncientOak.vine_leaf_material()
 for i in 3:
  var x:=-0.22+float(i)*0.22
  var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
  AncientOak.organic_tube(st,[Vector3(x,-0.42,0.34),Vector3(x+0.08,-0.85,0.40),Vector3(x-0.05,-1.25,0.34)],
   func(u:float)->float:return 0.030*(1.0-u*0.6),5,8,0.0,2.0,0.5,1.4,71+i,0.0)
  if not use_baked:
   var vm:=MeshInstance3D.new(); vm.mesh=st.commit(); vm.material_override=bark_m; head.add_child(vm)
  _leaf_cluster(head,Vector3(x,-0.95,0.38),0.42,80+i).material_override=vine_m
 # --- ноги: корни-лапы с пальцами ---
 for s in [-1.0,1.0]:
  var leg:=Node3D.new(); leg.position=Vector3(s*0.38,1.02,0); body.add_child(leg)
  if use_baked:_baked_part(leg,"legL" if s<0 else "legR")
  # v77: шаровая головка бедра сидит в гнезде тела и крутится в нём при
  # шаге — стык не раскрывается углом; бедро выходит наружу за силуэт
  # торса, голень видна целиком, пальцы короткие толстые, не клинья
  _ball(leg,Vector3(0,0.08,0),Vector3(0.80,0.84,0.80),bark_plain)
  _tube(leg,[Vector3(0,0.18,0),Vector3(s*0.11,-0.28,0.07),Vector3(s*0.09,-0.72,0.05),Vector3(s*0.10,-0.94,0.15)],
   0.35,0.22,11,10,0.18,91+int(s))
  _ball(leg,Vector3(s*0.11,-0.30,0.07),Vector3(0.58,0.62,0.58),bark_plain) # колено-нарост
  _ball(leg,Vector3(s*0.09,-0.58,0.05),Vector3(0.52,0.58,0.52),bark_plain) # икра-корень, голень цельная
  _ball(leg,Vector3(s*0.10,-0.92,0.14),Vector3(0.52,0.40,0.52),bark_plain) # лодыжка, пальцы растут из неё
  for f in 4: # пальцы-корни по земле: коротко, толсто, тупые концы
   var a:=deg_to_rad(-48.0+float(f)*32.0)
   var dir:=Vector3(sin(a),0,cos(a))
   _tube(leg,[Vector3(s*0.10,-0.93,0.14),Vector3(s*0.10,-0.98,0.14)+dir*0.26,
    Vector3(s*0.10,-1.01,0.14)+dir*0.50],0.13,0.065,7,6,0.10,101+f*3+int(s))
  _tube(leg,[Vector3(s*0.10,-0.93,0.10),Vector3(s*0.24,-0.99,-0.22)],0.10,0.04,7,5,0.12,113+int(s)) # пятка
  legs.append([leg,s])
 # --- руки: сучья в три уровня, пальцы-когти, листва на предплечьях ---
 for s in [-1.0,1.0]:
  var arm:=Node3D.new(); arm.position=Vector3(s*0.52+lean,2.78,0.05); body.add_child(arm)
  if use_baked:_baked_part(arm,"armL" if s<0 else "armR")
  _ball(arm,Vector3.ZERO,Vector3(0.62,0.58,0.58),bark_plain) # плечо-нарост
  _tube(arm,[Vector3.ZERO,Vector3(s*0.75,-0.28,0.14),Vector3(s*1.35,-0.85,0.30),Vector3(s*1.72,-1.55,0.48)],
   0.27,0.13,11,12,0.30,121+int(s))
  _ball(arm,Vector3(s*0.75,-0.28,0.14),Vector3(0.42,0.42,0.42),bark_plain) # v72: локоть-нарост
  _ball(arm,Vector3(s*1.72,-1.55,0.48),Vector3(0.32,0.32,0.32),bark_plain) # v72: запястье, когти из него
  _tube(arm,[Vector3(s*0.75,-0.28,0.14),Vector3(s*1.05,0.22,-0.18),Vector3(s*1.28,0.62,-0.34)],
   0.11,0.03,7,7,0.1,131+int(s)) # ветка вверх от локтя
  for f in 4: # когти-пальцы
   var spread:float=(float(f)-1.5)*0.30
   _tube(arm,[Vector3(s*1.72,-1.55,0.48),Vector3(s*(1.86+absf(spread)*0.3),-2.02,0.52+spread),
    Vector3(s*(1.80+absf(spread)*0.2),-2.38,0.46+spread*1.15)],0.075,0.012,6,7,0.1,141+f*5+int(s))
  _leaf_cluster(arm,Vector3(s*1.15,-0.35,-0.30),0.85,151+int(s))
  _leaf_cluster(arm,Vector3(s*1.55,-0.95,-0.12),0.65,161+int(s))
  _leaf_cluster(arm,Vector3(s*0.35,0.35,-0.45),0.80,171+int(s))
  arm.rotation.z=s*1.02 # спит: руки подняты ветками
  arms.append([arm,s])
 # --- крона как у дубов: кластеры на голове, плечах и спине ---
 body.add_child(crown)
 _leaf_cluster(crown,Vector3(lean*1.5,4.65,-0.45),1.55,181)
 _leaf_cluster(crown,Vector3(lean*1.5-1.05,4.25,-0.55),1.20,191)
 _leaf_cluster(crown,Vector3(lean*1.5+1.05,4.30,-0.50),1.25,201)
 _leaf_cluster(crown,Vector3(0,3.45,-0.95),1.40,211)
 _leaf_cluster(crown,Vector3(-0.95,3.05,-0.70),1.05,221)
 _leaf_cluster(crown,Vector3(0.95,3.10,-0.70),1.10,231)
 _leaf_cluster(crown,Vector3(lean,4.35,-0.85),0.85,241)
 # грибы-полочки и мох, как на стволах её карты
 var cap_m:=_mat("c9ab7e",0.85); var moss_m:=_mat("2a4420",1.0)
 for i in 6:
  var a:=rng.randf()*TAU; var y:=rng.randf_range(1.1,3.0)
  var cap:=_ball(body,Vector3(cos(a)*0.52,y,sin(a)*0.52),Vector3(0.34,0.09,0.30),cap_m)
  cap.rotation.y=-a
 for i in 8:
  var a:=PI+rng.randf()*PI; var y:=rng.randf_range(0.8,3.2) # мох сбоку/сзади, не на животе
  _ball(body,Vector3(cos(a)*0.50,y,sin(a)*0.50),Vector3(0.42,0.20,0.36),moss_m)
 bar.position.y=5.1
 aim_point.position.y=1.9

func awaken():
 awake=true; wait=1.15
 for e in eyes:e.visible=true
 if mouth_glow:mouth_glow.visible=true

func flinch():
 if awake:wait=maxf(wait,0.28)

func _process(dt):
 if hp<=0:return
 t+=dt
 if not awake:
  crown.rotation.z=sin(t*0.7+variant)*0.012 # спит деревом, только крона дышит
  return
 # v72: подъём рук smoothstep-ом, повороты демпфируются — без рывков
 raise_t=move_toward(raise_t,1.0,dt/1.1)
 raise=smoothstep(0.0,1.0,raise_t)
 var hit:=sin(clampf(1.0-swing/0.75,0,1)*PI) if swing>=0 else 0.0
 hit=hit*hit*(3.0-2.0*hit)
 var damp:=1.0-exp(-dt*11.0)
 for a in arms:
  var s:float=a[1]
  var slam:=hit if int(s)==slam_side else hit*0.25
  var rest_z:=s*(1.02*(1.0-raise)+0.16*raise)
  # v76: раньше -1.85 рад уносило когти высоко и далеко вперёд
  # (~2.2 м от тела, выше головы). Теперь короткий удар вниз перед
  # собой (-0.45), рука подтягивается к центру — когти ~1.5 м от тела.
  var target:=Vector3(-0.45*slam+sin(walk_phase)*0.10*s*raise*walk_amp,0,
   rest_z+sin(t*1.7+s*2.0)*0.045*raise+slam*s*-0.55)
  var cur:Vector3=a[0].rotation
  a[0].rotation=Vector3(lerp_angle(cur.x,target.x,damp),
   lerp_angle(cur.y,target.y,damp),lerp_angle(cur.z,target.z,damp))
 crown.rotation.z=sin(t*0.9+variant)*0.03
 crown.position.y=sin(t*1.8)*0.03*raise
 if wait>0 and raise_t<1.0: # просыпается, трясётся с огибающей
  body.rotation.z=sin(t*26)*0.035*sin(clampf(wait/1.15,0.0,1.0)*PI)

func move(dt,walking):
 # v72: шаг с огибающей амплитуды и скорости фазы — старт и остановка
 # плавные, ноги/корпус/крона не дёргаются
 walk_amp=move_toward(walk_amp,1.0 if walking else 0.0,dt*2.0)
 var amp:=walk_amp*walk_amp*(3.0-2.0*walk_amp)
 walk_phase+=dt*4.6*amp
 var k:=sin(walk_phase)
 var damp:=1.0-exp(-dt*12.0)
 legs[0][0].rotation.x=lerp_angle(legs[0][0].rotation.x,k*0.52*amp,damp)
 legs[1][0].rotation.x=lerp_angle(legs[1][0].rotation.x,-k*0.52*amp,damp)
 var target_z:=k*0.07*amp+sin(t*1.4)*0.02*(1.0-amp)
 var target_x:=(0.06+absf(cos(walk_phase))*0.03)*amp+0.03*(1.0-amp)
 body.rotation.z=lerp_angle(body.rotation.z,target_z,damp)
 body.rotation.x=lerp_angle(body.rotation.x,target_x,damp)
 body.position.y=lerpf(body.position.y,absf(k)*0.14*amp,damp)

func attack():
 swing=0.75; slam_side=-slam_side

func die():
 for e in eyes:e.visible=false
 if mouth_glow:mouth_glow.visible=false
 var tw:=create_tween()
 tw.tween_property(self,"rotation:x",-1.42,1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
 tw.parallel().tween_property(body,"position:y",-0.25,1.6)
