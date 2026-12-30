extends SkeletonModifier3D
var angle=0.0
var burst=0.0
var weapon_equipped=false
var finger_grip={}  # имя кости -> Transform3D относительно Hand.R
const FINGERS=["Index","Middle","Little","Thumb"]
const CURL={"Index":[-0.95,-0.95,-0.70],"Middle":[-0.95,-0.95,-0.70],
 "Little":[-1.05,-1.0,-0.75],"Thumb":[-0.35,-0.45,-0.40]}
func tilt(sk,bone,axis,theta):
 var id=sk.find_bone(bone)
 if id<0:return
 var p=sk.get_bone_global_pose(id)
 p.basis=Basis(axis,theta)*p.basis
 sk.set_bone_global_pose(id,p)
func build_finger_grip(sk,hid):
 finger_grip.clear()
 var hrest=sk.get_bone_global_rest(hid)
 for f in FINGERS:
  var rest_rel=[]
  for i in [1,2,3]:
   var id=sk.find_bone("%s.0%d.R"%[f,i])
   if id<0:return
   rest_rel.append(hrest.affine_inverse()*sk.get_bone_global_rest(id))
  var cum=0.0
  var prev_pos=rest_rel[0].origin
  for i in 3:
   cum+=CURL[f][i]
   var rot=Basis(Vector3.RIGHT,cum)
   var pos=prev_pos
   if i>0:
    # сегмент от предыдущего сустава поворачивается на суммарный
    # сгиб предыдущих суставов
    var prev_cum=cum-CURL[f][i]
    pos=prev_pos+Basis(Vector3.RIGHT,prev_cum)*(rest_rel[i].origin-rest_rel[i-1].origin)
   finger_grip["%s.0%d.R"%[f,i+1]]=Transform3D(rot*rest_rel[i].basis,pos)
   prev_pos=pos
const S=preload("res://player/animation/PoseMath.gd")
var actor
const Mirror=preload("res://player/animation/Handedness.gd")
var reflection=Mirror.new()
var frame=Transform3D.IDENTITY
var gait=0.
var strafe=0.
var travel=Vector3.BACK
var last_frame=-1
var last_tip=Vector3.ZERO
func arm(sk,side,target,weight=1.,pole=Vector3.ZERO):
 var wrist=S.gp(sk,"Hand."+side)
 var signx=1. if side=="L" else -1.
 var a=sk.find_bone("UpperArm."+side)
 var b=sk.find_bone("Forearm."+side)
 var qa=sk.get_bone_pose_rotation(a)
 var qb=sk.get_bone_pose_rotation(b)
 if pole==Vector3.ZERO:pole=Vector3(signx*.52,-1,-.69)
 S.ik(sk,"UpperArm."+side,"Forearm."+side,"Hand."+side,target,pole)
 sk.set_bone_pose_rotation(a,qa.slerp(sk.get_bone_pose_rotation(a),weight))
 sk.set_bone_pose_rotation(b,qb.slerp(sk.get_bone_pose_rotation(b),weight))
 S.set_basis(sk,"Hand."+side,wrist.basis)
var guard=0.
var cord_pin=0. # вес пришпилки Cord/Wrap на носочках, плавно 0..1
var cord_pin_src=null # Animation Idle, из которой взят эталон позы
var cord_pin_pose={} # имя кости -> [позиция, кватернион] из Idle
var sword_guard=0.
var stance=0.
func boxer(sk,t,w):
 var left=actor.attack_name=="PunchL"
 var forward=smoothstep(.094,.226,t)*(1.-smoothstep(.26,.448,t))*w
 var load=smoothstep(.0,.094,t)*(1.-smoothstep(.094,.19,t))*w
 var spin=(-1. if left else 1.)*((.205 if left else .355)*forward-.105*load)
 tilt(sk,"Hips",Vector3.UP,spin-.106*guard)
 tilt(sk,"Spine",Vector3.RIGHT,.072*guard+.089*forward)
 tilt(sk,"Chest",Vector3.BACK,spin*.21)
 for side in ["L","R"]:
  var signx=1. if side=="L" else -1.
  var hit=forward if side==actor.attack_name.right(1) else 0.
  var target=Vector3(signx*.197,1.39 if side=="L" else 1.43,.345 if side=="L" else .28)
  target.y+=.012*sin(actor.elapsed*4.+signx)
  target.z-=load*.042
  target=target.lerp(Vector3(signx*.094,1.36 if left else 1.31,.765),hit)
  var wrist="Hand."+side
  var initial=S.gp(sk,wrist).basis.orthonormalized()
  arm(sk,side,target,guard)
  var along=(S.gp(sk,wrist).origin-S.gp(sk,"Forearm."+side).origin).normalized()
  var knuckle=Vector3(0.,.74,.67).normalized().slerp(Vector3.BACK,hit)
  var y=along.lerp(knuckle,.42).normalized()
  var z=Vector3(signx,0.,0.).slide(y).normalized()
  S.set_basis(sk,wrist,initial.slerp(Basis(y.cross(z),y,z),guard))
  for f in FINGERS:
   for j in 3:
    var i=sk.find_bone("%s.0%d.%s"%[f,j+1,side])
    if i<0:continue
    var rest=sk.get_bone_rest(i).basis.orthonormalized()
    var axis=sk.get_bone_global_rest(i).basis.inverse()*sk.get_bone_global_rest(sk.find_bone(wrist)).basis.x
    var q=rest.get_rotation_quaternion()*Quaternion(axis.normalized(),CURL[f][j]*1.18)
    sk.set_bone_pose_rotation(i,sk.get_bone_pose_rotation(i).slerp(q,guard))
func legs(sk,dt,w,t):
 var v=actor.model.basis.inverse()*actor.velocity.slide(Vector3.UP)
 v.x*=actor.hand_sign()
 var speed=v.length()
 strafe=move_toward(strafe,1. if actor.aiming and actor.is_on_floor() and not actor.busy_except_attack() else 0.,dt*7)
 if strafe<.001 and actor.braking<=0 and stance<=0:return
 var stop=sin(PI*clampf(actor.braking/.59,0,1))
 var weight=max(strafe,stop,guard,sword_guard)
 travel=travel.lerp(v.limit_length(1.),1.-exp(-dt*13))
 gait+=dt*min(speed,2.25)*TAU/1.26
 var h=sk.find_bone("Hips")
 var hip=sk.get_bone_pose_position(h)
 hip.y=lerpf(hip.y,.828-.033*w-.059*stop,weight)
 hip.z=lerpf(hip.z,-.025+.055*w-.04*stop,weight)
 if w>0. and weapon_equipped:
  var side_weight=-1. if actor.attack_name=="SwordAttackLeft" else 1.
  var transfer=smoothstep(.36,.63,t)
  var press=sin(PI*smoothstep(.28,1.06,t))
  hip.x+=side_weight*lerpf(-.032,.04,transfer)*w*(1.-smoothstep(.72,1.21,t))
  hip.y-=.036*press*w
  hip.z+=lerpf(-.064,.041,transfer)*w*(1.-smoothstep(.77,1.17,t))
 var left=actor.attack_name=="PunchL"
 var press=smoothstep(.075,.231,t)*(1.-smoothstep(.275,.497,t))*w
 var load=smoothstep(.0,.087,t)*(1.-smoothstep(.087,.20,t))*w
 if guard>0:
  hip.x+=guard*((.044 if left else .068)*press-.038*load)
  hip.y+=guard*(.013*press-.032*load-.016)
  hip.z+=guard*((.051 if left else .066)*press-.055*load)
 sk.set_bone_pose_position(h,hip)
 for side in ["L","R"]:
  var signx=1. if side=="L" else -1.
  var phase=gait+(0 if side=="L" else PI)
  var step=sin(phase)*.24*travel
  var strike=1. if actor.attack_name=="PunchL" else -1.
  var lunge=sin(PI*clampf(t/max(.01,actor.attack_length),0,1))*w
  var foot=Vector3(signx*.164,.081,signx*.092+strike*signx*lunge*.14)
  foot+=step
  foot.x=signx*max(.083,signx*foot.x)
  foot.y+=max(0.,cos(phase))*.095*travel.length()+.045*sin(lunge*PI)*(1.-travel.length())
  var pivot=Basis.IDENTITY
  if guard>0:
   var still=1.-travel.length()
   var lead=side=="L"
   var advance=smoothstep(.016,.175,t)*(1.-smoothstep(.33,.527,t))
   var push=(.12 if left else .068)*advance*still
   var turn=(.13 if left else .36)*press*still
   var pose=Vector3(signx*.166,.083,.122 if lead else -.166)+step
   pose.y+=max(0.,cos(phase))*.095*travel.length()
   if lead:
    pose.z+=push
    pose.y+=.065*sin(advance*PI)*still
   else:
    pivot=Basis(Vector3.UP,turn)*Basis(Vector3.RIGHT,turn*.84)
    var toe=Vector3(0,-.074,.196)
    pose+=toe-pivot*toe
   foot=foot.lerp(pose,guard)
  foot=foot.lerp(Vector3(signx*.17,.083,signx*.25),stop)
  var n="Foot."+side
  var basis=S.gp(sk,n).basis
  var rest=sk.get_bone_global_rest(sk.find_bone(n)).basis
  var ids=[sk.find_bone("Thigh."+side),sk.find_bone("Shin."+side)]
  var qs=[sk.get_bone_pose_rotation(ids[0]),sk.get_bone_pose_rotation(ids[1])]
  S.ik(sk,"Thigh."+side,"Shin."+side,n,foot,Vector3(signx*.18,0,1))
  for j in 2:sk.set_bone_pose_rotation(ids[j],qs[j].slerp(sk.get_bone_pose_rotation(ids[j]),weight))
  S.set_basis(sk,n,basis.orthonormalized().slerp(pivot*rest.orthonormalized(),weight))
var solver=preload("res://weapons/WeaponContact.gd").new()
var swing_pitch=-.34
var carry=0.
var fold=0.
var crouch_mix=0. # 0..1 присядка/крадущаяся поза: рука с мечом, колени, полотенце
var carried_pos=Vector3.ZERO
var last_rotation=Basis.IDENTITY
var carry_ready=false
func reset_contact():
 solver.reset_contact()
 carry_ready=false
 carry=0.
 fold=0.
func sole(sk,side):
 var foot="Foot."+side
 var toe="Toe."+side
 var world=frame
 var ankle=S.gp(sk,foot)
 var correction=0.
 for name in [foot,toe]:
  var rest=sk.get_bone_global_rest(sk.find_bone(name))
  var pose=S.gp(sk,name)
  var x=1. if side=="L" else -1.
  var probes=[Vector3(.118*x,.002,-.104),Vector3(.118*x,.002,.038)] if name==foot else [Vector3(.125*x,.002,.101),Vector3(.121*x,.004,.161)]
  for point in probes:
   var p=world*(pose*(rest.affine_inverse()*point))
   var hit=actor.ray(p+Vector3.UP*.205,p-Vector3.UP*.12)
   if hit and hit.normal.y>.84:
    correction=maxf(correction,hit.position.y+.010-p.y)
 if correction<.0005:return
 var thigh="Thigh."+side
 var shin="Shin."+side
 var knee=S.gp(sk,shin).origin
 var root=S.gp(sk,thigh).origin
 var pole=knee-(root+ankle.origin)*.5
 if pole.length()<.025:pole=Vector3.BACK
 var goal=ankle.origin+Vector3.UP*minf(correction,.16)
 S.ik(sk,thigh,shin,foot,goal,pole)
 S.set_basis(sk,foot,ankle.basis)
func crouch_legs(sk):
 # Присядка: колени наружу над стопами (стопы не двигаем, только
 # плоскость колена через pole IK). В клипах Crouch/Sneak колени
 # почти сведены (0.26 м), внутренние бёдра/шорты сливаются, а
 # переднее полотенце, висящее на тазе, бёдра протыкают насквозь.
 # Колени наружу дают полотенцу висеть между бёдрами, не в них.
 if crouch_mix<.001 or actor.dead or actor.crafting:return
 for side in ["L","R"]:
  var signx=1. if side=="L" else -1.
  var foot=S.gp(sk,"Foot."+side)
  var ids=[sk.find_bone("Thigh."+side),sk.find_bone("Shin."+side)]
  var qs=[sk.get_bone_pose_rotation(ids[0]),sk.get_bone_pose_rotation(ids[1])]
  S.ik(sk,"Thigh."+side,"Shin."+side,"Foot."+side,foot.origin,Vector3(signx*.17,.18,1))
  for j in 2:sk.set_bone_pose_rotation(ids[j],qs[j].slerp(sk.get_bone_pose_rotation(ids[j]),crouch_mix))
  S.set_basis(sk,"Foot."+side,foot.basis)
func feed_cloth_crouch(sk):
 # Шейдер ткани (Editor.make_cloth_material) в присядке приподнимает
 # переднее полотенце на бёдра; вес позы знает только Balance.
 var outfit=sk.get_node_or_null("Outfit")
 if outfit==null:return
 for i in outfit.get_surface_override_material_count():
  var m=outfit.get_surface_override_material(i)
  if m is ShaderMaterial:m.set_shader_parameter("crouch_lift",crouch_mix)
func carry_pose(sk,w,dt):
 var clip=actor.ap.current_animation
 var normal=clip in ["Idle","RockIdle","Walk","Run","RunBurst","Crouch","Sneak"] and not actor.climbing and not actor.sliding and not actor.in_jump and actor.stagger<=0
 carry=move_toward(carry,1. if normal else 0.,dt*6.5)
 var power=smoothstep(0.,1.,carry)*(1.-w)
 var near=0.
 if normal:
  var reach=actor.weapon_profile.tip
  for x in [-.34,0.]:
   var start=frame*(Vector3(x,1.06,0.))
   var hit=actor.ray(start,start+actor.facing*(reach+.65))
   if hit and absf(hit.normal.y)<.64:
    near=maxf(near,1.-smoothstep(.38,reach+.61,start.distance_to(hit.position)))
 fold=lerpf(fold,near,1.-exp(-dt*(25. if near>fold else 10.)))
 if power>.001:
  var raw=S.gp(sk,"Hand.R").origin
  var pace=clampf(actor.velocity.slide(Vector3.UP).length()/5.,0.,1.)
  var swing=clampf(raw.z,-.39,.51)
  var pos=Vector3(-.303-.048*pace-.042*abs(swing),clampf(raw.y,.87,1.18),.074+swing*.79)
  if clip in ["Walk","Run","RunBurst","Idle","RockIdle"]:
   pos=Vector3(-.282-.022*pace,.966+.012*pace+.12*swing,.097+.17*pace+.49*swing)
  else:pos.y+=.078*pace+max(0.,swing)*.096
  var pitch=clampf(-.39+.29*pace+1.19*swing+.34*(pos.y-.96),-.72,.65)
  if crouch_mix>.001:
   # Присядка: рука не на стоячей высоте (pos.y клампился в .87..1.18
   # при тазе на .65, кисть уезжала вперёд-вверх, предплечье смотрело
   # вперёд, а клинок анатомический лимит разворачивал вбок-вниз к
   # земле). Кисть у бедра, локоть согнут, клинок вперёд-вниз.
   var hips_y=S.gp(sk,"Hips").origin.y
   var crouch_pos=Vector3(-.31-.02*pace,hips_y+.04+.04*pace,.20+.20*swing)
   pos=pos.lerp(crouch_pos,crouch_mix)
   pitch=lerpf(pitch,-.38+.15*swing,crouch_mix)
  swing_pitch=lerpf(swing_pitch,pitch,1.-exp(-dt*13.))
  pos.y=lerpf(pos.y,.895,1.-space_mix) if clip in ["Walk","Idle","RockIdle"] else pos.y
  pos=pos.lerp(Vector3(-.252,1.18+.012*sin(actor.elapsed*4.),.373),sword_guard)
  pos=pos.lerp(Vector3(-.376,1.29,.132),fold)
  if not carry_ready:carried_pos=pos
  carried_pos=carried_pos.lerp(pos,1.-exp(-dt*21))
  arm(sk,"R",carried_pos,power)
 return power
func weapon(sk,w,reach,dt):
 var power=carry_pose(sk,w,dt)
 var hid=sk.find_bone("Hand.R")
 if actor.attack_name in ["SwordAttackRight","SwordAttackLeft","SwordAttack"] and actor.attack_t>0.:
  var t=actor.attack_length-actor.attack_t
  var down=maxf(0.,actor.aim_pitch)
  var ready=Vector3(-.25,1.18,.37)
  if t<.24 and carry_ready:ready=carried_pos.lerp(ready,smoothstep(.0,.24,t))
  if actor.attack_name=="SwordAttack":
   var high=Vector3(-.395,1.56-.20*down,-.086+.37*down)
   var load=smoothstep(.0,.397,t)
   var goal=ready.lerp(high,load)
   var hit=Vector3(-.088,1.135-.238*down,.45-.1*down)
   goal=goal.lerp(hit,smoothstep(.406,.622,t))
   goal.z+=.175*sin(PI*smoothstep(.406,.622,t))
   var follow=smoothstep(.562,.726,t)
   goal=goal.lerp(Vector3(.144,.934,.339),follow)
   var recover=smoothstep(.78,1.22,t)
   goal=goal.lerp(ready,recover)
   goal.z+=.094*sin(PI*recover)
   arm(sk,"R",goal,1.,Vector3(-.78,-1.,-.36))
  elif actor.attack_name=="SwordAttackLeft":
   var load=smoothstep(.0,.35,t)
   var goal=ready.lerp(Vector3(.12,1.30-.33*down,.343),load)
   goal.z+=.074*sin(PI*load)
   var slash=smoothstep(.439,.695,t)
   goal=goal.lerp(Vector3(-.453,1.14-.066*down,.185),slash)
   goal.z+=(.198-.093*down)*sin(PI*slash)
   goal.y-=.14*sin(PI*slash)
   goal=goal.lerp(ready,smoothstep(.795,1.22,t))
   arm(sk,"R",goal,1.,Vector3(-.78,-1.,-.36))
  elif t>.60:
   # Return around the front of the ribs, even when aiming at the ground.
   var phase=smoothstep(.72,1.22,t)
   var goal=Vector3(.158,1.16-.21*down,.38).lerp(ready,phase)
   goal.z+=.112*sin(PI*phase)
   arm(sk,"R",goal,smoothstep(.60,.748,t),Vector3(-.71,-1.,-.43))
  elif t<.34:
   var start_pose=ready.lerp(Vector3(-.415,1.26,.025),smoothstep(.0,.32,t))
   arm(sk,"R",start_pose,1.-smoothstep(.19,.34,t),Vector3(-.71,-1.,-.43))
 var hand=S.gp(sk,"Hand.R")
 var pt=hand.origin
 var chest=S.gp(sk,"Chest").origin
 var pelvis=S.gp(sk,"Hips").origin
 var nearest=Geometry3D.get_closest_point_to_segment(pt,pelvis,chest)
 if (pt-nearest).length()<.247:
  pt=nearest+(pt-nearest).normalized()*.247
 for bone in ["Thigh.R","Shin.R","Thigh.L","Shin.L"]:
  var joint=S.gp(sk,bone).origin
  if pt.distance_to(joint)<.157:pt=joint+(pt-joint).normalized()*.157
 pt.y=max(.155,pt.y)
 if actor.climbing:
  var lip=frame.affine_inverse()*(actor.edge_point)
  if pt.y<lip.y-.17:pt.z=minf(pt.z,lip.z-.244)
  if pt.z>lip.z-.16 and pt.y<lip.y+.09:
   if pt.y>lip.y-.17:pt.y=lip.y+.09
   else:pt.z=lip.z-.16
  pt.y+=.029*clampf((lip.y+.21-pt.y)*8.,0.,1.)
 var wall=actor.ray(frame*(chest),frame*(pt))
 if wall:pt=frame.affine_inverse()*(wall.position+wall.normal*.12)
 var adjust=pt.distance_to(hand.origin)
 if adjust>.0001:arm(sk,"R",pt,smoothstep(0.,.03,adjust))
 hand=S.gp(sk,"Hand.R")
 if actor.climbing and actor.ledge_rest.weight>0.:
  var grip_pos=frame.affine_inverse()*actor.ledge_rest.anchor.origin
  var goal=grip_pos+Vector3(.012,.067+.042*smoothstep(.84,1.04,actor.timer)+.027*(1.-smoothstep(.30,.50,actor.timer)),-.106)
  var entry=1.-smoothstep(.15,.295,actor.timer-actor.start_time)
  goal+=Vector3(0,.067,-.051)*entry
  arm(sk,"R",goal,actor.ledge_rest.weight,Vector3(-.57,-.19,-1.25))
  hand=S.gp(sk,"Hand.R")
 var fore=S.gp(sk,"Forearm.R")
 var base=(fore.basis*S.grip(sk).basis).orthonormalized()
 var rot=base.slerp(hand.basis.orthonormalized(),w)
 var dir=-rot.x
 var cutting=0.
 if w>0.:
  var offset=actor.attack_length-actor.attack_t-actor.weapon_profile.hit_time
  if actor.attack_name in ["SwordAttack","SwordAttackLeft","SwordAttackRight"]:
   cutting=smoothstep(-.145,-.046,offset)*(1.-smoothstep(.068,.175,offset))
  var arc=clampf(offset*11.5,-1.23,1.23)
  var diagonal=actor.attack_name=="SwordAttack"
  var azimuth=arc*(-1. if actor.attack_name=="SwordAttackLeft" else (.65 if diagonal else 1.))
  var elevation=arc*(.83 if diagonal else .09)
  var line=Vector3.BACK.rotated(Vector3.RIGHT,elevation).rotated(Vector3.UP,azimuth)
  dir=dir.slerp(line.rotated(Vector3.RIGHT,actor.aim_pitch),cutting).normalized()
 var start=hand.origin
 var length=actor.weapon_profile.tip
 if actor.sliding:
  var flat_slide=smoothstep(.15,.43,actor.slide_t)*(1.-smoothstep(.85,1.17,actor.slide_t))
  dir=dir.lerp(Vector3(-.27,.14,.95),flat_slide).normalized()
 var climb_weight=0.
 if actor.climbing:
  climb_weight=1.-smoothstep(1.58,2.,actor.timer)
  dir=Vector3(-.25,.04,.97).slerp(Vector3(-.8660254,.08,-.5),climb_weight).normalized()
 if reach>0:dir=dir.lerp(Vector3(-.497,0,.868),reach).normalized()
 if power>.001:
  var carried=Vector3(-.25-.09*absf(carried_pos.z),sin(swing_pitch),cos(swing_pitch)).normalized()
  var fore_dir=(start-fore.origin).normalized()
  var natural=Vector3.LEFT.cross(fore_dir).normalized()
  carried=carried.slerp((natural+fore_dir*(.21+.075*sin(swing_pitch))-Vector3.RIGHT*.29).normalized(),smoothstep(0.,.85,space_mix))
  if crouch_mix>.001:
   # в присядке клинок ближе к оси тела, не наружу вбок
   carried.x=lerpf(carried.x,-.14,crouch_mix)
   carried=carried.normalized()
  carried=carried.slerp(Vector3(.175,.733,.657).normalized(),sword_guard)
  carried=carried.slerp(Vector3(-.29,.957,.013).normalized(),fold)
  if not actor.climbing:dir=dir.lerp(carried,power).normalized()
 var low=clampf((.171-start.y)/maxf(.01,length),-.94,.5)
 if dir.y<low:dir=dir.slide(Vector3.UP).normalized()*sqrt(1-low*low)+Vector3.UP*low
 for body in [pelvis,chest,S.gp(sk,"Head").origin+Vector3.UP*.16]:
  var near=Geometry3D.get_closest_point_to_segment(body,start,start+dir*length)
  if near.distance_to(body)<.233 and near.distance_to(start)>.05:
   dir=(dir+(near-body).normalized()*(.246-near.distance_to(body))/near.distance_to(start)).normalized()
 if actor.climbing:solver.reset_contact()
 else:dir=solver.contact(sk,dir,rot,actor.weapon_profile,dt,arm,false,frame)
 start=S.gp(sk,"Hand.R").origin
 # Include the offset from wrist to handle and the width of the blade.
 var minimum=clampf((.158-start.y)/maxf(.01,length),-.94,.6)
 if dir.y<minimum:
  var flat=dir.slide(Vector3.UP)
  if flat.length()<.001:flat=Vector3.LEFT
  dir=flat.normalized()*sqrt(1.-minimum*minimum)+Vector3.UP*minimum
 var y=rot.y.slide(dir)
 if y.length()<.05:y=Vector3.UP.slide(dir)
 if y.length()<.05:y=Vector3.BACK.slide(dir)
 y=y.normalized()
 var result=Basis(-dir,y,(-dir).cross(y))
 if power>.001:
  var along=(S.gp(sk,"Hand.R").origin-S.gp(sk,"Forearm.R").origin).normalized()
  var handle_y=Vector3(.0,-cos(swing_pitch),sin(swing_pitch)).lerp(along,.37).normalized()
  handle_y=handle_y.slerp(Vector3(.05,-.45,.89).normalized(),sword_guard)
  handle_y=handle_y.slerp(Vector3(0,-.02,.99).normalized(),fold).slide(dir).normalized()
  result=result.slerp(Basis(-dir,handle_y,(-dir).cross(handle_y)),power)
 var along_arm=(start-S.gp(sk,"Forearm.R").origin).normalized()
 var steady=sword_guard*power
 var anatomical=clampf(max(power,w,climb_weight,1. if actor.climbing else 0.),0.,1.)*(1.-steady)
 if anatomical>.0001:
  var tangent=dir.slide(along_arm)
  if tangent.length()<.001:tangent=Vector3.LEFT.slide(along_arm)
  var limit=lerpf(.285,.42,w)+cutting*.24
  # Присядка: предплечье смотрит вперёд, и обычный лимит (клинок почти
  # перпендикулярен предплечью) уводил остриё вбок-вниз. В крадущейся
  # позе хват другой: клинок продолжает линию предплечья/кулака
  # вперёд-вниз, поэтому лимит шире — только в carry, не в ударах.
  if crouch_mix>.001:limit=maxf(limit,lerpf(.285,.95,crouch_mix*power))
  var bend=clampf(asin(clampf(dir.dot(along_arm),-1.,1.)),-limit,limit)
  if actor.climbing and carry_ready and actor.ledge_rest.weight<.2 and actor.timer>actor.start_time+.001:
   var prior=(-last_rotation.x).slide(along_arm)
   if prior.length()>.05 and prior.dot(Vector3.LEFT)>.0:
    var change=prior.signed_angle_to(tangent,along_arm)
    tangent=prior.rotated(along_arm,clampf(change,-dt*11.,dt*11.))
    bend=move_toward(asin(clampf(-last_rotation.x.dot(along_arm),-.281,.281)),bend,dt*6.)
  var axis=tangent.normalized()*cos(bend)+along_arm*sin(bend)
  if cutting>0.:axis=axis.slerp(dir,cutting*.84).normalized()
  if axis.y<minimum:axis=axis.slide(Vector3.UP).normalized()*sqrt(1.-minimum*minimum)+Vector3.UP*minimum
  var forward=along_arm.slide(axis).normalized()
  result=result.slerp(Basis(-axis,forward,(-axis).cross(forward)),anatomical)
 if carry_ready and power>.92 and fold<.03 and not solver.touching:
  var blend=1.-exp(-dt*20.)
  var diff=last_rotation.x.angle_to(result.x)
  if sword_guard<.01 and diff>.001:blend=minf(blend,dt*5.7/diff)
  result=last_rotation.slerp(result,blend)
  if sword_guard<.01:
   var up=along_arm.slide(result.x).normalized()
   result=Basis(result.x,up,result.x.cross(up))
 if w>.01 and carry_ready and not solver.touching:
  var diff=last_rotation.x.angle_to(result.x)
  if diff>dt*22.:result=last_rotation.slerp(result,dt*22./diff)
 if actor.climbing and actor.ledge_rest.weight>.0:
  var down=Vector3.UP.slide(along_arm)
  if down.length()<.10:down=Vector3.FORWARD.slide(along_arm)
  var palm_normal=down.normalized().slerp(Vector3.UP,minf(.42,.46/maxf(.001,down.angle_to(Vector3.UP))))
  var fingers=along_arm.slide(palm_normal).normalized()
  var palm=Basis(fingers.cross(palm_normal),fingers,palm_normal)
  result=result.slerp(palm,actor.ledge_rest.weight)
 dir=-result.x
 last_rotation=result.orthonormalized()
 carry_ready=true
 share_twist(sk,"R",last_rotation,anatomical)
 S.set_basis(sk,"Hand.R",last_rotation)
 if finger_grip.is_empty():build_finger_grip(sk,hid)
 var grip=S.gp(sk,"Hand.R")
 for nm in finger_grip:sk.set_bone_global_pose(sk.find_bone(nm),grip*finger_grip[nm])
 last_tip=start+dir*length
func _process_modification():
 if actor==null:return
 var sk=get_skeleton()
 frame=sk.global_transform*Mirror.FLIP if actor.mirrored() else sk.global_transform
 var dt=get_physics_process_delta_time() if last_frame!=Engine.get_physics_frames() else 0.
 last_frame=Engine.get_physics_frames()
 var t=actor.attack_length-actor.attack_t
 var w=smoothstep(0.,.1,t)*smoothstep(0.,.14,actor.attack_t)
 var anim=actor.ap.current_animation
 crouch_mix=move_toward(crouch_mix,1. if anim in ["Crouch","Sneak"] and actor.is_on_floor() and not actor.climbing and not actor.sliding and not actor.in_jump else 0.,dt*5.5)
 var grounded=actor.is_on_floor() and not actor.busy_except_attack() and not actor.crouched and not actor.in_jump
 var ready_to_fight=grounded and actor.aiming
 var duration=(.112 if w>0 else .255) if ready_to_fight else (.47 if grounded and actor.velocity.length()<3. else .105)
 stance=move_toward(stance,1. if ready_to_fight else 0.,dt/duration)
 guard=0. if weapon_equipped else smoothstep(0.,1.,stance)
 sword_guard=smoothstep(0.,1.,stance) if weapon_equipped else 0.
 if w>0:
  var clip=actor.ap.get_animation(actor.attack_name)
  for i in clip.get_track_count():
   if clip.track_get_type(i)!=Animation.TYPE_ROTATION_3D:continue
   var bone=String(clip.track_get_path(i).get_subname(0))
   if bone.get_slice(".",0) in ["Thigh","Shin","Foot","Toe","Hips"]:continue
   if weapon_equipped and bone in ["Hand.L","UpperArm.L","Forearm.L"]:continue
   var id=sk.find_bone(bone)
   if id>=0:sk.set_bone_pose_rotation(id,sk.get_bone_pose_rotation(id).slerp(clip.rotation_track_interpolate(i,t),w))
  if weapon_equipped:
   var spin=-1. if actor.attack_name=="SwordAttackLeft" else 1.
   var sweep=smoothstep(.37,.65,t)
   var load=smoothstep(0.,.37,t)
   var recover=1.-smoothstep(.69,1.20,t)
   var twist=spin*lerpf(-.246*load,.33,sweep)*recover*w
   tilt(sk,"Hips",Vector3.UP,twist)
   tilt(sk,"Spine",Vector3.RIGHT,.095*sin(PI*smoothstep(.31,.99,t))*w)
   tilt(sk,"Chest",Vector3.BACK,twist*.24)
 if guard>0:boxer(sk,t,w)
 if sword_guard>0:
  var poised=sword_guard*(1.-w)
  tilt(sk,"Hips",Vector3.UP,-.22*poised)
  tilt(sk,"Spine",Vector3.RIGHT,.095*poised)

 if w>0 or guard>0 or anim=="Rummage":
  var head=S.gp(sk,"Head").basis.orthonormalized()
  var neutral=Basis(Vector3.RIGHT,.32 if anim=="Rummage" else .05)*sk.get_bone_global_rest(sk.find_bone("Head")).basis.orthonormalized()
  S.set_basis(sk,"Head",head.slerp(neutral,.89*(max(w,guard) if max(w,guard)>0 else smoothstep(0.,.18,actor.bag_phase))))
 if actor.aim_pitch!=0.:
  tilt(sk,"Spine",Vector3.RIGHT,actor.aim_pitch*.43)
  tilt(sk,"Chest",Vector3.RIGHT,actor.aim_pitch*.2)
  tilt(sk,"Neck",Vector3.RIGHT,actor.aim_pitch*.19)
  if w>0.:
   var lead="R" if weapon_equipped else actor.attack_name.right(1)
   tilt(sk,"UpperArm."+lead,Vector3.RIGHT,actor.aim_pitch*.37*w)
 legs(sk,dt,w,t)
 if actor.stagger>0:
  var fall=sin(PI*actor.stagger/.49)
  tilt(sk,"Spine",Vector3.RIGHT,-.49*fall)
  tilt(sk,"Thigh.L",Vector3.RIGHT,-.52*fall)
  tilt(sk,"UpperArm.L",Vector3.BACK,.5*fall)
 if actor.dodge_t>0:
  # Отскок ловкости: быстрый шаг-прыжок вбок. Присед в начале,
  # наклон корпуса в сторону отскока, руки раскрыты для баланса,
  # ведущая нога тянется к месту приземления, вторая поджата,
  # в конце присед-приземление. Не доска и не скольжение.
  var pr=1.-actor.dodge_t/actor.DODGE_TIME
  var arc=sin(PI*pr)
  var crouch=pow(1.-pr,2)*smoothstep(0.,.18,pr)+pow(pr,6)*.8
  var local=actor.model.basis.inverse()*actor.dodge_dir
  var sd=1. if local.x>=0. else -1.
  var wgt=smoothstep(0.,.12,pr)*(1.-smoothstep(.86,1.,pr))
  var hips_id3=sk.find_bone("Hips")
  var hp3=sk.get_bone_pose_position(hips_id3)
  hp3.y=lerpf(hp3.y,.86+.10*arc-.14*crouch,wgt)
  hp3.x=lerpf(hp3.x,sd*.10*arc,wgt)
  hp3.z=lerpf(hp3.z,clampf(local.z,-1.,1.)*.08*arc,wgt)
  sk.set_bone_pose_position(hips_id3,hp3)
  tilt(sk,"Hips",Vector3.BACK,sd*.30*arc*wgt)
  tilt(sk,"Spine",Vector3.BACK,sd*.34*arc*wgt)
  tilt(sk,"Chest",Vector3.BACK,sd*.26*arc*wgt)
  tilt(sk,"Spine",Vector3.RIGHT,.16*arc*wgt)
  tilt(sk,"Neck",Vector3.BACK,-sd*.30*arc*wgt)
  tilt(sk,"Head",Vector3.BACK,-sd*.18*arc*wgt)
  for side in ["L","R"]:
   var sx=1. if side=="L" else -1.
   var lead=sx==sd
   var foot=Vector3(sd*.46,.06+.10*arc,clampf(local.z,-1.,1.)*.22) if lead else Vector3(-sd*.16,.30*arc,-.30*arc)
   foot=foot.lerp(Vector3(sx*.17,.07,0.),pow(pr,3))
   var cur=S.gp(sk,"Foot."+side).origin
   var basis=S.gp(sk,"Foot."+side).basis
   S.ik(sk,"Thigh."+side,"Shin."+side,"Foot."+side,cur.lerp(foot,wgt),Vector3(sx*.3,.2,1))
   S.set_basis(sk,"Foot."+side,basis)
   var hand=Vector3(sd*.64,1.30+.24*arc,-.28) if lead else Vector3(-sd*.64,1.02+.36*arc,.30)
   arm(sk,side,hand,wgt,Vector3(sx*.8,-.4,-.5))
 if actor.fast_jump and actor.in_jump and actor.styles.airborne_id==0:
  var swing=sin(7.5*actor.airtime)*pow(sin(PI*clampf(actor.airtime/.61,0,1)),2)
  for side in [".L",".R"]:
   var v=swing if side==".L" else -swing
   tilt(sk,"UpperArm"+side,Vector3.RIGHT,.38*v)
   tilt(sk,"Thigh"+side,Vector3.RIGHT,-.27*v)
   tilt(sk,"Shin"+side,Vector3.RIGHT,.21*abs(v))
 if abs(angle)>.00001:tilt(sk,"Spine",Vector3.BACK,angle*actor.hand_sign())
 if burst>=.0001 and anim in ["Walk","Run","RunBurst"]:
  tilt(sk,"Hips",Vector3.RIGHT,.30*burst)
  tilt(sk,"Spine",Vector3.RIGHT,.10*burst)
  tilt(sk,"Chest",Vector3.RIGHT,.06*burst)
  tilt(sk,"Neck",Vector3.RIGHT,-.34*burst)
  for side in [".L",".R"]:
   var upper="UpperArm"+side
   tilt(sk,upper,Vector3.BACK,(.018 if side==".L" else -.018)*burst)
   var thigh="Thigh"+side
   var arm_vec=sk.get_bone_global_pose(sk.find_bone("Forearm"+side)).origin-sk.get_bone_global_pose(sk.find_bone(upper)).origin
   var leg=sk.get_bone_global_pose(sk.find_bone("Shin"+side)).origin-sk.get_bone_global_pose(sk.find_bone(thigh)).origin
   tilt(sk,upper,Vector3.RIGHT,(.173-clamp(arm_vec.z*.92,-.164,.164))*burst)
   var stride=clamp(-leg.z*.45,-.115,.115)*burst
   tilt(sk,thigh,Vector3.RIGHT,stride-.30*burst)
   tilt(sk,"Foot"+side,Vector3.RIGHT,-stride)
   tilt(sk,"Forearm"+side,Vector3.RIGHT,-.35*burst)

 actor.styles.pose(self,sk,anim,dt)
 actor.styles.compress(self,sk)
 if actor.pickup_phase==1 and actor.velocity.slide(Vector3.UP).length()<.01:
  var phase=actor.pickup_turn*4.5
  for side in ["L","R"]:
   var lift=maxf(0.,sin(phase)*(1. if side=="L" else -1.))*smoothstep(0.,.115,actor.pickup_pending)
   tilt(sk,"Thigh."+side,Vector3.RIGHT,-.21*lift)
   tilt(sk,"Shin."+side,Vector3.RIGHT,.37*lift)
   tilt(sk,"Foot."+side,Vector3.RIGHT,-.16*lift)
 if actor.step_over.sample_floor and not actor.in_jump and not actor.climbing:actor.step_over.pose(sk)
 if actor.climbing and actor.timer>1.28:
  sole(sk,"L")
 elif actor.is_on_floor() and anim in ["Walk","Run","RunBurst","Idle","RockIdle"] and not actor.in_jump:
  sole(sk,"L")
  sole(sk,"R")
 # Отдых на C — чистые клипы SitDown/Seated/StandUp как в DragonStudio:
 # прямые руки упираются сзади, ноги спокойно симметрично. Процедурная
 # посадка Seat остаётся только для сумки (наклон вперёд к сумке).
 # Сидение на C не трогаем; вставание StandUp — как в v20 (Seat+BagRise).
 if anim=="StandUp" or (anim in ["SitDown","Seated","Rummage"] and (actor.bag_open or actor.bag_closing)):
  preload("res://player/animation/Seat.gd").pose(self,sk,anim,actor.ap.current_animation_position if anim!="Rummage" else actor.bag_phase)
 # Отдых на C: попа левитировала над землёй — опускаем всё тело,
 # спину слегка сгорбить, пятки почти на месте (лишь чуть ниже),
 # руки прямые в опоре сзади возвращаем IK на землю.
 if anim in ["SitDown","Seated","StandUp"] and not actor.bag_open and not actor.bag_closing:
  var ratio=clampf(actor.ap.current_animation_position/maxf(.01,actor.ap.current_animation_length),0.,1.)
  var seat_w=1.
  if anim=="SitDown":seat_w=smoothstep(.45,.95,ratio)
  elif anim=="StandUp":seat_w=1.-smoothstep(.05,.5,ratio)
  if seat_w>.001:
   var feet={}
   var hands={}
   var foot_basis={}
   for side in ["L","R"]:
    feet[side]=S.gp(sk,"Foot."+side).origin
    foot_basis[side]=S.gp(sk,"Foot."+side).basis
    hands[side]=S.gp(sk,"Hand."+side).origin
   var hips_id=sk.find_bone("Hips")
   var hip_pos=sk.get_bone_pose_position(hips_id)
   hip_pos.y-=.07*seat_w
   sk.set_bone_pose_position(hips_id,hip_pos)
   tilt(sk,"Spine",Vector3.RIGHT,.13*seat_w)
   tilt(sk,"Chest",Vector3.RIGHT,.11*seat_w)
   tilt(sk,"Neck",Vector3.RIGHT,-.09*seat_w)
   for side in ["L","R"]:
    var signx=1. if side=="L" else -1.
    var girl=actor.gender==1
    var foot_goal=feet[side]+Vector3(0,-.018*seat_w,0)
    # колени чуть наружу обоим: девочке больше, пацану немного (v32)
    foot_goal.x*=1.28 if girl else 1.09
    S.ik(sk,"Thigh."+side,"Shin."+side,"Foot."+side,foot_goal,Vector3(signx*(.52 if girl else .31),.35,1))
    S.set_basis(sk,"Foot."+side,foot_basis[side])
    # ладони ниже к земле обоим, пацану как у девочки чуть меньше
    var hand_goal=hands[side]+Vector3(0,-(.105 if girl else .088)*seat_w,0)
    hand_goal.x*=1.12 if girl else 1.07
    arm(sk,side,hand_goal,seat_w,Vector3(signx*.35,-.4,-1))
 var reach=0.
 if actor.bag_open and anim=="SitDown":reach=smoothstep(.48,.91,actor.ap.current_animation_position)
 if actor.bag_closing:reach=1.-smoothstep(.24,.65,actor.ap.current_animation_position)
 if reach>0 and actor.weapon_equipped:
  if not actor.bag_closing:tilt(sk,"Spine",Vector3.BACK,.23*reach*(1.-smoothstep(.90,1.15,actor.ap.current_animation_position)))
  if not actor.bag_closing:tilt(sk,"Chest",Vector3.RIGHT,.19*reach*(1.-smoothstep(.90,1.15,actor.ap.current_animation_position)))
 if anim=="StandUp":preload("res://player/animation/BagRise.gd").pose(self,sk,actor.ap.current_animation_position)
 if reach>0 and actor.weapon_equipped:
  arm(sk,"R",actor.parked.origin+Vector3(.052,.096,.029),reach,Vector3(-.65,.23,-1.))
 if anim=="Rummage":
  actor.bag_phase+=dt
  for side in ["L","R"]:
   var s=1 if side=="L" else -1
   var rummage=Vector3(s*.114,.369+s*.062*sin(actor.bag_phase*6),.118)
   if side=="R" and actor.weapon_equipped and actor.bag_phase<.22:
    var lift=smoothstep(.0,.22,actor.bag_phase)
    var arc=(actor.parked.origin+Vector3(.052,.105,.029)).lerp(rummage,lift)
    arc.y+=.105*sin(PI*lift)
    arm(sk,side,arc,1.-.24*lift)
   else:arm(sk,side,rummage,.76*smoothstep(0.,.22,actor.bag_phase))
 if actor.sliding:
  var weight=smoothstep(.12,.42,actor.slide_t)*(1.-smoothstep(.84,1.17,actor.slide_t))
  var hand=S.gp(sk,"Hand.L")
  var fingers=Vector3(.41,-.49,.77).normalized()
  var across=fingers.cross(Vector3.UP).normalized()
  S.set_basis(sk,"Hand.L",hand.basis.orthonormalized().slerp(Basis(across,fingers,across.cross(fingers)),weight))
 if actor.climbing:
  for side in ["L","R"]:
   var lip=frame.affine_inverse()*(actor.edge_point)
   var pt=S.gp(sk,"Hand."+side).origin
   if side=="L" and pt.y<lip.y-.17 and pt.z>lip.z-.256:
    pt.z=lip.z-.256
    arm(sk,side,pt)
   if pt.z>lip.z-.218 and pt.y<lip.y+.11:
    if pt.y>lip.y-.14:pt.y=lip.y+.11
    else:pt.z=lip.z-.205
    arm(sk,side,pt)
 if actor.kick_t>=0.:actor.kick_pose() # v85 пинок трупа поверх клипа
 if actor.rabbit_ride:actor.rabbit_pose(self,sk) # v87 верхом на кролике: руки за основание ушей
 crouch_legs(sk)
 feed_cloth_crouch(sk)
 var walking=anim in ["Walk","Run","RunBurst"] and not actor.in_jump and not actor.climbing and not actor.sliding
 space_mix=move_toward(space_mix,1. if walking else 0.,dt*9.)
 var free=smoothstep(0.,1.,space_mix)*(1.-maxf(guard,w))
 if free>0.:
  give_room(sk,"L",free*(1.-sword_guard))
  if not weapon_equipped:give_room(sk,"R",free)
 if weapon_equipped:
  var balance=maxf(w,sword_guard)
  if balance>0.:
   var swing=sin(PI*smoothstep(.22,.96,t))*w
   var goal=Vector3(.302+.106*swing,1.185-.147*swing,.31-.295*swing)
   if actor.attack_name=="SwordAttackLeft" and w>0.:
    # Общая траектория левой руки рассчитана на удары справа: на замахе
    # кисть впереди, на проводке уходит назад-наружу. В обратном ударе
    # корпус крутится в другую сторону, и с этой траекторией предплечье
    # на проводке смотрит наружу вбок, а ладошка выворачивается к спине.
    # Ведём кисть по ключам левой руки из клипа LEFT (SwordAttack.gd):
    # замах — наружу-назад, проводка — вперёд-внутрь, затем стойка.
    var left_goal=Vector3(.302,1.185,.31)
    left_goal=left_goal.lerp(Vector3(.40,1.08,-.01),smoothstep(0.,.37,t))
    left_goal=left_goal.lerp(Vector3(.23,1.14,.27),smoothstep(.47,.64,t))
    left_goal=left_goal.lerp(Vector3(.302,1.185,.31),smoothstep(.86,1.20,t))
    goal=goal.lerp(left_goal,w)
   arm(sk,"L",goal,balance,Vector3(.83,-.63,-1.24))
   var elbow=S.gp(sk,"Forearm.L")
   var along=(S.gp(sk,"Hand.L").origin-elbow.origin).normalized()
   var back=Vector3(1.,.14,-.12).slide(along).normalized()
   var palm=Basis(along.cross(back),along,back)
   var lag=sin(TAU*smoothstep(.07,1.11,t))*w
   var curl=sin(PI*smoothstep(.33,1.10,t))*w
   palm=palm*Basis(Vector3.RIGHT,.16*lag-.09*curl)*Basis(Vector3.BACK,.13*curl)*Basis(Vector3.UP,.23*lag)
   var relaxed=S.gp(sk,"Hand.L").basis.orthonormalized().slerp(palm,balance)
   share_twist(sk,"L",relaxed,balance)
   S.set_basis(sk,"Hand.L",relaxed)
  weapon(sk,w,reach,dt)
 else:reset_contact()
 if actor.dead:
  # Смерть естественно: опустилась на колени с упором руками, голова
  # вниз, потом всем телом мягко перекатилась на бок (model.rotation.z
  # в Climber) и лежит спокойно. Никаких экстремальных IK/наклонoв,
  # конечности не ломаются во все стороны.
  var dt2=actor.death_t
  var kneel=smoothstep(.05,.65,dt2)
  var fall=smoothstep(.75,1.60,dt2)
  var hips_id=sk.find_bone("Hips")
  var hp2=sk.get_bone_pose_position(hips_id)
  hp2.y=lerpf(hp2.y,.48,kneel)
  hp2.z=lerpf(hp2.z,.05,kneel)
  sk.set_bone_pose_position(hips_id,hp2)
  tilt(sk,"Spine",Vector3.RIGHT,lerpf(.34,.16,fall)*kneel)
  tilt(sk,"Chest",Vector3.RIGHT,lerpf(.22,.10,fall)*kneel)
  tilt(sk,"Neck",Vector3.RIGHT,.30*kneel)
  tilt(sk,"Head",Vector3.RIGHT,.18*kneel)
  for side in ["L","R"]:
   var sx=1. if side=="L" else -1.
   var foot=Vector3(sx*.17,.07,-.40)
   var cur_f=S.gp(sk,"Foot."+side).origin
   var basis_f=S.gp(sk,"Foot."+side).basis
   S.ik(sk,"Thigh."+side,"Shin."+side,"Foot."+side,cur_f.lerp(foot,kneel),Vector3(sx*.25,.5,1))
   S.set_basis(sk,"Foot."+side,basis_f)
   var hand_k=Vector3(sx*.28,.12,.40)
   var hand_f=Vector3(sx*.24,.34,.28)
   arm(sk,side,hand_k.lerp(hand_f,fall),kneel,Vector3(sx*.6,-.5,-.3))
 if actor.crafting or actor.craft_fade>0.:
  # Костёр: сидит лицом к кучке на безопасном расстоянии, ноги
  # симметрично коленями наружу, бур вертикально между ладоней,
  # кончик в дровах у ближнего края кольца, ладони трут бур
  # туда-сюда в противофазе и держат его всё время.
  # v33: попа ниже (.20), кисти повёрнуты на 90° в сторону костра
  # (пальцы к костру), палку не двигаем. После крафта craft_fade
  # 1->0 плавно уводит позу в сидение C без вставания.
  var cw=1. if actor.crafting else actor.craft_fade
  if not actor.crafting:actor.craft_fade=maxf(0.,actor.craft_fade-dt/1.1)
  var ph=actor.craft_phase
  var hips_id2=sk.find_bone("Hips")
  var hp=sk.get_bone_pose_position(hips_id2);hp.y=lerpf(hp.y,.20,cw)
  sk.set_bone_pose_position(hips_id2,hp)
  tilt(sk,"Spine",Vector3.RIGHT,.42*cw)
  tilt(sk,"Chest",Vector3.RIGHT,.26*cw)
  tilt(sk,"Neck",Vector3.RIGHT,-.34*cw)
  var hips_o=S.gp(sk,"Hips").origin
  for side in ["L","R"]:
   var signx=1. if side=="L" else -1.
   S.ik(sk,"Thigh."+side,"Shin."+side,"Foot."+side,S.gp(sk,"Foot."+side).origin.lerp(Vector3(signx*.38,.05,hips_o.z+.60),cw),Vector3(signx*.55,.45,1))
   # ладони по обе стороны палки, трут её туда-сюда в противофазе:
   # левая вперёд — правая назад, палка крутится от трения.
   # Палку не двигаем: руки вокруг неё, ладони лицом друг к другу,
   # пальцы естественно, не крюками (хват меча тут не применяется).
   arm(sk,side,Vector3(signx*.055,hips_o.y+.37,hips_o.z+.60+signx*.090*sin(ph*9.0)),cw,Vector3(signx*.95,-.9,-.2))
   var palm_y=Vector3(0,.22,1).normalized() # пальцы к костру (+z), кисти на 90° от v32
   # ладонь — сторона -basis.z: basis.z наружу, ладони лицом друг
   # к другу и к палке между ними (v32: было тыльной стороной)
   var palm_z=Vector3(signx,0,0)
   var cur_b=S.gp(sk,"Hand."+side).basis.orthonormalized()
   S.set_basis(sk,"Hand."+side,cur_b.slerp(Basis(palm_y.cross(palm_z),palm_y,palm_z),cw))
   for f in FINGERS:
    for j in 3:
     var fi=sk.find_bone("%s.0%d.%s"%[f,j+1,side])
     if fi<0:continue
     var rest=sk.get_bone_rest(fi).basis.orthonormalized()
     var axis=sk.get_bone_global_rest(fi).basis.inverse()*sk.get_bone_global_rest(sk.find_bone("Hand."+side)).basis.x
     var q=rest.get_rotation_quaternion()*Quaternion(axis.normalized(),CURL[f][j]*.38)
     sk.set_bone_pose_rotation(fi,q)
  if actor.craft_drill and is_instance_valid(actor.craft_drill):
   var hl=sk.global_transform*S.gp(sk,"Hand.L").origin
   var hr=sk.global_transform*S.gp(sk,"Hand.R").origin
   actor.craft_hand_l=hl;actor.craft_hand_r=hr
   var top=(hl+hr)*.5-Vector3.UP*.03
   var tip=actor.craft_tip
   var dir=(top-tip).normalized()
   var twist=Quaternion(Vector3.UP,sin(ph*9.0)*1.25)
   var align=Quaternion(Vector3.UP,dir)
   actor.craft_drill.global_transform=Transform3D(Basis(align*twist),tip+dir*.26)
 # Верёвка/обмотка: кости Cord/Wrap анимированы в клипах и ведут
 # полотенчики (как в старых версиях до v32). На носочках RockIdle
 # и в присядке Crouch/Sneak верёвка отъезжала кольцом над поясом
 # (скрины пользователя v58), там и держим её на поясе. Эталон — НЕ рест (он на ~1,4 см выше позы Idle, оттого
 # петля торчала над полотенцем и скакала на входе/выходе), а
 # локальные значения из клипа Idle, где верёвка сидит на поясе.
 # Вес плавно нарастает/спадает за время бленда клипов (.28 c),
 # чтобы на переходах Idle<->RockIdle не было скачка за кадр.
 cord_pin=move_toward(cord_pin,1. if anim in ["RockIdle","Crouch","Sneak"] else 0.,clampf(dt,0.,.05)/.28)
 if cord_pin>.001:
  var idle=actor.ap.get_animation("Idle") if actor.ap.has_animation("Idle") else null
  if idle!=cord_pin_src:
   cord_pin_src=idle
   cord_pin_pose.clear()
   var names=["Cord0","Cord1","Cord2"]
   for wi in 24:names.append("Wrap%02d"%wi)
   for bn in names:
    var bi=sk.find_bone(bn)
    if bi<0:continue
    var rest=sk.get_bone_rest(bi)
    var pos=rest.origin
    var rot=rest.basis.get_rotation_quaternion()
    if idle:
     var path=NodePath("Char/Skeleton3D:"+bn)
     var pt=idle.find_track(path,Animation.TYPE_POSITION_3D)
     if pt>=0:pos=idle.position_track_interpolate(pt,0.)
     var rt=idle.find_track(path,Animation.TYPE_ROTATION_3D)
     if rt>=0:rot=idle.rotation_track_interpolate(rt,0.)
    cord_pin_pose[bn]=[pos,rot]
  for bn in cord_pin_pose:
   var bi=sk.find_bone(bn)
   if bi<0:continue
   var target=cord_pin_pose[bn]
   var tpos:Vector3=target[0]
   # в присядке таз наклонён и кольцо верёвки сзади приподнималось
   # над полотенцем с полоской кожи (скрин v58): опускаем кольцо
   # на полотенце, шнур чуть меньше
   if anim in ["Crouch","Sneak"]:tpos.y-=.030 if bn.begins_with("Wrap") else .018
   sk.set_bone_pose_position(bi,sk.get_bone_pose_position(bi).lerp(tpos,cord_pin))
   sk.set_bone_pose_rotation(bi,sk.get_bone_pose_rotation(bi).slerp(target[1],cord_pin))
 if actor.mirrored():
  reflection.apply(sk)
  last_tip.x=-last_tip.x

var space_mix=0.
func give_room(sk,side,weight):
 var signx=1. if side=="L" else -1.
 var h=S.gp(sk,"Hand."+side).origin
 var shoulder=S.gp(sk,"UpperArm."+side).origin
 var center=S.gp(sk,"Hips").origin
 var need=clampf(.266+.009*burst-(h.x-center.x)*signx,-.085,.15)
 if absf(need)<.0001:return
 # Swing the entire arm sideways, preserving the original elbow and finger curl.
 var ray=h-shoulder
 var target=ray+Vector3.RIGHT*signx*need
 var q=Quaternion(ray.normalized(),target.normalized())
 var upper="UpperArm."+side
 S.set_basis(sk,upper,Basis(Quaternion.IDENTITY.slerp(q,weight))*S.gp(sk,upper).basis)

func share_twist(sk,side,desired,weight):
 if weight<.001:return
 var elbow=S.gp(sk,"Forearm."+side)
 var axis=(S.gp(sk,"Hand."+side).origin-elbow.origin).normalized()
 var neutral=elbow.basis*sk.get_bone_rest(sk.find_bone("Hand."+side)).basis
 var twist=neutral.z.slide(axis).signed_angle_to(desired.z.slide(axis),axis)
 # Taper out near the ambiguous half turn.
 var amount=clampf(twist*.72,-1.12,1.12)*(1.-smoothstep(2.4,PI,absf(twist)))
 S.set_basis(sk,"Forearm."+side,Basis(axis,amount*weight)*elbow.basis)
