extends CanvasLayer
# v89: чит-лист — F1 открывает/закрывает. Читы чата, клавиши и
# спавн любого предмета в рюкзак кнопками (количество x1/x10/x100).
var climber
var panel:PanelContainer
var feedback:Label
var count:int=1
var count_buttons:Array=[]

const ITEMS:Array=[
	["apple","Яблоко"],["meat","Мясо"],["weapon","Меч"],["pants","Шорты"],
	["tusk","Бивень"],["stick","Палка"],["stone","Камень"],["rabbit","Кролик"],
]
const TEXT:String="""ЧИТЫ (Enter — чат, команда, Enter):
/item <предмет> [кол-во] — любой предмет в рюкзак
   apple яблоко · meat мясо · weapon меч · pants шорты
   tusk бивень · stick палка · stone камень · rabbit кролик
   пример: /item stone 10   (можно по-русски: /item камень 10)
/give — то же самое, что /item
/stone — 10 камушков кольцом вокруг героя
/wood — 10 палок в рюкзак
/help — этот чит-лист

КЛАВИШИ:
WASD движение · Shift бег · Ctrl присед/подкат (на склоне и ветках — скольжение до низа, рулить A/D, Space выпрыгнуть) · Space прыжок
мышь обзор · колесо — дистанция камеры · ЛКМ удар
E предмет/лут/седло · B сумка · C сесть · Enter чат
1 кулаки · 2 меч · 3–0 пустые слоты оружия
T приручить (нужна палка в сумке) · G кролик в сумку (уменьшение) · H кролик оставаться/следом
Кролик верхом: WASD ходьба · Shift скакать · Space большой прыжок
F или J пнуть труп · M карта · N звук · Tab скрыть HUD
F1 чит-лист · F6 меню телепорта · F7/F8/F9 свет темнее/светлее/сброс
F10 горный лес / Приливная долина · Esc закрыть/курсор
Space у ствола большого дерева — лезть (W/S, A/D, Space отпрыгнуть)
Кролик: E в седло, WASD шаг, Shift скакать, Space большой прыжок; без всадника рядом идёт шагом следом, в покое дышит
Костёр: в сумке перетащи палки на камушки (2 палки + 6 камушков)"""

func _ready()->void:
	layer=11
	panel=PanelContainer.new()
	panel.name="CheatSheetPanel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left=-330; panel.offset_right=330
	panel.offset_top=-330; panel.offset_bottom=330
	var sb:=StyleBoxFlat.new()
	sb.bg_color=Color(.06,.05,.11,.94)
	sb.border_color=Color("c9a24d"); sb.set_border_width_all(2)
	sb.set_corner_radius_all(12); sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel",sb)
	add_child(panel)
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",8)
	panel.add_child(box)
	var title:=Label.new()
	title.text="Чит-лист  (F1 — закрыть)"
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",24)
	title.add_theme_color_override("font_color",Color("ffd76a"))
	box.add_child(title)
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(620,400)
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var body:=Label.new()
	body.text=TEXT
	body.add_theme_font_size_override("font_size",16)
	body.add_theme_color_override("font_color",Color("fff3d6"))
	scroll.add_child(body)
	var spawn_title:=Label.new()
	spawn_title.text="Спавн в рюкзак:"
	spawn_title.add_theme_font_size_override("font_size",18)
	spawn_title.add_theme_color_override("font_color",Color("ffd76a"))
	box.add_child(spawn_title)
	var counts:=HBoxContainer.new()
	counts.add_theme_constant_override("separation",6)
	box.add_child(counts)
	for n in [1,10,100]:
		var cb:=Button.new()
		cb.text="x"+str(n)
		cb.custom_minimum_size=Vector2(70,32)
		cb.pressed.connect(_set_count.bind(n))
		counts.add_child(cb)
		count_buttons.append(cb)
	feedback=Label.new()
	feedback.text=""
	feedback.add_theme_font_size_override("font_size",16)
	feedback.add_theme_color_override("font_color",Color("8ff2dd"))
	counts.add_child(feedback)
	var grid:=GridContainer.new()
	grid.columns=4
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	box.add_child(grid)
	for item in ITEMS:
		var b:=Button.new()
		b.text="+ "+item[1]
		b.custom_minimum_size=Vector2(150,38)
		b.add_theme_font_size_override("font_size",17)
		b.pressed.connect(_spawn.bind(item[0],item[1]))
		grid.add_child(b)
	panel.visible=false
	_set_count(1)

func _set_count(n:int)->void:
	count=n
	for i in count_buttons.size():
		count_buttons[i].modulate=Color("ffd76a") if [1,10,100][i]==n else Color.WHITE

func _spawn(id:String,label_text:String)->void:
	var world=get_parent()
	var bag=world.get_node_or_null("BagUI") if world else null
	if bag and bag.has_method("add_item") and bag.add_item(id,count):
		feedback.text="+%d %s в рюкзак ♥"%[count,label_text]
	else:
		feedback.text="Не получилось: "+label_text

func toggle(show_it:Variant=null)->void:
	panel.visible=(not panel.visible) if show_it==null else bool(show_it)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if panel.visible else Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e)->void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_F1:
			if climber and (climber.chat_open or climber.editor_open):return
			toggle()
			get_viewport().set_input_as_handled()
		elif e.keycode==KEY_ESCAPE and panel.visible:
			toggle(false)
			get_viewport().set_input_as_handled()
