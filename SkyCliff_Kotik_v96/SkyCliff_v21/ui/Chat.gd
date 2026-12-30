extends CanvasLayer
# Общий чат: полупрозрачное чёрное окошко, белые буквы, активация
# на Enter. Офлайн работает локально, в мультиплеере сообщения уходят
# всем через Multiplayer.send_chat и приходят в add_message.
# Чит-коды: /stone — десяток камней вокруг, /wood — 10 палок в сумку,
# /item <предмет> [кол-во] — любой предмет в рюкзак, /help — чит-лист (F1).
var climber
var panel:PanelContainer
var history:RichTextLabel
var input:LineEdit
var messages:Array[String]=[]
var typing=false

func _ready():
	layer=5
	panel=PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left=14;panel.offset_right=454
	panel.offset_top=-252;panel.offset_bottom=-62
	var sb=StyleBoxFlat.new()
	sb.bg_color=Color(0,0,0,0.45)
	sb.border_color=Color(1,1,1,0.18)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel",sb)
	add_child(panel)
	var stack=VBoxContainer.new()
	stack.add_theme_constant_override("separation",6)
	panel.add_child(stack)
	history=RichTextLabel.new()
	history.bbcode_enabled=false
	history.scroll_following=true
	history.selection_enabled=false
	history.custom_minimum_size=Vector2(420,132)
	history.size_flags_vertical=Control.SIZE_EXPAND_FILL
	history.add_theme_color_override("default_color",Color.WHITE)
	history.add_theme_font_size_override("normal_font_size",15)
	history.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	history.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	stack.add_child(history)
	input=LineEdit.new()
	input.placeholder_text="Сообщение…  (/item stone 10, /help)"
	input.max_length=200
	input.visible=false
	input.custom_minimum_size=Vector2(420,34)
	var isb=StyleBoxFlat.new()
	isb.bg_color=Color(0,0,0,0.65)
	isb.border_color=Color(1,1,1,0.45)
	isb.set_border_width_all(1)
	isb.set_corner_radius_all(6)
	isb.set_content_margin_all(8)
	input.add_theme_stylebox_override("normal",isb)
	input.add_theme_stylebox_override("focus",isb)
	input.add_theme_color_override("font_color",Color.WHITE)
	input.add_theme_color_override("font_placeholder_color",Color(1,1,1,0.55))
	input.add_theme_font_size_override("font_size",15)
	input.text_submitted.connect(_on_submit)
	stack.add_child(input)
	add_message("Система","Чат: Enter — написать")

func player_name()->String:
	var mp=get_node_or_null("/root/Multiplayer")
	if mp and str(mp.get("player_name"))!="":
		return str(mp.player_name)
	if FileAccess.file_exists("user://editor.json"):
		var d=JSON.parse_string(FileAccess.get_file_as_string("user://editor.json"))
		if d is Dictionary and d.has("name"):
			return str(d.name)
	return "Искра"

func add_message(who:String,text:String):
	messages.append(who+": "+text)
	while messages.size()>40:
		messages.remove_at(0)
	history.text="\n".join(messages)
	history.scroll_to_line(maxi(0,messages.size()-1))

func open_chat():
	if typing:return
	typing=true
	input.visible=true
	input.text=""
	if climber:
		climber.chat_open=true
		climber.velocity.x=0;climber.velocity.z=0
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	input.grab_focus()

func close_chat():
	typing=false
	input.visible=false
	input.release_focus()
	if climber:
		climber.chat_open=false
		if not climber.bag_open and not climber.editor_open:
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if typing:
			if e.physical_keycode==KEY_ESCAPE:
				close_chat()
				get_viewport().set_input_as_handled()
			return
		if e.physical_keycode in [KEY_ENTER,KEY_KP_ENTER]:
			if climber and (climber.editor_open or climber.bag_open or climber.dead):
				return
			open_chat()
			get_viewport().set_input_as_handled()

func _on_submit(text:String):
	var t=text.strip_edges()
	close_chat()
	if t=="":
		return
	if t.begins_with("/"):
		run_cheat(t)
		return
	add_message(player_name(),t)
	var mp=get_node_or_null("/root/Multiplayer")
	if mp and mp.has_method("send_chat"):
		mp.send_chat(t)

func run_cheat(t:String):
	var parts:=t.split(" ",false)
	var cmd=parts[0].to_lower()
	var world=get_parent()
	if cmd=="/stone":
		# десяток камней появляется вокруг персонажа
		var center=climber.global_position if climber else Vector3.ZERO
		for i in 10:
			var a=TAU*float(i)/10.0
			var pos=center+Vector3(sin(a)*1.6,0,cos(a)*1.6)
			pos.y=center.y
			world.drop_food("stone",pos)
		add_message("Чит","+10 камушков вокруг")
	elif cmd=="/wood":
		# 10 палок в сумку
		var bag=world.get_node_or_null("BagUI")
		if bag:
			bag.amount[5]+=10
			bag.save();bag.refresh()
		add_message("Чит","+10 палок в сумку")
	elif cmd in ["/item","/give","/спавн"]:
		# любой предмет в рюкзак: /item stone 10, /item камень, /give rabbit
		var bag2=world.get_node_or_null("BagUI")
		if parts.size()<2:
			add_message("Чит","/item <предмет> [кол-во]: apple meat weapon pants tusk stick stone rabbit")
		elif bag2 and bag2.has_method("add_item"):
			var n:int=int(parts[2]) if parts.size()>2 else 1
			if bag2.add_item(parts[1],maxi(1,n)):
				add_message("Чит","+%d %s в рюкзак"%[maxi(1,n),parts[1]])
			else:
				add_message("Чит","Нет такого предмета: "+parts[1]+" (apple meat weapon pants tusk stick stone rabbit)")
	elif cmd=="/help":
		var sheet=world.get_node_or_null("CheatSheet")
		if sheet:sheet.toggle(true)
		add_message("Система","Чит-лист открыт (F1 закрыть)")
	else:
		add_message("Система","Неизвестная команда: "+cmd+" — /help покажет чит-лист")
