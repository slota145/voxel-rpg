extends SceneTree
## Pictures of the attack poses (for checking the animations without playing): for each weapon setup a grid of
## characters, one row per move (light1, light2, light3, heavy), columns at key moments of the move: drawn back,
## hanging at the top, the swing halfway, the impact (when the hit lands), and carrying through after it.
## Needs a window: xvfb-run godot --path . --resolution 1280x720 -s res://tools/pose_shots.gd -- <output folder>

const MOVES := ["light1", "light2", "light3", "heavy"]
## Moments as parts of the time to the impact (1 = impact); above 1: part of the time after it, plus 1.
const MOMENTS := [0.5, 0.82, 0.93, 1.0, 1.3]
const SETUPS := {
	"fist": ["", ""], "sword": ["sword", ""], "sword_shield": ["sword", "shield_iron"], "dual": ["sword", "axe"],
	"greatsword": ["greatsword", ""], "axe": ["axe", ""], "greataxe": ["greataxe", ""], "hammer": ["hammer", ""],
	"greathammer": ["greathammer", ""],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://poses"
	var only := args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out)
	var loot: LootConfig = load("res://data/loot/default.tres")
	var combat: CombatConfig = load("res://data/combat/default.tres")
	var roller := LootRoller.new(loot, combat)
	var rng := RandomNumberGenerator.new()
	for setup: String in SETUPS:
		if only != "" and setup != only:
			continue
		var stage := Node3D.new()
		root.add_child(stage)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.55, 0.7, 0.9)
		env.environment.ambient_light_color = Color.WHITE
		env.environment.ambient_light_energy = 0.6
		stage.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-0.9, 0.6, 0)
		stage.add_child(sun)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 11.0
		stage.add_child(cam)
		cam.size = 13.0
		cam.position = Vector3(4.6, 8.0, 20.0)
		cam.look_at(Vector3(4.6, -4.2, 0.0))
		cam.current = true
		var inv := Inventory.new(loot)
		var kinds: Array = SETUPS[setup]
		var level := 25
		if kinds[0] != "":
			inv.equipped[ItemBase.Slot.WEAPON] = roller.make_custom(loot.base(kinds[0]), loot.rarity("rare"), level, rng)
		if kinds[1] != "":
			inv.equipped[ItemBase.Slot.OFFHAND] = roller.make_custom(loot.base(kinds[1]), loot.rarity("rare"), level, rng)
		var players: Array[Player] = []
		for row in MOVES.size():
			for col in MOMENTS.size():
				var p: Player = load("res://scenes/player.tscn").instantiate()
				stage.add_child(p)
				p.position = Vector3(col * 2.3, -row * 3.1, 0)
				p.camera_rig.get_node("%Camera").current = false
				p.visual.set_equipment(inv)
				p.visual.rotation.y = -2.2
				players.append(p)
		await process_frame
		cam.current = true
		for k in 40:
			for i in players.size():
				var v := players[i].visual
				var move: String = MOVES[i / MOMENTS.size()]
				var impact := PlayerCombat.impact_of(move)
				var m: float = MOMENTS[i % MOMENTS.size()]
				v.set_action(move, impact * m if m <= 1.0 else impact + (1.0 - impact) * (m - 1.0))
				v.animate(1.0 / 60.0, 0.0, true, 0.0, false)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := out.path_join("pose_%s.png" % setup)
		root.get_texture().get_image().save_png(path)
		print("saved ", path)
		stage.queue_free()
		await process_frame
	quit()
