extends RefCounted
const S=preload("res://player/animation/PoseMath.gd")
const RUN=["Свободный","Пружинистый","Спринтерский"]
const JUMP=["Классический","Группировка","Выпад"]
const SAVE="user://sky_motion_v19.cfg"
var run_id=2
var jump_id=1
var airborne_id=0
var weights=Vector2.ZERO
var running=0.
var hint=Label.new()
var fade
func setup(actor):
 var cfg=ConfigFile.new()
 if cfg.load(SAVE)==OK:
  run_id=clampi(cfg.get_value("motion","run",2),0,2)
  jump_id=clampi(cfg.get_value("motion","jump",1),0,2)
 weights=goal()
 var layer=CanvasLayer.new()
 actor.add_child(layer)
 layer.add_child(hint)
 hint.position=Vector2(29,94)
 hint.add_theme_font_size_override("font_size",17)
 hint.add_theme_color_override("font_color",Color("fff0ca"))
 hint.add_theme_color_override("font_outline_color",Color("251e36"))
 hint.add_theme_constant_override("outline_size",5)
 hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
 hint.hide()
func goal():
 return Vector2(1. if run_id==1 else 0.,1. if run_id==2 else 0.)
func choose(actor,key):
 if key<=KEY_3:run_id=key-KEY_1
 else:jump_id=key-KEY_4
 hint.text="Бег  %d  ·  %s      Прыжок  %d  ·  %s"%[run_id+1,RUN[run_id],jump_id+4,JUMP[jump_id]]
 hint.show()
 hint.modulate.a=1.
 if fade:fade.kill()
 fade=hint.create_tween()
 fade.tween_interval(2.1)
 fade.tween_property(hint,"modulate:a",0.,.42)
 if actor.override_input:return
 var cfg=ConfigFile.new()
 cfg.set_value("motion","run",run_id)
 cfg.set_value("motion","jump",jump_id)
 cfg.save(SAVE)
func pose(b,sk,anim,dt):
 var actor=b.actor
 weights=weights.lerp(goal(),1.-exp(-dt*12.))
 running=move_toward(running,1. if anim in ["Run","RunBurst"] and not actor.in_jump else 0.,dt*6.5)
 if anim=="Jump" and actor.in_jump:
  jump(b,sk,actor)
 if anim not in ["Run","RunBurst","Walk"] or running<.001 or actor.in_jump:return
 var spring=weights.x*running
 var drive=weights.y*running
 var phase=TAU*actor.ap.current_animation_position/actor.ap.current_animation_length
 var beat=sin(phase+.42)
 var bounce=pow(sin(phase+.09),2.)
 var i=sk.find_bone("Hips")
 var root=sk.get_bone_pose_position(i)
 root.y+=spring*.046*bounce+drive*.012*bounce
 sk.set_bone_pose_position(i,root)
 # На RunBurst верх корпуса и руки — ремейк микс, стили его не перебивают.
 # Обычный Run — наш v20, стили как раньше.
 # Остаются подскок таза выше и акцент маховой ноги ниже.
 if anim!="RunBurst":
  var lean=-spring*(.057+.122*b.burst)+drive*(.185-.056*b.burst)
  b.tilt(sk,"Spine",Vector3.RIGHT,lean)
  b.tilt(sk,"Neck",Vector3.RIGHT,-.83*lean)
  b.tilt(sk,"Chest",Vector3.UP,beat*(.12*drive-.054*spring))
 for side in [".L",".R"]:
  var signx=1. if side==".L" else -1.
  var wave=signx*beat
  if anim!="RunBurst":
   var arm=S.gp(sk,"Forearm"+side).origin-S.gp(sk,"UpperArm"+side).origin
   b.tilt(sk,"UpperArm"+side,Vector3.RIGHT,clampf(arm.z*1.22,-.27,.27)*(spring-drive))
   b.tilt(sk,"Forearm"+side,Vector3.RIGHT,-.21*spring-.14*drive+.12*drive*wave)
  # Accentuate the swing leg, keeping the support leg on its original path.
  var foot=S.gp(sk,"Foot"+side)
  var lift=smoothstep(.145,.31,foot.origin.y-root.y+.89)
  b.tilt(sk,"Thigh"+side,Vector3.RIGHT,-lift*(.24*spring+.135*drive))
  b.tilt(sk,"Shin"+side,Vector3.RIGHT,lift*(.29*spring+.35*drive))
  b.tilt(sk,"Foot"+side,Vector3.RIGHT,-lift*(.05*spring+.215*drive))
func jump(b,sk,actor):
 var u=clampf(actor.airtime/.61,0.,1.)
 var air=sin(PI*u)*sin(PI*u)
 var scoop=sin(TAU*u)*air
 if airborne_id==0:return
 var tuck=airborne_id==1
 b.tilt(sk,"Spine",Vector3.RIGHT,air*(.29 if tuck else .135))
 b.tilt(sk,"Neck",Vector3.RIGHT,-.16*air)
 b.tilt(sk,"Chest",Vector3.UP,0. if tuck else -.23*air)
 for side in [".L",".R"]:
  var s=1. if side==".L" else -1.
  var knee=.46 if tuck else (.74 if s>0 else -.26)
  b.tilt(sk,"Thigh"+side,Vector3.RIGHT,-knee*air+.13*scoop)
  b.tilt(sk,"Shin"+side,Vector3.RIGHT,air*(.43 if tuck else (.18 if s>0 else .67)))
  b.tilt(sk,"Foot"+side,Vector3.RIGHT,.15*air)
  b.tilt(sk,"UpperArm"+side,Vector3.RIGHT,(-.39*air-.44*scoop) if tuck else s*.69*air)
  b.tilt(sk,"UpperArm"+side,Vector3.BACK,s*(.12 if tuck else .25)*air)
  b.tilt(sk,"Forearm"+side,Vector3.RIGHT,-.31*air)

func compress(b,sk):
 var weight=smoothstep(0.,1.,b.actor.compression)
 if weight<.001 or b.actor.climbing:return
 var feet=[S.gp(sk,"Foot.L"),S.gp(sk,"Foot.R")]
 var hips=sk.find_bone("Hips")
 var pos=sk.get_bone_pose_position(hips)
 var dip=weight*lerpf(.107,.083,clampf(b.actor.velocity.slide(Vector3.UP).length()/6.8,0.,1.))
 pos+=Vector3(0,-dip,-dip*.36)
 sk.set_bone_pose_position(hips,pos)
 b.tilt(sk,"Spine",Vector3.RIGHT,dip*1.58)
 b.tilt(sk,"Neck",Vector3.RIGHT,-dip)
 for side in ["L","R"]:
  var foot=feet[0 if side=="L" else 1]
  var a="Thigh."+side
  var c="Shin."+side
  var pole=S.gp(sk,c).origin-(S.gp(sk,a).origin+S.gp(sk,"Foot."+side).origin)*.5
  pole+=Vector3(.013 if side=="L" else -.013,0,.067)*weight
  S.ik(sk,a,c,"Foot."+side,foot.origin,pole)
  S.set_basis(sk,"Foot."+side,foot.basis)
  b.tilt(sk,"UpperArm."+side,Vector3.RIGHT,1.73*dip)
