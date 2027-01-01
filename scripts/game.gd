extends Node3D

const Story := preload("res://scripts/story.gd")
const OUT := [0, 15, 41, 51, 83, 103, 120, 132, 155, 169, 189, 215, 233, 255, 282, 318, 325, 340]
const BACK := [345, 318, 282, 255, 233, 215, 189, 181, 156, 130, 103, 81, 51, 41, 15]
const TIDE := preload("res://assets/music/tide.mp3")
const CHASE := preload("res://assets/music/chase.mp3")
const HIT := preload("res://assets/kenney/enemy_attack.ogg")
const CRASH := preload("res://assets/kenney/enemy_destroy.ogg")
const PICK := preload("res://assets/kenney/weapon_change.ogg")

@onready var world = $Coast
@onready var player = $Player
@onready var hud = $HUD
@onready var music: AudioStreamPlayer = $Music
@onready var voice = $Voice
var flags := {}
var checkpoint := 0
var chasing := false
var water := 100.0
var lines := []
var scene := ""
var mode := "play"
var focus := ""
var time := 0.0
var idle := 0.0
var jitter := 0.0
var enemy_d := 0.0
var taunt := 0.0
var escape_delay := 0.0
var visitor := 0.0
var memory := 0
var cinematic := false
var shot_fov := 56.0
var animation := {}
var falls := 0
var glitch := 0.0
var toll_prompt := false

var locks = preload("res://scripts/locks.gd").new()
var weights = preload("res://scripts/weights.gd").new()
var director = preload("res://scripts/director.gd").new()
var trials = preload("res://scripts/trials.gd").new()
var banter = preload("res://scripts/dialogue.gd").new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	music.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.sensitivity = SaveState.sensitivity
	player.jumped.connect(_jump)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var data := SaveState.read_save() if SaveState.resume else {}
	SaveState.resume = false
	if data and int(data.point) in [187, 202, 207]:
		data.point += 138
		data.flags.trial_echo = true
		data.flags.trial_exit = true
		data.flags.trial_mirror = true
	if data and int(data.point) in (BACK if data.chase else OUT):
		chasing = data.chase
		checkpoint = int(data.point)
		flags = data.flags
		memory = _count("memory")
		water = clampf(data.thirst, 1, 100)
	else:
		SaveState.clear()
	add_child(trials)
	add_child(director)
	locks.setup(self)
	weights.setup(self)
	trials.setup(self)
	director.setup(self)
	_sync()
	_reset()
	_score()
	_animate(world.lover, "Idle")
	_animate(world.fisher, "Idle")
	_animate(director.specter, "Idle")
	if checkpoint == 0:
		hud.notice("WASD  Move     Mouse  Look     E  Talk     Shift  Run     Space  Jump", 7)
	_save()


func _save() -> void:
	SaveState.checkpoint(
		{"version": 1, "flags": flags, "point": checkpoint, "chase": chasing, "thirst": water}
	)


func _score() -> void:
	music.stream = CHASE if chasing else TIDE
	music.stream.loop = true
	music.pitch_scale = 1
	voice.music_level = -9 if chasing else -13
	music.play()


func _sound(stream: AudioStream, pitch := 1.0) -> void:
	$Effect.stream = stream
	$Effect.pitch_scale = pitch
	$Effect.play()


func _animate(actor: Node3D, clip: String) -> void:
	if animation.get(actor) == clip:
		return
	var rig := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if rig and rig.has_animation(clip):
		var once := clip in ["Strike", "Recoil", "Land"]
		rig.get_animation(clip).loop_mode = Animation.LOOP_NONE if once else Animation.LOOP_LINEAR
		rig.play(clip, .15)
		animation[actor] = clip


func _count(prefix: String) -> int:
	var total := 0
	for key in flags:
		if key.begins_with(prefix):
			total += 1
	return total


func _done(id: String) -> bool:
	if id.begins_with("door"):
		return "doors" in flags
	return id in flags


func _sync() -> void:
	for id in world.targets:
		var item: Dictionary = world.targets[id]
		var active := not chasing and not _done(id)
		item.marker.visible = active and (id != "password" or "fuse" in flags)
		if item.object:
			item.object.visible = active
	for id in world.gates:
		if id == "closed":
			world.gates[id].visible = _count("switch") == 4
		else:
			world.set_solid(world.gates[id], not chasing and not _done(id))
	world.set_solid(world.bridge, "stone" in flags or chasing)
	world.stone.position = world.at(0, 46.5, -1.48) if "stone" in flags else world.at(0, 43)
	world.exit_sign.visible = not chasing and "credits" not in flags
	world.set_solid(world.troll_box, "fuse" in flags and "password" not in flags)
	world.hero.visible = not chasing
	world.beast.visible = chasing
	world.lover.visible = not chasing
	trials.sync()


func _reset() -> void:
	weights.reset()
	director.reset()
	trials.reset()
	voice.stop()
	player.position = world.at(0, checkpoint, world.height(checkpoint) + .09)
	player.velocity = Vector3.ZERO
	player.face(Vector3(0, -.12, 1 if chasing else -1))
	player.camera.rotation.z = 0
	hud.curtain.color = Color.BLACK
	visitor = 0
	toll_prompt = false
	world.set_solid(world.toll, chasing and checkpoint > 78)
	for trap in world.ambushes:
		trap.age = -1.0
		world.set_solid(trap.body, false)
	for p in world.platforms:
		p.timer = 0.0
		p.body.position = p.start
	for trap in world.traps:
		trap.time = -1.0
		trap.spike.position = trap.pos + Vector3.UP * 4
	for obstacle in world.chase_blocks:
		world.set_solid(obstacle, chasing and -obstacle.position.z < checkpoint)
	if chasing:
		enemy_d = checkpoint + 10.0
		escape_delay = 2.0
		taunt = 3.5
		_animate(world.beast, "Run")
		_place_enemy()
	elif "friend" in flags:
		world.hero.position = player.position + Vector3(1.4, 0, 2)
	else:
		_animate(world.hero, "Sit")


func _remark(cue: String, text: String, seconds := 3.0) -> void:
	voice.say(cue)
	hud.notice("7afozli9  /  " + text, seconds)


func _jump() -> void:
	water = maxf(1, water - .52)
	if absf(player.position.x) < 2.2 and absf(-player.position.z - 163) < 1.5 and not chasing:
		player.velocity.y = 13.5
		_remark("wind", "Free flight. Landing sold separately.", 2)


func _fail(cue: String, message: String) -> void:
	falls += 1
	_reset()
	glitch = .47
	_sound(HIT, .65)
	if chasing:
		cue = "caught"
		message = "7afozli9  /  Got you. This time, RUN."
	voice.say(cue)
	hud.notice(message + "   /   Retry " + str(falls), 2.9)
	banter.fall(self)


func _input(event: InputEvent) -> void:
	if mode == "terminal" and event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			locks.close()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			locks.submit(locks.field.text)
		elif event.keycode == KEY_BACKSPACE:
			locks.field.delete_char_at_caret()
		elif event.unicode >= 32 and event.unicode < 127:
			locks.field.insert_text_at_caret(String.chr(event.unicode))
		elif event.keycode == KEY_DELETE:
			locks.field.clear()
		else:
			return
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if mode == "terminal":
		return
	if mode == "play":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_N:
				locks.open(true)
				return
			if event.keycode == KEY_G:
				weights.rotate_lamp()
				return
			if event.keycode == KEY_F:
				weights.toggle()
				return
		if (
			weights.held
			and event is InputEventMouseButton
			and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT
		):
			weights.release(true)
			return
	if event.is_action_pressed("pause"):
		match mode:
			"play":
				_modal("pause")
			"pause", "bag", "leave":
				_resume()
			"ended":
				_menu()
		return
	if mode == "pause" and event.is_action_pressed("restart_checkpoint"):
		_menu()
	elif event.is_action_pressed("inventory") and mode in ["play", "bag"]:
		if mode == "bag":
			_resume()
		else:
			_modal("bag")
	elif event.is_action_pressed("restart_checkpoint") and mode == "play":
		_reset()
		hud.notice("Back at the last flag.")
	elif event.is_action_pressed("interact"):
		match mode:
			"pause", "bag":
				_resume()
			"leave":
				_ending("THE THIRD WHEEL")
			"ended":
				_menu()
			"talk":
				_next_line()
			"play":
				if toll_prompt:
					locks.open()
				elif focus != "":
					_use(focus)


func _menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu_ui.tscn")


func _modal(kind: String) -> void:
	mode = kind
	get_tree().paused = true
	player.enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	match kind:
		"pause":
			(
				hud
				. overlay(
					"INTERMISSION",
					(
						"Checkpoint saved   /   %d m\n\nWASD  Move    Shift  Run    Space  Jump\nE  Use    Tab  Bag    R  Retry"
						% checkpoint
					),
					"[ESC]  Return      [R]  Save and exit to menu"
				)
			)
		"bag":
			var items := PackedStringArray()
			for i in 15:
				if "junk" + str(i) in flags:
					items.append(Story.BAG[i])
			var body := ""
			for i in range(0, items.size(), 3):
				body += "   /   ".join(items.slice(i, i + 3)) + "\n"
			hud.overlay(
				"SOUVENIRS    %d / 15" % items.size(),
				body if body else "Not even a bottle of water.",
				"[TAB]  Close     /     Wedding photos   %d / 5" % _count("photo")
			)
		"leave":
			hud.overlay(
				"MIND YOUR BUSINESS?",
				"The last bus leaves in two minutes.\n7afozli9 hasn't noticed you reading this.",
				"[E]  Leave him here     [ESC]  Stay"
			)


func _resume() -> void:
	get_tree().paused = false
	hud.modal.hide()
	mode = "play"
	player.enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _ending(name_: String) -> void:
	SaveState.clear()
	mode = "ended"
	voice.stop()
	player.enabled = false
	music.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if name_ == "THE THIRD WHEEL":
		hud.overlay(
			name_,
			"You caught the bus home.\n7afozli9 caught the next one.\nHe knows where you live.",
			"[E]  Main menu",
			"كل واحد يديها فراسو"
		)
	else:
		hud.achievement.anchor_top = .49
		hud.achievement.add_theme_font_size_override("font_size", 22)
		hud.overlay(
			"GAME OVER   /   DEHYDRATION",
			(
				name_
				+ (
					"\n%d falls   /   %d photos   /   %d useless souvenirs"
					% [falls, _count("photo"), _count("junk")]
				)
			),
			"[E]  Main menu",
			Story.EPILOGUE + "\n★ " + Story.AWARD
		)


func _talk(kind: String, dialogue: Array) -> void:
	mode = "talk"
	scene = kind
	player.enabled = false
	lines = dialogue.duplicate()
	focus = ""
	_next_line()


func _next_line() -> void:
	voice.stop()
	if lines.is_empty():
		hud.panel.hide()
		mode = "play"
		player.enabled = true
		match scene:
			"friend", "rod":
				_grant(scene)
				if scene == "friend":
					banter.quest(self)
				else:
					hud.notice("Jump just before each edge. Keep moving!", 4)
			"reunion":
				chasing = true
				cinematic = false
				checkpoint = BACK[0]
				water = minf(water, 24)
				_sync()
				_reset()
				_score()
				_save()
				voice.say("run")
				hud.notice("RUN!   /   Shift + W     Jump the barricades!", 3)
			"end":
				_ending("TRUE LOVE" if _count("photo") == 5 else "THE PROFESSIONAL MEDDLER")
		return
	var row: Array = lines.pop_front()
	banter.present(self, row)
	var speaking: bool = row[0] == "7afozli9"
	if scene == "friend":
		_animate(world.hero, "SitTalk" if speaking else "Sit")
	elif scene == "rod":
		_animate(world.fisher, "Talk" if row[0] == "FISHERMAN" else "Idle")
		_animate(world.hero, "Talk" if speaking else "Idle")
	elif cinematic:
		if world.hero.visible:
			_animate(world.hero, "Talk" if speaking else "Idle")
		if world.lover.rotation.z == 0 and animation.get(world.lover) != "Recoil":
			_animate(world.lover, "Talk" if row[0] == "Zarzour" else "Idle")
		if world.beast.visible and row[3] != "strike_pause":
			_animate(world.beast, "Talk" if speaking else "Idle")
	if cinematic:
		_frame_reunion(row[3])
	if row.size() == 4:
		return
	match row[4]:
		"quake":
			jitter = .4
			music.pitch_scale = .67
		"transform":
			world.hero.hide()
			world.beast.position = world.hero.position
			world.beast.rotation.y = 1.1
			world.beast.show()
			_animate(world.beast, "Idle")
			jitter = .97
			hud.curtain.color = Color.WHITE
			music.pitch_scale = .38
			_sound(CRASH, .72)
		"strike":
			_animate(world.beast, "Strike")
			_animate(world.lover, "Recoil")
			var fall: Tween = world.lover.create_tween().set_parallel()
			fall.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			fall.tween_property(world.lover, "rotation:z", -PI * .5, .46).set_delay(.16)
			fall.tween_property(world.lover, "position:y", 6.55, .46).set_delay(.16)
			_sound(HIT, .5)
			hud.curtain.color = Color("bc232a")
		"silence":
			world.beast.look_at(player.position, Vector3.UP, true)
			music.stop()
			$Effect.stop()
			jitter = 0
		"collapse":
			player.camera.rotation.z = .93
			player.camera.position.y = -1.25
			_sound(HIT, .6)


func _grant(id: String) -> void:
	flags[id] = true
	focus = ""
	_sync()
	_save()
	_sound(PICK)
	idle = 0


func _use(id: String) -> void:
	if id.begins_with("trial"):
		trials.use(id)
		return
	if id.begins_with("glyph_") or id.begins_with("index_"):
		_grant(id)
		hud.notice(locks.entry(id) + "    /    [N] Field notes")
		return
	var item: Dictionary = world.targets[id]
	match id:
		"friend", "rod":
			if id == "rod" and "friend" not in flags:
				voice.say("check")
				hud.notice("Fisherman  /  Go check on the poor guy by the boat.")
				return
			if id == "friend":
				if player.position.distance_to(world.hero.position) < 1.7:
					player.position = world.hero.position + Vector3(.6, .01, 2.1)
				world.hero.look_at(
					Vector3(player.position.x, 0, player.position.z), Vector3.UP, true
				)
				item.marker.hide()
			player.face(
				(
					item.pos
					- player.camera.global_position
					- Vector3.UP * (.32 if id == "friend" else .0)
				)
			)
			_talk(id, Story.INTRO if id == "friend" else Story.FISH)
			return
		"water":
			water = maxf(1, water - 8)
			glitch = .45
			_remark("water", "Fresh from the Atlantic.   -8% H2O")
		"stone":
			_remark("stone", "I loosened the rock. And the entire cliff.")
		"fuse":
			if _count("key") < 3:
				hud.notice("Three brass keys needed. Look by the painted doorways.")
				return
			_remark("fuse", "Rewired it! Try the OTHER door.", 4)
		"password":
			if _count("glyph_") < 6 or _count("index_") < 6:
				hud.notice("Copy all twelve inscriptions first.   [N] Notes")
			elif "fuse" in flags:
				locks.open()
			return
		"plate":
			if not weights.balanced():
				hud.notice("Match both weights and align the shadows with the gold dots.")
				return
			_remark("plate", "I put the mountain on wheels.")
		"quit":
			_modal("leave")
			return
		"heart":
			if memory != 3 and "memories" not in flags:
				hud.notice("Touch the portraits in order. Read the arch.")
				return
			hud.notice("The heart is whole. What could go wrong?")
		_:
			if id.begins_with("door"):
				_grant("doors")
				_remark("doors", "Three doors. One room. I charged him for three.")
				return
			if id.begins_with("memory"):
				if id == ["memory1", "memory2", "memory0"][memory]:
					memory += 1
					hud.notice("Memory restored   %d / 3" % memory)
					if memory == 3:
						_grant("memories")
				else:
					memory = 0
					for key in ["memory0", "memory1", "memory2"]:
						flags.erase(key)
					_sync()
					_remark("album", "Wrong order. I shuffled the album again.")
					_sound(HIT)
					return
			elif id.begins_with("photo"):
				hud.notice(
					(
						"Wedding photo   %d / 5    /    Why is there pizza in every picture?"
						% (_count("photo") + 1)
					)
				)
			elif id.begins_with("junk"):
				hud.notice(
					"Bag  +  " + Story.BAG[int(id.trim_prefix("junk"))] + "     [TAB]  Inspect"
				)
			elif id.begins_with("switch"):
				if _count("switch") == 3:
					_remark("bridge", "Bridge closed. You could've jumped.")
				else:
					hud.notice("Bridge switch   %d / 4" % (_count("switch") + 1))
			elif id.begins_with("key"):
				hud.notice("Brass key   %d / 3" % (_count("key") + 1))
	_grant(id)


func _aim() -> void:
	focus = ""
	var best := 4.0
	var eye: Vector3 = player.camera.global_position
	for id in world.targets:
		var item: Dictionary = world.targets[id]
		if not item.marker.visible:
			continue
		var diff: Vector3 = item.pos - eye
		var dist := diff.length()
		var alignment: float = -player.camera.global_basis.z.dot(diff.normalized())
		if dist > 3.3 or (alignment < .64 and dist > 1.55):
			continue
		var score := dist + (1 - alignment) * 1.3
		if score < best:
			best = score
			focus = id
	hud.hint.text = "[E]   " + world.targets[focus].title if focus else ""


# Keep the couple on the same sides of the frame as the camera moves closer.
func _frame_reunion(cue: String) -> void:
	if cue.begins_with("betray") and cue != "betray01":
		return
	match cue:
		"villa02", "villa04", "villa06", "villa08", "villa10", "fight_scene02", "fight_scene04", "fight_scene06", "fight_scene08", "fight_scene10", "love2", "betray01":
			player.position = world.at(.25, 351.65, 6.2)
			player.face(Vector3(.57, -.1, -1.35))
			shot_fov = 44
		"villa01", "villa03", "villa05", "villa07", "villa09", "fight_scene01", "fight_scene03", "fight_scene05", "fight_scene07", "fight_scene09", "love1":
			player.position = world.at(.05, 351.0, 6.2)
			player.face(Vector3(-.79, -.18, -2.0))
			shot_fov = 45
		"pause":
			player.position = world.at(-.4, 350.6, 6.2)
			player.face(Vector3(-.6, .29, -2.4))
			shot_fov = 46
		"turn5", "run", "love3":
			return
		_:
			player.position = world.at(0, 349, 6.2)
			player.face(Vector3(0, -.13, -1))
			shot_fov = 56
	player.camera.fov = shot_fov


func _reunion() -> void:
	cinematic = true
	world.hero.position = world.at(-1, 353, 6.2)
	world.hero.rotation.y = .95
	world.lover.position = world.at(1, 353, 6.2)
	world.lover.rotation.y = -.51
	_animate(world.hero, "Idle")
	music.pitch_scale = 1
	voice.music_level = -9
	music.play()
	_talk(
		"reunion",
		Story.REUNION + (Story.LOVE if _count("photo") == 5 else Story.FIGHT) + Story.TURN
	)


func _goal(d: float) -> String:
	if chasing:
		return (
			"RUN   /   Beach  %d m     7afozli9  %d m behind"
			% [maxi(0, ceili(d - 5)), maxi(0, roundi(enemy_d - d))]
		)
	if "friend" not in flags:
		return "Meet the stranger by the boat"
	if "rod" not in flags:
		return "Talk to the fisherman at the arch"
	if 185 <= d and d < 323:
		return trials.goal(d)
	if d < 39:
		return "Jump across the broken pier"
	if "stone" not in flags and d < 49:
		return "Push the boulder into the gap"
	if "fuse" not in flags:
		return "Brass keys   %d / 3     Find the circuit by the password sign" % _count("key")
	if "password" not in flags:
		return (
			"Letters %d/6   Numbers %d/6   [N] Notes   Lock I behind you"
			% [_count("glyph_"), _count("index_")]
		)
	if d < 99:
		return "Cross the ravine     /     Bridge switches  %d / 4" % _count("switch")
	if 118 <= d and d < 128 and "plate" not in flags:
		return "F carry/drop    Click throw    G rotate nearest shadow to gold dots"
	if "plate" not in flags:
		return "Dodge the falling spikes. Find the gold plate."
	if d < 154:
		return "Climb the moving platforms"
	if d < 166:
		return "Jump from the turquoise wind pad"
	if "doors" not in flags:
		return "Choose a difficulty"
	if "entrance" not in flags:
		return "Find the villa key in the palm garden"
	if "memories" not in flags:
		return "Restore the wedding album   %d / 3" % memory
	return "Meet Zarzour" if "heart" in flags else "Mend the heart"


# Both short walks finish outside the player's path and leave interaction
# targets stationary until their conversations have been completed.
func _approach(actor: Node3D, goal: Vector3, facing: float, delta: float) -> void:
	var diff := goal - actor.position
	if diff.length() > .01:
		actor.rotation.y = lerp_angle(actor.rotation.y, atan2(diff.x, diff.z), minf(1, delta * 9))
		actor.position = actor.position.move_toward(goal, delta * 1.7)
		_animate(actor, "Walk")
	else:
		actor.rotation.y = lerp_angle(actor.rotation.y, facing, minf(1, delta * 6))
		_animate(actor, "Idle")


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	time += delta
	hud.update(delta, mode == "play")
	_lighting(delta)
	if mode != "play":
		return
	var d: float = -player.position.z
	banter.tick(self, delta, d)
	if mode != "play":
		return
	if player.position.y < -1.12 or (d > 150 and player.position.y < 1.2):
		_fail("fall", "7afozli9  /  Wa nta 7outa? Again!")
		return
	water = maxf(1, water - delta * (.24 if player.velocity.length() > 6 else .086))
	hud.stats.text = "H2O  %02d%%    /    PHOTOS  %d/5" % [ceili(water), _count("photo")]
	hud.area.text = [
		"01   SIDI BEACH",
		"02   THE EMPTY MEDINA",
		"03   ECHO CAVERNS",
		"04   WIND PASS",
		"08   ZARZOUR'S HOUSE"
	][[49, 82, 130, 323].bsearch(d)]
	if 185 <= d and d < 323:
		hud.area.text = trials.area(d)
	hud.task.text = _goal(d)
	for next in BACK if chasing else OUT:
		if (
			(chasing and d <= next and checkpoint > next)
			or (not chasing and d >= next and checkpoint < next)
		):
			if player.is_on_floor():
				checkpoint = next
				if chasing and 185 <= next and next <= 318:
					escape_delay = 3.0
				_save()
	weights.tick(delta)
	if trials.tick(delta, d) or _hazards(delta, d):
		return
	if chasing:
		hud.hint.text = ""
		_pursue(delta, d)
	else:
		if "rod" in flags:
			_approach(world.fisher, world.at(4.6, 13), -.95, delta)
		if d > 339:
			_approach(world.lover, world.at(1, 353, 6.2), -.51, delta)
		_aim()
		_guide(delta, d)
		_pranks(delta, d)
		if d > 348 and "heart" in flags:
			_reunion()
	if mode == "play":
		director.tick(delta, d)


func _pranks(delta: float, d: float) -> void:
	if "friend" not in flags:
		return
	if d > 179 and "credits" not in flags:
		flags.credits = true
		glitch = .85
		world.exit_sign.hide()
		_remark("credits", "You almost believed the credits, didn't you?")
	if d >= 49 and "stone" not in flags:
		_grant("stone")
		_remark("skip", "You jumped THAT? Fine. I'll build the way back.")
	for trap in world.ambushes:
		var gap: float = trap.d - d
		if trap.age < 0:
			if gap > 7.0 or gap < 4.0:
				continue
			trap.age = 0.0
			trap.body.position.y = trap.floor + 6.5
			world.set_solid(trap.body, true)
			world.hero.position = world.at(-2.9, trap.d, trap.floor - .5)
			visitor = 1.4
			if not voice.playing:
				var delivery := {
					10: "Careful! I just ordered these.",
					58: "Your shortcut has arrived.",
					72: "Express delivery!",
					92: "You'll need a running start.",
					329: "A wedding gift. From me to me."
				}
				_remark("drop" + str(trap.d), delivery[trap.d], 2.4)
		if trap.age < .55:
			trap.age += delta
			trap.body.position.y = trap.floor + maxf(0, 6.5 - 22 * trap.age * trap.age)
			if trap.age >= .55:
				_sound(CRASH, .85)
				jitter = .16


func _guide(delta: float, d: float) -> void:
	if "friend" not in flags:
		return
	idle += delta
	if idle > 38 and not voice.playing:
		idle = 0
		_remark("exam", "I wanted my husband back, not another final exam.")
	var hero: Node3D = world.hero
	visitor = maxf(0, visitor - delta)
	for event in [
		[17, "I removed the nails from every OTHER plank."],
		[52, "I hid your keys. The houses looked so empty."],
		[83, "I built you a bridge. Four little switches."],
		[101, "Don't step on red. I mean, definitely step on red."],
		[132, "The platforms were boring. I made them dance."],
		[169, "Pick impossible. Trust me."],
		[325, "I left the key under the mat. I also sold the mat."],
	]:
		var tag := "prank187" if event[0] == 325 else "prank" + str(event[0])
		if d >= event[0] and tag not in flags and not voice.playing:
			flags[tag] = true
			_remark(tag, event[1], 3.2)
			visitor = 2.3
			hero.position = world.at(-1.6, d + 4, world.height(d + 4))
	var lead := 3.6 if visitor > 0 else -2.6
	var target: Vector3 = world.at(-1.4 if visitor > 0 else .95, d + lead, world.height(d + lead))
	if visitor <= 0:
		target.x += player.position.x
	# Ride the same platforms as the player when stopping to heckle.
	if (d > 16 and d < 39) or (d > 131 and d < 154):
		var nearest: Node3D = world.platforms[0].body
		for pad in world.platforms:
			if absf(pad.body.position.z - target.z) < absf(nearest.position.z - target.z):
				nearest = pad.body
		target = nearest.position + Vector3(-1.3, .175, 0)
		if hero.position.distance_to(target) > 4.6:
			hero.position = target
	var walking := hero.position.distance_to(target) > .35
	if walking:
		hero.position = hero.position.move_toward(target, delta * 6.3)
	var look: Vector3 = target if walking else player.position
	var direction := look - hero.position
	if Vector2(direction.x, direction.z).length() > .1:
		hero.rotation.y = lerp_angle(
			hero.rotation.y, atan2(direction.x, direction.z), minf(1, delta * 12)
		)
	_animate(hero, director.gait(walking))


func _hazards(delta: float, d: float) -> bool:
	for pad in world.platforms:
		var p: Vector3 = pad.start
		if pad.move:
			pad.body.position = p + Vector3.RIGHT * sin(time * 1.6 + p.z) * 1.05
		elif pad.sink:
			if pad.timer > 0:
				pad.timer += delta
				pad.body.position.y = p.y - clampf((pad.timer - .62) * 4, 0, 3)
				if pad.timer > 2.6:
					pad.body.position = p
					pad.timer = 0.0
			elif absf(d + p.z) < 1.5 and absf(player.position.x - p.x) < 2 and player.is_on_floor():
				pad.timer = .01
				_sound(HIT, 1.5)
	world.rolling.position.x = sin(time * 1.7) * 5.6
	world.rolling.rotation.z = -world.rolling.position.x
	if player.position.distance_to(world.rolling.position) < 1.15:
		_fail("pebble", "7afozli9  /  Mind the pebble.")
		return true
	for trap in world.traps:
		if trap.time < 0:
			if player.position.distance_to(trap.pos) < 2.5:
				trap.time = 0.0
			continue
		trap.time += delta
		var y := maxf(0, 4.0 - 5.2 * trap.time * trap.time)
		trap.spike.position.y = y
		if y < 1.7 and y + .1 > player.position.y and player.position.distance_to(trap.pos) < .88:
			_fail("spike", "7afozli9  /  I said look UP!")
			return true
		if trap.time > 1.45:
			trap.spike.position.y = 4
			trap.time = -1.0
	return false


func _place_enemy() -> void:
	var x: float = lerpf(world.beast.position.x, player.position.x, .065)
	world.beast.position = world.at(x, enemy_d, world.height(enemy_d))
	world.beast.rotation.y = 0


func _pursue(delta: float, d: float) -> void:
	toll_prompt = world.toll.visible and d < 83 and d >= 78
	if toll_prompt:
		hud.hint.text = "[E]   Guess the password!"
	if d < 5:
		music.stop()
		world.beast.hide()
		water = 0
		_talk("end", Story.THIRST)
		return
	escape_delay -= delta
	taunt -= delta
	var rage := clampf(1 - d / 348, 0, 1)
	music.pitch_scale = .95 + rage * .24
	_animate(world.beast, "Run" if escape_delay < 0 else "Idle")
	if escape_delay < 0:
		enemy_d -= delta * (4.15 + rage * 1.9)
	if enemy_d - d > 25:
		enemy_d = d + 14
		glitch = .65
		hud.curtain.color = Color("a9204066")
		_sound(HIT)
	if taunt < 0 and not voice.playing:
		banter.chase(self, d)
		taunt = randf_range(6.0, 10.0)
	_place_enemy()
	for block in world.chase_blocks:
		if block.visible and enemy_d <= -block.position.z + 1:
			world.set_solid(block, false)
			jitter = .34
			_sound(CRASH)
	if enemy_d - d < 1.4:
		_fail("caught", "7afozli9  /  Got you. This time, RUN.")


func _lighting(delta: float) -> void:
	var d: float = -player.position.z
	var cave := smoothstep(79, 86, d) * (1.0 - smoothstep(124, 131, d))
	var night := maxf(cave, smoothstep(131, 346, d) * .84)
	var panic := 1.0 if chasing else 0.0
	var fear := clampf((12.0 - enemy_d + d) / 12.0, 0, 1) * panic
	var shade := maxf(night, panic * .85)
	world.env.ambient_light_energy = .54 - shade * .19
	world.env.ambient_light_color = Color("ffefd3").lerp(Color("b0bbff"), night).lerp(
		Color("ffc5be"), panic
	)
	world.sun.light_energy = .87 - shade * .60
	world.sky.sky_top_color = Color("238ac9").lerp(Color("171232"), shade).lerp(
		Color("421733"), panic
	)
	world.sky.sky_horizon_color = Color("ffe8bb").lerp(Color("ec7774"), night).lerp(
		Color("ff493b"), panic
	)
	world.env.fog_light_color = Color("f8dec1").lerp(Color("302646"), night).lerp(
		Color("651924"), panic
	)
	world.env.fog_density = .013 + .029 * shade + .035 * cave
	if not cinematic:
		jitter = move_toward(jitter, 0, delta)
	var shake := (jitter * .04 + fear * .013) if SaveState.shake else 0.0
	player.camera.h_offset = shake * sin(time * 74)
	player.camera.v_offset = shake * cos(time * 58)
	player.camera.fov = lerpf(
		player.camera.fov, shot_fov if cinematic else (84 if chasing else 76), delta * 5
	)
	glitch = move_toward(glitch, 0, delta)
	var fault := maxf(glitch, jitter if cinematic else fear * .16)
	hud.interference(fault if SaveState.shake else 0, fear)
