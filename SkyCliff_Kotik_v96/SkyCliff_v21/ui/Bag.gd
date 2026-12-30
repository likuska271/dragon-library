extends CanvasLayer
const ART:="res://ui/art/"
var climber
var window:=Control.new()
var hero_panel:Panel
var pants_slot
var preview
var pants_preview
var held
var portrait
func select_hand(left):
 climber.choose_hand(left)
 cfg.set_value("bag","left_handed",left)
 save()
 refresh()
func drop_hand(center):
 # The inventory portrait faces the camera, so its left hand is screen right.
 var x=center.x-hero_panel.global_position.x
 if absf(x-95.)>23.:select_hand(x>95.)
var equip_icon:TextureRect
var equip_drag:=false
var amount:=[5,4,0,0,0,0,0,1] # яблоко, мясо — как в camp.gd; [7] уменьшённый кролик для теста
var icons:Array[Control]=[]
var counts:Array[Label]=[]
var opened:=false
var dragging:=-1
var grip:=Vector2.ZERO
var win_drag:=false
var ghost=TextureRect.new()
var win_grip:=Vector2.ZERO
var cfg:=ConfigFile.new()
const SAVE:="user://skycliff_bag.cfg"
const IDS:=["apple","meat","weapon","pants","tusk","stick","stone","rabbit"]
var craft_icon
var craft_label
func make_label(text:String,size:int,col:String,align:=HORIZONTAL_ALIGNMENT_LEFT)->Label:
 var l=Label.new(); l.text=text; l.horizontal_alignment=align
 l.add_theme_font_size_override("font_size",size)
 l.add_theme_color_override("font_color",Color(col))
 l.add_theme_color_override("font_outline_color",Color(.06,.05,.14,.82))
 l.add_theme_constant_override("outline_size",5)
 return l
func _ready():
 visible=false
 cfg.load(SAVE)
 if climber:climber.choose_hand(cfg.get_value("bag","left_handed",false))
 add_child(window)
 ghost.mouse_filter=Control.MOUSE_FILTER_IGNORE
 ghost.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 ghost.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 ghost.size=Vector2(78,84)
 ghost.visible=false
 add_child(ghost)
 window.size=Vector2(456,400)
 window.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
 window.offset_left=-486; window.offset_right=-30
 window.offset_top=-200; window.offset_bottom=200
 var atlas:=AtlasTexture.new()
 atlas.atlas=load(ART+"bag.png"); atlas.region=Rect2(0,0,1177,1024)
 var back:=TextureRect.new(); back.texture=atlas
 back.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 back.size=Vector2(456,397); window.add_child(back)
 var end:=Button.new(); end.text="×"; end.position=Vector2(395,30); end.size=Vector2(39,38)
 end.pressed.connect(func(): if climber:climber.toggle_bag())
 window.add_child(end)
 # панель героя рядом с сумкой (слева от окна camp.gd)
 hero_panel=Panel.new(); hero_panel.size=Vector2(190,400)
 hero_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
 hero_panel.offset_left=-696; hero_panel.offset_right=-506
 hero_panel.offset_top=-200; hero_panel.offset_bottom=200
 var hs=StyleBoxFlat.new(); hs.bg_color=Color(0,0,0,0); hs.border_color=Color(0,0,0,0)
 hs.set_border_width_all(3); hs.set_corner_radius_all(14)
 hero_panel.add_theme_stylebox_override("panel",hs); add_child(hero_panel)
 var face=TextureRect.new()
 portrait=face
 face.texture=render_item("hero")
 face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 face.position=Vector2(-30,0)
 face.size=Vector2(250,400)
 face.mouse_filter=Control.MOUSE_FILTER_IGNORE
 hero_panel.add_child(face)
 equip_icon=slot(Vector2(-11,177),Vector2(72,201),2)
 pants_slot=slot(Vector2(60,191),Vector2(76,84),3)
 for i in 8:
  var icon=TextureRect.new()
  icon.texture=load(ART+["item-apple","item-meat"][i]+".png") if i<2 else render_item(IDS[i])
  icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
  icon.size=Vector2(78,84)
  icon.position=cfg.get_value("bag","slot%d"%i,[Vector2(104,143),Vector2(262,177),Vector2(178,95),Vector2(162,244),Vector2(258,80),Vector2(70,250),Vector2(300,250),Vector2(180,160)][i])
  icon.mouse_filter=Control.MOUSE_FILTER_STOP
  icon.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
  icon.tooltip_text=["Яблоко","Мясо",climber.weapon_profile.title,"Шорты","Бивень кабана","Палки: перетащи на камушки — костёр","Камушки: перетащи палки сюда — костёр","Уменьшённый кролик: двойной клик или вытащи из сумки — расширится, E в седло"][i]
  icon.gui_input.connect(item_event.bind(i))
  window.add_child(icon); icons.append(icon)
  var count=make_label("",17,"FFF1CB")
  count.mouse_filter=Control.MOUSE_FILTER_IGNORE
  count.position=Vector2(53,61); count.size=Vector2(32,26)
  icon.add_child(count); counts.append(count)
  if i in [0,1,4,5,6,7]:amount[i]=maxi(0,cfg.get_value("bag","amount%d"%i,amount[i]))
 window.gui_input.connect(win_event)
 craft_icon=TextureRect.new()
 craft_icon.texture=render_item("campfire")
 craft_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 craft_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 craft_icon.size=Vector2(110,110); craft_icon.position=Vector2(173,120)
 craft_icon.mouse_filter=Control.MOUSE_FILTER_STOP
 craft_icon.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
 craft_icon.tooltip_text="Костёр: 2 палки + 6 камушков"
 craft_icon.visible=false
 craft_icon.gui_input.connect(craft_event)
 window.add_child(craft_icon)
 craft_label=make_label("Костёр · 2 палки + 6 камушков",16,"FFF1CB",HORIZONTAL_ALIGNMENT_CENTER)
 craft_label.position=Vector2(143,232); craft_label.size=Vector2(170,24)
 craft_label.visible=false
 window.add_child(craft_label)


 refresh()
func _unanchor(c:Control):
 var gp=c.global_position; c.set_anchors_preset(Control.PRESET_TOP_LEFT); c.position=gp
func win_event(event:InputEvent):
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if event.pressed: _unanchor(window); win_drag=true; win_grip=get_viewport().get_mouse_position()-window.position; window.move_to_front()
  else: win_drag=false
 elif event is InputEventMouseMotion and win_drag:
  var vp=get_viewport().get_visible_rect().size
  window.position=(get_viewport().get_mouse_position()-win_grip).clamp(Vector2(-380,-320),vp-Vector2(76,80))
const ITEM_ALIASES:={"яблоко":"apple","мясо":"meat","меч":"weapon","оружие":"weapon","шорты":"pants","штаны":"pants","бивень":"tusk","палка":"stick","палки":"stick","палочка":"stick","камень":"stone","камни":"stone","камушек":"stone","камушки":"stone","кролик":"rabbit","заяц":"rabbit","зайчик":"rabbit"}
func add_item(id:String,count:int=1)->bool:
 # v89 чит: любой предмет в рюкзак (кнопки чит-листа F1 и /item в чате)
 var key:String=ITEM_ALIASES.get(id.strip_edges().to_lower(),id.strip_edges().to_lower())
 var i:int=IDS.find(key)
 if i<0 or count<=0:return false
 if key=="weapon":
  if climber:climber.weapon_taken=true;climber.weapon_equipped=false
 elif key=="pants":
  if climber:climber.set_trousers(false)
 else:
  amount[i]+=count
 save();refresh()
 return true
func save():
 if climber and climber.override_input:return
 for i in 8:cfg.set_value("bag","slot%d"%i,icons[i].position)
 for i in [0,1,4,5,6,7]:cfg.set_value("bag","amount%d"%i,amount[i])
 cfg.save(SAVE)
func refresh():
 for i in [0,1,4,5,6,7]:
  counts[i].text=str(amount[i]); icons[i].visible=amount[i]>0
 counts[2].text=""
 # одетое не остаётся в сумке
 icons[2].visible=climber!=null and climber.weapon_taken and not climber.weapon_equipped
 equip_icon.visible=climber!=null and climber.weapon_equipped
 if climber:
  icons[3].visible=not climber.trousers
  pants_slot.visible=climber.trousers
  sync_preview()
  climber.cloth(preview,climber.trousers)
  held.visible=climber.weapon_equipped
  portrait.flip_h=climber.left_handed and climber.weapon_equipped
  equip_icon.position.x=129 if climber.left_handed else -11
  equip_icon.tooltip_text="ПКМ — сменить руку"
  preview.get_parent().render_target_update_mode=SubViewport.UPDATE_ONCE
  if pants_preview:pants_preview.get_parent().render_target_update_mode=SubViewport.UPDATE_ONCE
func show_bag():
 opened=true; refresh(); visible=true
func hide_bag():
 ghost.hide(); equip_drag=false
 opened=false; visible=false; dragging=-1; save()
func craft_event(event:InputEvent):
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
  if amount[5]>=2 and amount[6]>=6:
   amount[5]-=2; amount[6]-=6; save(); refresh()
   craft_icon.visible=false; craft_label.visible=false
   climber.get_parent().craft_campfire(climber)
func show_craft():
 craft_icon.visible=true; craft_label.visible=true
 var ok=amount[5]>=2 and amount[6]>=6
 craft_icon.modulate=Color.WHITE if ok else Color(.35,.35,.35,.75)
 craft_label.text="Костёр · 2 палки + 6 камушков" if ok else "Костёр · палок %d/2, камушков %d/6"%[amount[5],amount[6]]
 craft_icon.move_to_front(); craft_label.move_to_front()
func item_event(event:InputEvent,i:int):
 if not opened or not visible or not climber.bag_ground:return
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if event.pressed and event.double_click and i==3 and climber:
   climber.set_trousers(true)
  elif event.pressed and event.double_click and IDS[i]=="rabbit" and climber:
   use_rabbit()
  elif event.pressed and event.double_click and IDS[i]=="weapon" and climber:
   climber.equip_weapon(true); refresh()
  elif event.pressed:
   dragging=i; grip=event.position; icons[i].move_to_front()
  else:
   if dragging==i:
    dragging=-1; drop_item(i)
 elif event is InputEventMouseMotion and dragging==i:
  # свободно, без clamp camp.gd только внутри: можно увести за окно чтобы выкинуть
  icons[i].position=window.get_local_mouse_position()-grip
func use_rabbit():
 # уменьшённый кролик из сумки расширяется рядом (тест седла)
 if amount[7]<=0 or not climber:return
 var host=climber.get_parent()
 if host and host.has_method("release_bag_rabbit") and host.release_bag_rabbit():
  amount[7]-=1
  save(); refresh()
  climber.close_bag_now(true)
func drop_item(i:int):
 var center=window.global_position+icons[i].position+icons[i].size*.5
 # перетащили палочки на камушки — предлагает сделать костёр
 if i in [5,6] and icons[11-i].visible and icons[11-i].get_global_rect().has_point(center):
  icons[i].position=icons[i].position.clamp(Vector2(51,77),Vector2(326,267))
  show_craft(); save(); refresh(); return
 var on_hero=hero_panel.get_global_rect().has_point(center)
 var in_bag=window.get_global_rect().has_point(center)
 if i==3:
  if on_hero:climber.set_trousers(true)
 elif IDS[i]=="weapon" and climber:
  if on_hero:
   drop_hand(center)
   climber.equip_weapon(true)
  elif not in_bag:climber.drop_weapon()
 elif IDS[i]=="rabbit":
  if not in_bag:use_rabbit()
 elif not in_bag and not on_hero:
  if amount[i]>0:
   amount[i]-=1
   if climber:climber.drop_food(IDS[i])
 # вернуть иконку внутрь сумки, если осталась в ней
 icons[i].position=icons[i].position.clamp(Vector2(51,77),Vector2(326,267))
 save(); refresh()

func slot(pos,extent,i):
 var area=TextureRect.new()
 area.mouse_filter=Control.MOUSE_FILTER_STOP
 area.position=pos
 area.size=extent
 area.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
 hero_panel.add_child(area)
 area.gui_input.connect(equip_event.bind(i,area,pos))
 return area
func equip_event(event,i,area,pos):
 if not opened or not visible or not climber.bag_ground:return
 if i==2 and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
  area.accept_event()
  select_hand(not climber.left_handed)
  return
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  area.accept_event()
  if event.pressed:
   equip_drag=true
  if event.double_click or not event.pressed and equip_drag:
   equip_drag=false
   if event.double_click or window.get_global_rect().has_point(get_viewport().get_mouse_position()):
    if i==2:climber.equip_weapon(false)
    else:climber.set_trousers(false)
   elif i==2 and hero_panel.get_global_rect().has_point(get_viewport().get_mouse_position()):
    drop_hand(get_viewport().get_mouse_position())
   ghost.hide()
 elif event is InputEventMouseMotion and equip_drag:
  area.accept_event()
  ghost.texture=icons[i].texture
  ghost.global_position=get_viewport().get_mouse_position()-ghost.size*.5
  ghost.show()
  ghost.move_to_front()
func sync_preview():
 # Иконка героя живая: тот же аватар и настройки редактора, что в игре
 # (пол, волосы, кожа, глаза, шортики, рисунок лица).
 if not climber or not preview:return
 var src=climber.model.get_node("Char/Skeleton3D")
 for target in [preview,pants_preview]:
  if not target:continue
  var dst=target.get_node("Char/Skeleton3D")
  for node_name in ["mesh_0_007","Hair","Outfit","Starlight_008"]:
   var s_node=src.get_node(node_name)
   var d_node=dst.get_node(node_name)
   d_node.mesh=s_node.mesh
   d_node.visible=s_node.visible
   for i in s_node.mesh.get_surface_count():
    d_node.set_surface_override_material(i,s_node.get_surface_override_material(i))
 # штанишки в слоте: тело прозрачное, видны только шортики
 if pants_preview:
  var hide=StandardMaterial3D.new()
  hide.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
  hide.albedo_color=Color.TRANSPARENT
  var psk=pants_preview.get_node("Char/Skeleton3D")
  psk.get_node("mesh_0_007").set_surface_override_material(0,hide)
  psk.get_node("Hair").visible=false
  psk.get_node("Starlight_008").visible=false
func render_item(kind):
 var view=SubViewport.new()
 view.own_world_3d=true
 view.transparent_bg=true
 view.size=Vector2i(500,800) if kind=="hero" else Vector2i(256,256)
 view.msaa_3d=Viewport.MSAA_4X
 add_child(view)
 var camera=Camera3D.new()
 view.add_child(camera)
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 camera.size=2.28 if kind=="hero" else (1.35 if kind in ["campfire","stick","stone"] else (.59 if kind=="pants" else climber.weapon_profile.icon_size()))
 camera.position=Vector3(0,1.055 if kind=="hero" else (.85 if kind=="pants" else 0.),4)
 for side in [-1,1]:
  var light=DirectionalLight3D.new()
  view.add_child(light)
  light.rotation_degrees=Vector3(-32,35*side,0)
  light.light_energy=.94 if side==1 else .58
 if kind=="rabbit":
  # иконка уменьшённого кролика: тело, голова, длинные уши, седло
  var fur=StandardMaterial3D.new(); fur.albedo_color=Color("8a8d94"); fur.roughness=.95
  var cream=StandardMaterial3D.new(); cream.albedo_color=Color("e8e2d4"); cream.roughness=.95
  var leather=StandardMaterial3D.new(); leather.albedo_color=Color("7a4a2c"); leather.roughness=.9
  var teal=StandardMaterial3D.new(); teal.albedo_color=Color("2e7a72"); teal.roughness=.9
  var parts=[[Vector3(0,-.12,0),Vector3(.52,.44,.72),fur],[Vector3(0,.16,.38),Vector3(.34,.34,.36),fur],[Vector3(0,-.22,.10),Vector3(.40,.30,.56),cream],[Vector3(0,.10,-.02),Vector3(.46,.16,.50),teal],[Vector3(0,.18,-.02),Vector3(.34,.14,.38),leather],[Vector3(0,-.06,-.44),Vector3(.20,.20,.18),cream]]
  for part in parts:
   var mi=MeshInstance3D.new(); var sm3=SphereMesh.new()
   sm3.radius=.5; sm3.height=1.0; sm3.radial_segments=18; sm3.rings=12
   mi.mesh=sm3; mi.material_override=part[2]
   mi.position=part[0]; mi.scale=part[1]
   view.add_child(mi)
  for side in [-1,1]:
   var ear=MeshInstance3D.new(); var em=CylinderMesh.new()
   em.top_radius=.035; em.bottom_radius=.075; em.height=.62; em.radial_segments=10
   ear.mesh=em; ear.material_override=fur
   ear.position=Vector3(side*.11,.58,.34); ear.rotation_degrees=Vector3(-18,0,side*-10)
   view.add_child(ear)
   var eye=MeshInstance3D.new(); var eym=SphereMesh.new()
   eym.radius=.035; eym.height=.07; eym.radial_segments=10; eym.rings=8
   eye.mesh=eym
   var darkm=StandardMaterial3D.new(); darkm.albedo_color=Color("1c1410")
   eye.material_override=darkm
   eye.position=Vector3(side*.13,.20,.53)
   view.add_child(eye)
  camera.size=1.25
  view.render_target_update_mode=SubViewport.UPDATE_ONCE
  return view.get_texture()
 if kind in ["stick","campfire","stone"]:
  if kind=="stone":
   # один большой камушек одним мешем (v29)
   var stn=MeshInstance3D.new(); var sm2=SphereMesh.new()
   sm2.radius=.5; sm2.height=1.0; sm2.radial_segments=18; sm2.rings=10
   stn.mesh=sm2; var stm=StandardMaterial3D.new(); stm.albedo_color=Color("8d8578"); stm.roughness=.95
   stn.material_override=stm; stn.position=Vector3(0,-.08,0); stn.scale=Vector3(.62,.42,.5)
   view.add_child(stn)
  elif kind=="stick":
   var st=MeshInstance3D.new(); var cm=CylinderMesh.new()
   cm.top_radius=.025; cm.bottom_radius=.045; cm.height=.85; cm.radial_segments=10
   st.mesh=cm; var bm=StandardMaterial3D.new(); bm.albedo_color=Color("7a5230"); bm.roughness=.95; st.material_override=bm
   st.rotation.z=.8; view.add_child(st)
   var tw=MeshInstance3D.new(); var cm2=CylinderMesh.new()
   cm2.top_radius=.012; cm2.bottom_radius=.025; cm2.height=.34; cm2.radial_segments=8
   tw.mesh=cm2; tw.material_override=bm; tw.position=Vector3(.12,.12,0); tw.rotation.z=-.7; view.add_child(tw)
  else:
   for a in 5:
    var log=MeshInstance3D.new(); var cm=CylinderMesh.new()
    cm.top_radius=.035; cm.bottom_radius=.05; cm.height=.62; cm.radial_segments=10
    log.mesh=cm; var bm=StandardMaterial3D.new(); bm.albedo_color=Color("6e4a2c"); log.material_override=bm
    log.rotation_degrees=Vector3(90,0,a*72); log.position=Vector3(sin(a*1.26)*.1,-.18,cos(a*1.26)*.1); view.add_child(log)
   var flame=MeshInstance3D.new(); var sm=SphereMesh.new(); sm.radius=.16; sm.height=.5; sm.radial_segments=16; sm.rings=8
   flame.mesh=sm; var fm=StandardMaterial3D.new(); fm.albedo_color=Color("ff8a2a"); fm.emission_enabled=true; fm.emission=Color("ff6a00"); fm.emission_energy_multiplier=3.
   flame.material_override=fm; flame.position.y=.05; flame.scale=Vector3(.8,1.4,.8); view.add_child(flame)
   var core=MeshInstance3D.new(); core.mesh=sm; var cm3=StandardMaterial3D.new(); cm3.albedo_color=Color("ffd76a"); cm3.emission_enabled=true; cm3.emission=Color("ffbe3c"); cm3.emission_energy_multiplier=4.
   core.material_override=cm3; core.position.y=-.02; core.scale=Vector3(.45,.9,.45); view.add_child(core)
  view.render_target_update_mode=SubViewport.UPDATE_ONCE
  return view.get_texture()
 if kind=="tusk":
  var tusk=MeshInstance3D.new()
  tusk.mesh=preload("res://actors/boar/Tusk.res")
  view.add_child(tusk)
  camera.size=.39
  tusk.rotation.z=-.22
  view.render_target_update_mode=SubViewport.UPDATE_ONCE
  return view.get_texture()
 var profile=climber.weapon_profile
 var weapon=profile.make_model()
 if kind=="weapon":
  view.add_child(weapon)
  weapon.rotation.z=-.76
  weapon.position=-weapon.basis.y*(profile.tip-profile.butt)*.5
 else:
  var boy=preload("res://player/Boy.glb").instantiate()
  view.add_child(boy)
  var sk=boy.get_node("Char/Skeleton3D")
  var anim=boy.get_node("AnimationPlayer")
  anim.play("Idle")
  anim.advance(0)
  anim.pause()
  if kind=="pants":
   pants_preview=boy
   weapon.free()
   var hide=StandardMaterial3D.new()
   hide.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
   hide.albedo_color=Color.TRANSPARENT
   sk.get_node("mesh_0_007").set_surface_override_material(0,hide)
   sk.get_node("Hair").visible=false
   sk.get_node("Starlight_008").visible=false
  else:
   preview=boy
   held=weapon
   var util=preload("res://player/animation/PoseMath.gd")
   var grip=preload("res://player/animation/Balance.gd").new()
   var id=sk.find_bone("Hand.R")
   var dir=Vector3(-.25,-.755,.61).normalized()
   var y=Vector3.DOWN.slide(dir).normalized()
   util.set_basis(sk,"Hand.R",Basis(-dir,y,(-dir).cross(y)))
   grip.build_finger_grip(sk,id)
   for nm in grip.finger_grip:sk.set_bone_global_pose(sk.find_bone(nm),util.gp(sk,"Hand.R")*grip.finger_grip[nm])
   grip.free()
   sk.add_child(weapon)
   weapon.transform=util.gp(sk,"Hand.R")*profile.attachment()
 view.render_target_update_mode=SubViewport.UPDATE_ONCE
 return view.get_texture()
