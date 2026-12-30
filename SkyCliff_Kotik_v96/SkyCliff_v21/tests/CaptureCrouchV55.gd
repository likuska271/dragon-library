extends SceneTree
var world;var p;var cam:Camera3D
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/crouch55/"+name+".png")
	print("shot ",name)
func view(target,offset):
	cam.global_position=target+offset
	cam.look_at(target)
func _initialize():call_deferred("go")
func go():
	DirAccess.make_dir_recursive_absolute("/tmp/crouch55")
	world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	p=world.get_node("Climber");p.override_input=true;p.weapon_taken=true
	cam=Camera3D.new();cam.fov=42;cam.far=500;root.add_child(cam);cam.current=true
	await frames(15)
	var ed=world.get_node_or_null("EditorUI")
	if ed:ed.close_editor()
	for g in [1]:
		var tag="girl" if g==1 else "boy"
		if ed:ed.state.gender=g;ed.apply_all()
		p.set_gender(g)
		for mode in ["crouch","idle"]:
			p.reset(true);p.equip_weapon(true);p.position=Vector3(0,.1,37);p.drive=Vector3.ZERO;p.fast=false;p.force_duck=(mode!="idle")
			if mode=="sneak":p.drive=Vector3.FORWARD
			await frames(40)
			var c=p.global_position+Vector3(0,.62,0)
			view(c,Vector3(.9,.45,-2.6));await frames(3);await shot(tag+"-"+mode+"-front34")
			view(c,Vector3(-2.6,.35,-.3));await frames(3);await shot(tag+"-"+mode+"-side")
			view(p.global_position+Vector3(0,.95,0),Vector3(.25,.35,2.6));await frames(3);await shot(tag+"-"+mode+"-back")
			print(tag,mode,"anim=",p.ap.current_animation,"crouch_mix=",p.balance.crouch_mix,"pos=",p.global_position)
	quit(0)
