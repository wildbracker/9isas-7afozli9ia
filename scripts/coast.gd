extends Node3D
## The route uses distance inland in metres. X runs across the trail, Y is elevation.
const SAND := "ecc386"
const STONE := "ad724f"
const SLATE := "454559"
const WOOD := "7d462c"
const TEAL := "206863"
const CREAM := "ffe4ad"

var sky := ProceduralSkyMaterial.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()
var models := {}
var materials := {}
var targets := {}
var gates := {}
var platforms := []
var traps := []
var hero: Node3D
var beast: Node3D
var lover: Node3D
var fisher: Node3D
var aura := OmniLight3D.new()
var wind: Node3D
var rolling: Node3D
var bridge: Node3D
var stone: Node3D
var troll_box: Node3D
var chase_blocks := []
var ambushes := []
var toll: Node3D
var exit_sign: Node3D
var water_bait: Node3D

var rng := RandomNumberGenerator.new()


func at(x: float, d: float, y := 0.0) -> Vector3:
	return Vector3(x, y, -d)


func _ready() -> void:
	rng.seed = 794
	_light()
	_beach()
	_village()
	_cave()
	_cliff()
	_home()
	hero = model("friend", at(-1.2, 5), 1, -1.12)
	beast = model("monster", at(0, 353, 6.2))
	beast.visible = false
	beast.add_child(aura)
	aura.position.y = 1.85
	aura.light_color = Color("ff2940")
	aura.light_energy = 7
	aura.omni_range = 8
	lover = model("zarzour", at(1, 355, 6.2), 1, -0.8)
	target("friend", "Talk to 7afozli9", hero.position + Vector3.UP, null, 1.2)
	_collectibles()
	for d in [15, 41, 51, 83, 103, 120, 132, 155, 169, 189, 215, 233, 255, 282, 318, 325, 340]:
		var banner := model("flag", at(-2.15, d, height(d)))
		var wave := banner.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if wave:
			for clip in wave.get_animation_list():
				if clip != "RESET":
					wave.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
					wave.play(clip)
	model("fountain", at(-2.55, 63))
	model("basket", at(3.5, 56, 1))
	model("basket", at(-3.7, 64, 1))
	_sabotage()
	for d in [328, 172, 125, 93, 65, 12]:
		var h := height(d)
		var block := box(at(0, d, h + .48), Vector3(5, .96, .6), TEAL, true)
		letter("ROAD CLOSED", block.position + Vector3(0, 0, -.32), 0.006, PI, block)
		chase_blocks.append(block)
		set_solid(block, false)


func _sabotage() -> void:
	# He drops the crates after the player sees the empty road.
	for d in [10, 58, 72, 92, 329]:
		var h := height(d)
		var pile := box(at(0, d, h + 7), Vector3(5, 1, 1), "", true)
		for i in 5:
			model("crate", Vector3(i - 2, -.5, 0), 1, 0, pile)
		letter("FREE SHORTCUT", at(0, d - .53, h + 7), .007, 0, pile)
		ambushes.append({"body": pile, "d": d, "floor": h + .5, "age": -1.0})
		set_solid(pile, false)
	# From the far side, the password door becomes a turnstile.
	toll = box(at(0, 78, 1.7), Vector3(22, 4.8, .32), TEAL, true, true)
	letter("LOCK II    [E]", at(0, 78.18, 2.1), .009, PI, toll)
	set_solid(toll, false)
	exit_sign = signpost(at(0, 182, 6.2), "THE END\nTHANKS FOR PLAYING")
	water_bait = model("bottle", at(0, 326, 6.2), 2)
	target("water", "Drink water", at(0, 326, 7.05), water_bait, .68)
	for d in [60, 88, 171, 334]:
		var side := 1 if d in [60, 171] else -1
		var pos := at(side * 3.65, d, height(d))
		signpost(
			pos,
			{
				60: "HE ATE IT",
				88: "ASK ABOUT\nTHE LAST SLICE",
				171: "I LOCKED HIM\nOUT FOR A REASON",
				334: "NO DIRTY\nDISHES"
			}[d],
			-side * .65
		)


func height(d: float) -> float:
	if d >= 165:
		return 6.2
	if d >= 152:
		return 3.6
	if d >= 146:
		return 2.7
	if d >= 140:
		return 1.8
	return .9 if d >= 135 else 0.0


func _light() -> void:
	var world := WorldEnvironment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffebd7")
	env.ambient_light_energy = .65
	env.fog_enabled = true
	env.fog_density = .014
	env.fog_sky_affect = .15
	env.fog_light_color = Color("fce2bf")
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	sky.sky_top_color = Color("3794c4")
	sky.sky_horizon_color = Color("ffe8bb")
	sky.ground_horizon_color = sky.sky_horizon_color
	world.environment = env
	add_child(world)
	add_child(sun)
	sun.rotation_degrees = Vector3(-43, -34, 0)
	sun.light_color = Color("fff0cc")
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 65
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(360, 640)
	plane.subdivide_width = 240
	plane.subdivide_depth = 310
	var water := ShaderMaterial.new()
	water.shader = preload("res://scripts/sea.gdshader")
	plane.material = water
	sea.mesh = plane
	sea.position = at(0, 173, -1.45)
	add_child(sea)
	for i in 46:
		var p := at(rng.randf_range(28, 75) * (-1 if i % 2 else 1), rng.randf_range(-60, 395), -7)
		model("rock", p, Vector3(10, rng.randf_range(5, 16), 11), i)


func model(id: String, pos: Vector3, size = 1.0, yaw := 0.0, parent: Node = self) -> Node3D:
	if not models.has(id):
		var folder := "cast" if id in ["friend", "fisher", "zarzour", "monster"] else "coast"
		models[id] = load("res://assets/%s/%s.glb" % [folder, id])
	var node: Node3D = models[id].instantiate()
	parent.add_child(node)
	node.position = pos
	node.rotation.y = yaw
	node.scale = size if size is Vector3 else Vector3.ONE * size
	return node


func box(
	pos: Vector3, size: Vector3, color: String, solid := false, tiled := false, parent: Node = self
) -> Node3D:
	var body := StaticBody3D.new() if solid else Node3D.new()
	parent.add_child(body)
	body.position = pos
	if solid:
		var hit := CollisionShape3D.new()
		hit.shape = BoxShape3D.new()
		hit.shape.size = size
		body.add_child(hit)
	if color != "":
		var visual := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		var key := color + str(tiled)
		if not materials.has(key):
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://scripts/stone.gdshader")
			mat.set_shader_parameter("tint", Color(color))
			mat.set_shader_parameter("tiled", tiled)
			materials[key] = mat
		mesh.material = materials[key]
		visual.mesh = mesh
		body.add_child(visual)
	return body


func set_solid(body: Node3D, on: bool) -> void:
	body.visible = on
	body.collision_layer = int(on)


func letter(
	words: String, pos: Vector3, unit := .006, yaw := 0.0, parent: Node3D = self
) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.font = preload("res://assets/VT323/VT323-Regular.ttf")
	label.font_size = 52
	label.outline_size = 11
	label.pixel_size = unit
	label.modulate = Color(CREAM)
	label.shaded = false
	parent.add_child(label)
	label.global_position = pos
	label.rotation.y = yaw
	return label


func signpost(pos: Vector3, words: String, yaw := 0.0) -> Node3D:
	var post := model("sign", pos, 1, yaw)
	letter(words, post.to_global(Vector3(0, 1.55, .16)), .005, 0, post)
	return post


func target(id: String, title: String, pos: Vector3, obj: Node3D = null, offset := .55) -> void:
	var marker := letter(
		"!" if not id.begins_with("junk") else "+", pos + Vector3.UP * offset, .009
	)
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.modulate = Color("fff77c") if not id.begins_with("junk") else Color("bdedec")
	targets[id] = {"title": title, "pos": pos, "object": obj, "marker": marker}


func ground(start: float, end: float, width: float, color: String, y := 0.0, x := 0.0) -> Node3D:
	return box(
		at(x, (start + end) / 2, y - 2.5),
		Vector3(width, 5, end - start),
		color,
		true,
		color in [STONE, TEAL, CREAM]
	)


func gate(id: String, d: float, width: float, y := 0.0, x := 0.0) -> void:
	model("arch", at(x, d, y))
	for side in [-1, 1]:
		var w := (width - 3) / 2
		box(
			at(x + side * (1.5 + w / 2), d, y + 1.8),
			Vector3(w, 3.6, .75),
			STONE if width > 6 else "",
			true
		)
	var panel := box(at(x, d, y + 1.65), Vector3(3, 3.3, .28), TEAL, true, true)
	for i in [-1, 1]:
		box(Vector3(0, i * .95, .16), Vector3(3, .105, .08), "cd8c4e", false, false, panel)
		model("lantern", at(x + i * 2, d - .54, y + 1.7))
	gates[id] = panel


func _beach() -> void:
	ground(-12, 17, 17, SAND)
	model("shell", at(1, 5), .9)
	model("sandal", at(-2, 5), .85, 1.1)
	for i in 12:
		var x := (6.4 + rng.randf_range(-.8, .8)) * (1 if i % 2 else -1)
		model("palm" if i % 3 else "rock", at(x, i * 2 - 9, -.19), rng.randf_range(.75, 1.3), i)
	model("boat", at(-6, 7), 1, -.54)
	model("parasol", at(4.7, 3), 1.15)
	model("crate", at(5, 4))
	for i in 5:
		model("boat", at(-13 - i * 4, 4 + i * 11, -1.4), 1, i)
	fisher = model("fisher", at(1.6, 13), 1, -.34)
	target("rod", "Ask the fisherman", at(1.6, 13, 1.2), null, 1.0)
	gate("rod", 16, 18)
	signpost(at(-3, 13), "NO FISHING\n(MON - SUN)")
	for i in 4:
		var p := at([0, -1, 1, 0][i], 20.5 + i * 5)
		var pier := box(p - Vector3.UP * .175, Vector3(4, .35, 3), "", true)
		model("pier", Vector3(0, -.175, 0), 1, 0, pier)
		platforms.append(
			{"body": pier, "start": pier.position, "sink": i in [1, 3], "move": false, "timer": 0.0}
		)
	ground(39, 44, 12, SAND)
	stone = model("rock", at(0, 43), 1.05)
	target("stone", "Push the boulder", at(0, 43, .95), null, 1.05)
	bridge = ground(44, 49, 3, STONE)
	model("palm", at(4, 40))
	signpost(at(-3.2, 42), "SWIMMING\nCOSTS EXTRA")


func _village() -> void:
	ground(49, 82, 20, STONE)
	box(at(0, 65.5, .007), Vector3(4, .01, 33), CREAM, false, true)
	for side in [-1, 1]:
		for i in 4:
			var d := 53 + i * 7.3
			var pos := at(side * 7.4, d)
			model("house", pos, 1, -side * PI / 2)
			box(pos + Vector3.UP * 2, Vector3(5, 4, 6), "", true)
			model("lantern", at(side * 4.87, d + 1.6, 1.5))
			box(at(side * 5, d + 1.6, 2.1), Vector3(.38, .07, .08), WOOD)
		for i in 3:
			model("crate", at(side * 3.65, 56 + i * 8), 1, side * .14)
	for d in [54, 63, 72]:
		box(at(0, d, 4.1), Vector3(11, .035, .035), WOOD)
		for i in 13:
			box(at((i - 6) * .76, d, 3.88), Vector3(.5, .46, .04), [TEAL, "ce5444", "efba43"][i % 3]).rotation.z = (
				.12 * sin(i)
			)
	for i in 3:
		var p := at([-4, 3.5, -3.8][i], [53, 61, 68][i], 0.0)
		target("key" + str(i), "Take brass key", p, model("key", p, 1.35), .9)
	gate("password", 80, 21)
	signpost(at(0, 77), "PASSWORD\nLOOK BEHIND YOU")
	target("fuse", "Reconnect the circuit", at(0, 77, 1.4))
	var door := box(at(2.6, 70, 1.5), Vector3(2.2, 3, .33), TEAL, true, true)
	letter("LOCK I", at(2.6, 70.18, 2.1), .007, PI)
	target("password", "Enter password", door.position, null, 1.8)
	troll_box = box(at(0, 76, .5), Vector3(2, 1, 1), "", true)
	for side in [-1, 1]:
		model("crate", Vector3(side * .5, -.5, 0), 1, 0, troll_box)


func _cave() -> void:
	ground(82, 98, 13, SLATE)
	ground(101, 106, 10, SLATE)
	ground(108, 111, 3, SLATE, 0, -1)
	ground(113, 116, 3, SLATE, 0, 1)
	ground(118, 130, 12, SLATE)
	box(at(0, 105, 9), Vector3(22, 4, 48), SLATE, true)
	for side in [-1, 1]:
		box(at(side * 7.4, 105, 3), Vector3(3, 10, 48), SLATE, true)
		for i in 14:
			var d := 82 + i * 3.4
			model("rock", at(side * 7, d, -1.7), Vector3(3.35, 7, 3.2), i)
			model("stalactite", at(side * rng.randf_range(.8, 5), d, rng.randf_range(3.4, 5)), 1.9)
			if i % 2:
				var p := at(side * 3.9, d)
				model("crystal", p, 1, i)
				var light := OmniLight3D.new()
				add_child(light)
				light.position = p + Vector3.UP
				light.light_color = Color("59f6de") if side < 0 else Color("d395ff")
				light.omni_range = 7
				light.light_energy = 2.6
	for i in 4:
		var pos := at(3 if i % 2 else -3, 86 if i < 2 else 94)
		box(pos, Vector3(1.7, .14, 1.7), TEAL, true)
		target(
			"switch" + str(i),
			"Turn bridge switch",
			pos + Vector3.UP * .35,
			model("lantern", pos + Vector3.UP * .07)
		)
	signpost(at(0, 91), "4 SWITCHES\n= 1 BRIDGE")
	var closed := signpost(at(-1.8, 97), "BRIDGE CLOSED\nJUST JUMP")
	gates["closed"] = closed
	for i in 3:
		var p := at([0, -1, 1][i], [104, 109.5, 114.5][i])
		var spike := model("stalactite", p + Vector3.UP * 4, 1.7)
		traps.append({"spike": spike, "pos": p, "time": -1.0})
		box(p + Vector3.UP * .012, Vector3(1.5, .02, 1.5), "cd5c48")
	gate("plate", 127, 14)
	box(at(-3, 123), Vector3(1.8, .12, 1.8), "d9be67", true)
	target("plate", "Press the gold plate", at(-3, 123, .25))
	signpost(at(3, 122), "HE SAID\nIT WAS HIS")
	target("quit", "Leave him here?", at(3, 122, 1.45))


func _cliff() -> void:
	ground(130, 134, 10, STONE)
	for i in 3:
		var p := at([-1, 1, 0][i], 138 + i * 6, .9 * (i + 1))
		var lift := AnimatableBody3D.new()
		lift.position = p - Vector3.UP * .175
		add_child(lift)
		var hit := CollisionShape3D.new()
		hit.shape = BoxShape3D.new()
		hit.shape.size = Vector3(4, .35, 4)
		lift.add_child(hit)
		model("pier", Vector3(0, -.175, 0), Vector3(1, 1, 1.333), 0, lift)
		platforms.append(
			{"body": lift, "start": lift.position, "sink": false, "move": true, "timer": 0.0}
		)
	ground(154, 164, 10, STONE, 3.6)
	rolling = model("rock", at(-5, 159, 3.6), 1.2)
	signpost(at(-3, 161, 3.6), "JUMP IN\nTHE WIND")
	wind = box(at(0, 163, 3.62), Vector3(4, .04, 2), TEAL)
	for i in 12:
		model("crystal", at(2.2 if i % 2 else -2.2, 162 + i * .2, 3.6), .46)
	ground(166, 183, 16, STONE, 6.2)
	for i in 3:
		var x := (i - 1) * 6.0
		var id := "door" + str(i)
		gate(id, 176, 6, 6.2, x)
		var title: String = ["EASY", "MEDIUM", "IMPOSSIBLE"][i]
		letter(title, at(x, 175.6, 7.9), .009, 0, gates[id])
		target(id, "Choose " + title, at(x, 175.6, 7.9))
	for side in [-1, 1]:
		for i in 8:
			model("rock", at(side * 13, 132 + 6 * i, -5), Vector3(6, 5 + i * .65, 5), i)
	for side in [-1, 1]:
		for i in 4:
			model("lantern", at(side * .9, 183 + .68 * i, 6.2), .65)
	box(at(0, 184, 6.02), Vector3(2, .36, 2), WOOD, true)


func _home() -> void:
	ground(323, 359, 18, CREAM, 6.2)
	for side in [-1, 1]:
		for i in 4:
			model("palm", at(side * 7, 324 + i * 3, 6.2), .92, i)
		for i in 4:
			box(at(side * 3.45, 350 + i * 2, 8.7), Vector3(.15, 5, .28), WOOD)
		model("palm", at(side * 2.45, 356, 6.2), .74)
		box(at(side * 6, 348, 8.7), Vector3(5, 5, 20), TEAL, true)
		box(at(side * 5.25, 337, 8.2), Vector3(7.5, 4, 3.9), "", true)
		for d in [339, 343, 347, 352, 356]:
			model("lantern", at(side * 3.29, d, 7.8))
			box(at(side * 3.38, d, 8.42), Vector3(.32, .08, .08), WOOD)
	model("villa", at(0, 337, 6.2))
	box(at(0, 358, 8.7), Vector3(18, 5, 1), TEAL, true, true)
	model("arch", at(0, 356.85, 6.2))
	model("heart", at(0, 356.45, 8.2), 1.75)
	for i in 9:
		box(
			at((i - 4) * .78, 356, 10.5 - 0.33 * cos(i * .78 - 3.12)),
			Vector3(.48, .62, .045),
			[TEAL, "ce5444", "efba43"][i % 3]
		)
	box(at(0, 348, 6.21), Vector3(3, .02, 19), "953d39", false, true)
	gates["entrance"] = box(at(0, 337, 8), Vector3(3, 3.6, .4), TEAL, true, true)
	var key_pos := at(5.5, 331, 7)
	model("crate", key_pos - Vector3.UP * .8, .8)
	target("entrance", "Take villa key", key_pos, model("key", key_pos), .84)
	for i in 3:
		var p := at(-3.35 if i != 1 else 3.35, 340 + i * 2, 7.65)
		var frame := portrait(p, i, PI / 2 if i != 1 else -PI / 2)
		target(
			"memory" + str(i), "Remember " + ["the kiss", "the vows", "the rings"][i], p, frame, .84
		)
	gate("heart", 347, 8, 6.2)
	letter("VOWS > RINGS > KISS", at(0, 346.7, 8.7), .005, 0, gates.heart)
	target("heart", "Mend the heart", at(0, 346.55, 7.6), model("heart", at(0, 346.5, 7.2)), .45)
	model("pizza", at(0, 354, 6.25), 1.8)


func portrait(pos: Vector3, i: int, yaw := 0.0) -> Node3D:
	var frame := box(pos, Vector3(1.25, 1.29, .1), CREAM)
	var sprite := Sprite3D.new()
	sprite.texture = load("res://assets/memories/%s.jpg" % ["kiss", "vows", "rings", "vows"][i])
	sprite.pixel_size = .00225
	sprite.position = Vector3(0, .1, .06)
	frame.add_child(sprite)
	letter(["KISS", "VOWS", "RINGS", "WEDDING"][i], pos + Vector3(0, -.49, .08), .004, 0, frame)
	frame.rotation.y = yaw
	return frame


func _collectibles() -> void:
	for i in 5:
		var d: int = [2, 65, 88, 179, 334][i]
		var pos := at([-5.4, 4, -3, 6, -5][i], d, height(d) + 1.35)
		target(
			"photo" + str(i),
			"Take wedding photograph",
			pos,
			portrait(pos, 3, -.44 if pos.x > 0 else .44),
			.86
		)
	for i in 15:
		var d: int = [1, 9, 41, 52, 59, 67, 83, 90, 121, 132, 157, 170, 180, 326, 332][i]
		var pos := at((-1 if i % 2 else 1) * 2.8, d, height(d))
		target(
			"junk" + str(i),
			"Collect souvenir",
			pos,
			model(
				[
					"shell",
					"sandal",
					"can",
					"sandal",
					"bottle",
					"bottle",
					"shell",
					"onion",
					"bottle",
					"can",
					"sandal",
					"shell",
					"bottle",
					"onion",
					"can"
				][i],
				pos,
				1.1
			),
			.36
		)
