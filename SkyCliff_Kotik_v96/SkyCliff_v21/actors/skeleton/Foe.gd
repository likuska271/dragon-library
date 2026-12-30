extends Node3D
# Общий противник долины: скелет из пещеры или дерево-энт.
# Подключён к тому же выбору цели и удару, что и кабаны.
var hero
var yard
var hp:=60
var max_hp:=60
var girth:=0.2
var speed:=2.4
var wake:=7.0
var reach:=1.7
var awake:=false
var wait:=0.0
var swing:=-1.0
var cool:=0.0
var bar:Label3D
var aim_point:=Marker3D.new()

func _ready():
 aim_point.position=Vector3.UP*1.1; add_child(aim_point)
 bar=Label3D.new(); bar.billboard=BaseMaterial3D.BILLBOARD_ENABLED; bar.pixel_size=.006; bar.font_size=42
 bar.outline_size=10; bar.modulate=Color("ffd7b0"); bar.visible=false
 bar.position=Vector3.UP*2.6; add_child(bar)
 build()

func ground(p:Vector3)->float:
 var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.6,p+Vector3.DOWN*3,1)
 var h:=get_world_3d().direct_space_state.intersect_ray(q)
 return p.y if h.is_empty() else h.position.y

func hurt(amount):
 if hp<=0:return
 hp=max(0,hp-int(round(amount)))
 bar.visible=hp>0; bar.text="♥ %d"%hp
 if not awake:awaken()
 if hp==0:die()
 else:flinch()

func _physics_process(dt):
 if hp<=0 or hero==null:return
 var to:Vector3=hero.global_position-global_position
 var flat:=Vector3(to.x,0,to.z); var d:=flat.length()
 if not awake:
  if d<wake and absf(to.y)<4:awaken()
  return
 wait-=dt; cool-=dt
 if wait>0:return
 if swing>=0:
  swing-=dt
  if swing<0 and d<reach+.5 and absf(to.y)<2:hero.shove(flat.normalized())
  return
 if d>30:return
 global_rotation.y=lerp_angle(global_rotation.y,atan2(flat.x,flat.z),1-exp(-dt*7))
 if d>reach:
  var p:Vector3=global_position+flat.normalized()*speed*dt
  var chest:=Vector3.UP*.8
  var q:=PhysicsRayQueryParameters3D.create(global_position+chest,p+chest+flat.normalized()*.5,1)
  if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
   p.y=ground(p); global_position=p
  move(dt,true)
 else:
  move(dt,false)
  if cool<=0:
   cool=2.2; attack()

func build():pass
func awaken():awake=true
func move(_dt,_walking):pass
func attack():swing=.6
func flinch():pass
func die():pass
