extends Node3D
# Горный лес (v64; v74 — по мотивам mountain_forest_scene_2, v75 — буквально
# по scene_2: те же формулы terrainMath, mulberry32-расстановка
# MountainForestEngine, билдеры forestBuilders и процедурные текстуры
# textures.ts, перегенерированные в assets/forest тестом
# tests/GenScene2Textures.py). Чужой код не запускался — только чтение.
# Свои добавки поверх scene_2: ущелье водопадов (v71), запечённые дубы
# (v72), её папоротник, враги/коллизии.
const TreeMesh=preload("res://world/wild/TreeMesh.gd")
const AncientOak=preload("res://world/forest/AncientOak.gd")
const ARCH_Z:=-17.5
const FORK_Z:=2.0
const GRAVEYARD_X:=-38.0
const GRAVEYARD_Z:=-7.0
const GRAVEYARD_RADIUS:=15.6
const GLADE_X:=38.0
const GLADE_Z:=-1.5
# v79: расширение по референсам Light No Fire (Hello Games): осенняя
# долина с маяком, бирюзовое озеро, золотая степь, каменный шар,
# снежные пики-гиганты, плотное внешнее кольцо леса. Ядро scene_2 не тронуто.
const AUTUMN_X:=80.0
const AUTUMN_Z:=20.0
const LAKE_X:=-42.0
const LAKE_Z:=54.0
const PLAIN_X:=16.0
const PLAIN_Z:=78.0
const ORB_X:=-74.0
const ORB_Z:=-46.0
# v80: по её шести кадрам Light No Fire ближе — красная долина и шар на
# горизонте, синяя трава полосами, деревня домиков, руины высоких арок
# на золотой земле, горы в облачных поясах. Ядро scene_2 не тронуто.
const VILLAGE_X:=54.0
const VILLAGE_Z:=52.0
const RUINS_X:=-52.0
const RUINS_Z:=-72.0
var mist_puffs:Array=[]
const WATER_Y:=0.08
var hero
var foes:Array=[]
var potions:Array=[]
var built:=false
var fern_mat:ShaderMaterial
var mote_mm
var mote_halo_mm:MultiMeshInstance3D
var points:Array=[]
var elapsed:=0.0

# ---------- рельеф: формулы terrainMath ----------
# mulberry32 из terrainMath: тот же поток случайных чисел, что в scene_2,
# поэтому расстановка деревьев/камней/травы совпадает по сидам.
class Mulberry:
 var a:int
 func _init(seed:int)->void:a=seed&0xFFFFFFFF
 func next()->float:
  a=(a+0x6D2B79F5)&0xFFFFFFFF
  var t:int=((a^(a>>15))*(1|a))&0xFFFFFFFF
  t=(((t+(((t^(t>>7))*(61|t))&0xFFFFFFFF))&0xFFFFFFFF)^t)&0xFFFFFFFF
  return float((t^(t>>14))&0xFFFFFFFF)/4294967296.0
var world_rng:Mulberry # общий поток Engine: деревья->кусты->камни->галька->папоротник->трава
func _hash2(ix:int,iz:int)->float:
 var n:=sin(float(ix)*127.1+float(iz)*311.7)*43758.5453123
 return n-floor(n)
func _noise2(x:float,z:float)->float:
 var ix:=floori(x); var iz:=floori(z)
 var fx:=x-ix; var fz:=z-iz
 var ux:=fx*fx*(3.0-2.0*fx); var uz:=fz*fz*(3.0-2.0*fz)
 var a:=_hash2(ix,iz); var b:=_hash2(ix+1,iz)
 var c:=_hash2(ix,iz+1); var d:=_hash2(ix+1,iz+1)
 return a+(b-a)*ux+(c-a)*uz+(a-b-c+d)*ux*uz
func _fbm(x:float,z:float,octaves:int=5)->float:
 var value:=0.0; var amp:=0.5; var freq:=1.0; var norm:=0.0
 for i in octaves:
  value+=amp*_noise2(x*freq,z*freq); norm+=amp; freq*=2.03; amp*=0.5
 return value/norm
func _ridged(x:float,z:float,octaves:int=4)->float:
 var value:=0.0; var amp:=0.55; var freq:=1.0; var norm:=0.0
 for i in octaves:
  var n:=1.0-absf(_noise2(x*freq,z*freq)*2.0-1.0)
  value+=amp*n*n; norm+=amp; freq*=2.11; amp*=0.5
 return value/norm
func path_x(z:float)->float:
 return sin(z*0.068+0.35)*3.1+sin(z*0.14-0.8)*0.9
func _dist_curve(px:float,pz:float,x0:float,z0:float,cx:float,cz:float,x1:float,z1:float)->float:
 var best:=999.0
 for i in 17:
  var t:=float(i)/16.0; var mt:=1.0-t
  var sx:=mt*mt*x0+2.0*mt*t*cx+t*t*x1
  var sz:=mt*mt*z0+2.0*mt*t*cz+t*t*z1
  best=minf(best,Vector2(px-sx,pz-sz).length())
 return best
func fork_x()->float:return path_x(FORK_Z)
func west_fork_mask(x:float,z:float)->float:
 if x>fork_x()+3.0 or x<GRAVEYARD_X+11.0 or z>12.0 or z<-22.0:return 0.0 # scene_2: GRAVEYARD_X+11
 var d:=_dist_curve(x,z,fork_x(),FORK_Z,-13.5,-1.8,GRAVEYARD_X+GRAVEYARD_RADIUS-0.5,GRAVEYARD_Z)
 var wobble:=(_fbm(x*0.22+5.4,z*0.22-2.9,3)-0.5)*1.1
 return 1.0-smoothstep(1.25,2.75,d+wobble*0.5)
func east_fork_mask(x:float,z:float)->float:
 if x<fork_x()-3.0 or x>GLADE_X+4.0 or z>12.0 or z<-18.0:return 0.0
 var d:=_dist_curve(x,z,fork_x(),FORK_Z,17.5,3.0,GLADE_X-9.5,GLADE_Z+0.5)
 var wobble:=(_fbm(x*0.22-3.1,z*0.22+6.4,3)-0.5)*1.1
 return 1.0-smoothstep(1.25,2.75,d+wobble*0.5)
func path_mask(x:float,z:float)->float:
 var wobble:=(_fbm(x*0.22+9.2,z*0.22-4.7,3)-0.5)*1.35
 var dist:=absf(x-path_x(z)+wobble*0.55)
 var width:=2.05+smoothstep(-36.0,32.0,z)*0.65
 var main:=(1.0-smoothstep(width*0.45,width*1.28,dist))*smoothstep(-98.0,-62.0,z)
 return maxf(main,maxf(west_fork_mask(x,z),east_fork_mask(x,z)))
func stream_x(z:float)->float:
 return path_x(z)-8.2-sin(z*0.11+1.2)*2.4
func stream_mask(x:float,z:float)->float:
 if z<-62.0 or z>48.0:return 0.0
 var d:=absf(x-stream_x(z))
 var pond:=exp(-pow((z-8.5)/6.2,2.0))*2.1
 var width:=2.05+pond+sin(z*0.23)*0.35
 # v71: русло продлено на север к водопаду ущелья (z~-37)
 var zfade:=smoothstep(-62.0,-40.0,z)*(1.0-smoothstep(32.0,48.0,z))
 return (1.0-smoothstep(width*0.35,width*1.15,d))*zfade
func graveyard_mask(x:float,z:float)->float:
 return 1.0-smoothstep(GRAVEYARD_RADIUS+1.2,GRAVEYARD_RADIUS+18.0,Vector2(x-GRAVEYARD_X,z-GRAVEYARD_Z).length())
func glade_mask(x:float,z:float)->float:
 return 1.0-smoothstep(13.5,32.0,Vector2((x-GLADE_X)*0.92,z-GLADE_Z).length())
func autumn_mask(x:float,z:float)->float:
 return 1.0-smoothstep(17.0,40.0,Vector2((x-AUTUMN_X)*0.9,z-AUTUMN_Z).length())
func lake_mask(x:float,z:float)->float:
 return 1.0-smoothstep(11.0,27.0,Vector2((x-LAKE_X)*0.82,z-LAKE_Z).length())
func plain_mask(x:float,z:float)->float:
 return 1.0-smoothstep(16.0,38.0,Vector2((x-PLAIN_X)*0.9,z-PLAIN_Z).length())
func orb_mask(x:float,z:float)->float:
 return 1.0-smoothstep(9.0,24.0,Vector2(x-ORB_X,z-ORB_Z).length())
func village_mask(x:float,z:float)->float:
 return 1.0-smoothstep(14.0,34.0,Vector2((x-VILLAGE_X)*0.9,z-VILLAGE_Z).length())
func ruins_mask(x:float,z:float)->float:
 return 1.0-smoothstep(12.0,30.0,Vector2(x-RUINS_X,z-RUINS_Z).length())
func arch_x()->float:return path_x(ARCH_Z)
func ground_h(x:float,z:float)->float:
 var dxp:=absf(x-path_x(z))
 var macro:=(_fbm(x*0.02+3.1,z*0.02+7.4,4)-0.46)*3.8
 var detail:=(_fbm(x*0.095-5.2,z*0.095+2.8,3)-0.5)*0.62
 var slope:=smoothstep(38.0,-68.0,z)*2.8-smoothstep(18.0,60.0,z)*0.4
 var g_soft:=1.0-smoothstep(GRAVEYARD_RADIUS+2.0,GRAVEYARD_RADIUS+28.0,Vector2(x-GRAVEYARD_X,z-GRAVEYARD_Z).length())
 var f_soft:=1.0-smoothstep(14.0,42.0,Vector2((x-GLADE_X)*0.9,z-GLADE_Z).length())
 var clear:=maxf(g_soft,f_soft)
 var side:=pow(smoothstep(6.0,52.0,dxp),1.48)*5.8*(1.0-clear*0.94)
 var r:=sqrt(pow(x*0.88,2.0)+pow((z+8.0)*0.88,2.0))
 var ring:=smoothstep(78.0,162.0,r)
 var ridge:=_ridged(x*0.018+11.7,z*0.018-6.3,4)
 var peaks:=pow(ring,1.28)*(18.0+ridge*36.0)
 var saddle:=smoothstep(-22.0,-96.0,z)*(1.0-smoothstep(4.0,32.0,absf(x-(path_x(z)+1.5))))*0.72
 peaks*=1.0-saddle
 var far:=smoothstep(-108.0,-168.0,z)*(18.0+ridge*28.0)
 var h:=slope+macro+detail+side+peaks+far
 var pm:=path_mask(x,z)
 var flat:=slope+detail*0.14+macro*0.16
 h=h*(1.0-pm*0.84)+flat*(pm*0.84)
 var gm:=graveyard_mask(x,z)
 if gm>0.001:h=h*(1.0-gm*0.92)+(1.9+detail*0.12)*(gm*0.92)
 var fm:=glade_mask(x,z)
 if fm>0.001:h=h*(1.0-fm*0.86)+(1.75+detail*0.24)*(fm*0.86)
 var ad:=Vector2(x-arch_x(),z-ARCH_Z).length()
 if ad<5.2:
  var ab:=1.0-smoothstep(1.8,5.2,ad)
  var abase:=smoothstep(38.0,-68.0,ARCH_Z)*2.8+0.06
  h=h*(1.0-ab*0.74)+abase*(ab*0.74)
 # v79: площадки новых зон — плавные, проходимые, без плоских столов
 var am:=autumn_mask(x,z)
 if am>0.001:h=h*(1.0-am*0.82)+(4.6+detail*0.5+macro*0.3)*(am*0.82)
 var lm:=lake_mask(x,z)
 if lm>0.001:h=h*(1.0-lm*0.94)+(0.05+detail*0.10)*(lm*0.94)
 var plm:=plain_mask(x,z)
 if plm>0.001:h=h*(1.0-plm*0.80)+(1.15+detail*0.45+macro*0.25)*(plm*0.80)
 var om:=orb_mask(x,z)
 if om>0.001:h=h*(1.0-om*0.55)+(7.5+detail*0.3)*(om*0.55)
 var vm:=village_mask(x,z)
 if vm>0.001:h=h*(1.0-vm*0.88)+(2.35+detail*0.35+macro*0.2)*(vm*0.88)
 var rm:=ruins_mask(x,z)
 if rm>0.001:h=h*(1.0-rm*0.82)+(7.0+detail*0.4)*(rm*0.82)
 var sm:=stream_mask(x,z)
 if sm>0.001:
  var bed:=-0.45+(_noise2(x*0.9,z*0.9)-0.5)*0.14
  h=h*(1.0-sm)+bed*sm
 return h
func ground(x:float,z:float)->Vector3:return Vector3(x,ground_h(x,z),z)
# Точная высота ВИДИМОГО меша террейна (v71): сетка 380/236 м как в scene_2,
# треугольники (a,a+1,a+segs+2) и (a,a+segs+2,a+segs+1) из _terrain().
# ground_h() — аналитическая формула: между узлами сетки она уходит
# под меш (детальный шум, склоны, русло), и предметы, поставленные по
# ней, проваливались под землю. Предметы ставим только по surface_h.
const TERRAIN_SIZE:=380.0
const TERRAIN_SEGS:=236 # buildMountainTerrain: size 380, segs 236
func surface_h(x:float,z:float)->float:
 var step:=TERRAIN_SIZE/TERRAIN_SEGS
 var gx:=clampf((x+TERRAIN_SIZE*0.5)/step,0.0,float(TERRAIN_SEGS)-0.001)
 var gz:=clampf((z+TERRAIN_SIZE*0.5)/step,0.0,float(TERRAIN_SEGS)-0.001)
 var i:=int(gx); var j:=int(gz)
 var u:=gx-float(i); var v:=gz-float(j)
 var x0:=-TERRAIN_SIZE*0.5+float(i)*step
 var z0:=-TERRAIN_SIZE*0.5+float(j)*step
 var h00:=ground_h(x0,z0); var h10:=ground_h(x0+step,z0)
 var h01:=ground_h(x0,z0+step); var h11:=ground_h(x0+step,z0+step)
 if v<=u:return h00+u*(h10-h00)+v*(h11-h10)
 return h00+u*(h11-h01)+v*(h01-h00)
func surface_normal(x:float,z:float)->Vector3:
 var e:=0.35
 var dx:=surface_h(x+e,z)-surface_h(x-e,z)
 var dz:=surface_h(x,z+e)-surface_h(x,z-e)
 return Vector3(-dx,2.0*e,-dz).normalized()

# ---------- материалы ----------
func _mat(col:String,rough:float=0.95)->StandardMaterial3D:
 var m:=StandardMaterial3D.new(); m.albedo_color=Color(col); m.roughness=rough; return m
func _stone_mat()->StandardMaterial3D:
 return AncientOak.stone_material() # v66: камень с её карты

func _multimesh(mesh:Mesh,list:Array,shadow:bool,mat:Material=null,colors:Array=[])->MultiMeshInstance3D:
 if list.is_empty():return null
 var mm:=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D
 if not colors.is_empty():mm.use_colors=true
 mm.mesh=mesh; mm.instance_count=list.size()
 for i in list.size():
  mm.set_instance_transform(i,list[i])
  if not colors.is_empty():mm.set_instance_color(i,colors[i])
 var mi:=MultiMeshInstance3D.new(); mi.multimesh=mm
 if mat:mi.material_override=mat
 if not shadow:mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mi.extra_cull_margin=60.0
 add_child(mi)
 return mi

# ---------- террейн ----------
func _terrain()->void:
 var size:=TERRAIN_SIZE; var segs:=TERRAIN_SEGS; var step:=size/segs
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var heights:=[]
 for j in segs+1:
  var row:=[]
  for i in segs+1:
   var x:=-size*0.5+i*step; var z:=-size*0.5+j*step
   row.append(ground_h(x,z))
  heights.append(row)
 # цвета вершин buildMountainTerrain дословно
 var c_dirt:=Color("705134"); var c_wet:=Color("473422")
 var c_moss:=Color("2f4f20"); var c_bright:=Color("466626")
 var c_loam:=Color("222e18"); var c_rock:=Color("444b45")
 var c_peak:=Color("5c6f6d"); var c_bed:=Color("252e27")
 for j in segs+1:
  for i in segs+1:
   var x:=-size*0.5+i*step; var z:=-size*0.5+j*step; var y:float=heights[j][i]
   var hx:float=heights[j][mini(i+1,segs)]-heights[j][maxi(i-1,0)]
   var hz:float=heights[mini(j+1,segs)][i]-heights[maxi(j-1,0)][i]
   var ny:=1.0/sqrt(1.0+pow(hx/(2.0*step),2.0)+pow(hz/(2.0*step),2.0))
   var patch:=_fbm(x*0.14+4.1,z*0.14-3.3,4)
   var col:=c_loam.lerp(c_moss,smoothstep(0.28,0.78,patch))
   col=col.lerp(c_bright,smoothstep(0.62,0.92,patch)*0.48)
   col=col.lerp(Color("273124"),graveyard_mask(x,z)*0.85) # cGrave
   col=col.lerp(Color("5a7a2e"),glade_mask(x,z)*0.85) # солнечная полянка
   var pm:=path_mask(x,z)
   col=col.lerp(c_dirt.lerp(c_wet,smoothstep(0.45,0.85,patch)*0.45),pm*0.92)
   col=col.lerp(c_rock,smoothstep(0.84,0.56,ny)*0.92)
   col=col.lerp(c_peak,smoothstep(12.5,34.0,y)*0.65)
   # v79 Light No Fire: сине-зелёная трава осенней долины, песок у озера,
   # золотая степь, снег на настоящих пиках
   # v80: земля красной долины красновато-коричневая, как на её кадре,
   # деревня — жёлто-зелёная, руины — сухая золотая
   col=col.lerp(Color("5d3423"),autumn_mask(x,z)*0.66)
   col=col.lerp(Color("2e5d4c"),autumn_mask(x,z)*0.28)
   col=col.lerp(Color("8a6f3c"),plain_mask(x,z)*0.66)
   col=col.lerp(Color("6d7a2e"),village_mask(x,z)*0.62)
   col=col.lerp(Color("96762f"),ruins_mask(x,z)*0.78)
   var ld:=Vector2((x-LAKE_X)*0.82,z-LAKE_Z).length()
   col=col.lerp(Color("c2a878"),(1.0-smoothstep(10.5,15.5,ld))*0.85)
   col=col.lerp(Color("dfe9ec"),smoothstep(25.0,42.0,y)*(0.35+0.65*smoothstep(0.55,0.85,ny))*0.9)
   # тропы к новым зонам: полянка->осенняя долина, юг->озеро и степь
   var tp1:=1.0-smoothstep(1.1,2.6,_dist_curve(x,z,GLADE_X+9.0,GLADE_Z+2.0,62.0,16.0,AUTUMN_X-8.0,AUTUMN_Z))
   var tp2:=1.0-smoothstep(1.1,2.6,_dist_curve(x,z,path_x(38.0),38.0,-16.0,50.0,LAKE_X+10.0,LAKE_Z))
   var tp3:=1.0-smoothstep(1.1,2.6,_dist_curve(x,z,path_x(44.0),44.0,10.0,62.0,PLAIN_X,PLAIN_Z-8.0))
   var tp4:=1.0-smoothstep(1.1,2.6,_dist_curve(x,z,PLAIN_X+10.0,PLAIN_Z-6.0,40.0,62.0,VILLAGE_X-6.0,VILLAGE_Z+4.0))
   var tp5:=1.0-smoothstep(1.1,2.6,_dist_curve(x,z,GRAVEYARD_X-8.0,GRAVEYARD_Z-10.0,-56.0,-42.0,RUINS_X+4.0,RUINS_Z+8.0))
   var tp6:=1.0-smoothstep(1.1,2.6,_dist_curve(x,z,VILLAGE_X+8.0,VILLAGE_Z-8.0,74.0,38.0,AUTUMN_X-4.0,AUTUMN_Z+10.0))
   col=col.lerp(c_dirt,maxf(maxf(tp1,tp2),maxf(maxf(tp3,tp4),maxf(tp5,tp6)))*0.85)
   if z>-62.0 and z<48.0:
    var ins:=1.0-smoothstep(1.0,2.5,absf(x-stream_x(z)))
    col=col.lerp(c_bed,ins*0.85)
   var above:=y-WATER_Y # влажная полоса у воды, как в scene_2
   if above>-0.15 and above<0.34 and x<2.0 and z>-58.0 and z<44.0:
    var wet:=1.0-smoothstep(0.0,0.34,maxf(0.0,above))
    col=col*(1.0-wet*0.36)
   var micro:=0.86+_fbm(x*0.45,z*0.45,2)*0.28
   st.set_color(Color(col.r*micro,col.g*micro,col.b*micro))
   st.set_uv(Vector2(x+size*0.5,z+size*0.5)/size*28.0) # repeat 28
   st.add_vertex(Vector3(x,y,z))
 for j in segs:
  for i in segs:
   var a:=j*(segs+1)+i
   for k in [a,a+1,a+segs+2,a,a+segs+2,a+segs+1]:st.add_index(k)
 st.generate_normals()
 st.generate_tangents()
 var mesh:=st.commit()
 # материал buildMountainTerrain: terrain PBR repeat 28, normalScale 0.72,
 # roughness 0.96, metalness 0.02, vertexColors
 var mat:=StandardMaterial3D.new()
 mat.albedo_texture=preload("res://assets/forest/terrain.webp")
 mat.normal_enabled=true
 mat.normal_texture=preload("res://assets/forest/terrain_normal.webp")
 mat.normal_scale=0.72
 mat.roughness_texture=preload("res://assets/forest/terrain_roughness.webp")
 mat.roughness=0.96; mat.metallic=0.02
 mat.vertex_color_use_as_albedo=true
 mat.texture_repeat=true
 var mi:=MeshInstance3D.new(); mi.name="ForestTerrain"; mi.mesh=mesh
 mi.material_override=mat; mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(mi)
 var body:=StaticBody3D.new(); var cs:=CollisionShape3D.new()
 cs.shape=mesh.create_trimesh_shape(); body.add_child(cs); add_child(body)

# ---------- ручей: buildForestStream дословно ----------
func _stream()->void:
 # Плоскость 58x108 (76x128 сегментов) на уровне STREAM_WATER_LEVEL=0.08,
 # центр (-8.5,-6.5); глубина каждой вершины = 0.08-groundHeightAt, шейдер
 # отбрасывает всё, где глубина < -0.02. Цвета/волны/пена/блик — из scene_2.
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var segs_x:=76; var segs_z:=128
 for j in segs_z+1:
  for i in segs_x+1:
   var x:=-8.5-29.0+58.0*float(i)/float(segs_x)
   var z:=-6.5-54.0+108.0*float(j)/float(segs_z)
   st.set_color(Color(WATER_Y-ground_h(x,z),0,0)) # aDepth в COLOR.r
   st.set_uv(Vector2(float(i)/segs_x,float(j)/segs_z))
   st.add_vertex(Vector3(x,WATER_Y,z))
 for j in segs_z:
  for i in segs_x:
   var a0:=j*(segs_x+1)+i
   for idx in [a0,a0+1,a0+segs_x+2,a0,a0+segs_x+2,a0+segs_x+1]:st.add_index(idx)
 st.generate_normals()
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, fog_disabled, unshaded;
varying float v_depth; varying vec3 w;
float wave_height(vec2 p,float t){
 float h=0.0;
 vec2 d1=vec2(0.84,0.54); vec2 d2=vec2(-0.52,0.85);
 vec2 d3=vec2(0.31,-0.95); vec2 d4=vec2(-0.92,-0.39);
 h+=sin(dot(p,d1)*1.45+t*1.15+sin(dot(p,d2)*0.95)*0.85)*0.34;
 h+=sin(dot(p,d2)*2.18-t*0.92+cos(dot(p,d3)*1.25)*0.7)*0.26;
 h+=sin(dot(p,d3)*3.74+t*1.48)*0.14;
 h+=cos(dot(p,d4)*5.83-t*1.32)*0.08;
 return h;
}
void vertex(){
 v_depth=COLOR.r;
 float amp_mask=smoothstep(0.0,0.28,v_depth);
 float w1=sin(VERTEX.z*1.45+TIME*1.85+VERTEX.x*0.45)*0.018;
 float w2=cos(VERTEX.x*2.15-TIME*1.35+VERTEX.z*0.65)*0.012;
 VERTEX.y+=(w1+w2)*amp_mask;
 w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
 vec2 wp=w.xz;
 float eps=0.09;
 float hc=wave_height(wp,TIME);
 float hx=wave_height(wp+vec2(eps,0.0),TIME);
 float hz=wave_height(wp+vec2(0.0,eps),TIME);
 float shore_wobble=(sin(wp.x*2.1+TIME*0.5)*cos(wp.y*1.9-TIME*0.42))*0.04;
 float d=v_depth+shore_wobble;
 if(d<-0.02)discard;
 float edge_fade=smoothstep(-0.02,0.38,d);
 float ripple=mix(0.035,0.13,smoothstep(0.0,0.38,v_depth));
 vec3 n=normalize(vec3((hc-hx)*ripple/eps,1.0,(hc-hz)*ripple/eps));
 vec3 v=normalize(VIEW);
 vec3 l=normalize(vec3(26.0,30.0,-24.0));
 vec3 shallow=vec3(0.075,0.115,0.082);
 vec3 deep=vec3(0.015,0.052,0.054);
 vec3 col=mix(shallow,deep,smoothstep(0.04,0.48,v_depth));
 float fresnel=pow(1.0-max(0.0,dot(v,n)),3.0);
 col=mix(col,vec3(0.323,0.474,0.392)*0.62,fresnel*0.68); // uSkyColor #9ab7a8
 float shimmer=smoothstep(0.35,0.98,hc*0.45+0.5);
 col+=vec3(0.014,0.028,0.024)*shimmer*smoothstep(0.08,0.38,v_depth);
 float foam_band=smoothstep(0.02,0.12,d)*(1.0-smoothstep(0.14,0.36,d));
 float foam_noise=sin(wp.x*3.1+TIME*0.65+hc*2.2)*cos(wp.y*2.7-TIME*0.55);
 float foam=foam_band*smoothstep(0.28,0.85,foam_noise*0.5+0.5)*0.22;
 col=mix(col,vec3(0.54,0.64,0.56),foam);
 vec3 hv=normalize(l+v);
 float spec=pow(max(0.0,dot(n,hv)),72.0)*1.45+pow(max(0.0,dot(n,hv)),18.0)*0.20;
 col+=vec3(1.0,0.638,0.223)*spec*smoothstep(0.04,0.26,v_depth); // uSunColor #ffd182
 ALBEDO=col;
 ALPHA=clamp(edge_fade*edge_fade*(0.28+0.58*smoothstep(0.0,0.55,d)+foam*0.25),0.0,0.9);
}"""
 var mat:=ShaderMaterial.new(); mat.shader=sh
 mat.render_priority=1
 var mi:=MeshInstance3D.new(); mi.name="Stream"; mi.mesh=st.commit()
 mi.material_override=mat; mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mi.extra_cull_margin=80.0
 add_child(mi)

# ---------- арка ----------
func _block(parent:Node,pos:Vector3,size:Vector3,mat:Material,rot_z:float=0.0,collide:bool=false)->void:
 var mi:=MeshInstance3D.new(); var bm:=BoxMesh.new(); bm.size=size; mi.mesh=bm
 mi.material_override=mat; mi.position=pos; mi.rotation.z=rot_z
 parent.add_child(mi)
 if collide:
  var body:=StaticBody3D.new(); body.position=pos; body.rotation.z=rot_z
  var cs:=CollisionShape3D.new(); var bs:=BoxShape3D.new(); bs.size=size
  cs.shape=bs; body.add_child(cs); parent.add_child(body)
func _arch()->void:
 var g:=Node3D.new(); g.name="StoneArchway"
 g.position=Vector3(arch_x(),ground_h(arch_x(),ARCH_Z)-0.18,ARCH_Z)
 g.rotation.y=0.08; add_child(g)
 var stone:=_stone_mat()
 var rng:=RandomNumberGenerator.new(); rng.seed=7731
 var span:=4.7; var pillar_h:=2.95; var arch_r:=span*0.5
 for side in [-1.0,1.0]:
  var px:float=side*arch_r
  for i in 6:
   var bw:=1.55 if i==0 else 1.24-i*0.03
   var bh:=0.56 if i==0 else 0.48
   var bd:=1.58 if i==0 else 1.32-i*0.03
   _block(g,Vector3(px+(rng.randf()-0.5)*0.05,i*0.48+0.24,(rng.randf()-0.5)*0.05),
    Vector3(bw,bh,bd),stone,0.0,true)
  _block(g,Vector3(px,pillar_h-0.04,0),Vector3(1.44,0.28,1.48),stone,0.0,true)
  for r in 3: # обломки у пилонов, buildStoneArchway
   var rub:=MeshInstance3D.new(); rub.mesh=_rock_mesh(440+r*31+int(side)*13,1)
   rub.material_override=stone
   var rs:=0.36+rng.randf()*0.42
   rub.scale=Vector3(rs*1.2,rs*0.72,rs)
   rub.position=Vector3(px+side*(1.02+rng.randf()*0.95),0.14,(rng.randf()-0.5)*1.4)
   rub.rotation=Vector3(rng.randf()*0.22,rng.randf()*PI,rng.randf()*0.22)
   g.add_child(rub)
 for i in 13:
  var t:=float(i)/12.0; var ang:=PI*(1.0-t); var key:=i==6
  _block(g,Vector3(cos(ang)*arch_r,pillar_h+sin(ang)*arch_r*0.9,(rng.randf()-0.5)*0.05),
   Vector3(0.76 if key else 0.62,0.98 if key else 0.78,1.38 if key else 1.22),
   stone,ang-PI*0.5,i<2 or i>10)
 var rune_mat:=StandardMaterial3D.new()
 rune_mat.albedo_color=Color("9ee8e4"); rune_mat.emission_enabled=true
 rune_mat.emission=Color("4ccac4"); rune_mat.emission_energy_multiplier=0.35 # scene_2
 rune_mat.roughness=0.35
 var rune:=MeshInstance3D.new(); var tm:=TorusMesh.new()
 tm.inner_radius=0.118; tm.outer_radius=0.162; tm.rings=24; tm.ring_segments=8
 rune.mesh=tm; rune.material_override=rune_mat
 rune.position=Vector3(0,pillar_h+arch_r*0.9,0.69); g.add_child(rune)
 # лианы с плеч арки: тонкие трубки + листочки-карточки
 var vine_mat:=_mat("2c4423",0.92)
 var leaf_mat:=TreeMesh.foliage()
 for v in 5:
  var ang:=0.4+float(v)/4.0*(PI-0.8)
  var top:=Vector3(cos(ang)*(arch_r+0.08),pillar_h+sin(ang)*arch_r*0.9+0.25,0.65)
  var drop:=1.2+rng.randf()*1.55
  var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
  var pts:Array=[]; var radii:Array=[]
  for k in 6:
   var u:=float(k)/5.0
   pts.append(top+Vector3(sin(u*5.0+v)*0.12,-drop*u,cos(u*4.0+v)*0.08))
   radii.append(0.022*(1.0-u*0.5))
  TreeMesh.tube(st,pts,radii,6,0.05)
  var mi:=MeshInstance3D.new(); mi.mesh=st.commit(); mi.material_override=vine_mat
  mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(mi)
  var lst:=SurfaceTool.new(); lst.begin(Mesh.PRIMITIVE_TRIANGLES)
  for k in 7:
   var u:=0.15+0.8*float(k)/6.0
   TreeMesh.cluster(lst,rng,top+Vector3(sin(u*5.0+v)*0.12,-drop*u,0.05),0.28,5)
  var lm:=MeshInstance3D.new(); lm.mesh=lst.commit(); lm.material_override=leaf_mat
  lm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(lm)


# v65: тёмный мох у основания — приземляет арку, камни и корни
func _moss_patches(spots:Array)->void:
 var sm:=SphereMesh.new(); sm.radius=0.5; sm.height=1.0
 sm.radial_segments=10; sm.rings=5
 var mat:=_mat("2a4420",1.0)
 var list:Array=[]; var cols:Array=[]
 var rng:=RandomNumberGenerator.new(); rng.seed=515
 for sp in spots:
  var pos:Vector3=sp[0]; var sc:float=sp[1]
  for k in 3:
   var a:=rng.randf()*TAU; var r:=sc*rng.randf_range(0.35,0.8)
   var px:=pos.x+cos(a)*r; var pz:=pos.z+sin(a)*r
   var s2:=sc*rng.randf_range(0.35,0.7)
   list.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(
    Vector3(s2,s2*0.22,s2*0.8)),Vector3(px,ground_h(px,pz)+0.03,pz)))
   var sh:=0.8+rng.randf()*0.45
   cols.append(Color(sh*0.85,sh,sh*0.8))
 var mm:=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D
 mm.use_colors=true; mm.mesh=sm; mm.instance_count=list.size()
 for i in list.size():
  mm.set_instance_transform(i,list[i]); mm.set_instance_color(i,cols[i])
 var mi:=MultiMeshInstance3D.new(); mi.multimesh=mm
 var m2:=mat.duplicate(); m2.vertex_color_use_as_albedo=true
 mi.material_override=m2
 mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mi.extra_cull_margin=30.0; add_child(mi)

# ---------- деревья: древние дубы с её карты (buildAncientTree) ----------
var tree_count:=0
var leaf_cluster_count:=0
# buildPineBoughGeo: 3 наклонные карточки 2.25x2.25 с провисом краёв
func _pine_bough_geo()->ArrayMesh:
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for card in [[0.0,0.0,0.14],[PI/3.0,0.08,-0.18],[PI*2.0/3.0,-0.06,0.22]]:
  var basis:=Basis.from_euler(Vector3(card[1],card[0],card[2]),EULER_ORDER_XYZ)
  var verts:Array=[]
  for iz in 3:
   for ix in 3:
    var fx:=float(ix)/2.0; var fz:=float(iz)/2.0
    var droop:=-pow(absf(fz-0.5)*2.0,1.8)*0.34-pow(absf(fx-0.5)*2.0,1.8)*0.26
    verts.append([basis*Vector3((fx-0.5)*2.25,droop,(fz-0.5)*2.25),Vector2(fx,fz)])
  for iz in 2:
   for ix in 2:
    var a0:=iz*3+ix
    for idx in [a0,a0+3,a0+1,a0+1,a0+3,a0+4]:
     st.set_normal(basis*Vector3.UP); st.set_uv(verts[idx][1]); st.add_vertex(verts[idx][0])
 return st.commit()
# buildTallPineTree: ствол 12.8-17.4 м, 9 ярусов, сид дерева задаёт всё
func _pine_tree(x:float,z:float,sc:float,seed:int,trunk_st:SurfaceTool,bough_xf:Array,bough_col:Array)->void:
 var rng:=Mulberry.new(seed)
 var base_y:=ground_h(x,z)
 var trunk_h:=(12.8+rng.next()*4.6)*sc
 var base_r:=(0.42+rng.next()*0.14)*sc
 var min_g:=base_y
 for k in 6:
  var a:=float(k)/6.0*TAU
  min_g=minf(min_g,ground_h(x+cos(a)*base_r*1.6,z+sin(a)*base_r*1.6))
 var sink:=base_y-min_g+0.45*sc
 var lean_x:=(rng.next()-0.5)*0.7*sc
 var lean_z:=(rng.next()-0.5)*0.7*sc
 var origin:=Vector3(x,base_y,z)
 var pts:Array=[origin+Vector3(0,-sink,0),origin+Vector3(lean_x*0.25,trunk_h*0.3,lean_z*0.25),
  origin+Vector3(lean_x*0.65,trunk_h*0.68,lean_z*0.65),origin+Vector3(lean_x,trunk_h,lean_z)]
 var radii:Array=[]
 for t in [0.0,0.3,0.68,1.0]:radii.append(base_r*(1.28*pow(1.0-t,3.0)+(1.0-t)*0.88+0.14))
 TreeMesh.tube(trunk_st,pts,radii,12,0.05)
 for r in 4:
  var ra:=float(r)/4.0*TAU+rng.next()*0.6
  var rx:=cos(ra)*base_r*2.5; var rz:=sin(ra)*base_r*2.5
  var gy:=ground_h(x+rx,z+rz)-base_y
  TreeMesh.tube(trunk_st,[origin+Vector3(cos(ra)*base_r*0.35,0.42*sc,sin(ra)*base_r*0.35),
   origin+Vector3(rx*0.55,gy*0.35+0.1*sc,rz*0.55),origin+Vector3(rx,gy-0.24,rz)],
   [base_r*0.42,base_r*0.42*0.58,base_r*0.42*0.16],7,0.04)
 var blue:=rng.next()>0.52
 for t in 9:
  var f:=float(t)/8.0
  var ty:=trunk_h*(0.28+f*0.68)
  var tier_x:=lean_x*(0.28+f*0.68); var tier_z:=lean_z*(0.28+f*0.68)
  var span:=(3.45-f*2.65)*sc
  var boughs:=3 if t>=7 else 4+(t%2)
  for b in boughs:
   var ba:=float(b)/float(boughs)*TAU+float(t)*0.72+(rng.next()-0.5)*0.35
   var droop:=(0.85-f*0.55)*sc
   if t<7:
    TreeMesh.tube(trunk_st,[origin+Vector3(tier_x,ty,tier_z),
     origin+Vector3(tier_x+cos(ba)*span*0.5,ty-droop*0.38,tier_z+sin(ba)*span*0.5),
     origin+Vector3(tier_x+cos(ba)*span,ty-droop*0.62,tier_z+sin(ba)*span)],
     [0.11*(1.0-f*0.45)*sc,0.11*(1.0-f*0.45)*0.64*sc,0.11*(1.0-f*0.45)*0.28*sc],5,0.04)
   var cs:=(1.38-f*0.56)*sc*(0.9+rng.next()*0.24)
   var rot:=Basis.from_euler(Vector3(sin(ba)*0.22,ba+rng.next()*0.5,-cos(ba)*0.22),EULER_ORDER_XYZ)
   bough_xf.append(Transform3D(rot.scaled(Vector3(cs*1.24,cs*0.84,cs*1.24)),
    Vector3(x+tier_x+cos(ba)*span*0.64,base_y+ty-droop*0.34,z+tier_z+sin(ba)*span*0.64)))
   var lift:=0.68+f*0.38+rng.next()*0.16
   bough_col.append(Color(0.42*lift,0.66*lift,0.5*lift) if blue else Color(0.46*lift,0.68*lift,0.38*lift))
 bough_xf.append(Transform3D(Basis(Vector3.UP,rng.next()*TAU).scaled(Vector3(0.68*sc,1.15*sc,0.68*sc)),
  Vector3(x+lean_x,base_y+trunk_h+0.4*sc,z+lean_z)))
 bough_col.append(Color(0.46,0.72,0.52) if blue else Color(0.52,0.78,0.42))
# buildGnarledDeadTree: ствол 6.8-9.4 м, 5 корявых ветвей с развилками
func _dead_tree(x:float,z:float,sc:float,seed:int,st:SurfaceTool)->void:
 var rng:=Mulberry.new(seed)
 var base_y:=ground_h(x,z)
 var trunk_h:=(6.8+rng.next()*2.6)*sc
 var base_r:=(0.48+rng.next()*0.16)*sc
 var min_g:=base_y
 for k in 6:
  var a:=float(k)/6.0*TAU
  min_g=minf(min_g,ground_h(x+cos(a)*base_r*1.6,z+sin(a)*base_r*1.6))
 var sink:=base_y-min_g+0.45*sc
 var bend_x:=(rng.next()-0.5)*1.8*sc
 var bend_z:=(rng.next()-0.5)*1.8*sc
 var origin:=Vector3(x,base_y,z)
 var radii:Array=[]
 for t in [0.0,0.35,0.72,1.0]:radii.append(base_r*(1.3*pow(1.0-t,3.0)+(1.0-t)*0.75+0.22))
 TreeMesh.tube(st,[origin+Vector3(0,-sink,0),origin+Vector3(bend_x*0.45,trunk_h*0.35,bend_z*0.45),
  origin+Vector3(bend_x*0.95,trunk_h*0.72,bend_z*0.8),origin+Vector3(bend_x*0.65,trunk_h,bend_z*1.05)],radii,11,0.12)
 for r in 5:
  var ra:=float(r)/5.0*TAU+rng.next()*0.5
  var rx:=cos(ra)*(2.0+rng.next()*0.8)*sc; var rz:=sin(ra)*(2.0+rng.next()*0.8)*sc
  var gy:=ground_h(x+rx,z+rz)-base_y
  TreeMesh.tube(st,[origin+Vector3(cos(ra)*base_r*0.35,0.65*sc,sin(ra)*base_r*0.35),
   origin+Vector3(rx*0.55,gy*0.35+0.25*sc,rz*0.55),origin+Vector3(rx,gy-0.22,rz)],
   [base_r*0.38,base_r*0.38*0.59,base_r*0.38*0.18],7,0.06)
 for b in 5:
  var ba:=float(b)/5.0*TAU+rng.next()*0.45
  var start_f:=0.52+rng.next()*0.42
  var o:=origin+Vector3(bend_x*start_f,trunk_h*start_f,bend_z*start_f)
  var len_:=(2.6+rng.next()*1.9)*sc
  var mid:=o+Vector3(cos(ba)*len_*0.5,len_*0.36,sin(ba)*len_*0.5)
  var tip_x:=cos(ba+(rng.next()-0.5)*0.45)*len_
  var tip_y:=len_*(0.58+rng.next()*0.25)
  var tip:=o+Vector3(tip_x,tip_y,sin(ba+(rng.next()-0.5)*0.45)*len_)
  TreeMesh.tube(st,[o,mid,tip],[0.17*sc,0.17*0.6*sc,0.17*0.2*sc],7,0.05)
  var sa:=ba+(0.65 if rng.next()>0.5 else -0.65)
  var s_tip:=mid+Vector3(cos(sa)*len_*0.55,len_*0.42,sin(sa)*len_*0.55)
  TreeMesh.tube(st,[mid,mid.lerp(s_tip,0.55)+Vector3(0,0.15*sc,0),s_tip],
   [0.08*sc,0.08*0.625*sc,0.08*0.25*sc],6,0.05)
func _trees()->void:
 var hero_trees:Array=[
  [path_x(8.5)-5.4,8.5,1.24,1.0],[path_x(7.0)+6.9,7.0,1.24,-1.0],
  [path_x(3.4)-8.8,3.4,1.34,1.0],[path_x(-0.5)+7.4,-0.5,1.32,-1.0],
  [path_x(-7.5)-7.1,-7.5,1.25,1.0],[path_x(-8.8)+6.8,-8.8,1.18,-1.0],
  [path_x(-14.5)-8.4,-14.5,1.22,1.0],[path_x(-15.5)+7.9,-15.5,1.26,-1.0],
  [arch_x()-8.6,ARCH_Z-7.5,1.35,1.0],[arch_x()+8.4,ARCH_Z-6.8,1.32,-1.0],
  [arch_x()-11.5,ARCH_Z-16.5,1.4,0.5],[arch_x()+10.5,ARCH_Z-17.5,1.36,-0.5]]
 var occupied:Array=[]
 var placements:Array=[]
 for i in hero_trees.size():
  var t:Array=hero_trees[i]
  placements.append([t[0],t[1],t[2],300+i*73,t[3]])
  occupied.append(Vector2(t[0],t[1]))
 # Engine: один mulberry32(202612) на всю расстановку, 176 деревьев
 world_rng=Mulberry.new(202612)
 var rng:=world_rng
 var pine_list:Array=[]; var dead_list:Array=[]
 var placed:=0; var attempts:=0
 while placed<176 and attempts<2600:
  attempts+=1
  var ang:=rng.next()*TAU
  var dist:=13.0+pow(rng.next(),0.72)*102.0
  var tx:=cos(ang)*dist+path_x(-8.0)*0.2
  var tz:=sin(ang)*dist-10.0
  if tz>60.0 or tz<-102.0:continue
  if path_mask(tx,tz)>0.08:continue
  if stream_mask(tx,tz)>0.1:continue
  var d_grave:=Vector2(tx-GRAVEYARD_X,tz-GRAVEYARD_Z).length()
  if d_grave<GRAVEYARD_RADIUS+3.2:continue
  if tx>GRAVEYARD_X+GRAVEYARD_RADIUS and tx<GRAVEYARD_X+GRAVEYARD_RADIUS+18.0 and absf(tz-GRAVEYARD_Z)<5.5:continue
  if glade_mask(tx,tz)>0.45:continue
  if Vector2(tx-VILLAGE_X,tz-VILLAGE_Z).length()<17.0:continue # v80 поляна деревни
  if Vector2(tx-RUINS_X,tz-RUINS_Z).length()<20.0:continue # v80 поляна руин
  if Vector2(tx-ORB_X,tz-ORB_Z).length()<16.0:continue # v80 шар виден
  if Vector2(tx-AUTUMN_X,tz-AUTUMN_Z).length()<25.0:continue # v80 красная долина без зелёных
  if tx>-17.5 and tx<0.5 and tz<-21.5 and tz>-42.5:continue # ущелье водопадов (не scene_2)
  if Vector2(tx-arch_x(),tz-ARCH_Z).length()<6.4:continue
  if tz>-14.0 and tz<20.0 and absf(tx-path_x(tz))<5.2:continue
  var hc:=ground_h(tx,tz)
  var slope:=maxf(maxf(absf(ground_h(tx+2.0,tz)-hc),absf(ground_h(tx-2.0,tz)-hc)),
   maxf(absf(ground_h(tx,tz+2.0)-hc),absf(ground_h(tx,tz-2.0)-hc)))
  if slope>1.55:continue
  var close:=false
  for o in occupied:
   if Vector2(tx,tz).distance_to(o)<5.0:close=true;break
  if close:continue
  occupied.append(Vector2(tx,tz))
  var d_glade:=Vector2(tx-GLADE_X,tz-GLADE_Z).length()
  var pick:=rng.next()
  var sc:=0.8+rng.next()*0.56
  var seed:=1200+placed*41
  if d_grave<34.0:
   if pick<0.24:dead_list.append([tx,tz,sc*0.95,seed])
   elif pick<0.68:pine_list.append([tx,tz,sc*1.05,seed])
   else:placements.append([tx,tz,sc,seed,0.35 if tx<GRAVEYARD_X else -0.35])
  elif d_glade<36.0:
   if pick<0.64:placements.append([tx,tz,sc*(0.94+rng.next()*0.14),seed,0.0])
   else:pine_list.append([tx,tz,sc,seed])
  else:
   if pick<0.44:pine_list.append([tx,tz,sc*(0.95+rng.next()*0.22),seed])
   elif pick<0.92:placements.append([tx,tz,sc,seed,0.3 if tx<path_x(tz) else -0.3])
   else:dead_list.append([tx,tz,sc*0.92,seed])
  placed+=1
 var leaf_xforms:Array=[]; var leaf_colors:Array=[]; var fungi:Array=[]
 var trunks:=StaticBody3D.new(); add_child(trunks)
 # v72: кора деревьев — 10 запечённых вариантов, каждый boolean union
 # ствола/корней/ветвей одним цельным мешем (Blender), инстансится
 # MultiMesh-ом с поворотом/масштабом; наклон варианта (+x) разворачиваем
 # к тропе, как раньше lean. Нет файла — старый процедурный путь.
 var baked_meta:Array=AncientOak.baked_tree_meta()
 var use_baked:bool=baked_meta.size()>0 and AncientOak.baked_mesh("tree0")!=null
 var variant_xforms:Dictionary={}
 if use_baked:
  var vrng:=RandomNumberGenerator.new(); vrng.seed=72072
  for pi in placements.size():
   var pl:Array=placements[pi]
   var variant:int=absi(int(pl[3]))%baked_meta.size()
   var lean_sign:float=signf(pl[4]) if pl[4]!=0.0 else 1.0
   var jitter:float=vrng.randf_range(-0.30,0.30) if pi<12 else vrng.randf_range(-1.0,1.0)
   var yaw:float=atan2(-lean_sign,0.0)+jitter # локальный +x наклона -> к тропе
   var sc:float=pl[2]
   var basis:=Basis(Vector3.UP,yaw).scaled(Vector3(sc,sc*vrng.randf_range(0.92,1.08),sc))
   var origin:=Vector3(pl[0],ground_h(pl[0],pl[1])-0.45*sc,pl[1])
   var xf:=Transform3D(basis,origin)
   if not variant_xforms.has(variant):variant_xforms[variant]=[]
   variant_xforms[variant].append(xf)
   var meta:Dictionary=baked_meta[variant]
   for leaf in meta.leaves:
    var lb:=Basis(Vector3(leaf[0],leaf[1],leaf[2]),Vector3(leaf[3],leaf[4],leaf[5]),Vector3(leaf[6],leaf[7],leaf[8]))
    leaf_xforms.append(xf*Transform3D(lb,Vector3(leaf[9],leaf[10],leaf[11])))
    leaf_colors.append(Color(leaf[12],leaf[13],leaf[14]))
   for fg in meta.fungi:
    var fb:=Basis(Vector3(fg[0],fg[1],fg[2]),Vector3(fg[3],fg[4],fg[5]),Vector3(fg[6],fg[7],fg[8]))
    fungi.append(xf*Transform3D(fb,Vector3(fg[9],fg[10],fg[11])))
   var cs:=CollisionShape3D.new(); var cy:=CylinderShape3D.new()
   cy.radius=0.72*sc; cy.height=7.0; cs.shape=cy
   cs.position=Vector3(pl[0],ground_h(pl[0],pl[1])+3.5,pl[1]); trunks.add_child(cs)
  var bark_mat:=AncientOak.bark_material_baked()
  var vine_mat:=AncientOak.vine_leaf_material()
  for variant in variant_xforms:
   _multimesh(AncientOak.baked_mesh("tree%d"%variant),variant_xforms[variant],true,bark_mat)
   var vine_mesh:ArrayMesh=AncientOak.baked_mesh("tree%d_vine"%variant)
   if vine_mesh!=null:
    var vmm:=_multimesh(vine_mesh,variant_xforms[variant],false,vine_mat)
    if vmm!=null:vmm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 else:
  var wood:=SurfaceTool.new(); wood.begin(Mesh.PRIMITIVE_TRIANGLES)
  var vine_leaves:=SurfaceTool.new(); vine_leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
  for pl in placements:
   AncientOak.ancient_tree(wood,vine_leaves,leaf_xforms,leaf_colors,fungi,
    pl[0],pl[1],pl[2],pl[3],pl[4],func(x:float,z:float)->float:return ground_h(x,z))
   var cs:=CollisionShape3D.new(); var cy:=CylinderShape3D.new()
   cy.radius=0.72*pl[2]; cy.height=7.0; cs.shape=cy
   cs.position=Vector3(pl[0],ground_h(pl[0],pl[1])+3.5,pl[1]); trunks.add_child(cs)
  wood.generate_tangents()
  var wood_mi:=MeshInstance3D.new(); wood_mi.name="AncientOaks"
  wood_mi.mesh=wood.commit(); wood_mi.material_override=AncientOak.bark_material()
  wood_mi.extra_cull_margin=60.0; add_child(wood_mi)
  var vine_mi:=MeshInstance3D.new(); vine_mi.name="OakVines"
  vine_mi.mesh=vine_leaves.commit(); vine_mi.material_override=AncientOak.vine_leaf_material()
  vine_mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  vine_mi.extra_cull_margin=60.0; add_child(vine_mi)
 # сосны и мёртвые деревья по билдерам scene_2, каждый со своим сидом
 var pine_st:=SurfaceTool.new(); pine_st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var bough_xf:Array=[]; var bough_col:Array=[]
 for pl in pine_list:
  _pine_tree(pl[0],pl[1],pl[2],pl[3],pine_st,bough_xf,bough_col)
  var pcs:=CollisionShape3D.new(); var pcy:=CylinderShape3D.new()
  pcy.radius=0.5*pl[2]; pcy.height=9.0; pcs.shape=pcy
  pcs.position=Vector3(pl[0],ground_h(pl[0],pl[1])+4.5,pl[1]); trunks.add_child(pcs)
 pine_st.generate_tangents()
 var pine_mi:=MeshInstance3D.new(); pine_mi.name="TallPines"
 pine_mi.mesh=pine_st.commit(); pine_mi.material_override=_pine_bark_mat()
 pine_mi.extra_cull_margin=80.0; add_child(pine_mi)
 var pine_mat:=StandardMaterial3D.new()
 pine_mat.albedo_texture=preload("res://assets/forest/pine_cluster.webp")
 pine_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
 pine_mat.alpha_scissor_threshold=0.18 # с мипмапами дальние карточки не растворяются
 pine_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 pine_mat.roughness=0.82; pine_mat.vertex_color_use_as_albedo=true
 _multimesh(_pine_bough_geo(),bough_xf,true,pine_mat,bough_col)
 var dead_st:=SurfaceTool.new(); dead_st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for pl in dead_list:
  _dead_tree(pl[0],pl[1],pl[2],pl[3],dead_st)
  var dcs:=CollisionShape3D.new(); var dcy:=CylinderShape3D.new()
  dcy.radius=0.55*pl[2]; dcy.height=6.0; dcs.shape=dcy
  dcs.position=Vector3(pl[0],ground_h(pl[0],pl[1])+3.0,pl[1]); trunks.add_child(dcs)
 dead_st.generate_tangents()
 var dead_mat:=AncientOak.bark_material()
 dead_mat.albedo_color=Color("7a7570"); dead_mat.normal_scale=1.25; dead_mat.roughness=0.95
 dead_mat.vertex_color_use_as_albedo=false
 var dead_mi:=MeshInstance3D.new(); dead_mi.name="DeadTrees"
 dead_mi.mesh=dead_st.commit(); dead_mi.material_override=dead_mat
 dead_mi.extra_cull_margin=60.0; add_child(dead_mi)
 # кусты Engine: 120, первые 26 жмутся к ограде кладбища, по 4 кластера листвы
 var s_placed:=0
 for attempt in 900:
  if s_placed>=120:break
  var sx:=0.0; var sz:=0.0
  if s_placed<26:
   var ga:=rng.next()*TAU
   if absf(atan2(sin(ga),cos(ga)))<0.32:continue
   var gr:=GRAVEYARD_RADIUS+1.4+rng.next()*9.5
   sx=GRAVEYARD_X+cos(ga)*gr; sz=GRAVEYARD_Z+sin(ga)*gr
  else:
   sx=(rng.next()-0.5)*168.0; sz=50.0-rng.next()*136.0
  if path_mask(sx,sz)>0.2 or stream_mask(sx,sz)>0.2:continue
  if Vector2(sx-GRAVEYARD_X,sz-GRAVEYARD_Z).length()<GRAVEYARD_RADIUS+1.0:continue
  if glade_mask(sx,sz)>0.45:continue
  if Vector2(sx-VILLAGE_X,sz-VILLAGE_Z).length()<14.0:continue
  if Vector2(sx-RUINS_X,sz-RUINS_Z).length()<12.0:continue
  if Vector2(sx-arch_x(),sz-ARCH_Z).length()<4.5:continue
  var sy:=ground_h(sx,sz)
  var b_scale:=0.58+rng.next()*0.52
  var tint:=rng.next()
  var near_grave:=Vector2(sx-GRAVEYARD_X,sz-GRAVEYARD_Z).length()<28.0
  for k in 4:
   var ka:=float(k)/4.0*TAU+rng.next()*0.6
   var ls:=b_scale*(0.72+rng.next()*0.3)
   var pos:=Vector3(sx+cos(ka)*0.38*b_scale,
    sy+0.32*b_scale+(0.28*b_scale if k==3 else rng.next()*0.14),sz+sin(ka)*0.38*b_scale)
   var rot:=Basis.from_euler(Vector3((rng.next()-0.5)*0.5,rng.next()*TAU,(rng.next()-0.5)*0.5),EULER_ORDER_XYZ)
   leaf_xforms.append(Transform3D(rot.scaled(Vector3(ls*1.15,ls*0.85,ls*1.15)),pos))
   leaf_colors.append(Color(0.42+tint*0.18,0.58+tint*0.22,0.36+tint*0.14) if near_grave
    else Color(0.55+tint*0.28,0.72+tint*0.24,0.36+tint*0.18))
  s_placed+=1
 tree_count=placements.size()+pine_list.size()+dead_list.size()
 leaf_cluster_count=leaf_xforms.size()
 _multimesh(AncientOak.leaf_cluster_mesh(),leaf_xforms,true,AncientOak.leaf_material(),leaf_colors)
 var cap:=SphereMesh.new(); cap.radius=0.14; cap.height=0.28
 cap.radial_segments=10; cap.rings=5
 _multimesh(cap,fungi,false,_mat("c9ab7e",0.85))
 var root_spots:Array=[]
 for o in occupied:root_spots.append([Vector3(o.x,0,o.y),1.1])
 _moss_patches(root_spots) # мох у корней

# ---------- камни, брёвна ----------
func _rock_mesh(seed:int,detail:int)->ArrayMesh:
 return AncientOak.mossy_rock_mesh(seed,detail) # v66: валуны с её карты
# buildFallenLog: бревно с торцами-кольцами, сучками, мхом и грибами с двух сторон
func _fallen_log(parent:Node,x:float,z:float,rot_y:float,length:float,seed:int)->Node3D:
 var rng:=Mulberry.new(seed)
 var cos_r:=cos(rot_y); var sin_r:=sin(rot_y)
 var y_start:=ground_h(x-cos_r*length*0.46,z+sin_r*length*0.46)
 var y_end:=ground_h(x+cos_r*length*0.46,z-sin_r*length*0.46)
 var g:=Node3D.new(); g.name="FallenLog"
 g.position=Vector3(x,(y_start+y_end)*0.5+0.16,z)
 g.rotation.y=rot_y; g.rotation.z=atan2(y_end-y_start,length*0.92)
 parent.add_child(g)
 var r_base:=0.28+rng.next()*0.08
 var bark:=AncientOak.bark_material()
 var end_mat:=StandardMaterial3D.new()
 end_mat.albedo_texture=preload("res://assets/forest/log_end.webp")
 end_mat.roughness=0.84; end_mat.metallic=0.01
 var log_mi:=MeshInstance3D.new(); var cm:=CylinderMesh.new()
 cm.top_radius=r_base*0.86; cm.bottom_radius=r_base; cm.height=length
 cm.radial_segments=16; cm.rings=10
 log_mi.mesh=cm; log_mi.material_override=bark
 log_mi.rotation.z=-PI*0.5; g.add_child(log_mi)
 for e in [-1.0,1.0]:
  var cap:=MeshInstance3D.new(); var dm:=CylinderMesh.new()
  dm.top_radius=(r_base*0.86 if e>0 else r_base)*0.99
  dm.bottom_radius=dm.top_radius; dm.height=0.02; dm.radial_segments=16
  cap.mesh=dm; cap.material_override=end_mat
  cap.rotation.z=-PI*0.5; cap.position.x=e*length*0.5; g.add_child(cap)
 for stub in [[-length*0.22,0.55,0.65,0.72,0.085],[length*0.24,-0.75,-0.45,0.58,0.07]]:
  var smi:=MeshInstance3D.new(); var sm:=CylinderMesh.new()
  sm.top_radius=stub[4]*0.66; sm.bottom_radius=stub[4]; sm.height=stub[3]; sm.radial_segments=10
  smi.mesh=sm; smi.material_override=bark
  smi.position=Vector3(stub[0],r_base*0.4,signf(stub[1])*r_base*0.5)
  smi.rotation=Vector3(stub[1],0.2,stub[2])
  smi.translate_object_local(Vector3(0,stub[3]*0.45,0))
  g.add_child(smi)
 var moss_m:=_mat("465e2d",0.96)
 for mc in [[-length*0.28,-0.05,1.4,0.42,0.14,0.18],[length*0.08,0.06,1.85,0.36,0.13,-0.12],
   [length*0.32,-0.04,1.15,0.38,0.12,0.24]]:
  var moss:=MeshInstance3D.new(); var mm:=SphereMesh.new()
  mm.radius=mc[4]; mm.height=mc[4]*2.0; mm.radial_segments=12; mm.rings=8
  moss.mesh=mm; moss.material_override=moss_m
  moss.scale=Vector3(mc[2],0.16,mc[3])
  moss.position=Vector3(mc[0],r_base*0.87,mc[1])
  moss.rotation=Vector3(mc[1]*1.4,mc[5],0)
  moss.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  g.add_child(moss)
 var fungi_m:=_mat("dfd0ad",0.78); fungi_m.metallic=0.01
 for side in [-1.0,1.0]:
  for m in 3:
   var mr:=0.095+rng.next()*0.055
   var cap2:=MeshInstance3D.new(); var fm:=CylinderMesh.new()
   fm.top_radius=mr; fm.bottom_radius=mr*0.62; fm.height=0.036; fm.radial_segments=10
   cap2.mesh=fm; cap2.material_override=fungi_m
   cap2.position=Vector3((float(m)-1.0)*0.55+side*0.18+(rng.next()-0.5)*0.15,
    0.06+rng.next()*0.14,side*r_base*0.84)
   cap2.rotation.x=side*0.12
   g.add_child(cap2)
 var body:=StaticBody3D.new(); body.position=g.position; body.rotation.y=rot_y
 var cs:=CollisionShape3D.new(); var bs:=BoxShape3D.new()
 bs.size=Vector3(length,0.6,0.62); cs.shape=bs; body.add_child(cs); parent.add_child(body)
 return g
func _rocks_logs()->void:
 # брёвна Engine (свои сиды), затем камни и галька общим потоком world_rng
 _fallen_log(self,path_x(10.5)-4.4,10.5,0.55,3.6,5101)
 _fallen_log(self,path_x(-3.2)+4.8,-3.2,-0.82,4.1,5202)
 _fallen_log(self,stream_x(2.0)+2.2,2.0,0.28,3.4,5303)
 var rng:=world_rng
 var rocks_a:Array=[]; var cols_a:Array=[]; var rocks_b:Array=[]; var cols_b:Array=[]
 var r_placed:=0
 for attempt in 1400:
  if r_placed>=124:break
  var rx:=(rng.next()-0.5)*136.0; var rz:=42.0-rng.next()*116.0
  if path_mask(rx,rz)>0.22:continue
  if Vector2(rx-GRAVEYARD_X,rz-GRAVEYARD_Z).length()<GRAVEYARD_RADIUS+2.5 or glade_mask(rx,rz)>0.22:continue
  if Vector2(rx-arch_x(),rz-ARCH_Z).length()<4.4:continue
  if rz>6.0 and absf(rx-path_x(rz))<4.6:continue
  var ry:=ground_h(rx,rz)
  var r_slope:=maxf(maxf(absf(ground_h(rx+1.4,rz)-ry),absf(ground_h(rx-1.4,rz)-ry)),
   maxf(absf(ground_h(rx,rz+1.4)-ry),absf(ground_h(rx,rz-1.4)-ry)))
  if r_slope>1.25:continue
  var sx:=1.2+rng.next()*2.1 if r_placed<18 else 0.42+rng.next()*0.95
  var basis:=Basis.from_euler(Vector3((rng.next()-0.5)*0.28,rng.next()*TAU,(rng.next()-0.5)*0.28),EULER_ORDER_XYZ)
  var xf:=Transform3D(basis.scaled(Vector3(sx*(0.85+rng.next()*0.55),
   sx*(0.58+rng.next()*0.45),sx*(0.85+rng.next()*0.45))),
   Vector3(rx,ry-sx*0.12,rz))
  var shade:=0.78+rng.next()*0.34
  var col:=Color(shade*0.96,shade,shade*0.94)
  if stream_mask(rx,rz)>0.05 or r_placed%2==1:
   rocks_b.append(xf); cols_b.append(col)
  else:
   rocks_a.append(xf); cols_a.append(col)
  r_placed+=1
 _multimesh(_rock_mesh(19,2),rocks_a,true,_stone_mat(),cols_a)
 _multimesh(_rock_mesh(47,2),rocks_b,true,_river_stone_mat(),cols_b)
 var pebbles:Array=[]; var pcols:Array=[]
 for attempt in 800:
  if pebbles.size()>=240:break
  var pz:=22.0-rng.next()*64.0
  var px:=path_x(pz)+(rng.next()-0.5)*4.4
  var sc:=0.09+pow(rng.next(),2.1)*0.28
  pebbles.append(Transform3D(Basis(Vector3.UP,rng.next()*TAU).scaled(
   Vector3(sc*(0.9+rng.next()*0.5),sc*0.58,sc*(0.8+rng.next()*0.45))),
   Vector3(px,ground_h(px,pz)+sc*0.04,pz)))
  var warm:=0.76+rng.next()*0.35
  pcols.append(Color(warm*1.05,warm*0.96,warm*0.86))
 _multimesh(_rock_mesh(88,1),pebbles,false,_stone_mat(),pcols)

# ---------- подлесок ----------
func _fern_mesh()->ArrayMesh:
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var r:=RandomNumberGenerator.new(); r.seed=31
 for ring in 2:
  var count:=8 if ring==0 else 5
  for f in count:
   var a:=float(f)/float(count)*TAU+float(ring)*0.42+r.randf()*0.45
   var dir:=Vector3(cos(a),0,sin(a)); var side:=Vector3(-sin(a),0,cos(a))
   side=(side+Vector3.UP*r.randf_range(-0.22,0.22)).normalized()
   var len_:=r.randf_range(0.68,0.92) if ring==0 else r.randf_range(0.48,0.66)
   var rise:=(0.88 if ring==0 else 1.05)*r.randf_range(0.65,1.25) # v69: вайи разной высоты, не зонтик
   var tint:=r.randf_range(0.90,1.05)
   for i in 8:
    var u0:=float(i)/8.0; var u1:=float(i+1)/8.0
    var p0:=dir*len_*u0+Vector3(0,rise*(sin(u0*1.9)-0.38*u0*u0)+0.03,0) # v69: вайя дугой, кончик свисает
    var p1:=dir*len_*u1+Vector3(0,rise*(sin(u1*1.9)-0.38*u1*u1)+0.03,0)
    var w0:=len_*0.24*(0.80+0.20*sin(PI*minf(1.0,u0*1.25)))
    var w1:=len_*0.24*(0.80+0.20*sin(PI*minf(1.0,u1*1.25)))
    var c0:=Color(0.30,0.42,0.34).lerp(Color(0.58,0.72,0.52),u0)*tint # v69: папоротник тёмный как в референсе
    var c1:=Color(0.30,0.42,0.34).lerp(Color(0.62,0.76,0.54),u1)*tint
    var nrm:=(Vector3.UP+side*0.35).normalized()
    for v in [[p0-side*w0,c0,Vector2(0,1-u0)],[p0+side*w0,c0,Vector2(1,1-u0)],
      [p1+side*w1,c1,Vector2(1,1-u1)],[p0-side*w0,c0,Vector2(0,1-u0)],
      [p1+side*w1,c1,Vector2(1,1-u1)],[p1-side*w1,c1,Vector2(0,1-u1)]]:
     st.set_normal(nrm); st.set_color(v[1]); st.set_uv(v[2]); st.add_vertex(v[0])
 return st.commit()
func _undergrowth()->void:
 # расстановка Engine общим потоком world_rng: папоротник 850, трава 2600
 var rng:=world_rng
 var ferns:Array=[]; var f_placed:=0
 for attempt in 3600:
  if f_placed>=850:break
  var fx:=0.0; var fz:=0.0
  if f_placed<180:
   fz=22.0-rng.next()*68.0
   var side:=1.0 if rng.next()>0.5 else -1.0
   fx=path_x(fz)+side*(2.1+pow(rng.next(),0.85)*14.5)
  elif f_placed<300:
   var ga:=rng.next()*TAU; var gr:=GRAVEYARD_RADIUS+0.7+rng.next()*20.0
   fx=GRAVEYARD_X+cos(ga)*gr; fz=GRAVEYARD_Z+sin(ga)*gr
  else:
   fx=(rng.next()-0.5)*172.0; fz=52.0-rng.next()*136.0
  if stream_mask(fx,fz)>0.22:continue
  if path_mask(fx,fz)>0.34:continue
  if Vector2(fx-GRAVEYARD_X,fz-GRAVEYARD_Z).length()<GRAVEYARD_RADIUS+0.5:continue
  if Vector2(fx-GLADE_X,fz-GLADE_Z).length()<6.5:continue
  var sc:=0.68+rng.next()*0.92
  var rot:=Basis.from_euler(Vector3((rng.next()-0.5)*0.14,rng.next()*TAU,(rng.next()-0.5)*0.14),EULER_ORDER_XYZ)
  ferns.append(Transform3D(rot.scaled(Vector3.ONE*sc),Vector3(fx,ground_h(fx,fz)-0.04,fz)))
  rng.next() # gt тинт scene_2: у её папоротника свой градиент, поток сохраняем
  f_placed+=1
 fern_mat=ShaderMaterial.new()
 fern_mat.shader=preload("res://assets/foliage/fern.gdshader")
 fern_mat.set_shader_parameter("fern_tex",preload("res://assets/foliage/fern.png"))
 _multimesh(_fern_mesh(),ferns,false,fern_mat)
 # трава пучками: крестовые карты с листвой, ветер в шейдере папоротника не нужен —
 # лёгкий материал с альфа-скотчем по той же текстуре листвы
 var grass_st:=SurfaceTool.new(); grass_st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var gr:=RandomNumberGenerator.new(); gr.seed=99
 for k in 7:
  var a:=float(k)/7.0*TAU+gr.randf()*0.5
  var dir:=Vector3(cos(a),0,sin(a)); var side:=Vector3(-sin(a),0,cos(a))
  var lean:=dir*gr.randf_range(0.10,0.30)
  var h:=gr.randf_range(0.35,0.62); var w:=0.16
  for v in [[-side*w,Vector2(0,1)],[side*w,Vector2(1,1)],
    [lean+side*w*0.3+Vector3.UP*h,Vector2(1,0)],
    [-side*w,Vector2(0,1)],[lean+side*w*0.3+Vector3.UP*h,Vector2(1,0)],
    [lean-side*w*0.3+Vector3.UP*h,Vector2(0,0)]]:
   grass_st.set_normal(Vector3.UP); grass_st.set_uv(v[1]); grass_st.add_vertex(v[0])
 var grass:Array=[]; var gcols:Array=[]; var g_placed:=0
 for attempt in 7600:
  if g_placed>=2600:break
  var gx:=0.0; var gz:=0.0; var inside_grave:=false
  if g_placed<600:
   gz=24.0-rng.next()*72.0
   var side:=1.0 if rng.next()>0.5 else -1.0
   gx=path_x(gz)+side*(1.65+pow(rng.next(),1.3)*16.5)
  elif g_placed<670:
   var ga:=rng.next()*TAU
   if absf(atan2(sin(ga),cos(ga)))<0.32:continue
   var grr:=GRAVEYARD_RADIUS-0.7-rng.next()*2.2
   gx=GRAVEYARD_X+cos(ga)*grr; gz=GRAVEYARD_Z+sin(ga)*grr
   inside_grave=true
  elif g_placed<1050:
   var ga2:=rng.next()*TAU; var gr2:=GRAVEYARD_RADIUS+0.6+rng.next()*28.0
   gx=GRAVEYARD_X+cos(ga2)*gr2; gz=GRAVEYARD_Z+sin(ga2)*gr2
  else:
   gx=(rng.next()-0.5)*184.0; gz=56.0-rng.next()*144.0
  if stream_mask(gx,gz)>0.25:continue
  if not inside_grave and path_mask(gx,gz)>0.48:continue
  if not inside_grave and Vector2(gx-GRAVEYARD_X,gz-GRAVEYARD_Z).length()<GRAVEYARD_RADIUS+0.4:continue
  if Vector2(gx-GLADE_X,gz-GLADE_Z).length()<4.2:continue
  var sc2:=0.5+rng.next()*0.55 if inside_grave else 0.6+rng.next()*1.05
  grass.append(Transform3D(Basis(Vector3.UP,rng.next()*TAU).scaled(
   Vector3(sc2,sc2*(0.72+rng.next()*0.58),sc2)),Vector3(gx,ground_h(gx,gz)-0.04,gz)))
  var tint:=rng.next()
  gcols.append(Color(0.46+tint*0.24,0.62+tint*0.26,0.36+tint*0.16) if inside_grave
   else Color(0.62+tint*0.4,0.78+tint*0.3,0.48+tint*0.24))
  g_placed+=1
 var grass_mat:=TreeMesh.foliage()
 grass_mat.vertex_color_use_as_albedo=true; grass_mat.albedo_color=Color.WHITE
 _multimesh(grass_st.commit(),grass,false,grass_mat,gcols)

# ---------- светлячки ----------
func _fireflies()->void:
 var gold:=StandardMaterial3D.new()
 gold.albedo_color=Color("ffe590"); gold.emission_enabled=true
 gold.emission=Color("ffad3d"); gold.emission_energy_multiplier=2.0
 var orb:=SphereMesh.new(); orb.radius=0.032; orb.height=0.064
 orb.radial_segments=6; orb.rings=3; orb.material=gold
 var rng:=Mulberry.new(8842) # buildFireflies: 260, сид 8842
 for i in 260:
  var z:=19.0-rng.next()*52.0
  var x:=path_x(z)+(rng.next()-0.5)*26.0
  var y:=ground_h(x,z)+0.65+rng.next()*5.8
  points.append([Vector3(x,y,z),rng.next()*TAU,4.5+rng.next()*8.5])
 var mm:=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D
 mm.mesh=orb; mm.instance_count=points.size()
 mote_mm=MultiMeshInstance3D.new(); mote_mm.multimesh=mm
 mote_mm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mote_mm.extra_cull_margin=30.0; add_child(mote_mm)
 # v69: мягкое аддитивное гало вокруг каждого светлячка, как softGlow в её сцене
 var img:=Image.create(64,64,false,Image.FORMAT_RGBA8)
 for yy in 64:
  for xx in 64:
   var d:=Vector2(xx-31.5,yy-31.5).length()/31.5
   var a:=pow(clampf(1.0-d,0.0,1.0),2.2)
   img.set_pixel(xx,yy,Color(1.0,0.85,0.45,a))
 var halo_mat:=StandardMaterial3D.new()
 halo_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 halo_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 halo_mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
 halo_mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
 halo_mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
 halo_mat.albedo_texture=ImageTexture.create_from_image(img)
 halo_mat.albedo_color=Color(1.0,0.9,0.55,0.55)
 var quad:=QuadMesh.new(); quad.size=Vector2(0.34,0.34); quad.material=halo_mat
 halo_mat.vertex_color_use_as_albedo=true
 var hmm:=MultiMesh.new(); hmm.transform_format=MultiMesh.TRANSFORM_3D; hmm.use_colors=true
 hmm.mesh=quad; hmm.instance_count=points.size()
 mote_halo_mm=MultiMeshInstance3D.new(); mote_halo_mm.multimesh=hmm
 mote_halo_mm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mote_halo_mm.extra_cull_margin=30.0; add_child(mote_halo_mm)

# ---------- враги на новой карте ----------
func _foes()->void:
 var Skeleton=preload("res://actors/skeleton/Skeleton.gd")
 var Ent=preload("res://actors/skeleton/Ent.gd")
 var Boar=preload("res://actors/boar/Boar.gd")
 # скелеты — на кладбище
 var spots:Array=[[GRAVEYARD_X+4.5,GRAVEYARD_Z+3.0,"Minion"],[GRAVEYARD_X+8.0,GRAVEYARD_Z-3.4,"Warrior"],
  [GRAVEYARD_X-1.5,GRAVEYARD_Z-7.0,"Rogue"],[GRAVEYARD_X+10.5,GRAVEYARD_Z+5.0,"Minion"]]
 for sp in spots:
  var sk=Skeleton.new(); sk.kind=sp[2]; sk.hero=hero
  sk.position=ground(sp[0],sp[1]); sk.rotation.y=PI*0.5
  add_child(sk); foes.append(sk)
 # кабанчики — на полянку
 for bp in [[GLADE_X-2.5,GLADE_Z+2.5],[GLADE_X+5.5,GLADE_Z+3.5],[GLADE_X-5.0,GLADE_Z-3.5],[GLADE_X+1.0,GLADE_Z-6.0]]:
  var boar=Boar.new(); boar.hero=hero; boar.yard=null
  boar.position=ground(bp[0],bp[1])+Vector3.UP*0.15
  boar.rotation.y=randf()*TAU
  add_child(boar); foes.append(boar)
 # дубовые монстры в лесу
 var bark:=AncientOak.bark_material_baked(); var leaf:=AncientOak.leaf_material()
 var i:=0
 for pp in [[path_x(-10.0)-9.5,-10.0],[path_x(-20.0)+10.5,-20.0],[stream_x(6.0)-3.5,6.0]]:
  var e=Ent.new(); e.variant=i; e.bark_m=bark; e.leaf_m=leaf; i+=1
  e.hero=hero; e.position=ground(pp[0],pp[1])
  add_child(e); foes.append(e)

# ---------- расширенный лес: развилка, мост, кладбище, полянка ----------
# makeScaledBoxGeo: UV бокса пропорциональны метрам, текстура не тянется;
# tile — размер тайла текстуры в метрах, как в билдерах scene_2
func _scaled_box_mesh(size:Vector3,tile:float)->ArrayMesh:
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var faces:Array=[
  [Vector3.RIGHT,Vector3.BACK,size.z,size.y],[Vector3.LEFT,Vector3.FORWARD,size.z,size.y],
  [Vector3.UP,Vector3.RIGHT,size.x,size.z],[Vector3.DOWN,Vector3.RIGHT,size.x,size.z],
  [Vector3.BACK,Vector3.RIGHT,size.x,size.y],[Vector3.FORWARD,Vector3.LEFT,size.x,size.y]]
 # Godot: BACK=+z, FORWARD=-z; v-ось грани = normal x u
 for f in faces:
  var n:Vector3=f[0]; var u:Vector3=f[1]
  var v:=n.cross(u)
  var hu:float=f[2]*0.5; var hv:float=f[3]*0.5
  var c:=n*Vector3(size.x*0.5,size.y*0.5,size.z*0.5)
  var corners:Array=[c-u*hu-v*hv,c+u*hu-v*hv,c+u*hu+v*hv,c-u*hu+v*hv]
  var su:float=f[2]/tile; var sv:float=f[3]/tile
  var uvs:Array=[Vector2(0,sv),Vector2(su,sv),Vector2(su,0),Vector2(0,0)]
  # v78: Godot — clockwise winding для лицевых граней; прежний порядок
  # [0,1,2,0,2,3] делал внешние грани back-facing, их отсекал cull и
  # оставалась видимая изнутри скорлупа (стены склепа «прозрачные»)
  for idx in [0,2,1,0,3,2]:
   st.set_normal(n); st.set_uv(uvs[idx]); st.add_vertex(corners[idx])
 st.generate_tangents()
 return st.commit()
func _box(parent:Node,pos:Vector3,size:Vector3,mat:Material,rot:=Vector3.ZERO,collide:=false,tile:=1.65)->MeshInstance3D:
 var mi:=MeshInstance3D.new(); mi.mesh=_scaled_box_mesh(size,tile)
 mi.material_override=mat; mi.position=pos; mi.rotation=rot; parent.add_child(mi)
 if collide:
  var body:=StaticBody3D.new(); body.position=pos; body.rotation=rot
  var cs:=CollisionShape3D.new(); var bs:=BoxShape3D.new(); bs.size=size
  cs.shape=bs; body.add_child(cs); parent.add_child(body)
 return mi
func _cyl(parent:Node,pos:Vector3,r:float,h:float,mat:Material,rot:=Vector3.ZERO,top_ratio:=0.85,segs:=8)->MeshInstance3D:
 var mi:=MeshInstance3D.new(); var cm:=CylinderMesh.new()
 cm.top_radius=r*top_ratio; cm.bottom_radius=r; cm.height=h; cm.radial_segments=segs
 mi.mesh=cm; mi.material_override=mat; mi.position=pos; mi.rotation=rot; parent.add_child(mi); return mi
func _iron_mat()->StandardMaterial3D:
 var m:=_mat("1f2528",0.44); m.metallic=0.72; return m
func _signpost()->void:
 # buildCrossroadsSignpost: столб r0.095/0.125, камни у основания, 3 таблички
 # (+ наша четвёртая к ущелью v71)
 var plank:=_plank_mat(); var head:=_headstone_mat()
 var x:=fork_x()+2.35; var z:=FORK_Z+1.05
 var g:=Node3D.new(); g.name="CrossroadsSignpost"
 g.position=Vector3(x,ground_h(x,z)-0.14,z); add_child(g)
 _cyl(g,Vector3(0,1.42,0),0.125,2.95,plank,Vector3.ZERO,0.76)
 var cap:=MeshInstance3D.new(); var cone:=CylinderMesh.new()
 cone.top_radius=0.0; cone.bottom_radius=0.16; cone.height=0.18; cone.radial_segments=4
 cap.mesh=cone; cap.material_override=plank; cap.position.y=2.96; cap.rotation.y=PI*0.25; g.add_child(cap)
 for i in 4:
  var a:=float(i)/4.0*TAU+0.3
  var stn:=MeshInstance3D.new(); stn.mesh=_rock_mesh(610+i*17,0)
  stn.material_override=head; stn.scale=Vector3(0.22,0.12,0.18)
  stn.position=Vector3(cos(a)*0.19,0.08,sin(a)*0.19); g.add_child(stn)
 var side_wood:=_mat("3b2615",0.92)
 for cfg in [["←  Кладбище",2.48,-0.96,0.14],["↑  К арке",2.0,0.0,0.0],["Полянка  →",1.52,0.92,-0.14],["↑  Ущелье",1.04,0.0,0.0]]:
  _box(g,Vector3(cfg[2],cfg[1],0.13),Vector3(2.15,0.45,0.08),side_wood,Vector3(0,cfg[3],0),true)
  var lab:=Label3D.new(); lab.text=cfg[0]; lab.font_size=72; lab.pixel_size=0.0038
  lab.modulate=Color("f2e4c2"); lab.outline_size=8; lab.outline_modulate=Color("24160a")
  lab.position=Vector3(cfg[2],cfg[1],0.19); lab.rotation.y=cfg[3]; g.add_child(lab)
func _bridge()->void:
 # buildWoodenFootbridge: диагональ (-14.4,-4.3)->(-6.2,-0.95) через ручей
 # по западной развилке, 18 досок, балки, лежни, сваи, 5 стоек с каждой стороны
 var plank:=_plank_mat()
 var west:=Vector2(-14.4,-4.3); var east:=Vector2(-6.2,-0.95)
 var mid:=(west+east)*0.5
 var span:=(east-west).length()
 var yaw:=-atan2(east.y-west.y,east.x-west.x)
 var west_y:=ground_h(west.x,west.y)+0.06
 var east_y:=ground_h(east.x,east.y)+0.06
 var deck:=func(t:float)->float:return west_y*(1.0-t)+east_y*t+sin(t*PI)*0.72
 var g:=Node3D.new(); g.name="Footbridge"
 g.position=Vector3(mid.x,0,mid.y); g.rotation.y=yaw; add_child(g)
 for sz in [-0.9,0.9]: # балки под настилом
  var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
  var pts:Array=[]; var radii:Array=[]
  for i in 19:
   var t:=-0.02+1.04*float(i)/18.0
   pts.append(Vector3((t-0.5)*span,deck.call(t)-0.15,sz)); radii.append(0.14)
  TreeMesh.tube(st,pts,radii,7,0.02)
  var beam:=MeshInstance3D.new(); beam.mesh=st.commit(); beam.material_override=plank; g.add_child(beam)
 for end_t in [0.02,0.98]: # лежни и сваи
  var ex:float=(end_t-0.5)*span; var ey:float=deck.call(end_t)
  _box(g,Vector3(ex,ey-0.24,0),Vector3(0.46,0.36,2.75),plank,Vector3.ZERO,false,1.4)
  for sz in [-0.92,0.92]:
   _cyl(g,Vector3(ex,ey-0.85,sz),0.13,1.45,plank,Vector3.ZERO,0.85,7)
 for i in 18: # доски по дуге
  var t:=float(i)/17.0
  var slope:=atan2(east_y-west_y+cos(t*PI)*PI*0.72,span)
  _box(g,Vector3((t-0.5)*span,deck.call(t),0),Vector3(span/18.0*0.92,0.11,2.42),plank,
   Vector3(0,0,slope),true,1.4)
 for sz in [-1.06,1.06]: # стойки и поручни
  for t in [0.04,0.27,0.5,0.73,0.96]:
   _cyl(g,Vector3((t-0.5)*span,deck.call(t)+0.44,sz),0.082,1.32,plank,Vector3.ZERO,0.83,7)
  for rail in [[0.98,0.056],[0.52,0.036]]:
   var st2:=SurfaceTool.new(); st2.begin(Mesh.PRIMITIVE_TRIANGLES)
   var pts2:Array=[]; var radii2:Array=[]
   for i in 17:
    var t:=0.03+0.94*float(i)/16.0
    pts2.append(Vector3((t-0.5)*span,deck.call(t)+rail[0],sz)); radii2.append(rail[1])
   TreeMesh.tube(st2,pts2,radii2,7,0.02)
   var rm:=MeshInstance3D.new(); rm.mesh=st2.commit(); rm.material_override=plank; g.add_child(rm)
func _lantern(parent:Node,pos:Vector3,spectral:=false)->void:
 # фонарь-клетка из buildGraveyardZone
 var iron:=_iron_mat()
 var glow:=StandardMaterial3D.new()
 glow.albedo_color=Color("56d9c8") if spectral else Color("ffe4a6")
 glow.emission_enabled=true
 glow.emission=Color("1db8a2") if spectral else Color("ffb642")
 glow.emission_energy_multiplier=1.05 if spectral else 1.55
 glow.roughness=0.25 if spectral else 0.22
 _box(parent,pos,Vector3(0.46,0.09,0.46),iron)
 _cyl(parent,pos+Vector3(0,0.24,0),0.12,0.38,glow,Vector3.ZERO,1.25,6)
 for c in 4:
  var ca:=float(c)/4.0*TAU+PI*0.25
  _cyl(parent,pos+Vector3(cos(ca)*0.185,0.24,sin(ca)*0.185),0.02,0.42,iron,Vector3.ZERO,1.0,4)
 var roof:=MeshInstance3D.new(); var cone:=CylinderMesh.new()
 cone.top_radius=0.0; cone.bottom_radius=0.36; cone.height=0.24; cone.radial_segments=4
 roof.mesh=cone; roof.material_override=iron; roof.position=pos+Vector3(0,0.54,0)
 roof.rotation.y=PI*0.25; parent.add_child(roof)
 var fin:=MeshInstance3D.new(); var sm:=SphereMesh.new()
 sm.radius=0.048; sm.height=0.096; sm.radial_segments=6; sm.rings=5
 fin.mesh=sm; fin.material_override=iron; fin.position=pos+Vector3(0,0.68,0); parent.add_child(fin)
# PBR-материалы Engine 2b: albedo+normal+roughness из textures.ts,
# normalScale/roughness/metalness и repeat текстуры — как в scene_2
func _pbr_mat(name:String,normal_scale:float,rough:float,metal:float,repeat_:float=1.0)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_texture=load("res://assets/forest/"+name+".webp")
 m.normal_enabled=true
 m.normal_texture=load("res://assets/forest/"+name+"_normal.webp")
 m.normal_scale=normal_scale
 m.roughness_texture=load("res://assets/forest/"+name+"_roughness.webp")
 m.roughness=rough; m.metallic=metal
 m.uv1_scale=Vector3(repeat_,repeat_,repeat_)
 m.texture_repeat=true
 return m
func _brick_mat()->StandardMaterial3D:return _pbr_mat("brick",1.75,0.94,0.02)
func _slate_mat()->StandardMaterial3D:return _pbr_mat("slate",1.28,0.88,0.05,2.0)
func _headstone_mat()->StandardMaterial3D:return _pbr_mat("headstone",0.85,0.9,0.02)
func _grave_soil_mat()->StandardMaterial3D:return _pbr_mat("grave_soil",1.1,0.97,0.01,2.0)
func _cobble_mat()->StandardMaterial3D:return _pbr_mat("cobble",1.2,0.92,0.02)
func _plank_mat()->StandardMaterial3D:return _pbr_mat("plank",1.05,0.88,0.02)
func _pine_bark_mat()->StandardMaterial3D:return _pbr_mat("pine_bark",0.85,0.94,0.01)
func _river_stone_mat()->StandardMaterial3D:
 var m:=_pbr_mat("river_stone",1.35,0.9,0.03)
 m.vertex_color_use_as_albedo=true
 return m

func _graveyard()->void:
 # buildGraveyardZone дословно: радиус 15.6, склеп-дом, булыжные дорожки,
 # площадь с жаровней, ограда с крыльями к воротам, саркофаги, 26 надгробий,
 # туман. Материалы — PBR из textures.ts (brick серая каменная кладка!).
 var brick:=_brick_mat(); var slate:=_slate_mat(); var head:=_headstone_mat()
 var cobble:=_cobble_mat(); var plank:=_plank_mat(); var soil:=_grave_soil_mat()
 var iron:=_iron_mat()
 var rng:=Mulberry.new(6619)
 var g:=Node3D.new(); g.name="Graveyard"
 var base_y:=ground_h(GRAVEYARD_X,GRAVEYARD_Z)
 g.position=Vector3(GRAVEYARD_X,base_y,GRAVEYARD_Z); add_child(g)
 var ly:=func(lx:float,lz:float)->float:return ground_h(GRAVEYARD_X+lx,GRAVEYARD_Z+lz)-base_y
 # 1. дорожки и площадь: аллея 22.4x3.0 в x=4.6, поперечная 2.3x21.5 в x=2.8
 _box(g,Vector3(4.6,ly.call(4.6,0)+0.015,0),Vector3(22.4,0.08,3.0),cobble,Vector3.ZERO,false,2.2)
 _box(g,Vector3(2.8,ly.call(2.8,0)+0.015,0),Vector3(2.3,0.08,21.5),cobble,Vector3.ZERO,false,2.2)
 var plaza:=MeshInstance3D.new(); var pm:=CylinderMesh.new()
 pm.top_radius=3.8; pm.bottom_radius=4.05; pm.height=0.1; pm.radial_segments=24
 plaza.mesh=pm
 var plaza_mat:=_cobble_mat(); plaza_mat.uv1_scale=Vector3(3,3,3) # uv площади x3
 plaza.material_override=plaza_mat
 plaza.position=Vector3(2.8,ly.call(2.8,0)+0.025,0); g.add_child(plaza)
 # жаровня с бирюзовым пламенем в центре площади x=2.8
 var br:=Node3D.new(); br.position=Vector3(2.8,ly.call(2.8,0)+0.06,0); g.add_child(br)
 _box(br,Vector3(0,0.12,0),Vector3(1.7,0.24,1.7),head,Vector3.ZERO,true,1.4)
 _box(br,Vector3(0,0.72,0),Vector3(0.95,0.95,0.95),brick,Vector3.ZERO,true,1.4)
 _box(br,Vector3(0,1.26,0),Vector3(1.22,0.18,1.22),head,Vector3.ZERO,false,1.4)
 var bowl:=MeshInstance3D.new(); var bm:=CylinderMesh.new()
 bm.top_radius=0.58; bm.bottom_radius=0.34; bm.height=0.32; bm.radial_segments=8
 bowl.mesh=bm; bowl.material_override=iron; bowl.position.y=1.48; br.add_child(bowl)
 var coals_m:=StandardMaterial3D.new(); coals_m.albedo_color=Color("1b2626")
 coals_m.emission_enabled=true; coals_m.emission=Color("0e5c52")
 coals_m.emission_energy_multiplier=0.65; coals_m.roughness=0.9
 var coals:=MeshInstance3D.new(); var com:=CylinderMesh.new()
 com.top_radius=0.46; com.bottom_radius=0.32; com.height=0.14; com.radial_segments=7
 coals.mesh=com; coals.material_override=coals_m; coals.position.y=1.62; br.add_child(coals)
 var flame_m:=StandardMaterial3D.new(); flame_m.albedo_color=Color(0.204,0.82,0.749,0.82)
 flame_m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 flame_m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 flame_m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
 var core_m:=StandardMaterial3D.new(); core_m.albedo_color=Color("a8fff1")
 core_m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 for cfg in [[0.0,2.0,0.28,0.78,0],[0.0,1.88,0.14,0.48,1]]:
  var fl:=MeshInstance3D.new(); var fm:=CylinderMesh.new()
  fm.top_radius=0.0; fm.bottom_radius=cfg[2]; fm.height=cfg[3]; fm.radial_segments=7 if cfg[4]==0 else 6
  fl.mesh=fm; fl.material_override=flame_m if cfg[4]==0 else core_m
  fl.position=Vector3(cfg[0],cfg[1],0)
  fl.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; br.add_child(fl)
 for f in 3:
  var fa:=float(f)/3.0*TAU+0.4
  var tongue:=MeshInstance3D.new(); var tm2:=CylinderMesh.new()
  tm2.top_radius=0.0; tm2.bottom_radius=0.11; tm2.height=0.44; tm2.radial_segments=5
  tongue.mesh=tm2; tongue.material_override=flame_m
  tongue.position=Vector3(cos(fa)*0.16,1.86,sin(fa)*0.16)
  tongue.rotation=Vector3(sin(fa)*0.22,0,cos(fa)*-0.22)
  tongue.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; br.add_child(tongue)
 # 2. склеп-дом 6.6x4.2x7.4, фасад на восток к воротам
 var crypt:=Node3D.new(); crypt.position=Vector3(-8.4,ly.call(-8.4,0)-0.16,0)
 crypt.rotation.y=PI*0.5; g.add_child(crypt)
 var cw:=6.6; var ch:=4.2; var cd:=7.4
 _box(crypt,Vector3(0,0.29,0),Vector3(cw+0.65,0.58,cd+0.65),head,Vector3.ZERO,true,2.0)
 _box(crypt,Vector3(0,0.12,cd*0.5+0.85),Vector3(3.6,0.24,1.15),head,Vector3.ZERO,false,1.8)
 _box(crypt,Vector3(0,0.34,cd*0.5+0.52),Vector3(3.1,0.24,0.7),head,Vector3.ZERO,false,1.8)
 _box(crypt,Vector3(0,0.58+ch*0.5,0),Vector3(cw,ch,cd),brick,Vector3.ZERO,true,2.2)
 for px in [-cw*0.5,cw*0.5]:
  for pz in [-cd*0.5,cd*0.5]:
   _box(crypt,Vector3(px,0.58+(ch-0.15)*0.5,pz),Vector3(0.76,ch-0.15,0.76),brick,Vector3.ZERO,false,1.8)
   _box(crypt,Vector3(px,0.72,pz),Vector3(0.94,0.36,0.94),head,Vector3.ZERO,false,1.5)
   _box(crypt,Vector3(px,0.58+ch-0.08,pz),Vector3(0.88,0.26,0.88),head,Vector3.ZERO,false,1.5)
 _box(crypt,Vector3(0,0.58+ch+0.12,0),Vector3(cw+0.58,0.34,cd+0.58),head,Vector3.ZERO,false,2.0)
 # кирпичный фронтон-треугольник под скатами (в v74 его не было)
 var roof_h:=2.85
 var gst:=SurfaceTool.new(); gst.begin(Mesh.PRIMITIVE_TRIANGLES)
 var gy0:=0.58+ch+0.22
 var tri:Array=[Vector2(-cw*0.5,0),Vector2(0,roof_h-0.12),Vector2(cw*0.5,0)]
 for zz in [-cd*0.5,cd*0.5]:
  var order:Array=[0,1,2] if zz>0 else [2,1,0] # треугольник BL->top->BR уже clockwise для Godot
  for idx in order:
   gst.set_normal(Vector3(0,0,signf(zz)))
   gst.set_uv(Vector2(tri[idx].x/2.2,tri[idx].y/2.2))
   gst.add_vertex(Vector3(tri[idx].x,gy0+tri[idx].y,zz))
 for e in 3:
  var p0:Vector2=tri[e]; var p1:Vector2=tri[(e+1)%3]
  var nrm:=Vector3(p1.y-p0.y,-(p1.x-p0.x),0).normalized()
  if nrm.y<0 and e!=2:nrm=-nrm
  for vtx in [Vector3(p0.x,gy0+p0.y,-cd*0.5),Vector3(p1.x,gy0+p1.y,-cd*0.5),
    Vector3(p1.x,gy0+p1.y,cd*0.5),Vector3(p0.x,gy0+p0.y,-cd*0.5),
    Vector3(p1.x,gy0+p1.y,cd*0.5),Vector3(p0.x,gy0+p0.y,cd*0.5)]:
   gst.set_normal(nrm); gst.set_uv(Vector2(vtx.x/2.2,vtx.y/2.2)); gst.add_vertex(vtx)
 gst.generate_tangents()
 var gable:=MeshInstance3D.new(); gable.mesh=gst.commit(); gable.material_override=brick
 crypt.add_child(gable)
 var slope_len:=sqrt(pow(cw*0.5+0.62,2.0)+roof_h*roof_h)
 var pitch:=atan2(roof_h,cw*0.5+0.62)
 var eave_y:=0.58+ch+0.18+roof_h*0.5-0.08
 for side in [-1.0,1.0]:
  _box(crypt,Vector3(side*(cw*0.5+0.62)*0.5,eave_y,0),Vector3(slope_len,0.22,cd+1.3),slate,
   Vector3(0,0,-side*pitch),true,2.4)
 _box(crypt,Vector3(0,0.58+ch+roof_h+0.18,0),Vector3(0.36,0.28,cd+1.4),head,Vector3.ZERO,false,1.8)
 _box(crypt,Vector3(0,0.58+ch+roof_h+0.96,cd*0.5+0.15),Vector3(0.22,1.38,0.18),head,Vector3.ZERO,false,1.2)
 _box(crypt,Vector3(0,0.58+ch+roof_h+1.18,cd*0.5+0.15),Vector3(0.86,0.2,0.18),head,Vector3.ZERO,false,1.2)
 _box(crypt,Vector3(-1.95,0.58+ch+1.65,-2.05),Vector3(0.95,2.35,0.95),brick,Vector3.ZERO,false,1.6)
 _box(crypt,Vector3(-1.95,0.58+ch+2.9,-2.05),Vector3(1.18,0.22,1.18),head,Vector3.ZERO,false,1.5)
 # дверь: рама, доски, решётка, фонари
 _box(crypt,Vector3(0,0.58+1.55,cd*0.5+0.08),Vector3(2.65,3.15,0.34),head,Vector3.ZERO,false,1.6)
 _box(crypt,Vector3(0,0.58+1.34,cd*0.5+0.21),Vector3(1.98,2.68,0.14),plank,Vector3.ZERO,false,1.5)
 for i in range(-2,3):
  _cyl(crypt,Vector3(i*0.36,0.58+1.34,cd*0.5+0.31),0.032,2.65,iron,Vector3.ZERO,1.0,6)
 for hy in [0.58+0.72,0.58+2.02]:
  _box(crypt,Vector3(0,hy,cd*0.5+0.31),Vector3(2.02,0.09,0.05),iron)
 _lantern(crypt,Vector3(-1.95,0.58+2.05,cd*0.5+0.42))
 _lantern(crypt,Vector3(1.95,0.58+2.05,cd*0.5+0.42))
 var void_m:=_mat("090b0e",0.98)
 for side in [-1.0,1.0]: # окна-ланцеты с решётками
  for wz in [-1.7,1.7]:
   _box(crypt,Vector3(side*(cw*0.5+0.06),0.58+2.25,wz),Vector3(0.24,2.15,1.05),head,Vector3.ZERO,false,1.4)
   _box(crypt,Vector3(side*(cw*0.5+0.14),0.58+2.25,wz),Vector3(0.16,1.78,0.72),void_m)
   for bz in [-0.2,0.0,0.2]:
    _cyl(crypt,Vector3(side*(cw*0.5+0.22),0.58+2.25,wz+bz),0.024,1.82,iron,Vector3.ZERO,1.0,6)
   for by in [-0.46,0.0,0.46]:
    _box(crypt,Vector3(side*(cw*0.5+0.22),0.58+2.25+by,wz),Vector3(0.045,0.048,0.76),iron)
 # круглое окно фронтона: кольцо, тёмный круг, 4 спицы, ступица
 var rose_y:=0.58+ch+1.15
 var rose:=MeshInstance3D.new(); var rm:=TorusMesh.new()
 rm.inner_radius=0.36; rm.outer_radius=0.56; rm.rings=20; rm.ring_segments=8
 rose.mesh=rm; rose.material_override=head; rose.rotation.x=PI*0.5 # v78: тор лежал плашмя, окно-роза было полоской
 rose.position=Vector3(0,rose_y,cd*0.5+0.06); crypt.add_child(rose)
 var rose_void:=MeshInstance3D.new(); var rvm:=CylinderMesh.new()
 rvm.top_radius=0.42; rvm.bottom_radius=0.42; rvm.height=0.03; rvm.radial_segments=16
 rose_void.mesh=rvm; rose_void.material_override=void_m
 rose_void.rotation.x=PI*0.5; rose_void.position=Vector3(0,rose_y,cd*0.5+0.04); crypt.add_child(rose_void)
 for i in 4:
  _box(crypt,Vector3(0,rose_y,cd*0.5+0.08),Vector3(0.045,0.86,0.045),iron,Vector3(0,0,float(i)*PI/4.0))
 var hub:=MeshInstance3D.new(); var hm:=TorusMesh.new()
 hm.inner_radius=0.155; hm.outer_radius=0.205; hm.rings=14; hm.ring_segments=6
 hub.mesh=hm; hub.material_override=iron; hub.rotation.x=PI*0.5
 hub.position=Vector3(0,rose_y,cd*0.5+0.08); crypt.add_child(hub)
 # 3. ограда: 20 сегментов, проём на восток |angle|<0.25, крылья к воротам
 var fence_r:=GRAVEYARD_RADIUS; var segs:=20
 var add_pillar:=func(px:float,pz:float)->void:
  var py:float=ly.call(px,pz)
  _box(g,Vector3(px,py+0.12,pz),Vector3(0.92,0.34,0.92),head,Vector3.ZERO,true,1.5)
  _box(g,Vector3(px,py+1.32,pz),Vector3(0.76,2.35,0.76),brick,Vector3.ZERO,true,1.8)
  _box(g,Vector3(px,py+2.58,pz),Vector3(0.94,0.22,0.94),head,Vector3.ZERO,false,1.5)
 var add_wall:=func(x0:float,z0:float,x1:float,z1:float)->void:
  var y0:float=ly.call(x0,z0); var y1:float=ly.call(x1,z1)
  var len:=Vector2(x1-x0,z1-z0).length()
  var seg:=Node3D.new(); seg.position=Vector3((x0+x1)*0.5,(y0+y1)*0.5,(z0+z1)*0.5)
  seg.rotation.y=-atan2(z1-z0,x1-x0); g.add_child(seg)
  _box(seg,Vector3(0,0.26,0),Vector3(len,0.62,0.44),brick,Vector3.ZERO,true,1.8)
  _box(seg,Vector3(0,0.62,0),Vector3(len,0.14,0.56),head,Vector3.ZERO,false,1.8)
  for ry in [0.95,1.98]:_box(seg,Vector3(0,ry,0),Vector3(len,0.065,0.065),iron)
  var pickets:=maxi(3,int(len*2.5))
  for k in pickets:
   var px:=-len*0.5+(float(k)+0.5)/pickets*len
   _cyl(seg,Vector3(px,1.44,0),0.028,1.55,iron,Vector3.ZERO,0.86,5)
   var spear:=MeshInstance3D.new(); var sm:=CylinderMesh.new()
   sm.top_radius=0.0; sm.bottom_radius=0.044; sm.height=0.16; sm.radial_segments=4
   spear.mesh=sm; spear.material_override=iron; spear.position=Vector3(px,2.28,0); seg.add_child(spear)
 for i in segs:
  var a0:=float(i)/segs*TAU; var a1:=float(i+1)/segs*TAU; var amid:=(a0+a1)*0.5
  if absf(atan2(sin(amid),cos(amid)))<0.25:continue
  var x0:=cos(a0)*fence_r; var z0:=sin(a0)*fence_r
  var x1:=cos(a1)*fence_r; var z1:=sin(a1)*fence_r
  add_pillar.call(x0,z0)
  add_wall.call(x0,z0,x1,z1)
 var gate_ang:=TAU/float(segs)
 var wing_x:=cos(gate_ang)*fence_r; var wing_z:=sin(gate_ang)*fence_r
 add_pillar.call(wing_x,-wing_z)
 # 4. ворота: столбы, крылья ограды, открытые створки, двойная арка, крест
 var gate_x:=fence_r-0.1; var gate_half:=2.95
 add_wall.call(wing_x,wing_z,gate_x,gate_half)
 add_wall.call(wing_x,-wing_z,gate_x,-gate_half)
 for sz in [-gate_half,gate_half]:
  var gy:float=ly.call(gate_x,sz)
  _box(g,Vector3(gate_x,gy+0.2,sz),Vector3(1.42,0.46,1.42),head,Vector3.ZERO,true,1.6)
  _box(g,Vector3(gate_x,gy+2.02,sz),Vector3(1.18,3.45,1.18),brick,Vector3.ZERO,true,1.9)
  _box(g,Vector3(gate_x,gy+3.84,sz),Vector3(1.44,0.28,1.44),head,Vector3.ZERO,false,1.6)
  _lantern(g,Vector3(gate_x,gy+4.02,sz))
  var leaf:=Node3D.new(); leaf.position=Vector3(gate_x-0.25,gy,sz+(-0.58 if sz>0 else 0.58))
  leaf.rotation.y=-1.05 if sz>0 else 1.05; g.add_child(leaf)
  for ry in [0.55,1.65,2.35]:
   _box(leaf,Vector3(0,ry,-1.16 if sz>0 else 1.16),Vector3(0.07,0.07,2.35),iron)
  for k in 6:
   var off:=(float(k)+0.6)*0.36*(-1.0 if sz>0 else 1.0)
   _cyl(leaf,Vector3(0,1.32,off),0.028,2.25,iron,Vector3.ZERO,0.86,5)
 var arch_y:float=ly.call(gate_x,0)+3.72
 for arch_cfg in [[arch_y,2.35,gate_half-0.1,0.09],[arch_y-0.32,1.95,gate_half-0.25,0.05]]:
  var ast:=SurfaceTool.new(); ast.begin(Mesh.PRIMITIVE_TRIANGLES)
  var apts:Array=[]; var aradii:Array=[]
  for i in 21:
   var t:=float(i)/20.0; var mt:=1.0-t
   apts.append(Vector3(gate_x,mt*mt*arch_cfg[0]+2.0*mt*t*(arch_y+arch_cfg[1])+t*t*arch_cfg[0],
    lerpf(-arch_cfg[2],arch_cfg[2],t)))
   aradii.append(arch_cfg[3])
  TreeMesh.tube(ast,apts,aradii,7,0.02)
  var arch_mi:=MeshInstance3D.new(); arch_mi.mesh=ast.commit(); arch_mi.material_override=iron; g.add_child(arch_mi)
 _box(g,Vector3(gate_x,arch_y+1.56,0),Vector3(0.09,0.92,0.12),iron)
 _box(g,Vector3(gate_x,arch_y+1.72,0),Vector3(0.09,0.12,0.56),iron)
 # свет: ворота тёплый, жаровня бирюзовая, склеп тёплый (радиусы scene_2)
 var gate_light:=OmniLight3D.new(); gate_light.light_color=Color("ffd082")
 gate_light.light_energy=0.9; gate_light.omni_range=24.0
 gate_light.position=Vector3(gate_x-1.2,ly.call(gate_x-1.2,0)+4.3,0); g.add_child(gate_light)
 var br_light:=OmniLight3D.new(); br_light.light_color=Color("7ce8d6")
 br_light.light_energy=0.8; br_light.omni_range=22.0
 br_light.position=Vector3(2.8,ly.call(2.8,0)+2.3,0); g.add_child(br_light)
 var crypt_light:=OmniLight3D.new(); crypt_light.light_color=Color("ffce7c")
 crypt_light.light_energy=0.7; crypt_light.omni_range=18.0
 crypt_light.position=Vector3(-3.6,ly.call(-3.6,0)+2.8,0); g.add_child(crypt_light)
 # 5. саркофаги вдоль аллеи
 for tz in [-4.8,4.8]:
  var tomb:=Node3D.new(); tomb.position=Vector3(8.4,ly.call(8.4,tz)-0.05,tz); g.add_child(tomb)
  _box(tomb,Vector3(0,0.14,0),Vector3(2.9,0.28,1.55),head,Vector3.ZERO,true,1.6)
  _box(tomb,Vector3(0,0.7,0),Vector3(2.55,0.85,1.25),brick,Vector3.ZERO,true,1.5)
  _box(tomb,Vector3(0,1.24,0),Vector3(2.75,0.22,1.44),head,Vector3.ZERO,false,1.6)
  _box(tomb,Vector3(0,1.42,0),Vector3(2.35,0.18,0.96),head,Vector3.ZERO,false,1.4)
 # 6. 26 надгробий по списку scene_2 на холмиках из могильной почвы
 var spots:Array=[
  [-3.2,-5.2,0],[-0.4,-6.2,1],[-3.8,-8.8,2],[0.2,-9.8,0],
  [5.8,-5.6,0],[8.6,-8.4,1],[5.4,-10.4,2],[10.8,-5.8,0],
  [-6.6,-7.8,1],[-1.4,-12.0,0],[6.6,-12.8,1],[11.6,-9.2,2],[-5.0,-11.4,0],
  [-3.0,5.4,1],[-0.2,6.4,0],[-3.6,9.0,0],[0.4,10.2,2],
  [5.8,5.8,1],[8.8,8.6,0],[5.2,10.8,0],[10.6,5.6,1],
  [-6.8,7.6,2],[-1.2,12.2,1],[6.4,12.8,0],[11.4,9.4,0],[-4.8,11.4,1]]
 for sp in spots:
  var stn:=Node3D.new(); stn.position=Vector3(sp[0],ly.call(sp[0],sp[1])-0.04,sp[1])
  stn.rotation=Vector3((rng.next()-0.5)*0.14,(rng.next()-0.5)*0.45+PI*0.5,(rng.next()-0.5)*0.16)
  g.add_child(stn)
  var mound:=MeshInstance3D.new(); var cm2:=SphereMesh.new()
  cm2.radius=0.68; cm2.height=1.36; cm2.radial_segments=12; cm2.rings=8; cm2.is_hemisphere=true
  mound.mesh=cm2; mound.material_override=soil
  mound.scale=Vector3(0.82,0.38,1.55); mound.position=Vector3(0,-0.02,0.92); stn.add_child(mound)
  _box(stn,Vector3(0,0.09,0),Vector3(0.95,0.2,0.42),head,Vector3.ZERO,false,1.2)
  if sp[2]==0: # плита с округлым верхом: профиль как в scene_2
   var sst:=SurfaceTool.new(); sst.begin(Mesh.PRIMITIVE_TRIANGLES)
   var prof:Array=[Vector2(-0.38,0),Vector2(0.38,0),Vector2(0.38,0.98)]
   for k in range(1,6):
    var t:=float(k)/6.0
    prof.append(Vector2(lerpf(0.38,0.0,t),0.98+sin(t*PI*0.5)*0.62))
   for k in range(5,0,-1):
    var t:=float(k)/6.0
    prof.append(Vector2(-lerpf(0.38,0.0,t),0.98+sin(t*PI*0.5)*0.62))
   prof.append(Vector2(-0.38,0.98))
   var center:=Vector2(0,0.7)
   for zz in [-0.09,0.09]:
    for k in prof.size():
     var p0:Vector2=prof[k]; var p1:Vector2=prof[(k+1)%prof.size()]
     var order:Array=[center,p1,p0] if zz>0 else [center,p0,p1] # v78: clockwise
     for pv in order:
      sst.set_normal(Vector3(0,0,signf(zz))); sst.set_uv(pv*0.8)
      sst.add_vertex(Vector3(pv.x,pv.y+0.18,zz))
   for k in prof.size():
    var p0:Vector2=prof[k]; var p1:Vector2=prof[(k+1)%prof.size()]
    var nrm:=Vector3(p1.y-p0.y,-(p1.x-p0.x),0).normalized()
    if nrm.dot(Vector3(p0.x,p0.y-0.7,0))<0:nrm=-nrm
    for vtx in [Vector3(p0.x,p0.y+0.18,-0.09),Vector3(p1.x,p1.y+0.18,0.09),
      Vector3(p1.x,p1.y+0.18,-0.09),Vector3(p0.x,p0.y+0.18,-0.09),
      Vector3(p0.x,p0.y+0.18,0.09),Vector3(p1.x,p1.y+0.18,0.09)]:
     sst.set_normal(nrm); sst.set_uv(Vector2(vtx.x,vtx.y)*0.8); sst.add_vertex(vtx)
   sst.generate_tangents()
   var slab:=MeshInstance3D.new(); slab.mesh=sst.commit(); slab.material_override=head
   stn.add_child(slab)
   var sbody:=StaticBody3D.new(); var scs:=CollisionShape3D.new()
   var sbs:=BoxShape3D.new(); sbs.size=Vector3(0.8,1.6,0.24); scs.shape=sbs
   scs.position.y=0.9; sbody.add_child(scs); stn.add_child(sbody)
  elif sp[2]==1: # кельтский крест, кольцо не у всех
   _box(stn,Vector3(0,1.02,0),Vector3(0.24,1.72,0.18),head,Vector3.ZERO,true,1.2)
   _box(stn,Vector3(0,1.38,0),Vector3(1.02,0.22,0.18),head,Vector3.ZERO,false,1.2)
   if rng.next()>0.45:
    var ring:=MeshInstance3D.new(); var rm2:=TorusMesh.new()
    rm2.inner_radius=0.232; rm2.outer_radius=0.328; rm2.rings=18; rm2.ring_segments=7
    ring.mesh=rm2; ring.material_override=head; ring.rotation.x=PI*0.5 # v78: кольцо креста в плоскости креста
    ring.position.y=1.38; stn.add_child(ring)
  else: # обелиск
   _box(stn,Vector3(0,0.42,0),Vector3(0.76,0.52,0.76),head,Vector3.ZERO,true,1.2)
   _cyl(stn,Vector3(0,1.68,0),0.26,2.05,head,Vector3(0,PI*0.25,0),0.08/0.26,4)
 # 7. туман: 14 билборд-спрайтов с радиальным градиентом, opacity ~0.36
 var mist_img:=Image.create(128,128,false,Image.FORMAT_RGBA8)
 for yy in 128:
  for xx in 128:
   var d:=Vector2(xx-64,yy-64).length()
   var col:=Color(0.78,0.89,0.87,0.4)
   if d>4.0:
    var t:=clampf((d-4.0)/56.0,0.0,1.0)
    col=Color(0.78,0.89,0.87,0.4).lerp(Color(0.59,0.73,0.71,0.16),minf(t/0.55,1.0)) if t<0.55 \
     else Color(0.59,0.73,0.71,0.16).lerp(Color(0.53,0.67,0.66,0.0),(t-0.55)/0.45)
   mist_img.set_pixel(xx,yy,col)
 var mist_m:=StandardMaterial3D.new()
 mist_m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mist_m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 mist_m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
 mist_m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
 mist_m.albedo_texture=ImageTexture.create_from_image(mist_img)
 mist_m.albedo_color=Color(1,1,1,0.9)
 for i in 14:
  var lx:=(rng.next()-0.5)*24.0; var lz:=(rng.next()-0.5)*22.0
  var puff:=MeshInstance3D.new(); var qm:=QuadMesh.new()
  puff.position=Vector3(lx,ly.call(lx,lz)+0.85+rng.next()*0.75,lz)
  qm.size=Vector2(7.5+rng.next()*4.5,2.3+rng.next()*1.1)
  puff.mesh=qm; puff.material_override=mist_m.duplicate()
  puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  g.add_child(puff); mist_puffs.append([puff,puff.position,float(i)])
func _glade()->void:
 # buildWildflowerGlade дословно, mulberry32(4417): лужа-купалка волнистым
 # овалом, камни по краю, 120 куртин цветов по 5 лепестков, ягодные кусты,
 # бревно. Камни-укрытия от чаржа (v68) — наша добавка поверх scene_2.
 var rng:=Mulberry.new(4417)
 var g:=Node3D.new(); g.name="WildflowerGlade"
 var base_y:=ground_h(GLADE_X,GLADE_Z)
 g.position=Vector3(GLADE_X,base_y,GLADE_Z); add_child(g)
 var ly:=func(lx:float,lz:float)->float:return ground_h(GLADE_X+lx,GLADE_Z+lz)-base_y
 var sun:=OmniLight3D.new(); sun.light_color=Color("ffe29c")
 sun.light_energy=0.7; sun.omni_range=36.0; sun.position=Vector3(0,6.2,0); g.add_child(sun)
 # озеро-лужа у кабанов: makeWavyOval, 28 точек, wobble 0.14, seedOff 0.8
 var puddle_x:=3.2; var puddle_z:=-2.2
 var puddle_y:float=ly.call(puddle_x,puddle_z)
 for cfg in [[3.2,2.55,0.05,"423526",0.96,0.0],[2.55,2.0,0.085,"4d655e",0.14,0.35]]:
  var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
  var ring:Array=[]
  for i in 29:
   var ang:=float(i)/28.0*TAU
   var w:=1.0+sin(ang*3.0+0.8)*0.14+cos(ang*5.0-0.8*0.7)*(0.14*0.55)
   ring.append(Vector3(cos(ang)*cfg[0]*w,0,-sin(ang)*cfg[1]*w))
  for i in 28:
   for vtx in [Vector3.ZERO,ring[i+1],ring[i]]:
    st.set_normal(Vector3.UP); st.add_vertex(vtx)
  var disc:=MeshInstance3D.new(); disc.name="BoarPuddle" if cfg[3]=="4d655e" else "BoarPuddleMud"
  disc.mesh=st.commit()
  var m:=_mat(cfg[3],cfg[4]); m.metallic=cfg[5]; m.metallic_specular=0.25
  disc.material_override=m
  disc.position=Vector3(puddle_x,puddle_y+cfg[2],puddle_z); g.add_child(disc)
 var rim_m:=_mat("6b7064",0.94)
 for i in 6: # камни по краю лужи
  var ang:=float(i)/6.0*TAU+0.4
  var rx:=puddle_x+cos(ang)*(2.6+rng.next()*0.55)
  var rz:=puddle_z+sin(ang)*(2.1+rng.next()*0.45)
  var stn:=MeshInstance3D.new(); stn.mesh=_rock_mesh(310+i*19,0)
  stn.material_override=rim_m
  var sc:=0.28+rng.next()*0.26
  stn.scale=Vector3(sc*1.3,sc*0.6,sc)
  stn.position=Vector3(rx,ly.call(rx,rz)+0.02,rz)
  stn.rotation.y=rng.next()*PI
  g.add_child(stn)
 # v68: большие камни у полянки — укрытие от чаржа кабана: уворачиваешься
 # за камень, кабан по прямой бьётся об него и оглушается со звёздочками
 var rock_i:=0
 for rp in [[-3.6,-0.8,1.9,7],[0.6,4.8,1.65,13],[6.6,0.8,2.1,21]]:
  rock_i+=1
  var rock:=MeshInstance3D.new(); rock.name="BoarRock%d"%rock_i
  rock.mesh=AncientOak.mossy_rock_mesh(rp[3],2)
  rock.material_override=_stone_mat()
  var rs:float=rp[2]
  rock.scale=Vector3(rs*0.92,rs*1.02,rs*0.92)
  rock.rotation.y=float(rp[3])*0.7
  rock.rotation.z=0.10 if rock_i%2==0 else -0.08
  rock.position=Vector3(rp[0],ly.call(rp[0],rp[1])+rs*0.20,rp[1]) # v69: камень сидит в земле
  rock.set_meta("boar_rock",true)
  g.add_child(rock)
  var rbody:=StaticBody3D.new(); rbody.name="BoarRockBody%d"%rock_i
  # v70: коллайдер по самому мешу камня, а не сфера внутри него — сфера
  # r=rs*0.68 была на ~0.5 м уже видимого камня, и рыло кабана при
  # оглушении заходило внутрь меша. Выпуклая оболочка вершин меша:
  # кабан (и герой) останавливаются ровно у видимой поверхности.
  rbody.position=rock.position
  rbody.rotation=rock.rotation
  rbody.set_meta("boar_rock",true)
  var rcs:=CollisionShape3D.new(); var rss:=ConvexPolygonShape3D.new()
  var rverts:PackedVector3Array=(rock.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
  var rpts:=PackedVector3Array()
  for v in rverts:rpts.append(v*rock.scale)
  rss.points=rpts; rcs.shape=rss; rbody.add_child(rcs); g.add_child(rbody)
 # цветы: 120 куртин, 2-3 цветка, 5 лепестков + золотая серединка
 var petal_cols:Array=[Color("f2cb52"),Color("e48ea8"),Color("ba96dc"),Color("f6efe0"),Color("e87856")]
 var stems:Array=[]; var petals:Array=[]; var petal_cols_i:Array=[]
 var discs:Array=[]; var base_leaves:Array=[]
 for i in 120:
  var ang:=rng.next()*TAU; var rad:=pow(rng.next(),0.66)*11.4
  var cx:=cos(ang)*rad; var cz:=sin(ang)*rad
  if Vector2(cx-puddle_x,cz-puddle_z).length()<3.45:continue
  if Vector2(cx+4.2,cz-3.4).length()<2.25:continue
  var clump:=2+(i%2)
  for k in clump:
   var fx:=cx+(rng.next()-0.5)*0.52
   var fz:=cz+(rng.next()-0.5)*0.52
   var fy:float=ly.call(fx,fz)
   var sc:=0.8+rng.next()*0.7
   var origin:=Vector3(fx,fy,fz)
   stems.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*sc),origin+Vector3(0,0.2*sc,0)))
   if k==0:
    for lf in 2:
     var lrot:=Basis.from_euler(Vector3(-PI*0.36,float(lf)*2.4+rng.next(),0),EULER_ORDER_YXZ)
     base_leaves.append(Transform3D(lrot.scaled(Vector3.ONE*sc),origin+Vector3(0,0.09*sc,0)))
   var head_rot:=Basis.from_euler(Vector3((rng.next()-0.5)*0.38,rng.next()*TAU,(rng.next()-0.5)*0.38),EULER_ORDER_XYZ)
   var head_xf:=Transform3D(head_rot.scaled(Vector3.ONE*sc),origin+Vector3(0,0.41*sc,0))
   for petal in 5:
    var prot:=Basis(Vector3.UP,float(petal)/5.0*TAU)*Basis(Vector3.RIGHT,-PI*0.44)
    petals.append(head_xf*Transform3D(prot,Vector3.ZERO))
    petal_cols_i.append(petal_cols[i%petal_cols.size()])
   discs.append(head_xf*Transform3D(Basis.IDENTITY,Vector3(0,0.015,0)))
 var stem_mesh:=CylinderMesh.new(); stem_mesh.top_radius=0.015; stem_mesh.bottom_radius=0.022
 stem_mesh.height=0.42; stem_mesh.radial_segments=4
 var stem_m:=_mat("446b28",0.88); stem_m.cull_mode=BaseMaterial3D.CULL_DISABLED
 _multimesh_local(g,stem_mesh,stems,stem_m,[])
 var petal_st:=SurfaceTool.new(); petal_st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for k in 5:
  var a0:=float(k)/5.0*TAU; var a1:=float(k+1)/5.0*TAU
  for vtx in [Vector3(0,0.085,0),
    Vector3(cos(a0)*0.085*0.85,0.085+sin(a0)*0.085*1.35,0),
    Vector3(cos(a1)*0.085*0.85,0.085+sin(a1)*0.085*1.35,0)]:
   petal_st.set_normal(Vector3.BACK); petal_st.add_vertex(vtx)
 var petal_m:=_mat("ffffff",0.72); petal_m.cull_mode=BaseMaterial3D.CULL_DISABLED
 _multimesh_local(g,petal_st.commit(),petals,petal_m,petal_cols_i)
 var disc_mesh:=SphereMesh.new(); disc_mesh.radius=0.052; disc_mesh.height=0.104
 disc_mesh.radial_segments=6; disc_mesh.rings=4
 _multimesh_local(g,disc_mesh,discs,_mat("d49422",0.82),[])
 var leaf_st:=SurfaceTool.new(); leaf_st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for k in 5:
  var a0:=float(k)/5.0*TAU; var a1:=float(k+1)/5.0*TAU
  for vtx in [Vector3.ZERO,
    Vector3(cos(a0)*0.11*0.55,sin(a0)*0.11*1.5,0),
    Vector3(cos(a1)*0.11*0.55,sin(a1)*0.11*1.5,0)]:
   leaf_st.set_normal(Vector3.BACK); leaf_st.add_vertex(vtx)
 _multimesh_local(g,leaf_st.commit(),base_leaves,stem_m,[])
 # ягодные кусты по краю: 10 кустов, 6 долей листвы, 7 ягод
 var berry_m:=_mat("c8424c",0.45)
 for i in 10:
  var ang:=float(i)/10.0*TAU+0.28
  var bx:=cos(ang)*(10.3+rng.next()*2.2); var bz:=sin(ang)*(9.5+rng.next()*2.1)
  var bush:=Node3D.new(); bush.position=Vector3(bx,ly.call(bx,bz)+0.38,bz); g.add_child(bush)
  for k in 6:
   var lobe:=MeshInstance3D.new(); lobe.mesh=AncientOak.leaf_cluster_mesh()
   lobe.material_override=AncientOak.leaf_material()
   var ls:=0.62+rng.next()*0.26
   var is_top:=k>=4
   lobe.scale=Vector3(ls*1.15,ls*(1.0 if is_top else 0.92),ls*1.15)
   lobe.position=Vector3(
    (rng.next()-0.5)*0.35 if is_top else cos(float(k)/4.0*TAU)*0.42,
    0.32+rng.next()*0.14 if is_top else rng.next()*0.16,
    (rng.next()-0.5)*0.35 if is_top else sin(float(k)/4.0*TAU)*0.42)
   lobe.rotation=Vector3((rng.next()-0.5)*0.55,rng.next()*TAU,(rng.next()-0.5)*0.55)
   bush.add_child(lobe)
  for berry in 7:
   var ba:=float(berry)/7.0*TAU+rng.next()*0.5; var br:=0.28+rng.next()*0.36
   var dot:=MeshInstance3D.new(); var sm:=SphereMesh.new()
   sm.radius=0.062; sm.height=0.124; sm.radial_segments=6; sm.rings=5
   dot.mesh=sm; dot.material_override=berry_m
   dot.position=Vector3(cos(ba)*br,0.08+rng.next()*0.32,sin(ba)*br); bush.add_child(dot)
 # бревно для фуражировки у полянки
 _fallen_log(self,GLADE_X-4.2,GLADE_Z+3.4,0.45,3.8,8812)
func _multimesh_local(parent:Node,mesh:Mesh,list:Array,mat:Material,colors:Array)->void:
 if list.is_empty():return
 var mm:=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D
 if not colors.is_empty():mm.use_colors=true
 mm.mesh=mesh; mm.instance_count=list.size()
 for i in list.size():
  mm.set_instance_transform(i,list[i])
  if not colors.is_empty():mm.set_instance_color(i,colors[i])
 var mi:=MultiMeshInstance3D.new(); mi.multimesh=mm
 var m2:Material=mat
 if not colors.is_empty() and mat is StandardMaterial3D:
  m2=mat.duplicate(); m2.vertex_color_use_as_albedo=true
 mi.material_override=m2
 mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mi.extra_cull_margin=30.0; parent.add_child(mi)

# v74 по scene_2: рунные фонари-столбы, светящиеся колокольчики, грибы
var bell_rigs:Array=[]
func _rune_lantern(x:float,z:float,yaw:float,has_light:bool)->void:
 # buildRuneLanternPillar: столб 1.2 м из речного камня, руна-плакетка, пламя
 var g:=Node3D.new(); g.name="RuneLantern"
 g.position=Vector3(x,ground_h(x,z)-0.08,z); g.rotation.y=yaw; add_child(g)
 var stone:=_river_stone_mat(); stone.vertex_color_use_as_albedo=false
 _box(g,Vector3(0,0.11,0),Vector3(0.62,0.22,0.62),stone,Vector3.ZERO,true)
 _cyl(g,Vector3(0,0.64,0),0.27,0.92,stone,Vector3(0,PI*0.25,0),0.22/0.27,4)
 _box(g,Vector3(0,1.14,0),Vector3(0.54,0.14,0.54),stone)
 var rune_m:=StandardMaterial3D.new()
 rune_m.albedo_texture=preload("res://assets/forest/rune_emblem.webp")
 rune_m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 rune_m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 rune_m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
 for side in [1.0,-1.0]:
  var plaque:=MeshInstance3D.new(); var qm:=QuadMesh.new()
  qm.size=Vector2(0.32,0.36); plaque.mesh=qm; plaque.material_override=rune_m
  plaque.position=Vector3(0,0.66,side*0.215)
  if side<0:plaque.rotation.y=PI
  plaque.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(plaque)
 var outer_m:=StandardMaterial3D.new(); outer_m.albedo_color=Color(1.0,0.68,0.24,0.88)
 outer_m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 outer_m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 outer_m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
 var flame:=MeshInstance3D.new(); var fm:=CylinderMesh.new()
 fm.top_radius=0.0; fm.bottom_radius=0.11; fm.height=0.32; fm.radial_segments=6
 flame.mesh=fm; flame.material_override=outer_m; flame.position.y=1.36
 flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(flame)
 var core_m:=StandardMaterial3D.new(); core_m.albedo_color=Color("fff3b8")
 core_m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 var core:=MeshInstance3D.new(); var cm:=CylinderMesh.new()
 cm.top_radius=0.0; cm.bottom_radius=0.058; cm.height=0.2; cm.radial_segments=5
 core.mesh=cm; core.material_override=core_m; core.position.y=1.32
 core.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(core)
 if has_light:
  var li:=OmniLight3D.new(); li.light_color=Color("ffbd5e"); li.light_energy=0.75
  li.omni_range=12.5; li.position.y=1.52; g.add_child(li)
# buildSculptedLeafGeo: ланцетный лист с аркой и V-складкой (единичный, масштабируется)
func _sculpted_leaf_geo()->ArrayMesh:
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var verts:Array=[]
 for iy in 13:
  var t:=float(iy)/12.0
  var blade:=sin(pow(t,0.68)*PI)
  var width_profile:=0.18+(t/0.08)*0.22 if t<0.08 else maxf(0.02,blade)
  for ix in 5:
   var px:=(float(ix)/4.0-0.5) # maxW=1
   var u_norm:=absf(px/0.5)
   verts.append([Vector3(px*width_profile,sin(t*PI)*0.35-t*t*0.19+u_norm*0.032*blade,pow(t,0.92)),
    Vector2(float(ix)/4.0,1.0-t)])
 for iy in 12:
  for ix in 4:
   var a0:=iy*5+ix
   for idx in [a0,a0+1,a0+6,a0,a0+6,a0+5]:
    st.set_normal(Vector3.UP); st.set_uv(verts[idx][1]); st.add_vertex(verts[idx][0])
 st.generate_normals()
 return st.commit()
func _lathe_geo(profile:Array,segs:int,scallop:bool=false)->ArrayMesh:
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var rings:Array=[]
 for pt in profile:
  var ring:Array=[]
  for k in segs+1:
   var ang:=float(k)/float(segs)*TAU
   var r:float=pt.x; var y:float=pt.y
   if scallop and r>0.14:
    var flare:=clampf((-y-0.17)/0.28,0.0,1.0)
    y+=cos(ang*6.0)*0.042*flare
    r*=1.0+cos(ang*6.0)*0.11*flare
   ring.append(Vector3(cos(ang)*r,y,sin(ang)*r))
  rings.append(ring)
 for i in profile.size()-1:
  for k in segs:
   for vtx in [rings[i][k],rings[i+1][k],rings[i+1][k+1],rings[i][k],rings[i+1][k+1],rings[i][k+1]]:
    st.add_vertex(vtx)
 st.generate_normals()
 return st.commit()
func _bellflower(x:float,z:float,sc:float,seed:int,has_light:bool)->void:
 # buildGlowingBellFlower: розетка листьев, дуговой стебель, колокольчик-чаша
 var rng:=Mulberry.new(seed)
 var g:=Node3D.new(); g.name="Bellflower"
 g.position=Vector3(x,ground_h(x,z)-0.04,z); g.rotation.y=rng.next()*TAU
 add_child(g)
 var stem_m:=_mat("3b7542",0.65); stem_m.cull_mode=BaseMaterial3D.CULL_DISABLED
 var leaf_m:=StandardMaterial3D.new()
 leaf_m.albedo_texture=preload("res://assets/forest/bell_leaf.webp")
 leaf_m.roughness=0.58; leaf_m.metallic=0.02
 leaf_m.cull_mode=BaseMaterial3D.CULL_DISABLED
 var leaf_geo:=_sculpted_leaf_geo()
 for i in 6:
  var leaf:=MeshInstance3D.new(); leaf.mesh=leaf_geo; leaf.material_override=leaf_m
  leaf.scale=Vector3(0.24*sc,0.74*sc,0.74*sc)
  leaf.rotation.y=float(i)/6.0*TAU+0.18; leaf.position.y=0.03*sc
  g.add_child(leaf)
 for i in 4:
  var leaf2:=MeshInstance3D.new(); leaf2.mesh=leaf_geo; leaf2.material_override=leaf_m
  leaf2.scale=Vector3(0.18*sc,0.5*sc,0.5*sc)
  leaf2.rotation.y=float(i)/4.0*TAU+0.56; leaf2.position.y=0.05*sc
  g.add_child(leaf2)
 var pivot:=Node3D.new(); g.add_child(pivot)
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var curve_pts:Array=[]
 for pt in [[0,-0.32],[0.01,0.1],[0.06,0.62],[0.24,1.08],[0.5,1.24],[0.68,1.15],[0.72,1.02]]:
  curve_pts.append(Vector3(pt[0]*sc,pt[1]*sc,0))
 TreeMesh.tube(st,curve_pts,[0.026*sc,0.026*sc,0.026*sc,0.026*sc,0.026*sc,0.026*sc,0.026*sc],12,0.01)
 var stem:=MeshInstance3D.new(); stem.mesh=st.commit(); stem.material_override=stem_m; pivot.add_child(stem)
 var blossom:=Node3D.new(); blossom.position=Vector3(0.72*sc,1.02*sc,0)
 # ось колокольчика вдоль касательной стебля в конце дуги
 var tangent:=Vector3(0.72-0.68,1.02-1.15,0).normalized()
 blossom.basis=Basis(Quaternion(Vector3.DOWN,tangent))
 pivot.add_child(blossom)
 var cup_profile:Array=[]
 for pt in [[0,0.065],[0.0255,0.065],[0.0307,0.03],[0.0507,-0.005],[0.095,-0.038],[0.118,-0.062],[0.075,-0.075]]:
  cup_profile.append(Vector2(pt[0]*sc,pt[1]*sc))
 var cup:=MeshInstance3D.new(); cup.mesh=_lathe_geo(cup_profile,18)
 cup.material_override=stem_m; blossom.add_child(cup)
 for sep in 6:
  var sa:=float(sep)/6.0*TAU
  var sepal:=MeshInstance3D.new(); sepal.mesh=leaf_geo; sepal.material_override=stem_m
  sepal.scale=Vector3(0.068*sc,0.2*sc,0.2*sc)
  sepal.position=Vector3(cos(sa)*0.042*sc,-0.028*sc,sin(sa)*0.042*sc)
  sepal.rotation=Vector3(0.42,atan2(cos(sa),sin(sa)),0)
  blossom.add_child(sepal)
 var bell_m:=StandardMaterial3D.new(); bell_m.albedo_color=Color(0.43,0.78,1.0,0.94)
 bell_m.emission_enabled=true; bell_m.emission=Color("2ca6ff")
 bell_m.emission_energy_multiplier=0.98; bell_m.roughness=0.26
 bell_m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 bell_m.cull_mode=BaseMaterial3D.CULL_DISABLED
 var bell_profile:Array=[]
 for pt in [[0,-0.015],[0.068,-0.03],[0.105,-0.06],[0.148,-0.15],[0.184,-0.27],[0.258,-0.38],[0.338,-0.45]]:
  bell_profile.append(Vector2(pt[0]*sc,pt[1]*sc))
 var bell:=MeshInstance3D.new(); bell.mesh=_lathe_geo(bell_profile,24,true)
 bell.material_override=bell_m; blossom.add_child(bell)
 var core_m:=StandardMaterial3D.new(); core_m.albedo_color=Color("e6fcff")
 core_m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 var core:=MeshInstance3D.new(); var csm:=SphereMesh.new()
 csm.radius=0.068*sc; csm.height=0.136*sc; csm.radial_segments=10; csm.rings=8
 core.mesh=csm; core.material_override=core_m; core.position.y=-0.31*sc; blossom.add_child(core)
 var bead_m:=StandardMaterial3D.new(); bead_m.albedo_color=Color.WHITE
 bead_m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 var bead:=MeshInstance3D.new(); var bsm:=SphereMesh.new()
 bsm.radius=0.03*sc; bsm.height=0.06*sc; bsm.radial_segments=8; bsm.rings=6
 bead.mesh=bsm; bead.material_override=bead_m; bead.position.y=-0.43*sc; blossom.add_child(bead)
 var halo_m:=StandardMaterial3D.new()
 halo_m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 halo_m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 halo_m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
 halo_m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
 halo_m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
 halo_m.albedo_texture=preload("res://assets/forest/bell_glow.webp")
 halo_m.albedo_color=Color(0.43,0.78,1.0,0.56)
 var halo:=MeshInstance3D.new(); var hqm:=QuadMesh.new()
 hqm.size=Vector2(1.55*sc,1.55*sc); halo.mesh=hqm; halo.material_override=halo_m
 halo.position.y=-0.27*sc
 halo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; blossom.add_child(halo)
 if has_light:
  var li:=OmniLight3D.new(); li.light_color=Color("66ccff"); li.light_energy=0.55
  li.omni_range=8.0; li.position.y=-0.3*sc; blossom.add_child(li)
 bell_rigs.append([pivot,rng.next()*TAU,x,z])
func _mushroom_cluster(x:float,z:float,seed:int)->void:
 # buildMushroomCluster: 3-5 грибов, коричневые шляпки-чаши
 var rng:=Mulberry.new(seed)
 var g:=Node3D.new(); g.name="Mushrooms"
 g.position=Vector3(x,ground_h(x,z)-0.03,z); add_child(g)
 var stem_m:=_mat("d8ccb4",0.85)
 var cap_cols:Array=["a87d56","8d6648","b8946e","7e634c"]
 var count:=3+int(rng.next()*3.0)
 for i in count:
  var ang:=float(i)/float(count)*TAU+rng.next()*0.6
  var d:=0.0 if i==0 else 0.14+rng.next()*0.24
  var sc:=1.05+rng.next()*0.35 if i==0 else 0.55+rng.next()*0.45
  var h:=0.24*sc
  var tilt:=(rng.next()-0.5)*0.16
  _cyl(g,Vector3(cos(ang)*d,h*0.5,sin(ang)*d),0.052*sc,h,stem_m,Vector3(0,0,tilt),0.035/0.052,7)
  var cap_m:=_mat(cap_cols[int(rng.next()*4.0)%4],0.72)
  var profile:Array=[]
  for pt in [[0,0.09],[0.08,0.08],[0.14,0.035],[0.16,0.0]]:
   profile.append(Vector2(pt[0]*sc,pt[1]*sc))
  var cap:=MeshInstance3D.new(); cap.mesh=_lathe_geo(profile,9)
  cap.material_override=cap_m
  cap.position=Vector3(cos(ang)*d-sin(tilt)*h*0.35,h*0.94,sin(ang)*d)
  cap.rotation.z=tilt*0.8
  g.add_child(cap)
func _props()->void:
 for cfg in [[path_x(11.5)+2.35,11.5,-0.35,true],[path_x(5.2)-2.3,5.2,0.38,false],
   [path_x(-2.6)+2.4,-2.6,-0.4,false],[path_x(-11.2)-2.35,-11.2,0.28,false],
   [-5.1,-0.5,-0.8,true],[-15.2,-4.6,0.9,false]]:
  _rune_lantern(cfg[0],cfg[1],cfg[2],cfg[3])
 var bells:Array=[[path_x(9.2)-3.0,9.2,1.15,true],[path_x(7.8)+3.1,7.8,1.0,false],
  [path_x(2.4)-3.3,2.4,0.95,false],[path_x(-5.2)+3.1,-5.2,1.08,false],
  [arch_x()-3.4,ARCH_Z+1.4,1.12,true],[arch_x()+3.3,ARCH_Z+1.1,0.96,false],
  [stream_x(4.8)+2.5,4.8,1.04,false],[stream_x(1.5)-3.05,1.75,0.98,false],
  [-7.2,-3.2,0.92,false],[-14.8,-2.4,1.05,false],
  [path_x(12.8)+2.9,12.8,0.92,false],[path_x(-9.0)-3.4,-9.0,1.02,false],
  [GRAVEYARD_X+GRAVEYARD_RADIUS+2.8,GRAVEYARD_Z+4.4,0.95,false],
  [GRAVEYARD_X+GRAVEYARD_RADIUS+2.6,GRAVEYARD_Z-4.2,0.95,false]]
 for i in bells.size():
  var b:Array=bells[i]; _bellflower(b[0],b[1],b[2],7200+i*53,b[3])
 var shrooms:Array=[[path_x(10.2)-3.8,10.2],[path_x(9.4)-4.9,9.4],[path_x(7.4)+3.9,7.4],
  [path_x(1.8)-4.2,1.8],[path_x(-2.8)+4.1,-2.8],[path_x(-7.8)-3.6,-7.8],
  [arch_x()-3.1,ARCH_Z+0.4],[arch_x()+3.0,ARCH_Z-0.5],[stream_x(2.4)+2.6,2.4],
  [-8.4,4.2],[-13.8,-5.8],[GLADE_X-4.5,GLADE_Z+3.8]]
 for i in shrooms.size():_mushroom_cluster(shrooms[i][0],shrooms[i][1],9300+i*37)

# ---------- ущелье водопадов (v71, по референсу 1000082953) ----------
var gorge_birds:Array=[]
func _copper_mat()->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=Color("a05c33"); m.metallic=0.78; m.roughness=0.42
 return m
func _dome(parent:Node,pos:Vector3,r:float)->void:
 # медный купол с рёбрами, барабаном и шпилем, как на референсе
 var copper:=_copper_mat()
 var trim:=_mat("d8c9a3",0.8)
 var drum:=MeshInstance3D.new(); var dc:=CylinderMesh.new()
 dc.top_radius=r*0.98; dc.bottom_radius=r*1.04; dc.height=r*0.34; dc.radial_segments=16
 drum.mesh=dc; drum.material_override=trim; drum.position=pos; parent.add_child(drum)
 var dome:=MeshInstance3D.new(); var sm:=SphereMesh.new()
 sm.radius=r; sm.height=r*2.0; sm.radial_segments=24; sm.rings=12; sm.is_hemisphere=true
 dome.mesh=sm; dome.material_override=copper
 dome.position=pos+Vector3.UP*r*0.17; dome.scale.y=0.82; parent.add_child(dome)
 for i in 8: # рёбра купола
  var a:=float(i)/8.0*TAU
  var rib:=MeshInstance3D.new(); var tm:=TorusMesh.new()
  tm.inner_radius=r*0.985; tm.outer_radius=r*1.015; tm.rings=24; tm.ring_segments=6
  rib.mesh=tm; rib.material_override=copper
  rib.position=dome.position; rib.rotation.y=a; rib.scale=Vector3(1,0.82,1)
  parent.add_child(rib)
 var fin:=MeshInstance3D.new(); var cone:=CylinderMesh.new()
 cone.top_radius=0.0; cone.bottom_radius=r*0.10; cone.height=r*0.55; cone.radial_segments=10
 fin.mesh=cone; fin.material_override=copper
 fin.position=pos+Vector3.UP*(r*0.17+r*0.82+r*0.24); parent.add_child(fin)
 var ball:=MeshInstance3D.new(); var bs:=SphereMesh.new()
 bs.radius=r*0.09; bs.height=r*0.18; bs.radial_segments=12; bs.rings=6
 ball.mesh=bs; ball.material_override=copper
 ball.position=pos+Vector3.UP*(r*0.17+r*0.82+r*0.06); parent.add_child(ball)
func _arch_window(parent:Node,pos:Vector3,yaw:float,lit:bool,scale_w:=1.0)->void:
 # арочное окно: тёмный или тёпло светящийся проём с наличником
 var trim:=_mat("d8c9a3",0.85)
 var glass:=StandardMaterial3D.new()
 if lit:
  glass.albedo_color=Color("ffca7a"); glass.emission_enabled=true
  glass.emission=Color("ff9a3c"); glass.emission_energy_multiplier=1.5
 else:
  glass.albedo_color=Color("1c2422"); glass.roughness=0.35; glass.metallic=0.2
 var g:=Node3D.new(); g.position=pos; g.rotation.y=yaw; parent.add_child(g)
 _box(g,Vector3(0,0,-0.03),Vector3(0.62*scale_w,1.15*scale_w,0.08),trim)
 _box(g,Vector3(0,-0.06,0.02),Vector3(0.46*scale_w,1.0*scale_w,0.08),glass)
 var top:=MeshInstance3D.new(); var cm:=CylinderMesh.new()
 cm.top_radius=0.23*scale_w; cm.bottom_radius=0.23*scale_w; cm.height=0.08; cm.radial_segments=14
 top.mesh=cm; top.material_override=glass
 top.position=Vector3(0,0.44*scale_w,0.02); top.rotation.x=PI/2; g.add_child(top)
 _box(g,Vector3(0,-0.06,0.07),Vector3(0.045,1.0*scale_w,0.03),trim)
func _tower(parent:Node,x:float,z:float,h:float,r:float,face_yaw:float)->void:
 var base_y:=surface_h(x,z)
 var g:=Node3D.new(); g.name="GorgeTower_%d_%d"%[int(x*10.0),int(z*10.0)]; g.position=Vector3(x,base_y-0.4,z); parent.add_child(g)
 var stone:=_stone_mat().duplicate(); stone.albedo_color=Color(1.42,1.36,1.26); var trim:=_mat("d8c9a3",0.85)
 var body:=MeshInstance3D.new(); var cm:=CylinderMesh.new()
 cm.top_radius=r*0.92; cm.bottom_radius=r*1.08; cm.height=h; cm.radial_segments=18
 body.mesh=cm; body.material_override=stone; body.position.y=h*0.5; g.add_child(body)
 var plinth:=MeshInstance3D.new(); var pm:=CylinderMesh.new()
 pm.top_radius=r*1.22; pm.bottom_radius=r*1.38; pm.height=0.7; pm.radial_segments=18
 plinth.mesh=pm; plinth.material_override=stone; plinth.position.y=0.35; g.add_child(plinth)
 for fy in [0.38,0.68]: # карнизы этажей
  var ring:=MeshInstance3D.new(); var rm:=CylinderMesh.new()
  rm.top_radius=r*1.02; rm.bottom_radius=r*1.02; rm.height=0.20; rm.radial_segments=18
  ring.mesh=rm; ring.material_override=trim; ring.position.y=h*fy; g.add_child(ring)
 _dome(g,Vector3(0,h+0.15,0),r*1.02)
 # окна по кругу на двух этажах, часть светится
 for floor_i in 2:
  var wy:=h*(0.52+0.30*float(floor_i))
  for i in 6:
   var a:=face_yaw+float(i)/6.0*TAU
   var wp:=Vector3(sin(a)*(r*0.97),wy,cos(a)*(r*0.97))
   _arch_window(g,wp,a,(i+floor_i)%3==0,0.9)
 # арочная дверь к ущелью + фонари по бокам
 var da:=face_yaw
 _arch_window(g,Vector3(sin(da)*r*1.02,1.15,cos(da)*r*1.02),da,false,1.9)
 var body_col:=StaticBody3D.new(); var cs:=CollisionShape3D.new()
 var cyl:=CylinderShape3D.new(); cyl.radius=r*1.05; cyl.height=h
 cs.shape=cyl; cs.position.y=h*0.5; body_col.add_child(cs); g.add_child(body_col)
func _gazebo(parent:Node,x:float,z:float)->void:
 var base_y:=surface_h(x,z)
 var g:=Node3D.new(); g.name="GorgeGazebo"; g.position=Vector3(x,base_y,z); parent.add_child(g)
 var stone:=_stone_mat().duplicate(); stone.albedo_color=Color(1.42,1.36,1.26); var trim:=_mat("d8c9a3",0.85)
 var deck:=MeshInstance3D.new(); var dm:=CylinderMesh.new()
 dm.top_radius=2.05; dm.bottom_radius=2.35; dm.height=0.55; dm.radial_segments=8
 deck.mesh=dm; deck.material_override=stone; deck.position.y=0.28; g.add_child(deck)
 var deck_col:=StaticBody3D.new(); var dcs:=CollisionShape3D.new()
 var dcyl:=CylinderShape3D.new(); dcyl.radius=2.1; dcyl.height=0.6
 dcs.shape=dcyl; dcs.position.y=0.28; deck_col.add_child(dcs); g.add_child(deck_col)
 for i in 6:
  var a:=float(i)/6.0*TAU+PI/6.0
  var cp:=Vector3(sin(a)*1.72,0,cos(a)*1.72)
  _cyl(g,cp+Vector3.UP*1.85,0.13,2.6,trim)
  _box(g,cp+Vector3.UP*0.62,Vector3(0.34,0.22,0.34),trim)
  _box(g,cp+Vector3.UP*3.08,Vector3(0.36,0.24,0.36),trim)
 var ring:=MeshInstance3D.new(); var rm:=CylinderMesh.new()
 rm.top_radius=2.02; rm.bottom_radius=2.02; rm.height=0.30; rm.radial_segments=8
 ring.mesh=rm; ring.material_override=trim; ring.position.y=3.32; g.add_child(ring)
 _dome(g,Vector3(0,3.55,0),1.98)
 for i in 3: # ступеньки к тропе (восток)
  _box(g,Vector3(2.15+float(i)*0.34,0.42-float(i)*0.17,0),Vector3(0.36,0.17,1.3),stone,Vector3.ZERO,true)
 _lantern(g,Vector3(1.55,0.62,1.15))
func _stairs(parent:Node,from:Vector3,to:Vector3,width:float)->void:
 # каменная лестница с парапетом и фонарями, ступени с коллизией
 var stone:=_stone_mat().duplicate(); stone.albedo_color=Color(1.42,1.36,1.26); var trim:=_mat("d8c9a3",0.85)
 var dir:=to-from; dir.y=0
 var length:=dir.length(); dir=dir.normalized()
 var yaw:=atan2(dir.x,dir.z)
 var side:=Vector3(dir.z,0,-dir.x)
 var steps:=maxi(4,int(ceil(absf(to.y-from.y)/0.17)))
 for i in steps:
  var t:=(float(i)+0.5)/float(steps)
  var p:Vector3=from.lerp(to,t)
  _box(parent,p,Vector3(width,0.18,length/float(steps)+0.06),stone,Vector3(0,yaw,0),true)
 for s in [-1.0,1.0]:
  for i in steps:
   if i%3!=0:continue
   var t:=(float(i)+0.5)/float(steps)
   var p:Vector3=from.lerp(to,t)+side*s*(width*0.5+0.10)
   _box(parent,p+Vector3.UP*0.42,Vector3(0.20,0.85,0.20),trim,Vector3(0,yaw,0),true)
  var rail_st:=SurfaceTool.new(); rail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
  TreeMesh.tube(rail_st,[from+side*s*(width*0.5+0.10)+Vector3.UP*0.92,
   from.lerp(to,0.5)+side*s*(width*0.5+0.10)+Vector3.UP*0.92,
   to+side*s*(width*0.5+0.10)+Vector3.UP*0.92],[0.07,0.07,0.07],7,0.02)
  var rail:=MeshInstance3D.new(); rail.mesh=rail_st.commit()
  rail.material_override=trim; parent.add_child(rail)
 _lantern(parent,from+side*(width*0.5+0.35)+Vector3.UP*0.1)
 _lantern(parent,to-side*(width*0.5+0.35)+Vector3.UP*0.1)
func _waterfall(parent:Node,pos:Vector3,top_y:float,width:float,yaw:float)->void:
 # водопад: изогнутая лента с бегущими струями + пена и туман у основания
 var g:=Node3D.new(); g.name="Waterfall_%d_%d"%[int(pos.x*10.0),int(pos.z*10.0)]; g.position=pos; g.rotation.y=yaw; parent.add_child(g)
 var height:=top_y-pos.y
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var rows:=14; var cols:=7
 for j in rows+1:
  var v:=float(j)/float(rows) # 0 верх, 1 низ
  for k in cols:
   var u:=float(k)/float(cols-1)*2.0-1.0
   var bow:=sin(v*PI*0.5)*1.15 # низ выгибается от скалы
   st.set_uv(Vector2(u*0.5+0.5,v))
   st.add_vertex(Vector3(u*width*0.5*(1.0+v*0.22),height*(1.0-v),bow))
 for j in rows:
  for k in cols-1:
   var a:=j*cols+k
   for idx in [a,a+cols,a+1,a+1,a+cols,a+cols+1]:st.add_index(idx)
 st.generate_normals()
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled, fog_disabled;
varying vec2 uv; varying vec3 w;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float vnoise(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
void vertex(){uv=UV; w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 float edge=abs(uv.x*2.0-1.0);
 float streaks=vnoise(vec2(uv.x*26.0,uv.y*3.2-TIME*1.55));
 float streaks2=vnoise(vec2(uv.x*52.0+7.0,uv.y*6.0-TIME*2.6));
 float body=smoothstep(1.0,0.55,edge+(streaks-.5)*.35);
 vec3 col=mix(vec3(.55,.72,.74),vec3(.94,.97,.96),streaks*.55+streaks2*.45);
 col=mix(col,vec3(.98),smoothstep(.72,1.0,uv.y)*.8); // пена внизу
 ALBEDO=col;
 ALPHA=body*(.52+streaks*.34)*smoothstep(0.0,.10,uv.y);
 ROUGHNESS=.18; SPECULAR=.6;
 EMISSION=vec3(.75,.85,.85)*.16;
}"""
 var mat:=ShaderMaterial.new(); mat.shader=sh
 var mi:=MeshInstance3D.new(); mi.mesh=st.commit(); mi.material_override=mat
 mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(mi)
 # пенный круг и туман у основания
 var foam:=MeshInstance3D.new(); var fm:=CylinderMesh.new()
 fm.top_radius=width*0.72; fm.bottom_radius=width*0.85; fm.height=0.07; fm.radial_segments=20
 foam.mesh=fm
 var foam_mat:=StandardMaterial3D.new()
 foam_mat.albedo_color=Color(0.92,0.96,0.94,0.75)
 foam_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA; foam_mat.roughness=0.4
 foam.material_override=foam_mat; foam.position=Vector3(0,0.05,1.15); g.add_child(foam)
 var mist:=CPUParticles3D.new(); mist.amount=26; mist.lifetime=2.4
 mist.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
 mist.emission_sphere_radius=width*0.42
 mist.direction=Vector3.UP; mist.spread=38.0
 mist.initial_velocity_min=0.35; mist.initial_velocity_max=0.9
 mist.gravity=Vector3.UP*0.22; mist.scale_amount_min=1.4; mist.scale_amount_max=3.0
 var mm:=SphereMesh.new(); mm.radius=0.16; mm.height=0.32; mm.radial_segments=8; mm.rings=4
 var mmat:=StandardMaterial3D.new(); mmat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 mmat.vertex_color_use_as_albedo=true; mmat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mm.material=mmat; mist.mesh=mm
 mist.color_ramp=Gradient.new()
 mist.color_ramp.colors=PackedColorArray([Color(0.88,0.93,0.92,0.16),Color(0.88,0.93,0.92,0.0)])
 mist.position=Vector3(0,0.25,1.15); g.add_child(mist)
func _gorge()->void:
 # фэнтези-ущелье севернее арки над ручьём, по референсу: скалы,
 # арочный каменный мост, башни с медными куполами, беседка, лестницы,
 # водопады, фонари, лианы, птицы
 var g:=Node3D.new(); g.name="WaterfallGorge"; add_child(g)
 var stone:=_stone_mat().duplicate(); stone.albedo_color=Color(1.38,1.32,1.22)
 var trim:=_mat("cbb98f",0.85)
 var rock_mat:=_stone_mat().duplicate()
 rock_mat.vertex_color_use_as_albedo=true
 rock_mat.albedo_color=Color(1.45,1.38,1.25) # скалы не чёрные монолиты
 var rng:=RandomNumberGenerator.new(); rng.seed=1000082953
 var rock_meshes:Array=[AncientOak.mossy_rock_mesh(31,1),AncientOak.mossy_rock_mesh(47,1),AncientOak.mossy_rock_mesh(59,1)]
 # скальные стены по берегам ручья и северная стена с водопадом
 var cliff_rows:Array=[]
 for i in 9:
  var zz:=-23.5-float(i)*2.05
  cliff_rows.append([stream_x(zz)+2.3,zz,3.2+rng.randf()*2.0]) # восточная
  cliff_rows.append([stream_x(zz)-3.5,zz-0.9,4.0+rng.randf()*2.4]) # западная выше
 for i in 6:
  var xx:=stream_x(-38.0)-6.5+float(i)*2.6
  if absf(xx-stream_x(-38.0))<1.9:continue # проём главного водопада
  cliff_rows.append([xx,-40.6,5.5+rng.randf()*2.5])
 for cfg in cliff_rows:
  var blocked:=false
  for bp in [Vector2(-4.3,-23.4),Vector2(-3.35,-28.5),Vector2(-3.4,-32.0),Vector2(-13.9,-32.0),Vector2(-14.4,-35.0),Vector2(-4.7,-36.6),Vector2(-15.4,-28.0)]:
   if Vector2(cfg[0],cfg[1]).distance_to(bp)<3.1:blocked=true
  if blocked:continue
  var rock:=MeshInstance3D.new()
  rock.mesh=rock_meshes[rng.randi()%3]
  rock.material_override=rock_mat
  var sy:float=cfg[2]
  rock.scale=Vector3(1.9+rng.randf()*0.7,sy,2.2+rng.randf()*0.7)
  rock.position=Vector3(cfg[0],surface_h(cfg[0],cfg[1])+sy*0.30,cfg[1])
  rock.rotation.y=rng.randf()*TAU
  g.add_child(rock)
 # мост через ущелье: арочный, каменный, с парапетом и фонарями
 var bz:=-32.0
 var east:=Vector3(-3.4,5.35,bz); var west:=Vector3(-13.9,5.55,bz)
 var span:=east.x-west.x
 for i in 18:
  var t:=(float(i)+0.5)/18.0
  var px:=lerpf(west.x,east.x,t)
  var py:=lerpf(west.y,east.y,t)+sin(t*PI)*0.85
  var slope:=cos(t*PI)*0.85*PI/span
  _box(g,Vector3(px,py,bz),Vector3(span/18.0+0.08,0.34,2.5),stone,Vector3(0,0,atan(slope)),true)
  # арка под настилом: клинья по дуге
  var ay:=lerpf(west.y,east.y,t)-0.55-sin(t*PI)*1.55
  _box(g,Vector3(px,ay,bz),Vector3(span/18.0+0.05,0.85,2.1),stone,Vector3(0,0,atan(slope)*1.4))
 for s in [-1.0,1.0]: # парапет: столбики и поручень
  for i in 11:
   var t:=float(i)/10.0
   var px:=lerpf(west.x,east.x,t)
   var py:=lerpf(west.y,east.y,t)+sin(t*PI)*0.85
   _box(g,Vector3(px,py+0.55,bz+s*1.16),Vector3(0.20,0.85,0.20),trim,Vector3.ZERO,true)
  var rail_st:=SurfaceTool.new(); rail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
  var rail_pts:Array=[]
  for i in 9:
   var t:=float(i)/8.0
   rail_pts.append(Vector3(lerpf(west.x,east.x,t),
    lerpf(west.y,east.y,t)+sin(t*PI)*0.85+1.02,bz+s*1.16))
  TreeMesh.tube(rail_st,rail_pts,[0.09,0.09,0.09,0.09,0.09,0.09,0.09,0.09,0.09],7,0.02)
  var rail:=MeshInstance3D.new(); rail.mesh=rail_st.commit()
  rail.material_override=trim; g.add_child(rail)
 for endp in [east,west]: # устои моста
  _box(g,Vector3(endp.x,endp.y-1.7,bz),Vector3(1.7,3.6,2.9),stone,Vector3.ZERO,true)
  _lantern(g,endp+Vector3(0,0.25,1.55))
  _lantern(g,endp+Vector3(0,0.25,-1.55))
 var bridge_lamp:=OmniLight3D.new(); bridge_lamp.light_color=Color("ffb84a")
 bridge_lamp.light_energy=1.1; bridge_lamp.omni_range=7.0
 bridge_lamp.position=Vector3((east.x+west.x)*0.5,east.y+1.6,bz); g.add_child(bridge_lamp)
 # лестницы: с тропы на мост (восток) и с моста на западную террасу
 _stairs(g,Vector3(-3.35,surface_h(-3.35,-25.6)+0.10,-25.6),east+Vector3(0.35,0.05,0),1.75)
 _stairs(g,west+Vector3(-0.35,0.05,0),Vector3(-14.6,surface_h(-14.6,-37.6)+0.10,-37.6),1.75)
 # башни с медными куполами и беседка
 _tower(g,-4.7,-36.6,8.6,1.55,atan2(-1.0,0.35))
 _tower(g,-15.4,-28.0,9.6,1.72,atan2(1.0,0.3))
 _tower(g,-15.0,-37.9,6.8,1.28,atan2(1.0,-0.4))
 _gazebo(g,-4.3,-23.4)
 # водопады: главный с северной стены в ручей, второй с западной скалы
 _waterfall(g,Vector3(stream_x(-37.6),WATER_Y,-37.6),9.6,3.3,0.0)
 _waterfall(g,Vector3(stream_x(-27.0)-3.1,WATER_Y,-27.0),6.4,1.8,PI/2.0)
 # лианы с моста и скал
 var vine_mat:=_mat("2c4423",0.92)
 for i in 14:
  var t:=rng.randf()
  var vx:=lerpf(west.x,east.x,t)
  var vy:=lerpf(west.y,east.y,t)+sin(t*PI)*0.85-0.4
  var vz:=bz+(1.25 if i%2==0 else -1.25)
  var drop:=1.1+rng.randf()*1.9
  var vst:=SurfaceTool.new(); vst.begin(Mesh.PRIMITIVE_TRIANGLES)
  TreeMesh.tube(vst,[Vector3(vx,vy,vz),Vector3(vx+0.14,vy-drop*0.55,vz+0.10),
   Vector3(vx-0.08,vy-drop,vz-0.05)],[0.035,0.028,0.018],6,0.02)
  var vine:=MeshInstance3D.new(); vine.mesh=vst.commit()
  vine.material_override=vine_mat; g.add_child(vine)
 # птицы кружат над ущельем, как на референсе
 var bird_mat:=_mat("2a2f2c",0.9)
 for i in 6:
  var bird:=Node3D.new(); bird.name="GorgeBird%d"%i
  for s in [-1.0,1.0]:
   var wing:=MeshInstance3D.new(); var bm:=BoxMesh.new()
   bm.size=Vector3(0.62,0.03,0.20); wing.mesh=bm; wing.material_override=bird_mat
   wing.position.x=s*0.32; wing.name="Wing"+("L" if s<0 else "R")
   bird.add_child(wing)
  g.add_child(bird)
  gorge_birds.append([bird,rng.randf()*TAU,7.0+rng.randf()*6.0,10.5+rng.randf()*3.5,0.10+rng.randf()*0.08])
# ---------- v79: расширение мира по Light No Fire ----------
var lnf_counts:Dictionary={}
func _lnf_leaf_mat()->ShaderMaterial:
 # осенняя листва: цвет из палитры, текстура даёт только яркость и форму,
 # иначе зелёная текстура x оранжевый тинт = оливковая грязь
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaf_tex:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
varying vec4 vc;
void vertex(){vc=COLOR;
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 float ph=wp.x*0.37+wp.z*0.43;
 float sway=sin(TIME*1.15+ph)*0.5+sin(TIME*2.3+ph*1.7)*0.5;
 VERTEX.x+=sway*0.045*max(VERTEX.y+0.4,0.0);
 VERTEX.z+=cos(TIME*0.9+ph)*0.035*max(VERTEX.y+0.4,0.0);}
void fragment(){vec4 tex=texture(leaf_tex,UV);
 float lum=dot(tex.rgb,vec3(0.299,0.587,0.114));
 ALBEDO=vc.rgb*(0.35+lum*1.9);
 ALPHA=tex.a; ALPHA_SCISSOR_THRESHOLD=0.34;
 ROUGHNESS=0.78; SPECULAR=0.25; BACKLIGHT=vec3(0.16,0.08,0.02);}
"""
 var m:=ShaderMaterial.new(); m.shader=sh
 m.set_shader_parameter("leaf_tex",preload("res://assets/forest/oak_leaf_cluster.webp"))
 return m
func _lnf_oaks(spots:Array,palette:Array,rng:RandomNumberGenerator)->int:
 # дубы запечённой коры, листва перекрашена в палитру зоны (осень/берег)
 var meta:Array=AncientOak.baked_tree_meta()
 if meta.is_empty() or AncientOak.baked_mesh("tree0")==null:return 0
 var variant_xforms:Dictionary={}
 var leaf_xf:Array=[]; var leaf_col:Array=[]
 var trunks:=StaticBody3D.new(); add_child(trunks)
 for sp in spots:
  var x:float=sp[0]; var z:float=sp[1]; var sc:float=sp[2]
  var variant:int=rng.randi()%meta.size()
  var basis:=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(sc,sc*rng.randf_range(0.94,1.12),sc))
  var xf:=Transform3D(basis,Vector3(x,ground_h(x,z)-0.45*sc,z))
  if not variant_xforms.has(variant):variant_xforms[variant]=[]
  variant_xforms[variant].append(xf)
  for leaf in meta[variant].leaves:
   var lb:=Basis(Vector3(leaf[0],leaf[1],leaf[2]),Vector3(leaf[3],leaf[4],leaf[5]),Vector3(leaf[6],leaf[7],leaf[8]))
   leaf_xf.append(xf*Transform3D(lb,Vector3(leaf[9],leaf[10],leaf[11])))
   var c:Color=palette[rng.randi()%palette.size()]
   var sh:=rng.randf_range(0.82,1.14)
   leaf_col.append(Color(c.r*sh,c.g*sh,c.b*sh))
  var cs:=CollisionShape3D.new(); var cy:=CylinderShape3D.new()
  cy.radius=0.72*sc; cy.height=7.0; cs.shape=cy
  cs.position=Vector3(x,ground_h(x,z)+3.5,z); trunks.add_child(cs)
 for variant in variant_xforms:
  _multimesh(AncientOak.baked_mesh("tree%d"%variant),variant_xforms[variant],true,AncientOak.bark_material_baked())
 _multimesh(AncientOak.leaf_cluster_mesh(),leaf_xf,true,_lnf_leaf_mat(),leaf_col)
 return spots.size()
func _lnf_scatter(cx:float,cz:float,r_min:float,r_max:float,count:int,rng:RandomNumberGenerator,slope_max:float=1.7)->Array:
 var out:Array=[]; var tries:=0
 while out.size()<count and tries<count*40:
  tries+=1
  var a:=rng.randf()*TAU; var d:=r_min+pow(rng.randf(),0.8)*(r_max-r_min)
  var x:=cx+cos(a)*d; var z:=cz+sin(a)*d
  if path_mask(x,z)>0.15 or stream_mask(x,z)>0.15:continue
  if Vector2(x-GRAVEYARD_X,z-GRAVEYARD_Z).length()<GRAVEYARD_RADIUS+4.0:continue
  if glade_mask(x,z)>0.4:continue
  if village_mask(x,z)>0.55 or ruins_mask(x,z)>0.55:continue
  var hc:=ground_h(x,z)
  var slope:=maxf(absf(ground_h(x+2.0,z)-hc),absf(ground_h(x,z+2.0)-hc))
  if slope>slope_max:continue
  var close:=false
  for o in out:
   if Vector2(x,z).distance_to(Vector2(o[0],o[1]))<4.6:close=true;break
  if close:continue
  out.append([x,z,rng.randf_range(0.85,1.45)])
 return out
func _lnf_beacon(x:float,z:float)->void:
 # каменный маяк с огнём на холме — ориентир как в трейлере LNF
 var g:=Node3D.new(); g.name="LnfBeacon"; var gy:=surface_h(x,z)
 g.position=Vector3(x,gy-0.3,z); add_child(g)
 var stone:=_stone_mat().duplicate(); stone.albedo_color=Color(1.30,1.24,1.12)
 var tower:=MeshInstance3D.new(); var cm:=CylinderMesh.new()
 cm.top_radius=1.15; cm.bottom_radius=1.95; cm.height=7.2; cm.radial_segments=9
 tower.mesh=cm; tower.material_override=stone; tower.position.y=3.6; g.add_child(tower)
 for i in 7: # каменные ступени-плиты вокруг
  var a:=float(i)/7.0*TAU
  _box(g,Vector3(cos(a)*2.35,0.28,sin(a)*2.35),Vector3(1.15,0.55,0.8),stone,Vector3(0,-a,0),true)
 var bowl:=MeshInstance3D.new(); var bm:=CylinderMesh.new()
 bm.top_radius=1.35; bm.bottom_radius=0.55; bm.height=0.75; bm.radial_segments=12
 bowl.mesh=bm; bowl.material_override=_mat("3a332c",0.8); bowl.position.y=7.55; g.add_child(bowl)
 var flame_mat:=StandardMaterial3D.new()
 flame_mat.albedo_color=Color("ffb84a"); flame_mat.emission_enabled=true
 flame_mat.emission=Color("ff8a2a"); flame_mat.emission_energy_multiplier=2.6
 flame_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 for i in 5:
  var fl:=MeshInstance3D.new(); var fm:=CylinderMesh.new()
  fm.top_radius=0.02; fm.bottom_radius=0.34-float(i)*0.045; fm.height=1.5-float(i)*0.16; fm.radial_segments=7
  fl.mesh=fm; fl.material_override=flame_mat
  fl.position=Vector3(sin(float(i)*2.4)*0.32,8.45,cos(float(i)*2.4)*0.32)
  fl.rotation.z=sin(float(i)*1.7)*0.22; g.add_child(fl)
 var lamp:=OmniLight3D.new(); lamp.light_color=Color("ff9a3c")
 lamp.light_energy=1.6; lamp.omni_range=13.0; lamp.position.y=8.6; g.add_child(lamp)
 var col:=StaticBody3D.new(); var cs:=CollisionShape3D.new()
 var cyl:=CylinderShape3D.new(); cyl.radius=1.8; cyl.height=7.2
 cs.shape=cyl; cs.position.y=3.6; col.add_child(cs); g.add_child(col)
 # поленница рядом — поселение начинается с брёвен, как в LNF
 for i in 6:
  var logm:=MeshInstance3D.new(); var lm:=CylinderMesh.new()
  lm.top_radius=0.21; lm.bottom_radius=0.23; lm.height=3.4; lm.radial_segments=9
  logm.mesh=lm; logm.material_override=_pine_bark_mat()
  logm.position=Vector3(3.6,0.24+float(i/3)*0.4,-1.2+float(i%3)*0.46)
  logm.rotation.z=PI/2.0; g.add_child(logm)
func _lnf_orb(x:float,z:float)->void:
 # v80: шар как на её кадрах — большой тёмный каменный, наполовину в холме,
 # без бирюзовых колец; силуэт читается с тропы и из красной долины
 var g:=Node3D.new(); g.name="LnfOrb"; var gy:=surface_h(x,z)
 g.position=Vector3(x,gy,z); add_child(g)
 var stone:=_stone_mat().duplicate(); stone.albedo_color=Color(0.62,0.66,0.70)
 for i in 11:
  var a:=float(i)/11.0*TAU
  _box(g,Vector3(cos(a)*8.2,0.85,sin(a)*8.2),Vector3(1.1,1.9+sin(float(i)*2.1)*0.4,0.8),stone,Vector3(sin(float(i))*0.07,-a,cos(float(i)*1.3)*0.07),true)
 var orb:=MeshInstance3D.new(); var sm:=SphereMesh.new()
 sm.radius=6.8; sm.height=13.6; sm.radial_segments=36; sm.rings=20
 orb.mesh=sm; orb.material_override=stone; orb.position.y=5.1; g.add_child(orb)
 # кратеры-пятна на поверхности: тёмные диски, утопленные в шар
 var dark:=_mat("3d444a",0.98)
 var crng:=RandomNumberGenerator.new(); crng.seed=8080
 for i in 26:
  var th:=crng.randf_range(-0.5,1.25); var ph:=crng.randf()*TAU
  var dir:=Vector3(cos(ph)*cos(th),sin(th),sin(ph)*cos(th))
  var disc:=MeshInstance3D.new(); var dm:=CylinderMesh.new()
  var rr:=crng.randf_range(0.35,1.15)
  dm.top_radius=rr; dm.bottom_radius=rr; dm.height=0.10; dm.radial_segments=10
  disc.mesh=dm; disc.material_override=dark
  disc.position=Vector3(0,5.1,0)+dir*6.74
  disc.basis=Basis.looking_at(dir,Vector3.UP)*Basis(Vector3.RIGHT,PI/2.0)
  g.add_child(disc)
 var col:=StaticBody3D.new(); var cs:=CollisionShape3D.new()
 var sph:=SphereShape3D.new(); sph.radius=6.7
 cs.shape=sph; cs.position.y=5.1; col.add_child(cs); g.add_child(col)
 # далёкий шар на горизонте за красной долиной, как на первом кадре
 var far:=MeshInstance3D.new(); far.name="LnfFarOrb"
 var fm:=SphereMesh.new(); fm.radius=21.0; fm.height=42.0
 fm.radial_segments=28; fm.rings=16; far.mesh=fm
 var fmat:=_mat("6a7076",0.98); far.material_override=fmat
 far.position=Vector3(112.0,24.0,-92.0)
 far.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(far)
func _lnf_lake(rng:RandomNumberGenerator)->void:
 var g:=Node3D.new(); g.name="LnfLake"; add_child(g)
 var gy:=surface_h(LAKE_X,LAKE_Z)
 # песчаный берег и бирюзовая вода волнистым овалом
 var shore:=MeshInstance3D.new(); var shm:=CylinderMesh.new()
 shm.top_radius=1.0; shm.bottom_radius=1.0; shm.height=0.22; shm.radial_segments=36
 shore.mesh=shm; shore.material_override=_mat("c2a878",1.0)
 shore.scale=Vector3(14.5,1.0,11.5); shore.position=Vector3(LAKE_X,gy+0.10,LAKE_Z); g.add_child(shore)
 var water:=MeshInstance3D.new(); var wm:=CylinderMesh.new()
 wm.top_radius=1.0; wm.bottom_radius=1.0; wm.height=0.16; wm.radial_segments=36
 water.mesh=wm
 var wmat:=StandardMaterial3D.new()
 wmat.albedo_color=Color(0.10,0.48,0.52,0.88)
 wmat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 wmat.roughness=0.28; wmat.metallic=0.05
 wmat.emission_enabled=true; wmat.emission=Color("0e4a4c"); wmat.emission_energy_multiplier=0.18
 water.material_override=wmat
 water.scale=Vector3(12.6,1.0,9.8); water.position=Vector3(LAKE_X,gy+0.30,LAKE_Z); g.add_child(water)
 # камыши по кромке
 var reed:=CylinderMesh.new(); reed.top_radius=0.015; reed.bottom_radius=0.045
 reed.height=1.5; reed.radial_segments=5
 var reed_xf:Array=[]; var reed_col:Array=[]
 for i in 240:
  var a:=rng.randf()*TAU; var rr:=rng.randf_range(0.94,1.06)
  var x:=LAKE_X+cos(a)*12.6*rr; var z:=LAKE_Z+sin(a)*9.8*rr
  var s:=rng.randf_range(0.7,1.35)
  reed_xf.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.14,0.14),rng.randf()*TAU,rng.randf_range(-0.14,0.14))).scaled(Vector3(s,s,s)),Vector3(x,surface_h(x,z)+0.62*s,z)))
  reed_col.append(Color(0.32,0.52,0.30).lerp(Color(0.62,0.58,0.30),rng.randf()))
 var reed_mat:=_mat("ffffff",0.9); reed_mat.vertex_color_use_as_albedo=true
 _multimesh(reed,reed_xf,false,reed_mat,reed_col)
 # плот из брёвен с мачтой у берега
 var raft:=Node3D.new(); raft.name="LnfRaft"
 raft.position=Vector3(LAKE_X+7.5,gy+0.42,LAKE_Z+3.5); raft.rotation.y=0.6; g.add_child(raft)
 for i in 6:
  var logm:=MeshInstance3D.new(); var lm:=CylinderMesh.new()
  lm.top_radius=0.24; lm.bottom_radius=0.26; lm.height=4.6; lm.radial_segments=9
  logm.mesh=lm; logm.material_override=_pine_bark_mat()
  logm.position=Vector3(-1.25+float(i)*0.5,0,0); logm.rotation.x=PI/2.0; raft.add_child(logm)
 _cyl(raft,Vector3(0,1.7,0),0.09,3.4,_pine_bark_mat())
 _box(raft,Vector3(0.55,2.15,0),Vector3(1.25,1.7,0.05),_mat("e8dcc0",0.95))
var lnf_clouds:Array=[]
func _lnf_peak_mesh(h:float,r:float,seed:int)->ArrayMesh:
 # v80: пик не конус — кольца с шумом радиуса, рёбра и снег по высоте/крутизне
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var rng:=RandomNumberGenerator.new(); rng.seed=seed
 var segs:=13; var rings:=7
 var grid:Array=[]
 for j in rings+1:
  var t:=float(j)/float(rings) # 0 низ, 1 вершина
  var row:Array=[]
  for i in segs:
   var a:=float(i)/float(segs)*TAU
   var jag:=1.0+(_noise2(cos(a)*2.3+float(seed)*0.01,sin(a)*2.3+t*3.1)-0.5)*0.85
   var rr:=r*pow(1.0-t,0.82)*jag
   if j==rings:rr=0.4
   row.append(Vector3(cos(a)*rr,-6.0+t*h,sin(a)*rr))
  grid.append(row)
 for j in rings:
  for i in segs:
   var i2:=(i+1)%segs
   var quad:Array=[grid[j][i],grid[j][i2],grid[j+1][i2],grid[j+1][i]]
   var t:=float(j)/float(rings)
   for idx in [0,2,1,0,3,2]:
    var v:Vector3=quad[idx]
    var snow:=smoothstep(0.42,0.66,(v.y+6.0)/h)
    var rock:=Color("46545a").lerp(Color("6d7d7a"),_noise2(v.x*0.2,v.z*0.2))
    st.set_color(rock.lerp(Color("eef4f6"),snow))
    st.set_uv(Vector2(v.x,v.z)*0.05)
    st.add_vertex(v)
 st.generate_normals()
 return st.commit()
func _lnf_cloud_band(cx:float,cy:float,cz:float,scale_:float,rng:RandomNumberGenerator)->void:
 # облачный пояс вокруг горы: плоские мягкие эллипсоиды, дрейфуют в _process
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled;
void fragment(){float f=abs(dot(normalize(NORMAL),normalize(VIEW)));
 ALBEDO=vec3(0.97,0.98,1.0); ALPHA=pow(f,1.6)*0.52;}
"""
 var mat:=ShaderMaterial.new(); mat.shader=sh
 for i in 11:
  var puff:=MeshInstance3D.new(); var sm:=SphereMesh.new()
  sm.radius=1.0; sm.height=2.0; sm.radial_segments=14; sm.rings=8
  puff.mesh=sm; puff.material_override=mat
  var a:=rng.randf()*TAU; var d:=rng.randf_range(0.25,1.0)*scale_
  puff.position=Vector3(cx+cos(a)*d,cy+rng.randf_range(-2.5,2.5),cz+sin(a)*d*0.7)
  puff.scale=Vector3(rng.randf_range(7.0,13.0),rng.randf_range(3.4,5.2),rng.randf_range(5.0,8.5))
  puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(puff)
  lnf_clouds.append([puff,puff.position.x,rng.randf()*TAU,rng.randf_range(0.5,1.1)])
func _lnf_peaks(rng:RandomNumberGenerator)->void:
 # горы-гиганты вокруг в облаках, как на её кадрах
 var mat:=_mat("ffffff",0.97); mat.vertex_color_use_as_albedo=true
 var spots:Array=[[-128.0,-96.0,74.0],[-58.0,-142.0,88.0],[26.0,-148.0,80.0],
  [104.0,-116.0,70.0],[148.0,-38.0,64.0],[150.0,52.0,58.0],
  [-146.0,18.0,62.0],[-118.0,96.0,54.0],[92.0,122.0,52.0],[8.0,152.0,60.0]]
 var n:=0
 for sp in spots:
  var h:float=sp[2]; var r:=h*rng.randf_range(0.58,0.72)
  var peak:=MeshInstance3D.new(); peak.name="LnfPeak%d"%n
  peak.mesh=_lnf_peak_mesh(h,r,9100+n*131); peak.material_override=mat
  peak.position=Vector3(sp[0],0.0,sp[1]); peak.rotation.y=rng.randf()*TAU
  peak.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  peak.extra_cull_margin=120.0; add_child(peak)
  _lnf_cloud_band(sp[0],h*rng.randf_range(0.52,0.68),sp[1],r*0.85,rng)
  n+=1
 lnf_counts["peaks"]=spots.size()
 lnf_counts["cloud_puffs"]=lnf_clouds.size()
# ---------- v80: синяя трава, деревня, руины по её кадрам ----------
func _lnf_grass_mat()->ShaderMaterial:
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
render_mode cull_disabled;
varying vec4 vc;
void vertex(){vc=COLOR;
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 float ph=wp.x*0.55+wp.z*0.48;
 VERTEX.x+=sin(TIME*1.35+ph)*0.055*max(VERTEX.y,0.0);
 VERTEX.z+=cos(TIME*1.05+ph*1.3)*0.04*max(VERTEX.y,0.0);}
void fragment(){ALBEDO=vc.rgb; ROUGHNESS=0.82; SPECULAR=0.22;
 BACKLIGHT=vec3(0.10,0.12,0.16);}
"""
 var m:=ShaderMaterial.new(); m.shader=sh; return m
func _lnf_blade_mesh()->ArrayMesh:
 # пучок изогнутых травинок треугольниками, цвет градиентом основание->кончик
 var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var rng:=RandomNumberGenerator.new(); rng.seed=8008
 for k in 11:
  var a:=rng.randf()*TAU; var d:=rng.randf_range(0.0,0.30)
  var base:=Vector3(cos(a)*d,0,sin(a)*d)
  var lean:=Vector3(cos(a),0,sin(a))*rng.randf_range(0.10,0.34)
  var side:=Vector3(-sin(a),0,cos(a))*rng.randf_range(0.035,0.06)
  var h:=rng.randf_range(0.55,1.05)
  var mid:=base+lean*0.45+Vector3.UP*h*0.55
  var tip:=base+lean+Vector3.UP*h
  var c0:=Color(0.42,0.46,0.52); var c1:=Color(0.85,0.92,1.05); var c2:=Color(1.12,1.18,1.25)
  for v in [[base-side,c0],[base+side,c0],[mid+side*0.55,c1],
    [base-side,c0],[mid+side*0.55,c1],[mid-side*0.55,c1],
    [mid-side*0.55,c1],[mid+side*0.55,c1],[tip,c2]]:
   st.set_normal(Vector3.UP); st.set_color(v[1]); st.add_vertex(v[0])
 return st.commit()
func _lnf_grass_patches(patches:Array,rng:RandomNumberGenerator)->int:
 # patches: [cx,cz,rx,rz,yaw,count,palette] — полосы как на кадрах:
 # синяя трава лентами рядом с жёлтой и зелёной
 var xf:Array=[]; var col:Array=[]
 for pa in patches:
  var palette:Array=pa[6]
  for i in int(pa[5]):
   var a:=rng.randf()*TAU; var d:=sqrt(rng.randf())
   var lx:float=cos(a)*d*float(pa[2]); var lz:float=sin(a)*d*float(pa[3])
   var yaw:float=float(pa[4])
   var x:float=float(pa[0])+lx*cos(yaw)-lz*sin(yaw)
   var z:float=float(pa[1])+lx*sin(yaw)+lz*cos(yaw)
   if path_mask(x,z)>0.42:continue
   var s:=rng.randf_range(0.85,1.65)
   xf.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(
    Vector3(s,s*rng.randf_range(0.8,1.35),s)),Vector3(x,surface_h(x,z)-0.03,z)))
   var c:Color=palette[rng.randi()%palette.size()]
   var sh:=rng.randf_range(0.82,1.16)
   col.append(Color(c.r*sh,c.g*sh,c.b*sh))
 _multimesh(_lnf_blade_mesh(),xf,false,_lnf_grass_mat(),col)
 return xf.size()
func _lnf_cabin(parent:Node,x:float,z:float,yaw:float,w:float,d:float,wall_h:float,roof_mat:Material)->void:
 var g:=Node3D.new(); g.position=Vector3(x,surface_h(x,z)-0.18,z); g.rotation.y=yaw
 parent.add_child(g)
 var plank:=_plank_mat(); var stone:=_stone_mat()
 _box(g,Vector3(0,0.30,0),Vector3(w+0.5,0.62,d+0.5),stone,Vector3.ZERO,true)
 _box(g,Vector3(0,0.62+wall_h*0.5,0),Vector3(w,wall_h,d),plank,Vector3.ZERO,true)
 # брёвна углов и верхняя обвязка
 for sx in [-1.0,1.0]:
  for sz in [-1.0,1.0]:
   _cyl(g,Vector3(sx*w*0.5,0.62+wall_h*0.5,sz*d*0.5),0.17,wall_h+0.25,_pine_bark_mat(),Vector3.ZERO,1.0,8)
 _box(g,Vector3(0,0.68+wall_h,0),Vector3(w+0.45,0.22,d+0.45),_pine_bark_mat())
 # двускатная крыша двумя плитами + конёк + фронтоны
 var roof_h:=w*0.34; var slope:=atan2(roof_h,w*0.5+0.55)
 var slab:=sqrt(pow(w*0.5+0.55,2.0)+roof_h*roof_h)
 for sx in [-1.0,1.0]:
  _box(g,Vector3(sx*(w*0.25+0.14),0.78+wall_h+roof_h*0.5,0),
   Vector3(slab,0.16,d+1.1),roof_mat,Vector3(0,0,-sx*slope),true,1.3)
 _cyl(g,Vector3(0,0.86+wall_h+roof_h,0),0.13,d+1.15,_pine_bark_mat(),Vector3(PI/2.0,0,0),1.0,7)
 for sz in [-1.0,1.0]:
  var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
  var zz:float=sz*d*0.5
  var tri:Array=[Vector3(-w*0.5,0.72+wall_h,zz),Vector3(w*0.5,0.72+wall_h,zz),
   Vector3(0,0.80+wall_h+roof_h,zz)]
  var order:Array=[0,1,2] if sz>0.0 else [0,2,1]
  for idx in order:
   st.set_normal(Vector3(0,0,sz)); st.set_uv(Vector2(tri[idx].x,tri[idx].y)*0.5)
   st.add_vertex(tri[idx])
  var mi:=MeshInstance3D.new(); mi.mesh=st.commit(); mi.material_override=plank
  g.add_child(mi)
 # дверь, тёплые окна, крыльцо, труба
 var dark:=_mat("2c1c10",0.92)
 _box(g,Vector3(-w*0.24,1.62,d*0.5+0.06),Vector3(0.92,2.05,0.12),dark)
 _box(g,Vector3(-w*0.24,0.52,d*0.5+0.55),Vector3(1.7,0.18,1.15),plank,Vector3.ZERO,true)
 var win:=StandardMaterial3D.new()
 win.albedo_color=Color("ffd98a"); win.emission_enabled=true
 win.emission=Color("ffab3d"); win.emission_energy_multiplier=1.9
 win.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 for wx in [w*0.26,-w*0.26]:
  _box(g,Vector3(wx,0.62+wall_h*0.58,d*0.5+0.05),Vector3(0.78,0.92,0.10),dark)
  _box(g,Vector3(wx,0.62+wall_h*0.58,d*0.5+0.11),Vector3(0.62,0.76,0.06),win)
  _box(g,Vector3(wx,0.62+wall_h*0.58,d*0.5+0.15),Vector3(0.07,0.76,0.04),dark)
 _box(g,Vector3(w*0.5+0.05,0.62+wall_h*0.58,0),Vector3(0.10,0.86,0.72),dark)
 _box(g,Vector3(w*0.5+0.11,0.62+wall_h*0.58,0),Vector3(0.06,0.70,0.56),win)
 _box(g,Vector3(w*0.30,1.05+wall_h+roof_h*0.72,-d*0.22),Vector3(0.55,1.5,0.55),stone,Vector3.ZERO,true)
 var lamp:=OmniLight3D.new(); lamp.light_color=Color("ffb45e")
 lamp.light_energy=0.85; lamp.omni_range=7.5
 lamp.position=Vector3(-w*0.24,2.35,d*0.5+0.8); g.add_child(lamp)
func _lnf_village(rng:RandomNumberGenerator)->void:
 var g:=Node3D.new(); g.name="LnfVillage"; add_child(g)
 var slate:=_slate_mat()
 var thatch:=_mat("6f5527",0.98)
 _lnf_cabin(g,VILLAGE_X-7.5,VILLAGE_Z-4.5,0.35,5.6,4.6,2.7,slate)
 _lnf_cabin(g,VILLAGE_X+6.8,VILLAGE_Z-6.5,-0.30,4.8,4.2,2.5,thatch)
 _lnf_cabin(g,VILLAGE_X+1.5,VILLAGE_Z+6.8,PI+0.18,6.2,4.8,2.9,slate)
 _lnf_cabin(g,VILLAGE_X-10.5,VILLAGE_Z+5.5,1.15,4.2,3.8,2.35,thatch)
 # каменная башня-колокольня как на кадре деревни
 var tx:=VILLAGE_X+11.5; var tz:=VILLAGE_Z+2.5
 var tg:=Node3D.new(); tg.position=Vector3(tx,surface_h(tx,tz)-0.2,tz); g.add_child(tg)
 _box(tg,Vector3(0,3.4,0),Vector3(2.3,6.8,2.3),_stone_mat(),Vector3.ZERO,true)
 _box(tg,Vector3(0,7.15,0),Vector3(2.9,0.7,2.9),_plank_mat())
 var cone:=MeshInstance3D.new(); var cm:=CylinderMesh.new()
 cm.top_radius=0.05; cm.bottom_radius=2.05; cm.height=2.5; cm.radial_segments=4
 cone.mesh=cm; cone.material_override=slate; cone.position.y=8.7
 cone.rotation.y=PI*0.25; tg.add_child(cone)
 var win:=StandardMaterial3D.new()
 win.albedo_color=Color("ffd98a"); win.emission_enabled=true
 win.emission=Color("ffab3d"); win.emission_energy_multiplier=1.8
 win.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 _box(tg,Vector3(0,5.9,1.18),Vector3(0.85,1.35,0.08),win)
 # заборы, поленницы, колодец, фонари
 var plank:=_plank_mat()
 for seg in [[-13.0,-9.5,-3.0,-10.5],[3.0,-11.0,13.0,-9.0],[-13.5,10.0,-4.0,11.0]]:
  var a:=Vector2(VILLAGE_X+float(seg[0]),VILLAGE_Z+float(seg[1]))
  var b:=Vector2(VILLAGE_X+float(seg[2]),VILLAGE_Z+float(seg[3]))
  var n:=int(a.distance_to(b)/1.45)
  for i in n+1:
   var t:=float(i)/float(maxi(n,1)); var px:=a.lerp(b,t)
   _cyl(g,Vector3(px.x,surface_h(px.x,px.y)+0.55,px.y),0.07,1.25,plank,
    Vector3(sin(float(i)*2.2)*0.06,0,cos(float(i)*1.7)*0.06),0.85,6)
  var mid:=a.lerp(b,0.5)
  _box(g,Vector3(mid.x,surface_h(mid.x,mid.y)+0.82,mid.y),
   Vector3(a.distance_to(b),0.09,0.07),plank,Vector3(0,-atan2(b.y-a.y,b.x-a.x),0))
 for pile in [[-3.5,-7.5],[9.5,7.5]]:
  for i in 8:
   var px:float=VILLAGE_X+float(pile[0])+float(i%4)*0.46; var pz:float=VILLAGE_Z+float(pile[1])
   _cyl(g,Vector3(px,surface_h(px,pz)+0.24+float(i/4)*0.42,pz),0.21,2.6,
    _pine_bark_mat(),Vector3(PI/2.0,0,0),1.0,8)
 var wx:=VILLAGE_X-1.5; var wz:=VILLAGE_Z-1.0
 var wg:=Node3D.new(); wg.position=Vector3(wx,surface_h(wx,wz),wz); g.add_child(wg)
 _cyl(wg,Vector3(0,0.45,0),0.95,0.9,_stone_mat(),Vector3.ZERO,1.08,12)
 for sx in [-0.95,0.95]:
  _cyl(wg,Vector3(sx,1.25,0),0.09,2.5,plank,Vector3.ZERO,0.9,7)
 _box(wg,Vector3(0,2.62,0),Vector3(2.5,0.14,1.5),thatch,Vector3(0,0,0.10))
 _rune_lantern(VILLAGE_X-4.0,VILLAGE_Z+1.0,0.4,true)
 _rune_lantern(VILLAGE_X+8.0,VILLAGE_Z-1.5,-0.5,false)
 lnf_counts["village_cabins"]=4
func _lnf_ruins(rng:RandomNumberGenerator)->void:
 # руины высоких арок на золотой земле, как кадр A FANTASY EARTH
 var g:=Node3D.new(); g.name="LnfRuins"; add_child(g)
 var stone:=_stone_mat().duplicate(); stone.albedo_color=Color(1.08,1.02,0.90)
 var dark:=_mat("4a3d2c",0.98)
 # четыре колонны разной высоты, две арки между ними (сегментами по дуге)
 var cols:Array=[[-5.4,0.0,11.5],[-1.8,0.0,13.0],[1.8,0.0,10.2],[5.4,0.0,12.4],
  [-3.6,4.6,7.5],[3.6,4.6,6.0]]
 for c in cols:
  var px:float=RUINS_X+float(c[0]); var pz:float=RUINS_Z+float(c[1]); var gy:=surface_h(px,pz)
  _box(g,Vector3(px,gy+0.45,pz),Vector3(1.5,0.9,1.5),stone,Vector3(0,rng.randf()*0.2,0),true)
  _cyl(g,Vector3(px,gy+0.9+float(c[2])*0.5,pz),0.52,float(c[2]),stone,Vector3.ZERO,0.82,10)
  _box(g,Vector3(px,gy+1.05+float(c[2]),pz),Vector3(1.35,0.42,1.35),stone)
 for pair in [[0,1],[1,2],[2,3]]:
  var a:Array=cols[pair[0]]; var b:Array=cols[pair[1]]
  var top_a:float=surface_h(RUINS_X+float(a[0]),RUINS_Z+float(a[1]))+1.25+float(a[2])
  var top_b:float=surface_h(RUINS_X+float(b[0]),RUINS_Z+float(b[1]))+1.25+float(b[2])
  var broken:bool=int(pair[0])==1 # средняя арка обрушена посередине
  for i in 9:
   var t:=float(i)/8.0
   if broken and t>0.38 and t<0.72:continue
   var px:float=RUINS_X+lerpf(float(a[0]),float(b[0]),t)
   var py:=lerpf(top_a,top_b,t)+sin(t*PI)*1.15
   _box(g,Vector3(px,py,RUINS_Z),Vector3(0.72,0.55,0.95),stone,
    Vector3(0,0,cos(t*PI)*0.55),false,1.2)
 # упавшие колонны, обломки, мёртвые деревья, синий призрачный огонёк
 for i in 5:
  var px:=RUINS_X+rng.randf_range(-8.5,8.5); var pz:=RUINS_Z+rng.randf_range(2.5,8.5)
  _cyl(g,Vector3(px,surface_h(px,pz)+0.5,pz),0.5,rng.randf_range(2.2,4.2),
   stone,Vector3(PI/2.0,0,rng.randf()*TAU),0.9,10)
 for i in 14:
  var px:=RUINS_X+rng.randf_range(-11.0,11.0); var pz:=RUINS_Z+rng.randf_range(-6.0,10.0)
  var rock:=MeshInstance3D.new(); rock.mesh=_rock_mesh(12000+i*41,0)
  rock.material_override=stone
  var s:=rng.randf_range(0.5,1.6); rock.scale=Vector3(s,s*0.72,s)
  rock.position=Vector3(px,surface_h(px,pz)+0.18*s,pz)
  rock.rotation.y=rng.randf()*TAU; g.add_child(rock)
 var dead_st:=SurfaceTool.new(); dead_st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in 6:
  var px:=RUINS_X+rng.randf_range(-13.0,13.0); var pz:=RUINS_Z+rng.randf_range(-5.0,9.0)
  if absf(px-RUINS_X)<7.0 and absf(pz-RUINS_Z)<3.0:continue
  _dead_tree(px,pz,rng.randf_range(0.8,1.25),31000+i*97,dead_st)
 var dead_mi:=MeshInstance3D.new(); dead_mi.mesh=dead_st.commit()
 dead_mi.material_override=dark; dead_mi.extra_cull_margin=40.0; g.add_child(dead_mi)
 _rune_lantern(RUINS_X+2.8,RUINS_Z+3.2,0.2,true)
 lnf_counts["ruins_columns"]=cols.size()
func _lnf_expansion()->void:
 var rng:=RandomNumberGenerator.new(); rng.seed=20261226
 # осенняя долина: оранжево-золотые дубы на сине-зелёной траве
 # v80: деревья именно красные, как на кадрах, оранжевый только акцент
 var autumn_palette:Array=[Color(0.78,0.16,0.10),Color(0.88,0.22,0.12),
  Color(0.68,0.12,0.10),Color(0.92,0.34,0.14),Color(0.80,0.28,0.12),
  Color(0.95,0.52,0.16)]
 var autumn_spots:=_lnf_scatter(AUTUMN_X,AUTUMN_Z,10.5,32.0,58,rng) # поляна у маяка
 lnf_counts["autumn_oaks"]=_lnf_oaks(autumn_spots,autumn_palette,rng)
 _lnf_beacon(AUTUMN_X-2.0,AUTUMN_Z-3.0)
 # опавшие листья ковром под деревьями
 var leaf_disc:=CylinderMesh.new(); leaf_disc.top_radius=1.0; leaf_disc.bottom_radius=1.0
 leaf_disc.height=0.05; leaf_disc.radial_segments=10
 var disc_xf:Array=[]; var disc_col:Array=[]
 for sp in autumn_spots:
  for k in 3:
   var x:float=sp[0]+rng.randf_range(-2.4,2.4); var z:float=sp[1]+rng.randf_range(-2.4,2.4)
   var s:=rng.randf_range(0.9,2.0)
   disc_xf.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(s,1,s*rng.randf_range(0.7,1.0))),Vector3(x,surface_h(x,z)+0.06,z)))
   disc_col.append(autumn_palette[rng.randi()%autumn_palette.size()])
 var disc_mat:=_mat("ffffff",1.0); disc_mat.vertex_color_use_as_albedo=true
 _multimesh(leaf_disc,disc_xf,false,disc_mat,disc_col)
 # озеро + береговые деревья
 _lnf_lake(rng)
 var shore_spots:Array=[]
 for i in 18:
  var a:=float(i)/18.0*TAU+rng.randf_range(-0.12,0.12)
  shore_spots.append([LAKE_X+cos(a)*rng.randf_range(15.5,19.5),LAKE_Z+sin(a)*rng.randf_range(13.0,16.5),rng.randf_range(0.9,1.35)])
 lnf_counts["lake_oaks"]=_lnf_oaks(shore_spots,[Color(0.42,0.62,0.30),Color(0.85,0.24,0.12),Color(0.50,0.70,0.34)],rng)
 # золотая степь: высокая трава, одинокие дубы, круг менгиров
 var tuft:=AncientOak.leaf_cluster_mesh() # пучки высокой травы, не конусы-шипы
 var tuft_xf:Array=[]; var tuft_col:Array=[]
 for i in 1500:
  var a:=rng.randf()*TAU; var d:=pow(rng.randf(),0.7)*30.0
  var x:=PLAIN_X+cos(a)*d; var z:=PLAIN_Z+sin(a)*d*0.85
  var s:=rng.randf_range(0.7,1.5)
  tuft_xf.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.16,0.16),rng.randf()*TAU,rng.randf_range(-0.16,0.16))).scaled(Vector3(s*0.62,s*0.85,s*0.62)),Vector3(x,surface_h(x,z)+0.42*s,z)))
  tuft_col.append(Color(0.78,0.62,0.26).lerp(Color(0.55,0.62,0.30),rng.randf()))
 _multimesh(tuft,tuft_xf,false,_lnf_leaf_mat(),tuft_col)
 lnf_counts["plain_tufts"]=tuft_xf.size()
 lnf_counts["plain_oaks"]=_lnf_oaks(_lnf_scatter(PLAIN_X,PLAIN_Z,11.0,27.0,9,rng),[Color(0.48,0.66,0.30),Color(0.85,0.24,0.12)],rng)
 var stone:=_stone_mat().duplicate(); stone.albedo_color=Color(1.22,1.18,1.08)
 for i in 8:
  var a:=float(i)/8.0*TAU
  var x:=PLAIN_X+cos(a)*6.5; var z:=PLAIN_Z+sin(a)*6.5
  _box(self,Vector3(x,surface_h(x,z)+1.15,z),Vector3(0.9,2.7+sin(float(i)*1.9)*0.5,0.65),stone,Vector3(sin(float(i))*0.08,-a,cos(float(i)*1.4)*0.08),true)
 _rune_lantern(PLAIN_X+8.5,PLAIN_Z+2.0,0.4,true)
 # каменный шар и его роща
 _lnf_orb(ORB_X,ORB_Z)
 lnf_counts["orb_oaks"]=_lnf_oaks(_lnf_scatter(ORB_X,ORB_Z,14.5,27.0,16,rng),[Color(0.36,0.58,0.36),Color(0.82,0.20,0.11),Color(0.44,0.66,0.40)],rng)
 # v80: деревня и руины + деревья вокруг них
 _lnf_village(rng)
 _lnf_ruins(rng)
 lnf_counts["village_oaks"]=_lnf_oaks(_lnf_scatter(VILLAGE_X,VILLAGE_Z,16.5,29.0,20,rng),[Color(0.85,0.24,0.12),Color(0.92,0.52,0.16),Color(0.44,0.64,0.30)],rng)
 # v80: синяя трава полосами рядом с жёлтой, как на кадрах деревни и красного дерева
 var blue_pal:Array=[Color(0.22,0.40,0.82),Color(0.30,0.50,0.92),Color(0.18,0.34,0.74),Color(0.36,0.56,0.88)]
 var yellow_pal:Array=[Color(0.92,0.74,0.20),Color(0.85,0.64,0.16),Color(0.98,0.82,0.30)]
 var green_pal:Array=[Color(0.34,0.62,0.28),Color(0.42,0.70,0.32)]
 lnf_counts["blue_grass"]=_lnf_grass_patches([
  [VILLAGE_X-4.0,VILLAGE_Z+13.5,17.0,4.2,0.25,1500,blue_pal],
  [VILLAGE_X+9.0,VILLAGE_Z+11.0,12.0,3.4,-0.35,900,yellow_pal],
  [VILLAGE_X-13.0,VILLAGE_Z-2.0,4.0,13.0,0.15,800,blue_pal],
  [AUTUMN_X-13.0,AUTUMN_Z+13.0,16.0,4.5,0.55,1400,blue_pal],
  [AUTUMN_X+4.0,AUTUMN_Z+17.0,14.0,4.0,-0.20,900,yellow_pal],
  [PLAIN_X+2.0,PLAIN_Z+13.0,16.0,4.0,0.10,1100,blue_pal],
  [ORB_X+11.0,ORB_Z+11.0,12.0,3.6,0.70,800,blue_pal],
  [RUINS_X,RUINS_Z+7.0,15.0,6.0,0.0,1200,yellow_pal],
  [VILLAGE_X+2.0,VILLAGE_Z-13.5,15.0,3.6,0.05,800,green_pal]],rng)
 # внешнее кольцо леса: сосны и дубы плотнее к горам (биомы переходят плавно)
 var pine_st:=SurfaceTool.new(); pine_st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var bough_xf:Array=[]; var bough_col:Array=[]
 var pine_count:=0; var tries:=0
 var trunks:=StaticBody3D.new(); add_child(trunks)
 while pine_count<85 and tries<2400:
  tries+=1
  var a:=rng.randf()*TAU; var d:=rng.randf_range(62.0,112.0)
  var x:=cos(a)*d; var z:=sin(a)*d-8.0
  if autumn_mask(x,z)>0.25 or lake_mask(x,z)>0.25 or plain_mask(x,z)>0.25 or orb_mask(x,z)>0.25 or village_mask(x,z)>0.25 or ruins_mask(x,z)>0.25:continue
  if path_mask(x,z)>0.12 or stream_mask(x,z)>0.12:continue
  if Vector2(x-GRAVEYARD_X,z-GRAVEYARD_Z).length()<GRAVEYARD_RADIUS+5.0:continue
  if glade_mask(x,z)>0.35:continue
  var hc:=ground_h(x,z)
  if hc>15.0:continue
  if maxf(absf(ground_h(x+2.0,z)-hc),absf(ground_h(x,z+2.0)-hc))>1.8:continue
  var sc:=rng.randf_range(0.9,1.5)
  _pine_tree(x,z,sc,77000+pine_count*37,pine_st,bough_xf,bough_col)
  var cs:=CollisionShape3D.new(); var cy:=CylinderShape3D.new()
  cy.radius=0.5*sc; cy.height=9.0; cs.shape=cy
  cs.position=Vector3(x,hc+4.5,z); trunks.add_child(cs)
  pine_count+=1
 pine_st.generate_tangents()
 var pine_mi:=MeshInstance3D.new(); pine_mi.name="LnfOuterPines"
 pine_mi.mesh=pine_st.commit(); pine_mi.material_override=_pine_bark_mat()
 pine_mi.extra_cull_margin=90.0; add_child(pine_mi)
 var pine_mat:=StandardMaterial3D.new()
 pine_mat.albedo_texture=preload("res://assets/forest/pine_cluster.webp")
 pine_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
 pine_mat.alpha_scissor_threshold=0.18
 pine_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 pine_mat.roughness=0.82; pine_mat.vertex_color_use_as_albedo=true
 _multimesh(_pine_bough_geo(),bough_xf,true,pine_mat,bough_col)
 lnf_counts["outer_pines"]=pine_count
 _lnf_peaks(rng)
 # фонари-ориентиры по новым тропам
 _rune_lantern(58.0,13.0,-0.5,true)
 _rune_lantern(-18.0,47.0,0.6,false)
 _rune_lantern(9.0,60.0,-0.3,false)

func build()->void:
 if built:return
 built=true
 _terrain(); _stream(); _arch(); _bridge(); _signpost(); _graveyard(); _glade(); _gorge(); _trees(); _rocks_logs(); _undergrowth(); _props(); _lnf_expansion()
 _moss_patches([[Vector3(arch_x()-2.35,0,ARCH_Z),1.5],[Vector3(arch_x()+2.35,0,ARCH_Z),1.5]])
 _fireflies(); _foes()
func _process(dt:float)->void:
 elapsed+=dt
 for rig in bell_rigs: # покачивание как в Engine.tick
  var pivot:Node3D=rig[0]
  var spatial:float=rig[2]*0.24+rig[3]*0.19
  var gust:=sin(elapsed*0.72+spatial)*0.55+0.45
  pivot.rotation.z=(sin(elapsed*1.55+rig[1]+spatial*0.4)*0.065
   +sin(elapsed*3.1+rig[1]*1.7)*0.024)*(0.65+gust*0.65)
  pivot.rotation.x=(cos(elapsed*1.18+rig[1]*0.8+spatial*0.3)*0.048
   +sin(elapsed*2.45+rig[1])*0.018)*(0.65+gust*0.65)
 for b in gorge_birds:
  var bird:Node3D=b[0]
  var ang:float=b[1]+elapsed*b[4]
  var center:=Vector3(stream_x(-32.0),b[3],-32.0)
  bird.position=center+Vector3(cos(ang)*b[2],sin(elapsed*0.7+b[1])*0.8,sin(ang)*b[2]*0.72)
  bird.rotation.y=-ang
  var flap:=sin(elapsed*9.0+b[1]*7.0)*0.55
  bird.get_node("WingL").rotation.z=flap
  bird.get_node("WingR").rotation.z=-flap
 if fern_mat and hero:
  fern_mat.set_shader_parameter("walker",hero.global_position)
  fern_mat.set_shader_parameter("walker_speed",hero.velocity.length())
 for cl in lnf_clouds: # v80: облачные пояса гор медленно дрейфуют
  cl[0].position.x=cl[1]+sin(elapsed*0.021*cl[3]+cl[2])*7.0
 for mp in mist_puffs: # дрейф тумана как в Engine.tick
  mp[0].position.x+=sin(elapsed*0.25+mp[2]*1.4)*dt*0.22
  mp[0].material_override.albedo_color.a=0.34+0.16*sin(elapsed*0.55+mp[2])
 if mote_mm: # движение и мерцание как в шейдере buildFireflies
  for i in points.size():
   var p=points[i]
   var alpha:=0.35+0.65*(0.5+0.5*sin(elapsed*1.65+p[1]*2.1))
   var mp:Vector3=p[0]+Vector3(cos(elapsed*0.55+p[1]*1.3)*0.35,sin(elapsed*0.85+p[1])*0.42,0)
   var sc:float=p[2]/13.0
   mote_mm.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*sc),mp))
   if mote_halo_mm:
    mote_halo_mm.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*sc),mp))
    mote_halo_mm.multimesh.set_instance_color(i,Color(1.0,0.9,0.55,0.55*alpha))
