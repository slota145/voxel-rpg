extends "res://tests/test_base.gd"
## The character in the real world scene: loading, walking, running, jumping, camera, touch stick, swimming, pause.

var world: Node
var player: Player


func run() -> void:
	remove_tree("user://test_saves")
	root.size = Vector2i(1280, 720)
	var w: Dictionary = game.saves.create_world("Test", "42")
	var c: Dictionary = game.saves.create_character("Aria")
	game.world_id = w.id
	game.character_id = c.id
	change_scene_to_file(game.WORLD)
	await wait_frames(2)
	world = current_scene
	player = world.get_node("%Player")
	check(player.frozen and world.loading, "frozen while the world loads")
	for i in 1500:
		await process_frame
		if not world.loading:
			break
	check(not world.loading and not player.frozen, "world loaded")
	await physics(30)
	check(player.is_on_floor(), "standing on the ground")
	check(absf(player.global_position.y - player.ground_height(player.global_position)) < 0.2, "on top of the terrain")

	var start := player.global_position
	Input.action_press("move_forward")
	await physics(60)
	var walked := _flat(player.global_position - start)
	Input.action_press("sprint")
	start = player.global_position
	await physics(60)
	var ran := _flat(player.global_position - start)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	check(walked > 2.0, "walks forward (%.1f m in 1 s)" % walked)
	check(ran > walked * 1.4, "runs faster (%.1f m in 1 s)" % ran)
	check(player.global_position.y > player.ground_height(player.global_position) - 0.3, "never sinks into the ground")

	await physics(30)
	var ground_y := player.global_position.y
	Input.action_press("jump")
	await physics(2)
	Input.action_release("jump")
	var peak := ground_y
	for i in 60:
		await physics(1)
		peak = maxf(peak, player.global_position.y)
	check(peak - ground_y > 1.0, "jumps over two blocks (%.2f m)" % (peak - ground_y))

	var yaw: float = player.camera_rig.yaw
	player.input.look = Vector2(0.5, 0)
	await wait_frames(2)
	check(absf(player.camera_rig.yaw - yaw) > 0.4, "camera turns")
	start = player.global_position
	player.input.move = Vector2(0, -1)
	await physics(40)
	player.input.move = Vector2.ZERO
	var dir := _flat_vec(player.global_position - start).normalized()
	var expected := Vector2(-sin(player.camera_rig.yaw), -cos(player.camera_rig.yaw))
	check(dir.dot(expected) > 0.7, "the stick moves towards where the camera looks")

	# touch stick: a finger on the left half, dragged up
	var touch: TouchControls = world.get_node("%TouchControls")
	touch.show()
	_touch(0, Vector2(200, 500), true)
	_drag(0, Vector2(200, 400), Vector2(0, -100))
	check(player.input.move.y < -0.9 and player.input.sprint, "touch stick pushed to the edge runs")
	_touch(0, Vector2(200, 400), false)
	check(player.input.move == Vector2.ZERO, "lifting the finger stops")
	_touch(1, Vector2(1000, 300), true)
	_drag(1, Vector2(1100, 300), Vector2(100, 0))
	check(player.input.look.x > 0.3, "dragging on the right half turns the camera")
	_touch(1, Vector2(1100, 300), false)
	touch.hide()

	# swimming: over the open sea
	var gen: TerrainGenerator = world.generator
	var sea_spot := _find_sea(gen)
	check(sea_spot != Vector2i.MAX, "deep sea near the start")
	var bs := gen.config.block_size
	player.global_position = Vector3(sea_spot.x * bs, player.water_height() + 2.0, sea_spot.y * bs)
	player.velocity = Vector3.ZERO
	await physics(180)
	check(player.swimming, "swims in deep water")
	check(absf(player.water_height() - player.global_position.y - Player.FLOAT_DEPTH) < 0.4, "floats at the surface")

	player.respawn()
	await physics(30)
	var esc := InputEventAction.new()
	esc.action = "pause"
	esc.pressed = true
	Input.parse_input_event(esc)
	Input.flush_buffered_events()
	await wait_frames(2)
	check(world.paused and paused, "Esc pauses the game")
	var held := player.global_position
	Input.action_press("move_forward")
	await wait_frames(20)
	Input.action_release("move_forward")
	check(player.global_position.distance_to(held) < 0.01, "nothing moves while paused")
	world.set_paused(false)
	check(not paused, "resumed")
	# a spinning heavy swing ends facing forward again (head and body), not turned round
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var visual := player.visual
	var style: String = visual.weapon_style
	visual.weapon_style = "blade"
	for i in 61:
		visual.set_action("heavy", i / 60.0)
		visual.animate(1.0 / 60.0, 0.0, true, 0.0, false)
	for i in 90:
		visual.set_action("", 0.0)
		visual.animate(1.0 / 60.0, 0.0, true, 0.0, false)
	var head: Node3D = visual.get_node("%Head")
	var body: Node3D = visual.get_node("%Body")
	check(absf(wrapf(head.rotation.y, -PI, PI)) < 0.1 and absf(wrapf(body.rotation.y, -PI, PI)) < 0.1,
		"facing forward after a spin (head %.2f, body %.2f)" % [head.rotation.y, body.rotation.y])
	# no weapon sinks into the ground: every style, size and variant, all through every move
	var hand_r: Node3D = visual.get_node("%HandR")
	var lowest := 10.0
	var kinds := {}
	for setup: Array in [["blade", false], ["blade", true], ["axe", true], ["hammer", false], ["hammer", true]]:
		visual.weapon_style = setup[0]
		visual.two_handed = setup[1]
		visual.set("_reach_r", 1.9 if setup[1] else 1.25)
		for variant in 2:
			visual.variant_override = variant
			for move in ["light1", "light2", "light3", "heavy"]:
				kinds[str(visual._swing_of(move))] = true
				for i in 31:
					visual.set_action(move, i / 30.0)
					visual.animate(1.0 / 60.0, 0.0, true, 0.0, false)
					lowest = minf(lowest, (hand_r.position + hand_r.basis.y * float(visual.get("_reach_r"))).y)
	check(lowest > 0.0, "weapon tips stay above the ground (lowest %.2f)" % lowest)
	check(kinds.size() >= 30, "moves come in many different swings (%d)" % kinds.size())
	# every weapon kind has its own stance at rest, standing and walking, with the weapon above the ground
	var stances := {}
	lowest = 10.0
	for setup: Array in [["blade", false, false], ["blade", true, false], ["axe", false, false], ["axe", true, false],
			["hammer", false, false], ["hammer", true, false], ["blade", false, true]]:
		visual.weapon_style = setup[0]
		visual.two_handed = setup[1]
		visual.dual = setup[2]
		visual.set("_reach_r", 1.9 if setup[1] else 1.25)
		for speed: float in [0.0, 4.0]:
			for i in 60:
				visual.set_action("", 0.0)
				visual.animate(1.0 / 60.0, speed, true, 0.0, false)
				lowest = minf(lowest, (hand_r.position + hand_r.basis.y * float(visual.get("_reach_r"))).y)
		stances[str(hand_r.basis.y.snapped(Vector3.ONE * 0.1))] = true
	visual.dual = false
	check(lowest > 0.0, "weapons at rest stay above the ground (lowest %.2f)" % lowest)
	check(stances.size() >= 6, "each weapon kind is held its own way (%d)" % stances.size())
	visual.variant_override = -1
	# two blows in a row never go the same way (light combos; heavy slams and spins may repeat)
	var repeats := 0
	var blows := 0
	for setup: Array in [["blade", false, false], ["blade", true, false], ["axe", false, false], ["hammer", true, false], ["blade", false, true]]:
		visual.weapon_style = setup[0]
		visual.two_handed = setup[1]
		visual.dual = setup[2]
		var last := Vector3.ZERO
		for k in 60:
			var move: String = "heavy" if k % 7 == 6 else "light%d" % (k % 3 + 1)
			for i in 3:
				visual.set_action(move, i / 2.0)
				visual.animate(1.0 / 60.0, 0.0, true, 0.0, false)
			var went: Vector3 = visual.get("_last_dir")
			if move != "heavy" and last != Vector3.ZERO:
				blows += 1
				if went.dot(last) >= 0.6:
					repeats += 1
			last = Vector3.ZERO if move == "heavy" else went
	check(blows > 200 and repeats == 0, "no two blows the same way in a row (%d of %d)" % [repeats, blows])
	visual.dual = false
	visual.two_handed = false
	visual.set("_reach_r", 0.0)
	visual.set_action("", 0.0)
	visual.weapon_style = style
	player.process_mode = Node.PROCESS_MODE_INHERIT
	world.quit_to_menu()
	await wait_frames(3)
	check(current_scene.name == "MainMenu", "quit to the main menu")
	remove_tree("user://test_saves")


func physics(count: int) -> void:
	for i in count:
		await physics_frame


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _flat_vec(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _find_sea(gen: TerrainGenerator) -> Vector2i:
	for r in range(100, 4000, 50):
		for k in 16:
			var p := Vector2i(Vector2.from_angle(k * TAU / 16) * r)
			var deep := true
			for d in [Vector2i(0, 0), Vector2i(20, 0), Vector2i(-20, 0), Vector2i(0, 20), Vector2i(0, -20)]:
				deep = deep and gen.height_at(p.x + d.x, p.y + d.y) < gen.config.sea_level - 6
			if deep:
				return p
	return Vector2i.MAX


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _drag(index: int, pos: Vector2, relative: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	e.relative = relative
	Input.parse_input_event(e)
	Input.flush_buffered_events()
