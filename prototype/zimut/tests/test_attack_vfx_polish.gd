extends SceneTree
var fails := 0
func check(ok: bool, message: String) -> void:
	print(("OK " if ok else "FAIL ")+message)
	if not ok: fails+=1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var v := SpellVfx2D.new()
	root.add_child(v)
	check(is_equal_approx(SpellVfx2D.arrow_duration(Vector2.ZERO,Vector2(1,0)),0.16),"short shot lower bound")
	check(is_equal_approx(SpellVfx2D.arrow_duration(Vector2.ZERO,Vector2(10000,0)),0.32),"long shot upper bound")
	check(SpellVfx2D.arrow_duration(Vector2.ZERO,Vector2(280,0))>0.16,"travel duration follows distance")
	check(SpellVfx2D.supports("arrow"),"arrow texture")
	v._arrow_flight(Vector2.ZERO,Vector2(100,0),0.16)
	check(v.find_children("*","Line2D",true,false).size()==1,"directional trail added")
	await create_timer(0.35).timeout
	check(v.get_child_count()==0,"arrow and trail cleaned up")
	await v.play("arrow",Vector2(0,0),Vector2(150,0),[Vector2(150,0)],Color.WHITE,Color.WHITE)
	await create_timer(0.65).timeout
	check(v.get_child_count()==0,"single arrow impact cleaned up")
	await v.play("volley",Vector2.ZERO,Vector2(150,0),[Vector2(100,0),Vector2(150,0),Vector2(200,0)],Color.WHITE,Color.WHITE)
	await create_timer(0.7).timeout
	check(v.get_child_count()==0,"volley cleaned up")
	v.queue_free()
	await process_frame
	print("Failures: ",fails)
	quit(1 if fails else 0)
