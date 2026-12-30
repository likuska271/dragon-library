extends Node
# v57: звук шага от пользователя (stable_audio_3_00002.mp3 -> StepUser.wav,
# пик нормализован, края сглажены от щелчка) на 20% громкости.
# Динамика от скорости/приседа сохранена вокруг этих 20%: бег — ровно
# 20%, ходьба тише, присед ещё тише. Камень — тот же звук чуть ниже тоном.
const VOLUME:float=0.20 # 20% громкости
var random=RandomNumberGenerator.new()
var clip:AudioStream
var voices=[]
var next=0
func _ready():
 clip=load("res://audio/StepUser.wav")
 for i in 2:
  var voice=AudioStreamPlayer.new()
  add_child(voice)
  voices.append(voice)
func step(stone,db):
 var voice=voices[next]
 next=1-next
 voice.stream=clip
 # db от Climber: бег -12.5, ходьба ~-16, присед -23; бег = 20%
 voice.volume_db=linear_to_db(VOLUME)+(db+12.5)*0.5+random.randf_range(-1.2,.6)
 voice.pitch_scale=random.randf_range(.94,1.02) if stone else random.randf_range(.98,1.06)
 voice.play()
