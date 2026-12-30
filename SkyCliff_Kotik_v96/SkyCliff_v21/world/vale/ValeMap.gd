extends Control
# v82: карта Приливной долины сверху на M. Рельеф сэмплится из
# аналитической height() карты Vale и кэшируется картинкой; маркеры —
# деревня, кабаны, энты, скелеты, дракон, город, пещеры, мечи, герой.
var host
var radius:=450.0 # полуширина карты в метрах, колесо мыши — масштаб
var center:=Vector2.ZERO
var tex:ImageTexture
var tex_center:=Vector2(1e9,1e9)
var tex_radius:=0.0
var redraw_t:=0.0
const RES:=176

func _ready()->void:
	mouse_filter=MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _gui_input(e)->void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP:radius=clampf(radius*.72,120.,20000.)
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN:radius=clampf(radius*1.38,120.,20000.)
		elif e.button_index==MOUSE_BUTTON_LEFT:
			if host:host.toggle_map()

func _process(dt)->void:
	if not visible or host==null:return
	redraw_t-=dt
	var hp:Vector3=host.hero_pos()
	center=Vector2(hp.x,hp.z)
	if redraw_t<=0.0:
		redraw_t=.25
		if tex==null or center.distance_to(tex_center)>radius*.35 or absf(radius-tex_radius)>1.0:
			build_texture()
		queue_redraw()

func build_texture()->void:
	tex_center=center; tex_radius=radius
	var img:=Image.create(RES,RES,false,Image.FORMAT_RGB8)
	var vale=host.vale
	for j in RES:
		for i in RES:
			var x:=center.x+(float(i)/float(RES-1)*2.-1.)*radius
			var z:=center.y+(float(j)/float(RES-1)*2.-1.)*radius
			var h:float=vale.height(x,z)
			var c:Color
			if h<0.4:c=Color("1d6f7a").lerp(Color("7fd4c9"),clampf((h+28.)/28.,0.,1.))
			elif h<3.:c=Color("dbc58c")
			elif h<42.:c=Color("4a7a3d").lerp(Color("97a94b"),clampf(h/42.,0.,1.))
			elif h<95.:c=Color("6d7a52").lerp(Color("776e68"),clampf((h-42.)/53.,0.,1.))
			elif h<175.:c=Color("776e68").lerp(Color("a8a29a"),clampf((h-95.)/80.,0.,1.))
			else:c=Color("c8ccd4").lerp(Color.WHITE,clampf((h-175.)/90.,0.,1.))
			# красная долина как на карте
			if h>=0.4:c=c.lerp(Color("b04a32"),.45*smoothstep(-40.,-110.,x)*smoothstep(30.,-40.,z))
			img.set_pixel(i,j,c)
	tex=ImageTexture.create_from_image(img)

func to_map(p:Vector3,rect:Rect2)->Vector2:
	return rect.position+Vector2(
		(p.x-tex_center.x)/tex_radius*.5+.5,
		(p.z-tex_center.y)/tex_radius*.5+.5)*rect.size

func _draw()->void:
	if host==null:return
	var vp:=get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO,vp),Color(.04,.06,.09,.72))
	var side:=minf(vp.x,vp.y)*.92
	var rect:=Rect2((vp-Vector2(side,side))*.5,Vector2(side,side))
	if tex:draw_texture_rect(tex,rect,false)
	draw_rect(rect,Color("c9a24d"),false,2.0)
	var font:=ThemeDB.fallback_font
	draw_string(font,rect.position+Vector2(14,26),"ПРИЛИВНАЯ ДОЛИНА — вид сверху",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("fff1cb"))
	draw_string(font,rect.position+Vector2(14,48),"M закрыть · колесо масштаб · север ↑ · радиус %d м"%int(radius),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color(1,1,1,.85))
	# компас
	var nc:=rect.position+Vector2(rect.size.x-34,34)
	draw_circle(nc,17,Color(.05,.07,.1,.75))
	draw_string(font,nc+Vector2(-5,6),"С",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("ffd76a"))
	for m in host.map_markers():
		var p:Vector3=m[0]
		var q:=to_map(p,rect)
		if not rect.grow(30).has_point(q):continue
		var col:Color=m[2]
		draw_circle(q,6.5,Color(.05,.05,.08,.9))
		draw_circle(q,5.0,col)
		if String(m[1])!="":
			draw_string(font,q+Vector2(9,5),String(m[1]),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color(1,1,1,.95))
	# герой стрелкой по направлению взгляда
	var hp:Vector3=host.hero_pos()
	var hq:=to_map(hp,rect)
	var yaw:float=host.hero_yaw()
	var dir:=Vector2(sin(yaw),-cos(yaw)) # -z север вверх; yaw героя: вперёд -z при yaw=0
	# модель смотрит по basis.z; направление движения задаёт yaw камеры
	dir=Vector2(-sin(yaw),-cos(yaw))
	var sidev:=Vector2(-dir.y,dir.x)
	draw_colored_polygon(PackedVector2Array([hq+dir*13.,hq-dir*8.+sidev*7.,hq-dir*8.-sidev*7.]),Color("ffd76a"))
	draw_circle(hq,3.0,Color(.1,.08,.05))
