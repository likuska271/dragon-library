extends Node
var random=RandomNumberGenerator.new()
var clips=[]
var voices=[]
var last=-1
var next=0
func _ready():
 for surface in ["Grass","Stone"]:
  for i in 4:clips.append(load("res://audio/Steps/%s%d.wav"%[surface,i]))
 for i in 2:
  var voice=AudioStreamPlayer.new()
  add_child(voice)
  voices.append(voice)
func step(stone,db):
 last=(last+random.randi_range(1,3))%4
 var voice=voices[next]
 next=1-next
 voice.stream=clips[last+(4 if stone else 0)]
 voice.volume_db=db
 voice.pitch_scale=random.randf_range(.94,1.055)
 voice.play()
