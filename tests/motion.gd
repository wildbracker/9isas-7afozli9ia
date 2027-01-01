extends SceneTree
## Verify imported clips and the actual conversation and encounter transitions.
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func expect(actor: Node3D, clip: String) -> void:
	var rig := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not rig or rig.current_animation != clip:
		printerr(actor.name, " expected ", clip)
		failures += 1


func run() -> void:
	var save = root.get_node("SaveState")
	save.save_path = "user://motion-test.json"
	change_scene_to_file("res://scenes/first.tscn")
	await scene_changed
	var game = current_scene
	var w = game.world
	for actor in [w.hero, w.fisher, w.lover, w.beast]:
		var rig = actor.find_child("AnimationPlayer", true, false)
		var skeleton = actor.find_children("*", "Skeleton3D", true, false)[0]
		for bone in ["Chest", "HipL", "KneeR", "ArmL", "ArmR"]:
			if skeleton.find_bone(bone) < 0:
				printerr("Missing bone ", bone)
				failures += 1
		for clip in ["Walk", "Idle", "Talk"]:
			if not rig.has_animation(clip):
				printerr("Missing clip ", clip)
				failures += 1
	expect(w.hero, "Sit")
	expect(w.fisher, "Idle")
	game._use("friend")
	game._next_line()
	expect(w.hero, "SitTalk")
	while game.mode == "talk":
		game._next_line()
	game._use("rod")
	expect(w.fisher, "Talk")
	while game.mode == "talk":
		game._next_line()
	await create_timer(.25).timeout
	expect(w.fisher, "Walk")
	await create_timer(2.0).timeout
	expect(w.fisher, "Idle")
	game.player.position = w.at(0, 341, 6.2)
	await create_timer(.25).timeout
	expect(w.lover, "Walk")
	game._reunion()
	game._next_line()
	expect(w.lover, "Talk")
	var struck := false
	while game.mode == "talk":
		game._next_line()
		if game.animation.get(w.lover) == "Recoil" and not struck:
			struck = true
			expect(w.beast, "Strike")
			expect(w.lover, "Recoil")
	if not struck:
		failures += 1
	game.escape_delay = 0
	game._pursue(.01, 345)
	expect(w.beast, "Run")
	game.music.stop()
	game.voice.stop()
	save.clear()
	await create_timer(.5).timeout
	game._menu()
	await scene_changed
	await create_timer(.4).timeout
	print("Motion failures: ", failures)
	quit(int(failures > 0))
