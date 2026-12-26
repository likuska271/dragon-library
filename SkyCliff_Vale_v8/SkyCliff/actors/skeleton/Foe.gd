extends Node3D
# Общий противник долины: скелет из пещеры или дерево-энт.
# Подключён к тому же выбору цели и удару, что и кабаны.
var hero
var yard
var hp:=60
var max_hp:=60
var girth:=0.2
var speed:=2.4
var wake:=7.0
var reach:=1.7
var awake:=false
var wait:=0.0
var swing:=-1.0
var cool:=0.0
var bar:Label3D
var aim_point:=Marker3D.new()

func _ready():
 aim_point.position=Vector3.UP*1.1; add_child(aim_point)
 bar=Label3D.new(); bar.billboard=BaseMaterial3D.BILLBOARD_ENABLED; bar.pixel_size=.006; bar.font_size=42
 bar.outline_size=10; bar.modulate=Color("ffd7b0"); bar.visible=false
 bar.position=Vector3.UP*2.6; add_child(bar)
 build()

func build():pass
func awaken():awake=true
func move(_dt,_walking):pass
func attack():swing=.6
func flinch():pass
func die():pass
