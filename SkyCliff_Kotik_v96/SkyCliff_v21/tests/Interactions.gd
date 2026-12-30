extends SceneTree
var p
var world
var failed=0
var sk
var stats={}
var grip_error=0.
func _initialize():call_deferred("go")
func frames(n):
 for i in n:await physics_frame
func check(cond,label):
 if not cond:failed+=1
 print("OK " if cond else "FAIL ",label)
func key(code):
 var k=InputEventKey.new()
 k.physical_keycode=code
 k.pressed=true
 p._unhandled_input(k)
func go():
 world=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 p=world.get_node("Climber")
 p.override_input=true
 var y=world.yard
 var b=y.beasts[0]
 var bag=world.bag_ui
 await frames(580)
 check(p.ap.current_animation=="Idle","normal idle")
 await frames(42)
 check(p.rocking and p.ap.current_animation=="RockIdle","delay")
 await frames(480)
 check(not p.rocking and p.next_rock>=5. and p.next_rock<=15.,"idle reset")
 p.drive=Vector3.RIGHT
 await frames(6)
 p.drive=Vector3.ZERO
 await frames(16)
 check(p.next_rock==10.,"movement resets idle")
 p.position=Vector3(14.55,.05,22.58)
 await frames(4)
 key(KEY_E)
 await frames(52)
 check(y.blocked and y.hinge.rotation.y<1.53 and y.panel_distance(p.position,y.hinge.rotation.y)>.43,"stop at hero")
 p.position=Vector3(11.9,.05,23)
 await frames(55)
 check(y.hinge.rotation.y>1.55,"resume")
 p.position=Vector3(17.2,.05,22.1)
 check(y.near_gate(),"E at open tip")
 p.position=Vector3(11.9,.05,23)
 key(KEY_E)
 for i in 120:
  await physics_frame
  if y.hinge.rotation.y<.001:break
 check(y.hinge.rotation.y<.001,"closed")
 b.position=Vector3(4,.05,23)
 b.rotation.y=0.
 b.hurt(100)
 p.position=Vector3(2,.05,23)
 p.drive=Vector3.RIGHT
 await frames(65)
 p.drive=Vector3.ZERO
 await frames(10)
 check(p.position.x<3.35 and p.position.x>2.9 and y.loot_target()==b,"corpse collision")
 var amount=bag.amount[4]
 key(KEY_E)
 key(KEY_E)
 await frames(30)
 check(p.ap.current_animation=="Pickup" and is_instance_valid(b),"reach for tusks")
 await frames(19)
 var glow=world.get_node_or_null("TuskGlow")
 check(glow!=null and glow.get_child(0).light_color.g<.1,"red glow")
 await frames(50)
 check(not is_instance_valid(b) and bag.amount[4]==amount+2 and y.beasts.size()==2,"loot once")
 key(KEY_B)
 await frames(96)
 check(bag.icons[4].visible and bag.counts[4].text==str(amount+2),"tusk icon and count")
 var before=bag.hero_panel.position
 var click=InputEventMouseButton.new()
 click.button_index=MOUSE_BUTTON_LEFT
 click.pressed=true
 bag.pants_slot.gui_input.emit(click)
 bag.pants_slot.gui_input.emit(InputEventMouseMotion.new())
 check(bag.ghost.visible and bag.hero_panel.position==before and bag.pants_slot.texture==null,"independent drag")
 click.pressed=false
 bag.pants_slot.gui_input.emit(click)
 print("FAILURES ",failed)
 quit(failed)
