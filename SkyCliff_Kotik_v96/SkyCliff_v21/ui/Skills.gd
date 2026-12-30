extends CanvasLayer
# Прокачка как в Ultima: скиллы растут от использования, проценты 0.0–100.0.
# Кнопка «Скиллы» / клавиша K — свиток с надписями.
var hero
var opened=false
var panel=Control.new()
var rows={}
var toast=Label.new()
var toast_t=0.
var announce_label=Label.new()
var announce_t=0.
var cfg=ConfigFile.new()
const SAVE="user://skycliff_skills.cfg"
const DEFS=[
 ["sword","Владение мечом","Урон мечом по живым врагам. Манекены не в счёт."],
 ["unarmed","Рукопашный бой","Урон ударами руками по живым врагам."],
 ["endurance","Выносливость","Бег. Медленнее тратится выносливость."],
 ["recovery","Восстановление","Естественное восстановление здоровья."],
 ["elixir","Восприятие к эликсирам","Лечение едой и эликсирами сильнее."],
 ["toughness","Стойкость","Тебя бьют живые враги. Урона со временем меньше."],
 ["agility","Ловкость","Крошечный шанс увернуться отскоком. Растёт от уворотов."],
]
# Древнеписьменные шрифты свитка (OFL, кириллица): Ruslan Display —
# заголовок и названия, Cormorant SC — подсказки и итоги, читаемо.
const FONT_TITLE=preload("res://assets/fonts/RuslanDisplay.ttf")
const FONT_TEXT=preload("res://assets/fonts/CormorantSC.ttf")
var values={}
func _ready():
 cfg.load(SAVE)
 for d in DEFS: values[d[0]]=clampf(cfg.get_value("skills",d[0],5. if d[0]=="agility" else 0.),0.,100.) # ловкость стартует с 5: шанс крошечный, но есть чему расти
 var btn=Button.new()
 btn.text="✦ Скиллы"
 btn.position=Vector2(28,92)
 btn.size=Vector2(126,38)
 btn.add_theme_font_size_override("font_size",18)
 var bs=StyleBoxFlat.new()
 bs.bg_color=Color("3a2a3f"); bs.border_color=Color("c9a24d")
 bs.set_border_width_all(2); bs.set_corner_radius_all(10)
 btn.add_theme_stylebox_override("normal",bs)
 var bh=bs.duplicate(); bh.bg_color=Color("54406b")
 btn.add_theme_stylebox_override("hover",bh)
 btn.add_theme_color_override("font_color",Color("ffe9b8"))
 btn.pressed.connect(toggle)
 add_child(btn)
 # свиток
 panel.visible=false
 panel.set_anchors_preset(Control.PRESET_CENTER)
 panel.offset_left=-255; panel.offset_right=255; panel.offset_top=-332; panel.offset_bottom=332
 add_child(panel)
 var parchment=Panel.new()
 parchment.position=Vector2(18,26); parchment.size=Vector2(474,584)
 var ps=StyleBoxFlat.new()
 ps.bg_color=Color("e8d5a8"); ps.border_color=Color("9a743f")
 ps.set_border_width_all(3); ps.set_corner_radius_all(8)
 ps.shadow_color=Color(0,0,0,.45); ps.shadow_size=12; ps.shadow_offset=Vector2(0,6)
 parchment.add_theme_stylebox_override("panel",ps)
 panel.add_child(parchment)
 for y in [6,604]: # валики свитка
  var roll=Panel.new()
  roll.position=Vector2(0,y); roll.size=Vector2(510,30)
  var rs=StyleBoxFlat.new()
  rs.bg_color=Color("c9a86a"); rs.border_color=Color("8a623e")
  rs.set_border_width_all(2); rs.set_corner_radius_all(15)
  rs.shadow_color=Color(0,0,0,.4); rs.shadow_size=8
  roll.add_theme_stylebox_override("panel",rs)
  panel.add_child(roll)
 var title=label("✦  С К И Л Л Ы  ✦",30,"5a3d1e",HORIZONTAL_ALIGNMENT_CENTER,FONT_TITLE)
 title.position=Vector2(18,44); title.size=Vector2(474,40)
 panel.add_child(title)
 var sub=label("растут от использования, как в Ultima",17,"8a623e",HORIZONTAL_ALIGNMENT_CENTER,FONT_TEXT)
 sub.position=Vector2(18,84); sub.size=Vector2(474,24)
 panel.add_child(sub)
 var y=118.
 for d in DEFS:
  var name_l=label(d[1],20,"4a3018",HORIZONTAL_ALIGNMENT_LEFT,FONT_TITLE)
  name_l.position=Vector2(52,y); name_l.size=Vector2(300,26)
  panel.add_child(name_l)
  var pct=label("0.0%",20,"7a4a1e",HORIZONTAL_ALIGNMENT_RIGHT,FONT_TEXT)
  pct.position=Vector2(368,y); pct.size=Vector2(90,26)
  panel.add_child(pct)
  var bar=Panel.new() # тонкая полоска: ProgressBar раздувал высоту
  bar.position=Vector2(52,y+29); bar.size=Vector2(406,7)
  var bg=StyleBoxFlat.new(); bg.bg_color=Color("cbb27e"); bg.set_corner_radius_all(3)
  bar.add_theme_stylebox_override("panel",bg)
  panel.add_child(bar)
  var fill=Panel.new()
  fill.position=Vector2(52,y+29); fill.size=Vector2(0,7)
  var fg=StyleBoxFlat.new(); fg.bg_color=Color("b4762e"); fg.set_corner_radius_all(3)
  fill.add_theme_stylebox_override("panel",fg)
  panel.add_child(fill)
  var hint=label(d[2],15,"7d5a33",HORIZONTAL_ALIGNMENT_LEFT,FONT_TEXT)
  hint.position=Vector2(52,y+37); hint.size=Vector2(406,20)
  panel.add_child(hint)
  rows[d[0]]={"pct":pct,"bar":fill}
  y+=60.
 var total=label("",18,"5a3d1e",HORIZONTAL_ALIGNMENT_CENTER,FONT_TEXT)
 total.position=Vector2(18,552); total.size=Vector2(474,28)
 total.name="Total"
 panel.add_child(total)
 toast.add_theme_font_override("font",FONT_TITLE)
 toast.position=Vector2(28,172)
 toast.add_theme_font_size_override("font_size",17)
 toast.add_theme_color_override("font_color",Color("ffe9a8"))
 toast.add_theme_color_override("font_outline_color",Color(.06,.05,.14,.85))
 toast.add_theme_constant_override("outline_size",5)
 toast.modulate.a=0
 add_child(toast)
 announce_label.position=Vector2(28,138)
 announce_label.add_theme_font_override("font",FONT_TITLE)
 announce_label.add_theme_font_size_override("font_size",24)
 announce_label.add_theme_color_override("font_color",Color("b8f0ff"))
 announce_label.add_theme_color_override("font_outline_color",Color(.06,.05,.14,.85))
 announce_label.add_theme_constant_override("outline_size",6)
 announce_label.modulate.a=0
 add_child(announce_label)
 refresh()
func label(text,size,col,align=HORIZONTAL_ALIGNMENT_LEFT,font=null):
 var l=Label.new(); l.text=text; l.horizontal_alignment=align
 if font:l.add_theme_font_override("font",font)
 l.add_theme_font_size_override("font_size",size)
 l.add_theme_color_override("font_color",Color(col))
 return l
func refresh():
 var sum=0.
 for d in DEFS:
  var v=values[d[0]]; sum+=v
  rows[d[0]].pct.text="%.1f%%"%v
  rows[d[0]].bar.size.x=406.*v/100.
 panel.get_node("Total").text="Всего: %.1f%%"%sum
func toggle():
 opened=not opened
 panel.visible=opened
 if opened: refresh()
func _unhandled_input(e):
 if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_K:
  toggle()
func value(id): return values.get(id,0.)
func announce(text):
 announce_label.text=text
 announce_label.modulate.a=1.; announce_t=2.2
func train(id,factor=1.,force=false):
 # шанс роста падает с уровнем, как в Ultima; прирост 0.1 (редко 0.2)
 # force — гарантированный рост (уворот ловкости: +0.1 за сам факт)
 var v=values[id]
 if v>=100.: return false
 var chance=(1.-v/100.)*.30*factor
 if not force and randf()>chance: return false
 var gain=.2 if randf()<.18 else .1
 values[id]=minf(100.,v+gain)
 refresh(); save()
 for d in DEFS:
  if d[0]==id: toast.text="+%.1f  %s  (%.1f%%)"%[gain,d[1],values[id]]
 toast.modulate.a=1.; toast_t=2.6
 return true
func save():
 if hero and hero.override_input: return
 for d in DEFS: cfg.set_value("skills",d[0],values[d[0]])
 cfg.save(SAVE)
func _process(dt):
 if toast_t>0:
  toast_t-=dt
  toast.modulate.a=clampf(toast_t/.7,0.,1.)
 if announce_t>0:
  announce_t-=dt
  announce_label.modulate.a=clampf(announce_t/.7,0.,1.)
