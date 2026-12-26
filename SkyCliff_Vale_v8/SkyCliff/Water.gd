extends RefCounted
const DURATION=preload("res://player/animation/WaterMotion.gd").DURATIONS.Dive
const SURFACE=.215
var diving=false
var swimming=false
var elapsed=0.
var last_press=-10.
var start=Vector3.ZERO
var direction=Vector3.FORWARD
var distance=0.
var depth=0.
var stroke=false
var yaw=0.
var rise_delay=0.
func reset():
	diving=false
	swimming=false
	stroke=false
	last_press=-10.
	rise_delay=0.
func allowed(w):
	return not w.fly and not w.rider.flying and w.rider.on_isle<0 and w.caves.current<0
func space(w):
	if not allowed(w) or diving:return
	var now=Time.get_ticks_msec()*.001
	var twice=now-last_press<=.36
	last_press=now
	if twice:
		last_press=-10.
		if begin(w):return
		if swimming:w.game.note("Для нырка нужна глубокая вода впереди")
	if not swimming and absf(w.dy)<.01:w.dy=6.7
func begin(w):
	if not allowed(w) or diving:return false
	start=w.eye.position
	if start.y<-.65 or start.y>5.2:return false
	yaw=w.eye.rotation.y
	direction=Vector3.FORWARD.rotated(Vector3.UP,yaw)
	# Keep room for the outstretched hands and check the whole entry corridor.
	for travel in [3.6,4.6,5.6,6.6]:
		var clear=true
		var bottom=-1000.
		for i in range(1,21):
			var t=i/20.
			var q=start+direction*travel*t
			var h=w.ground(q.x,q.z)
			if t>=.65:bottom=maxf(bottom,h)
			if t<.65 and h>lerpf(start.y,.1,t/.65)+.69*sin(t*PI)-.53:clear=false
		if clear and bottom< -2.35:
			distance=travel
			depth=minf(2.65,-bottom-1.27)
			elapsed=0.
			diving=true
			w.dy=0.
			w.game.attack=-1.
			w.game.cancel_offer()
			return true
	return false
func step(w,dt,axis):
	var p=w.eye.position
	var before=p.y
	if not allowed(w):
		reset()
		return false
	var floor_y=w.ground(p.x,p.z)
	if not diving and not swimming and floor_y< -1.42 and p.y<.52 and w.dy<=0.:
		swimming=true
		w.dy=0.
		yaw=w.eye.rotation.y
		w.game.attack=-1.
		w.game.cancel_offer()
	if not diving and not swimming:return false
	w.dy=0.
	if diving:
		elapsed=minf(DURATION,elapsed+dt)
		var t=elapsed/DURATION
		p=start+direction*(distance*t)
		p.y=lerpf(start.y,-depth,smoothstep(.15,1.,t))+.63*sin(PI*t)*(1.-smoothstep(.42,.91,t))
		p.y=maxf(p.y,w.ground(p.x,p.z)+1.2)
		if t>=1.:
			diving=false
			swimming=true
			rise_delay=1.1
			stroke=true
	else:
		var vertical=w.key(KEY_SPACE)-w.key(KEY_CTRL)
		var v=axis.rotated(Vector3.UP,w.eye.rotation.y)
		stroke=v.length_squared()>.01 or vertical!=0.
		if v.length_squared()>.01:yaw=lerp_angle(yaw,atan2(-v.x,-v.z),minf(1.,dt*8.))
		v.y=vertical
		var speed=lerpf(2.32,4.05,w.key(KEY_SHIFT))*w.game.speed()
		p+=v.limit_length()*speed*dt
		rise_delay-=dt
		if vertical<0:rise_delay=1.4
		if vertical==0. and rise_delay<=0.:
			p.y=move_toward(p.y,SURFACE,dt*(.17 if stroke and p.y<-.32 else .93))
		p.y=minf(SURFACE,p.y)
		var bed=w.ground(p.x,p.z)
		if bed> -1.26:
			swimming=false
			stroke=false
			p.y=bed+1.73
		else:p.y=maxf(p.y,bed+1.09)
	if before>=0. and p.y<0. and diving:splash(w,p)
	w.eye.position=p
	w.wet=p.y<0.
	w.ocean.position=Vector3(p.x,0,p.z)
	return true
func splash(w,p):
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color("b1e6ce")
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a=.77
	var mesh=SphereMesh.new()
	mesh.radial_segments=7
	mesh.rings=4
	mesh.material=mat
	for i in 28:
		var bead=MeshInstance3D.new()
		bead.mesh=mesh
		w.add_child(bead)
		var origin=Vector3(p.x,0.,p.z)
		var v=Vector3(cos(i*2.4)*1.6,2.1+sin(i*4.2),sin(i*2.4)*1.6)
		bead.position=origin
		bead.scale=Vector3(.059,.14,.059)
		var tw=w.create_tween()
		tw.tween_method(func(t):bead.position=origin+v*t-Vector3.UP*5.*t*t,0.,v.y*.2,v.y*.2)
		tw.tween_callback(bead.queue_free)
