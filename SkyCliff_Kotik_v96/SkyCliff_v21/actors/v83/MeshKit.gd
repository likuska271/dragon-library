extends RefCounted
# v83: цельные лоу-поли тела из эллипсоидов/труб/листьев с vertex-цветом
# и smooth-нормалями. Не голые примитивы-шарики: силуэт собирается
# перекрывающимися объёмами, хвост/лапы/шея — трубы по кривой.
var st:SurfaceTool
var rng:=RandomNumberGenerator.new()

static var _mat:StandardMaterial3D
static var _glow:StandardMaterial3D
static var _alpha:StandardMaterial3D
static func mat()->StandardMaterial3D:
	if _mat==null:
		_mat=StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo=true
		_mat.vertex_color_is_srgb=true
		_mat.roughness=.88
		_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	return _mat
static func glow_mat()->StandardMaterial3D:
	if _glow==null:
		_glow=StandardMaterial3D.new()
		_glow.vertex_color_use_as_albedo=true
		_glow.vertex_color_is_srgb=true
		_glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.cull_mode=BaseMaterial3D.CULL_DISABLED
		_glow.disable_fog=true
	return _glow
static func alpha_mat()->StandardMaterial3D:
	if _alpha==null:
		_alpha=StandardMaterial3D.new()
		_alpha.vertex_color_use_as_albedo=true
		_alpha.vertex_color_is_srgb=true
		_alpha.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		_alpha.albedo_color=Color(1,1,1,.82)
		_alpha.roughness=.35
		_alpha.cull_mode=BaseMaterial3D.CULL_DISABLED
	return _alpha

func begin(seed_value:int=1)->void:
	rng.seed=seed_value
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func _v(p:Vector3,n:Vector3,c:Color)->void:
	st.set_normal(n.normalized())
	st.set_color(c)
	st.add_vertex(p)

func _tri(a:Vector3,b:Vector3,c:Vector3,col:Color,na:Vector3,nb:Vector3,nc:Vector3)->void:
	_v(a,na,col); _v(b,nb,col); _v(c,nc,col)

# эллипсоид с smooth-нормалями; yaw/pitch поворачивают объём целиком
func ellipsoid(center:Vector3,radii:Vector3,col:Color,seg:int=14,rings:int=10,yaw:float=0.0,pitch:float=0.0,rag:float=0.0)->void:
	var basis:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	var rows:Array=[]
	for j in range(rings+1):
		var lat:float=-PI*.5+PI*float(j)/float(rings)
		var row:Array=[]
		for i in range(seg+1):
			var lon:float=TAU*float(i)/float(seg)
			var d:=Vector3(cos(lat)*sin(lon),sin(lat),cos(lat)*cos(lon))
			var wob:float=1.0+rag*sin(lon*3.0+lat*5.0+center.x*7.0)
			var p:Vector3=center+basis*(d*radii*wob)
			var n:Vector3=(basis*(d/radii)).normalized()
			row.append([p,n])
		rows.append(row)
	for j in range(rings):
		for i in range(seg):
			var a:Array=rows[j][i]; var b:Array=rows[j][i+1]
			var c:Array=rows[j+1][i+1]; var d2:Array=rows[j+1][i]
			var shade:float=.92+.08*sin(float(i)*2.39+float(j)*1.71)
			_tri(a[0],b[0],c[0],col*shade,a[1],b[1],c[1])
			_tri(a[0],c[0],d2[0],col*shade,a[1],c[1],d2[1])

# труба по точкам (хвост, лапа, шея, ветка, рог): радиусы по точкам
func tube(points:Array,radii:Array,col:Color,sides:int=9)->void:
	var rows:Array=[]
	var axis:=Vector3.UP
	for j in range(points.size()):
		var p:Vector3=points[j]
		var p_prev:Vector3=points[maxi(j-1,0)]
		var p_next:Vector3=points[mini(j+1,points.size()-1)]
		var dir:Vector3=(p_next-p_prev).normalized()
		if absf(axis.dot(dir))>.94:axis=Vector3.RIGHT
		axis=(axis-dir*axis.dot(dir)).normalized()
		var row:Array=[]
		for i in range(sides+1):
			var n:Vector3=axis.rotated(dir,TAU*float(i)/float(sides))
			row.append([p+n*float(radii[j]),n])
		rows.append(row)
	for j in range(points.size()-1):
		for i in range(sides):
			var a:Array=rows[j][i]; var b:Array=rows[j][i+1]
			var c:Array=rows[j+1][i+1]; var d2:Array=rows[j+1][i]
			var shade:float=.93+.07*cos(float(i)*1.7+float(j))
			_tri(a[0],c[0],b[0],col*shade,a[1],c[1],b[1])
			_tri(a[0],d2[0],c[0],col*shade,a[1],d2[1],c[1])
	# торцевые крышки веером
	for end_i in [0,points.size()-1]:
		var center:Vector3=points[end_i]
		var dir2:Vector3=(points[mini(end_i+1,points.size()-1)]-points[maxi(end_i-1,0)]).normalized()
		if end_i==0:dir2=-dir2
		for i in range(sides):
			var a:Array=rows[end_i][i]; var b:Array=rows[end_i][i+1]
			if end_i==0:_tri(center,b[0],a[0],col,dir2,b[1],a[1])
			else:_tri(center,a[0],b[0],col,dir2,a[1],b[1])

func cone(base:Vector3,tip:Vector3,r:float,col:Color,sides:int=8)->void:
	tube([base,base.lerp(tip,.55),tip],[r,r*.55,.004],col,sides)

# плоский лист/чешуя: ромб с изгибом, остриё по dir
func leaf(center:Vector3,dir:Vector3,size:float,col:Color,tilt:float=.45)->void:
	var f:Vector3=dir.normalized()
	var side:Vector3=f.cross(Vector3.UP)
	if side.length()<.1:side=Vector3.RIGHT
	side=side.normalized()
	var up:Vector3=side.cross(f).normalized()
	var base:Vector3=center-f*size*.5
	var tip:Vector3=center+f*size*.62+up*size*tilt*.35
	var mid:Vector3=center+up*size*.16
	var l:Vector3=center+side*size*.34+up*size*.05
	var r:Vector3=center-side*size*.34+up*size*.05
	var n:Vector3=up
	_tri(base,l,mid,col,n,n,n); _tri(base,mid,r,col,n,n,n)
	_tri(l,tip,mid,col*1.06,n,n,n); _tri(mid,tip,r,col*1.06,n,n,n)

# мембрана крыла: веер треугольников от корня по точкам кромки
func fan(root:Vector3,edge:Array,col:Color)->void:
	for i in range(edge.size()-1):
		var a:Vector3=edge[i]; var b:Vector3=edge[i+1]
		var n:Vector3=(a-root).cross(b-root).normalized()
		if n.length()<.1:n=Vector3.UP
		_tri(root,a,b,col*(.9+.1*float(i%2)),n,n,n)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color)->void:
	var n:Vector3=(b-a).cross(d-a).normalized()
	_tri(a,b,c,col,n,n,n); _tri(a,c,d,col,n,n,n)

func commit(material:Material=null)->MeshInstance3D:
	var mi:=MeshInstance3D.new()
	mi.mesh=st.commit()
	mi.material_override=material if material!=null else mat()
	return mi
