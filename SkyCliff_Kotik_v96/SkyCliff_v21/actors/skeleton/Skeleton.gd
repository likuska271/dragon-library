extends "res://actors/skeleton/Foe.gd"
# Скелет пропорциями как наши персонажи (v59): ниже ростом, большая голова.
const T=preload("res://world/wild/TreeMesh.gd")
var kind:="Warrior"
var blood_kind:="none" # скелеты не кровят
var j:={}
var rig:=Node3D.new()
var t:=0.0
var rise:=0.0
var walking:=false
var hurt_t:=0.0
var bone_m:StandardMaterial3D
var dark_m:StandardMaterial3D
const VOICE=preload("res://audio/Blood.wav")
var voice:=AudioStreamPlayer3D.new()
var words:=Label3D.new()
var talk:=0.0
func whisper(dt):
 talk-=dt
 words.visible=talk>0 and talk<3.0
 words.position=Vector3(sin(t*23.0)*.02,1.72,0)
 if talk<=-randf_range(1.5,4.0):
  talk=3.0; voice.pitch_scale=randf_range(.85,1.1); voice.play()

func mat(c:String,metal:=0.0)->StandardMaterial3D:
 var n:=FastNoiseLite.new(); n.frequency=.06
 var tex:=NoiseTexture2D.new(); tex.noise=n; tex.width=256; tex.height=256; tex.seamless=true
 var g:=Gradient.new(); g.set_color(0,Color(c).darkened(.22)); g.set_color(1,Color(c)); tex.color_ramp=g
 var m:=StandardMaterial3D.new(); m.albedo_texture=tex; m.uv1_triplanar=true; m.uv1_scale=Vector3.ONE*3; m.roughness=.8; m.metallic=metal
 return m

func joint(n:String,parent:String,pos:Vector3):
 var node:=Node3D.new(); node.position=pos; (rig if parent=="" else j[parent]).add_child(node); j[n]=node

func mesh(n:String,st:SurfaceTool,m:Material):
 var mi:=MeshInstance3D.new(); mi.mesh=st.commit(); mi.material_override=m; j[n].add_child(mi)

# гладкая кость по точкам с утолщениями на концах
func bone(n:String,pts:Array,radii:Array,m:Material=null):
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 T.tube(st,pts,radii,10,0.0)
 mesh(n,st,m if m else bone_m)

func long_bone(n:String,end:Vector3,r:float,off:=Vector3.ZERO):
 var pts:=[]; var radii:=[]
 for p in [[0.0,.3],[.03,1.9],[.09,1.5],[.2,.95],[.5,.8],[.8,.95],[.91,1.5],[.97,1.8],[1.0,.3]]:
  pts.append(off+end*p[0]); radii.append(r*p[1])
 bone(n,pts,radii)

# череп: деформированный овоид с глазницами, носом и скулами
func skull():
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var U:=48; var V:=36
 var holes:=[[Vector3(-.4,-.05,.9).normalized(),.30],[Vector3(.4,-.05,.9).normalized(),.30],[Vector3(0,-.38,.92).normalized(),.14]]
 var point:=func(u:float,v:float)->Array:
  var d:=Vector3(sin(v)*sin(u),cos(v),sin(v)*cos(u))
  var p:=d*Vector3(.098,.115,.118)
  if d.y<-.25:p.x*=1.0-.35*smoothstep(-.25,-.9,d.y)
  var deep:=0.0
  for h in holes:deep=maxf(deep,1.0-smoothstep(h[1]*.65,h[1],d.angle_to(h[0])))
  p*=1.0-.34*deep
  p.z+=.012*exp(-pow((d.y-.2)*6,2))*maxf(d.z,0) # надбровье
  p.x*=1.0+.1*exp(-pow((d.y+.25)*6,2))*maxf(d.z,0) # скулы
  return [p+Vector3(0,.12,.005),Color.WHITE.lerp(Color(.04,.03,.02),deep)]
 for a in U:
  for b in V:
   for q in [[0,0],[1,1],[1,0],[0,0],[0,1],[1,1]]:
    var r:Array=point.call(TAU*(a+q[0])/U,PI*(b+q[1])/V)
    st.set_color(r[1]); st.add_vertex(r[0])
 st.index(); st.generate_normals()
 var m:=bone_m.duplicate(); m.vertex_color_use_as_albedo=true; m.cull_mode=BaseMaterial3D.CULL_DISABLED
 mesh("head",st,m)
 bone("head",[Vector3(-.068,.07,.025),Vector3(-.055,.01,.075),Vector3(-.022,-.008,.1),Vector3(.022,-.008,.1),Vector3(.055,.01,.075),Vector3(.068,.07,.025)],[.012,.016,.019,.019,.016,.012])
 for i in 8:
  var a:=(i-3.5)*.2
  for y in [[.038,.018],[.006,.023]]:
   bone("head",[Vector3(sin(a)*.058,y[0],.048+cos(a)*.052),Vector3(sin(a)*.058,y[1],.048+cos(a)*.052)],[.0055,.004])

func build():
 hp=70 if kind=="Warrior" else 45; max_hp=hp; speed=2.1; wake=8.0
 bone_m=mat("cfc4a8"); dark_m=mat("6b4a36",.6)
 add_child(rig)
 joint("hips","",Vector3(0,.86,0))
 joint("chest","hips",Vector3(0,.24,-.02))
 joint("neck","chest",Vector3(0,.27,0))
 joint("head","neck",Vector3(0,.05,.01))
 j.head.scale=Vector3.ONE*1.42 # большая голова как у героев
 skull()
 # позвонки
 for i in 6:bone("hips",[Vector3(0,i*.05+.03,-.04),Vector3(0,i*.05+.065,-.04)],[.032,.027])
 for i in 8:bone("chest",[Vector3(0,i*.043,-.055),Vector3(0,i*.043+.03,-.055)],[.03,.025])
 for i in 3:bone("neck",[Vector3(0,i*.032-.01,-.02),Vector3(0,i*.032+.012,-.02)],[.023,.019])
 # таз
 for s in [-1.0,1.0]:
  bone("hips",[Vector3(0,.03,-.06),Vector3(s*.09,.09,-.05),Vector3(s*.135,.07,.0),Vector3(s*.1,0,.03),Vector3(s*.02,-.05,.055)],[.035,.028,.022,.03,.018])
 # рёбра и грудина
 for i in 9:
  var y:=.01+i*.033
  var w:float=[.11,.125,.138,.145,.147,.14,.125,.105,.08][i]
  for s in [-1.0,1.0]:
   var pts:=[]
   for k in 11:
    var a:float=PI*k/10.0*(.82 if i<2 else .96)
    pts.append(Vector3(s*sin(a)*w,y-.035*sin(a*.5),-.025-cos(a)*.09))
   bone("chest",pts,[.012,.011,.01,.0095,.009,.009,.009,.009,.009,.009,.008])
 bone("chest",[Vector3(0,.06,.06),Vector3(0,.18,.07),Vector3(0,.29,.05)],[.012,.022,.028])
 for s in [-1.0,1.0]:
  var S:="R" if s<0 else "L"
  bone("chest",[Vector3(0,.3,.05),Vector3(s*.1,.33,.04),Vector3(s*.215,.31,-.02)],[.018,.014,.019]) # ключица
  bone("chest",[Vector3(s*.05,.28,-.1),Vector3(s*.12,.24,-.11),Vector3(s*.09,.14,-.1)],[.012,.04,.008]) # лопатка
  joint("arm"+S,"chest",Vector3(s*.20,.23,-.02))
  joint("fore"+S,"arm"+S,Vector3(s*.02,-.27,0))
  joint("hand"+S,"fore"+S,Vector3(0,-.23,0))
  long_bone("arm"+S,Vector3(s*.02,-.27,0),.021)
  for o in [-.016,.016]:long_bone("fore"+S,Vector3(0,-.23,0),.012,Vector3(o,0,0))
  for f in 4:
   var x:=(f-1.5)*.022
   bone("hand"+S,[Vector3(x*.4,0,0),Vector3(x,-.07,.005),Vector3(x*1.15,-.115,.025),Vector3(x*1.2,-.135,.05)],[.009,.008,.0065,.004])
  joint("thigh"+S,"hips",Vector3(s*.09,.01,0))
  joint("shin"+S,"thigh"+S,Vector3(0,-.43,0))
  joint("foot"+S,"shin"+S,Vector3(0,-.39,0))
  long_bone("thigh"+S,Vector3(0,-.43,0),.029)
  long_bone("shin"+S,Vector3(0,-.39,0),.024)
  long_bone("shin"+S,Vector3(s*.012,-.37,0),.011,Vector3(s*.03,-.02,-.008))
  for f in 4:
   var x:=(f-1.5)*.024
   bone("foot"+S,[Vector3(0,0,-.04),Vector3(x,-.03,.07),Vector3(x*1.2,-.045,.14)],[.022,.012,.007])
 if kind!="Minion":
  bone("handR",[Vector3(0,-.07,-.09),Vector3(0,-.07,.07)],[.018,.018],mat("3a2a20"))
  bone("handR",[Vector3(0,-.15,.075),Vector3(0,.01,.075)],[.017,.017],dark_m)
  var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
  T.tube(st,[Vector3(0,0,.08),Vector3(0,0,.3),Vector3(0,0,.72),Vector3(0,0,.86)],[.035,.042,.034,.002],4,0.0)
  var blade:=MeshInstance3D.new(); blade.mesh=st.commit(); blade.material_override=dark_m; blade.position.y=-.07; blade.scale.y=.22; j.handR.add_child(blade)
 rig.scale=Vector3.ONE*(.94 if kind=="Warrior" else .88) # немного ниже героев
 bar.position.y=1.85
 voice.stream=VOICE; voice.max_distance=22; voice.unit_size=5; voice.position.y=1.35; add_child(voice)
 words.text="blood… blood… blood…"; words.billboard=BaseMaterial3D.BILLBOARD_ENABLED; words.pixel_size=.004; words.font_size=40
 words.modulate=Color("d8201c"); words.outline_size=9; words.visible=false; add_child(words)
 pose()

func rx(n:String,x:float,z:=0.0):j[n].rotation=Vector3(x,0,z)

var swing_kind:=0
func pose():
 # ходьба и удары мечом как у героя (v59): ноги перебирают с перекатом
 # стопы, таз качается, грудь контр-вращается, руки в противофазе ногам;
 # удары трёх видов по кругу: сверху, слева направо, справа налево.
 var ph:=t*7.4
 var k:=sin(ph) if walking else 0.0
 var breathe:=sin(t*2.0)*.03
 var crouch:=1.0-rise
 rig.rotation.x=-PI/2*(1.0-smoothstep(0.0,.75,rise))
 rig.position.y=.12*(1.0-rise)+(absf(cos(ph))*.035+.012)*float(walking)
 # таз/грудь: контр-вращение вокруг Y, крен (z) почти нулевой — без перекоса
 j.hips.rotation=Vector3(.06*float(walking),k*.10*float(walking),sin(ph)*.025*float(walking))
 rx("chest",-.14+breathe+sin(PI*rise)*.6) # меньше сутулость
 j.chest.rotation.y=-k*.14*float(walking)
 j.chest.rotation.z=k*.02*float(walking)
 rx("neck",.10); rx("head",.12+breathe)
 for s in [["L",1.0],["R",-1.0]]:
  var S:String=s[0]; var step:float=k*s[1]
  var bend:=sin(PI*rise)*1.2
  var swing_ph:=ph+(0.0 if s[1]>0 else PI)
  # нога: вынос бедра, сгиб колена в переносе, перекат стопы
  rx("thigh"+S,-step*.62*float(walking)-bend-.05,s[1]*.05)
  var knee:=maxf(0.0,sin(swing_ph-.7))*1.05*float(walking)+bend*1.5+.12
  rx("shin"+S,knee)
  rx("foot"+S,-bend*.3-.04+sin(swing_ph+.5)*.38*float(walking))
  # рука в противофазе своей ноге, мечом рука держит стойку
  if S=="R" and kind!="Minion":
   rx("arm"+S,-.42+step*.18*float(walking),-.34)
   rx("fore"+S,-.85*rise)
  else:
   rx("arm"+S,step*.5*float(walking)*rise,s[1]*(.10+crouch*.25))
   rx("fore"+S,-.4*rise-maxf(0.0,-step)*.35*float(walking))
 if swing>=0:
  var u:=1.0-swing/.75
  var wind:=smoothstep(0.0,.45,u)
  var hit:=smoothstep(.45,.78,u)
  var rec:=smoothstep(.78,1.0,u)
  var a:=lerpf(-.42,-2.65,wind)
  a=lerpf(a,-.55,hit); a=lerpf(a,-.42,rec)
  var yaw:=0.0; var roll:=0.0
  if swing_kind==1: # слева направо
   yaw=lerpf(.85,-.95,hit); roll=lerpf(-.5,.75,hit); a=lerpf(-1.25,-1.05,hit)
  elif swing_kind==2: # справа налево
   yaw=lerpf(-.85,.95,hit); roll=lerpf(.75,-.5,hit); a=lerpf(-1.05,-1.25,hit)
  rx("armR",a,-.25+roll*.55)
  j.armR.rotation.y=yaw*.8
  rx("foreR",-.85-.75*sin(PI*u))
  rx("chest",.08+.38*hit-.2*rec) # yaw — вокруг Y, не креном z (был перекос)
  j.chest.rotation.y=yaw*.55
  j.chest.rotation.z=roll*.10
  j.hips.rotation.y=yaw*.4
  j.hips.rotation.z=0.0
  # выпад передней ногой как у героя
  rx("thighL",-.55*hit); rx("shinL",.75*hit+.1); rx("thighR",.42*hit); rx("shinR",.18*hit+.08)
 if hurt_t>0:rx("chest",-.35*sin(PI*hurt_t/.4)); rx("head",-.4*sin(PI*hurt_t/.4))

func _process(dt):
 if hp<=0 or not awake:return
 t+=dt; hurt_t=maxf(0.0,hurt_t-dt); rise=move_toward(rise,1.0,dt/1.5)
 pose()
 whisper(dt)

func awaken():
 awake=true; wait=1.55; talk=-randf_range(.3,1.2)-1.5
func move(_dt,w):walking=w
func attack():swing=.75;swing_kind=(swing_kind+1)%3
func flinch():
 hurt_t=.4; wait=.4; swing=-1
# смерть: скелет рассыпается на кости
func die():
 voice.stop(); words.visible=false
 var rng:=RandomNumberGenerator.new(); rng.randomize()
 for part in rig.find_children("*","MeshInstance3D",true,false):
  part.reparent(self)
  var from:Transform3D=part.transform
  var local:Vector3=part.mesh.get_aabb().get_center()
  var centre:Vector3=from*local
  var goal:=centre+Vector3(rng.randf_range(-.3,.3),.04-centre.y,rng.randf_range(-.3,.3))
  # длинная ось кости ложится на землю
  var box:Vector3=part.mesh.get_aabb().size
  var axis:Vector3=(from.basis*(Vector3.UP if box.y>=maxf(box.x,box.z) else (Vector3.RIGHT if box.x>box.z else Vector3.BACK))).normalized()
  var flat:=Vector3(axis.x,0,axis.z)
  if flat.length()<.05:flat=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
  var turn:=Quaternion(axis,flat.normalized())
  var fall:=func(u:float):
   var basis:=Basis(Quaternion.IDENTITY.slerp(turn,u))*from.basis
   part.transform=Transform3D(basis,centre.lerp(goal,u)-basis*local)
  create_tween().tween_method(fall,0.0,1.0,rng.randf_range(.35,.7)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
