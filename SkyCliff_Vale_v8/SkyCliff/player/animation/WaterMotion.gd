extends "res://player/animation/PoseMath.gd"
const DURATIONS={"TreadWater":2.1,"Swim":1.52,"Submerged":1.36,"Dive":1.18}
const PATH="Char/Skeleton3D:"
static func install(ap,sk,lib):
	ap.play("Idle",0.)
	ap.advance(0)
	var base=[]
	for i in sk.get_bone_count():base.append([sk.get_bone_pose_rotation(i),sk.get_bone_pose_position(i)])
	for id in DURATIONS:
		var clip=Animation.new()
		clip.length=DURATIONS[id]
		clip.loop_mode=Animation.LOOP_NONE if id=="Dive" else Animation.LOOP_LINEAR
		var bones=["Hips","Spine","Chest","Neck","Head"]
		for side in [".R",".L"]:
			for joint in ["UpperArm","Forearm","Hand","Thigh","Shin","Foot"]:bones.append(joint+side)
		var rot={}
		for bone in bones:
			rot[bone]=clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(rot[bone],NodePath(PATH+bone))
		var pos=clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(pos,NodePath(PATH+"Hips"))
		var last={}
		for j in 61:
			reset_body(sk,base)
			make_pose(sk,id,j/60.)
			var t=clip.length*j/60.
			for bone in bones:
				var q=sk.get_bone_pose_rotation(sk.find_bone(bone)).normalized()
				if last.has(bone) and last[bone].dot(q)<0:q=-q
				clip.rotation_track_insert_key(rot[bone],t,q)
				last[bone]=q
			clip.position_track_insert_key(pos,t,sk.get_bone_pose_position(sk.find_bone("Hips")))
		lib.add_animation(id,clip)
	reset_body(sk,base)
static func reset_body(sk,base):
	for i in base.size():
		sk.set_bone_pose_rotation(i,base[i][0])
		sk.set_bone_pose_position(i,base[i][1])
static func make_pose(sk,id,u):
	var rest=id=="TreadWater"
	var dive=id=="Dive"
	var wet=id=="Submerged"
	var a=TAU*u
	var lift=sin(a)
	var tilt=14.+4.*lift if rest else (83.+4.*lift if wet else 65.+6.*lift)
	var neck=-7. if rest else (-12. if wet else -43.)
	var reach=smoothstep(.03,.31,u) if dive else 0.
	if dive:
		tilt=14.+105.*smoothstep(0.,.61,u)-36.*smoothstep(.66,1.,u)
		neck=-8.-14.*sin(PI*u)
	turn(sk,"Spine",0.,-4.)
	turn(sk,"Chest",0.,-3.)
	turn(sk,"Neck",0.,neck*.47)
	turn(sk,"Head",0.,neck*.53)
	for side in [".L",".R"]:
		var s=1. if side==".L" else -1.
		var phase=a+(PI if s<0. else 0.)
		# Breaststroke: extend, sweep outward, draw under chest and recover.
		var path=[Vector3(.113,1.81,.235),Vector3(.34,1.71,.19),Vector3(.57,1.45,.22),Vector3(.49,1.28,.32),Vector3(.235,1.26,.36),Vector3(.093,1.4,.345),Vector3(.121,1.65,.337),Vector3(.111,1.8,.26)]
		var i=floori(u*8.)%8
		var hand=path[i].cubic_interpolate(path[(i+1)%8],path[(i+7)%8],path[(i+2)%8],fposmod(u*8.,1.))
		if rest:hand=Vector3(.478+.118*sin(a),1.163+.065*cos(a),.21+.114*cos(a))
		if dive:hand=Vector3(.43,1.13,.263).lerp(Vector3(.117,1.81,.221),reach)
		hand.x*=s
		ik(sk,"UpperArm"+side,"Forearm"+side,"Hand"+side,hand,Vector3(s,-.42,-.33))
		var along=(gp(sk,"Hand"+side).origin-gp(sk,"Forearm"+side).origin).normalized()
		aim(sk,"Hand"+side,"Middle.01"+side,along)
		var kick=sin(phase*3.) if wet else sin(phase)
		var fold=pow(maxf(0.,sin(a-1.42)),2.)
		var knee=Vector3(s*(.154+fold*.108),.47,.05+.165*fold)
		var foot=Vector3(s*(.133+fold*.2),.081+.29*fold,-.112-.217*fold)
		if wet or rest:
			knee=Vector3(s*.14,.47,.108+.111*kick)
			foot=Vector3(s*.161,.123+.063*kick,-.071+.214*sin(phase*(3. if wet else 1.)-.63))
		if dive:
			knee=Vector3(.107*s,.47,.126-.094*reach)
			foot=Vector3(.119*s,.086,-.11+.074*reach)
		aim(sk,"Thigh"+side,"Shin"+side,knee-gp(sk,"Thigh"+side).origin)
		aim(sk,"Shin"+side,"Foot"+side,foot-gp(sk,"Shin"+side).origin)
		aim(sk,"Foot"+side,"Toe"+side,Vector3(.09*s,-.93,.36))
	turn(sk,"Hips",0.,tilt)
	var eye=(gp(sk,"Eye.R").origin+gp(sk,"Eye.L").origin)*.5
	var anchor=Vector3(0,1.73+(.0 if dive else .038*lift),0)
	var hip=sk.find_bone("Hips")
	sk.set_bone_pose_position(hip,sk.get_bone_pose_position(hip)+anchor-eye)
