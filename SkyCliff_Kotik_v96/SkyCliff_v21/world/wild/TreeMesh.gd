extends RefCounted
# Деревья строятся кодом: изогнутый ствол с корнями, ветви и тысячи листьев на картах.
static func bark()->StandardMaterial3D:
 var n:=FastNoiseLite.new(); n.frequency=.04; n.fractal_octaves=4
 var img:=Image.create(256,256,false,Image.FORMAT_RGB8)
 for y in 256:
  for x in 256:
   var r:=absf(n.get_noise_2d(x*3.0,y*.45))
   img.set_pixel(x,y,Color("241d18").lerp(Color("57483a"),clampf(r*2.6+n.get_noise_2d(x*8,y*8)*.15,0,1)))
 img.generate_mipmaps()
 var m:=StandardMaterial3D.new(); m.albedo_texture=ImageTexture.create_from_image(img); m.roughness=.95
 return m

static func foliage()->StandardMaterial3D:
 var rng:=RandomNumberGenerator.new(); rng.seed=7
 var img:=Image.create(256,256,false,Image.FORMAT_RGBA8); img.fill(Color(.16,.3,.1,0))
 for i in 150:
  var c:=Vector2(128,128)+Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*104
  var a:=rng.randf()*TAU; var ax:=Vector2.from_angle(a); var ay:=ax.orthogonal()
  var col:=Color("2f5629").lerp(Color("4f7835"),rng.randf())
  for y in range(-20,21):
   for x in range(-20,21):
    var p:=Vector2(x,y); var u:=p.dot(ax)/19.0; var v:=p.dot(ay)/8.0
    if absf(u)<1 and absf(v)<(1-u*u):
     var q:=Vector2i(c+p)
     if q.x>=0 and q.y>=0 and q.x<256 and q.y<256:img.set_pixelv(q,col.lightened(.18) if absf(v)<.08 else col)
 img.generate_mipmaps()
 var m:=StandardMaterial3D.new(); m.albedo_texture=ImageTexture.create_from_image(img)
 m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold=.4
 m.cull_mode=BaseMaterial3D.CULL_DISABLED; m.roughness=1.0; m.albedo_color=Color(.80,.90,.78)
 m.backlight_enabled=true; m.backlight=Color(.22,.34,.12)
 return m

static func tube(st:SurfaceTool,pts:Array,radii:Array,sides:int=10,rough:float=.12):
 var rings:=[]
 for i in pts.size():
  var d:Vector3=(pts[mini(i+1,pts.size()-1)]-pts[maxi(i-1,0)]).normalized()
  var s:=d.cross(Vector3.FORWARD if absf(d.z)<.9 else Vector3.RIGHT).normalized(); var t:=d.cross(s)
  var ring:=[]
  for k in sides+1:
   var a:float=TAU*(k%sides)/sides
   var r:float=radii[i]*(1.0+rough*sin(a*5+i*.7)+rough*.6*sin(a*9-i))
   var nrm:=(s*cos(a)+t*sin(a)).normalized()
   ring.append([pts[i]+nrm*r,nrm,Vector2(float(k)/sides*2.0,pts[i].y*.35+i*.1)])
  rings.append(ring)
 for i in pts.size()-1:
  for k in sides:
   for v in [rings[i][k],rings[i+1][k],rings[i+1][k+1],rings[i][k],rings[i+1][k+1],rings[i][k+1]]:
    st.set_normal(v[1]); st.set_uv(v[2]); st.add_vertex(v[0])

static func cluster(st:SurfaceTool,rng:RandomNumberGenerator,c:Vector3,r:float,n:int):
 for i in n:
  var dir:=Vector3(rng.randf_range(-1,1),rng.randf_range(-.6,.8),rng.randf_range(-1,1)).normalized()
  var p:=c+dir*r*rng.randf_range(.25,1.0)
  var b:=Basis.from_euler(Vector3(rng.randf_range(-.8,.8),rng.randf()*TAU,rng.randf_range(-.8,.8)))
  var h:=r*rng.randf_range(.45,.7)
  var q:=[[Vector3(-h,0,-h),Vector2(0,0)],[Vector3(h,0,-h),Vector2(1,0)],[Vector3(h,0,h),Vector2(1,1)],[Vector3(-h,0,h),Vector2(0,1)]]
  for j in [0,1,2,0,2,3]:
   st.set_normal((dir+Vector3.UP).normalized()); st.set_uv(q[j][1]); st.add_vertex(p+b*q[j][0])

static func make(seed:int,height:float,bark_m:Material,leaf_m:Material,clumps:int=44)->ArrayMesh:
 var rng:=RandomNumberGenerator.new(); rng.seed=seed
 var wood:=SurfaceTool.new(); wood.begin(Mesh.PRIMITIVE_TRIANGLES)
 var leaf:=SurfaceTool.new(); leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
 var base_r:=height*.035
 var pts:=[]; var radii:=[]
 for i in 10:
  var u:=i/9.0
  pts.append(Vector3(sin(u*3+seed)*.35*u,height*u*.92,cos(u*2.3+seed)*.3*u))
  radii.append(base_r*(1.0-.72*u)+base_r*.8*pow(1.0-u,8))
 tube(wood,pts,radii,14)
 for i in 6: # корни
  var d:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6+rng.randf())
  tube(wood,[Vector3(0,base_r*2.2,0),d*base_r*1.7+Vector3.UP*base_r*.5,d*base_r*3.4-Vector3.UP*.15],[base_r*.55,base_r*.35,.04],8)
 for i in clumps:
  var u:=rng.randf_range(.55,1.0)
  var from:Vector3=pts[int(u*9)]
  var d:=Vector3.RIGHT.rotated(Vector3.UP,i*2.4+rng.randf())
  var reach:=rng.randf_range(2.2,8.0)*(1.3-u*.6)
  var end:=from+d*reach+Vector3.UP*rng.randf_range(.4,2.4)
  tube(wood,[from,from.lerp(end,.5)+Vector3.UP*.5,end],[base_r*.3,base_r*.17,.04],7,.05)
  cluster(leaf,rng,end,rng.randf_range(1.6,2.5),24)
 cluster(leaf,rng,pts[9]+Vector3.UP,2.6,45)
 var mesh:ArrayMesh=wood.commit()
 leaf.commit(mesh)
 mesh.surface_set_material(0,bark_m); mesh.surface_set_material(1,leaf_m)
 return mesh
