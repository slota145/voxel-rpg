class_name PlayerShip
extends Node3D
## The ship the player sails. Up / down on the stick (W / S) opens and furls the sails, which stay as they are set;
## left / right turns. Looking to a side aims that side's guns: dots show the arc of the balls, the camera's tilt sets
## how far, and the attack button fires the whole side, which then loads again. The hull has its own health: at zero
## the ship goes down (sank). While sailing, the player stands at the helm and is not a target for land enemies.

signal sank

## Cosine from the side at which the camera counts as looking to it.
const AIM_FROM := 0.35
const DOTS := 11
const RIPPLE := 0.09
## Camera tilt (radians) for the shortest and the longest shot.
const PITCH_NEAR := -0.62
const PITCH_FAR := -0.08

var config: ShipConfig
var combat: CombatConfig
var generator: TerrainGenerator
var player: Player
var level := 1
var hull: Vitals
var drive := ShipDrive.new()
var model: ShipModel
## The player is on board and steers.
var sailed := false
var sunk := false
## How far the sails are open (0..1).
var sail := 0.0
## Seconds until each side is loaded: [port, starboard].
var loading: Array[float] = [0.0, 0.0]
## Side the guns are aimed at: -1 port, 1 starboard, 0 none; and where the balls would fall (middle one).
var aim_side := 0
var aim_at := Vector3.ZERO
var water := 0.0
## The harbour it was taken from.
var harbor: Harbors.Harbor
var velocity := Vector3.ZERO

var _shots: Array[Dictionary] = []
var _dots := MultiMeshInstance3D.new()
var _mark := MeshInstance3D.new()
var _dot_material := StandardMaterial3D.new()
var _body: StaticBody3D
var _back := 0.0
var _creak := 6.0


func setup(ship_config: ShipConfig, combat_config: CombatConfig, gen: TerrainGenerator, who: Player,
		from: Harbors.Harbor) -> void:
	config = ship_config
	combat = combat_config
	generator = gen
	player = who
	harbor = from
	name = "PlayerShip"
	water = gen.config.sea_level * gen.config.block_size - 0.1
	level = who.combat.level
	hull = Vitals.new(max_hull())
	hull.health_regen = config.repair
	hull.health_delay = config.repair_delay
	drive.setup(gen, config)
	model = ShipModel.create()
	add_child(model)
	_body = make_body()
	add_child(_body)
	_build_aim()
	if from:
		position = from.berth() + Vector3(0, water, 0)
		rotation.y = from.heading()


func max_hull() -> float:
	return roundf(config.hull * combat.level_scale(level))


## Something solid to stand on and bump into while the ship is not sailed.
static func make_body() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	for part: AABB in [AABB(Vector3(-2.2, -1.0, -6.6), Vector3(4.4, 2.4, 9.8)), AABB(Vector3(-2.1, -1.0, 3.2), Vector3(4.2, 3.3, 3.4))]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part.size
		shape.shape = box
		shape.position = part.get_center()
		body.add_child(shape)
	return body


## The player goes on board or leaves.
func set_sailed(on: bool) -> void:
	sailed = on
	sail = 0.0
	drive.speed = 0.0
	drive.rudder = 0.0
	velocity = Vector3.ZERO
	aim_side = 0
	_shots.clear()
	_body.collision_layer = 0 if on else 1
	player.input.attack = false
	player.input.jump = false
	if on:
		player.frozen = true
		player.velocity = Vector3.ZERO
		_carry_player()
	_show_aim()


## Whether a point in the world is inside its hull.
func hull_at(at: Vector3, reach := 0.3) -> bool:
	return not sunk and ShipModel.hull_has(global_transform.affine_inverse() * at, reach)


func take_hit(amount: float, at: Vector3) -> void:
	if sunk:
		return
	SeaFx.splinters(get_parent(), at, water)
	Sfx.play(self, "wood_break", at, -6.0, 0.12)
	player.camera_rig.shake(0.45)
	model.kick(-signf((global_transform.affine_inverse() * at).x) * 0.6)
	if player.combat.invulnerable:
		return
	var taken := hull.damage(amount)
	FloatingText.spawn(get_parent(), at + Vector3(0, 1.8, 0), str(int(taken)), Color(1.0, 0.45, 0.35), 1.7)
	if hull.is_dead():
		sunk = true
		sail = 0.0
		aim_side = 0
		_shots.clear()
		_show_aim()
		_body.collision_layer = 0
		model.sink()
		SeaFx.splash(get_parent(), Vector3(global_position.x, water, global_position.z), 2.4)
		sank.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not sailed or player.touch_mode and event is InputEventMouseButton:
		return
	if event.is_action_pressed("attack_light"):
		player.input.attack = true


func _physics_process(delta: float) -> void:
	model.sails = sail
	model.speed = drive.speed
	model.rudder = drive.rudder
	if sunk:
		return
	hull.tick(delta)
	for i in 2:
		loading[i] = maxf(0.0, loading[i] - delta)
	if not sailed:
		return
	if player.combat.level != level:  # a new level makes the ship stronger too
		level = player.combat.level
		hull.set_max_health(max_hull())
	player.combat.vitals.tick(delta, true)
	var stick := (player.input.move + Input.get_vector("move_left", "move_right", "move_forward", "move_back")).limit_length(1.0)
	steer(delta, stick)
	update_aim(player.camera_rig.yaw, player.camera_rig.pitch)
	if player.input.attack:
		player.input.attack = false
		fire()
	_run_shots(delta)
	_carry_player()
	_creak -= delta
	if _creak <= 0.0 and absf(drive.speed) > 2.0:
		_creak = randf_range(5.0, 10.0)
		Sfx.play(self, "ship_creak", null, -16.0, 0.15)


## One step of sailing; stick: x right, y back.
func steer(delta: float, stick: Vector2) -> void:
	# a sideways push should not touch the sails
	var up := -stick.y if absf(stick.y) > 0.45 else 0.0
	_back = 0.0
	if up > 0.0:
		sail = minf(1.0, sail + config.sail_speed * delta)
	elif up < 0.0:
		if sail > 0.0:
			sail = maxf(0.0, sail - config.sail_speed * delta)
		else:
			_back = -1.0
	var turn := stick.x if absf(stick.x) > 0.15 else 0.0
	var before := position
	var was_fast := absf(drive.speed) > 3.5
	drive.step(self, delta, sail if sail > 0.0 else _back, turn)
	_keep_off_others()
	velocity = (position - before) / maxf(delta, 0.0001)
	if drive.aground and was_fast:
		player.camera_rig.shake(0.3)
		Sfx.play(self, "wood_break", global_position, -12.0)
		sail = minf(sail, 0.25)


## Ships do not sail through each other.
func _keep_off_others() -> void:
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(SeaFoe.GROUP):
		var other := node as PirateShip
		if other == null or other.is_dead():
			continue
		for along: float in [-4.5, 0.0, 4.5]:
			for along2: float in [-4.5, 0.0, 4.5]:
				var mine := global_position + ShipDrive.bow(self) * along
				var away := mine - (other.global_position + ShipDrive.bow(other) * along2)
				away.y = 0.0
				if away.length() < 4.6:
					var push := away.normalized() * (4.6 - away.length()) * 0.5
					if drive.trouble(position + push, rotation.y) <= drive.trouble(position, rotation.y):
						position += push
					drive.speed *= 0.97


# --- guns ---

## Aims by where the camera looks: to a side, near or far.
func update_aim(yaw: float, pitch: float) -> void:
	var look := Vector3(-sin(yaw), 0, -cos(yaw))
	var side := look.dot(ShipDrive.starboard(self))
	aim_side = 0 if absf(side) < AIM_FROM else (1 if side > 0.0 else -1)
	if aim_side != 0:
		var out := ShipDrive.starboard(self) * aim_side
		var turn := clampf(out.signed_angle_to(look, Vector3.UP), -config.gun_arc, config.gun_arc)
		var dir := out.rotated(Vector3.UP, turn)
		var reach := lerpf(config.range_min, config.range_max, clampf(inverse_lerp(PITCH_NEAR, PITCH_FAR, pitch), 0.0, 1.0))
		aim_at = Vector3(global_position.x, water, global_position.z) + dir * reach
		var foe := _aimed_foe(dir)
		if foe:
			var to := foe.aim_point()
			var time := Cannonball.flight_time(Vector2(to.x - global_position.x, to.z - global_position.z).length(), config.ball_speed)
			aim_at = to + foe.velocity * time
	_show_aim()


## The enemy nearest to the aimed direction, within the guns' reach.
func _aimed_foe(dir: Vector3) -> SeaFoe:
	if not is_inside_tree():
		return null
	var best: SeaFoe = null
	var best_angle := config.assist
	for node in get_tree().get_nodes_in_group(SeaFoe.GROUP):
		var foe := node as SeaFoe
		if foe == null or not foe.exposed():
			continue
		var to := foe.aim_point() - global_position
		to.y = 0.0
		if to.length() > config.range_max + 4.0 or to.length() < 3.0:
			continue
		var angle := absf(dir.signed_angle_to(to.normalized(), Vector3.UP))
		# a near target covers more of the view
		angle -= atan2(2.0, to.length())
		var side_angle := absf((ShipDrive.starboard(self) * aim_side).signed_angle_to(to.normalized(), Vector3.UP))
		if angle < best_angle and side_angle < config.gun_arc + 0.35:
			best_angle = angle
			best = foe
	return best


func loaded(side: int) -> bool:
	return loading[0 if side < 0 else 1] <= 0.0


## Fires the aimed side; false when it is not loaded or nothing is aimed.
func fire() -> bool:
	if aim_side == 0 or sunk or not loaded(aim_side):
		return false
	loading[0 if aim_side < 0 else 1] = config.reload
	for i in ShipModel.GUNS.size():
		_shots.append({"in": RIPPLE * i, "gun": i, "side": aim_side, "to": _gun_target(i)})
	model.kick(float(aim_side))
	player.camera_rig.shake(0.4)
	return true


## Where one gun's ball falls: beside the middle one, closer together than the guns stand.
func _gun_target(gun: int) -> Vector3:
	return aim_at - ShipDrive.bow(self) * ShipModel.GUNS[gun] * 0.55


func ball_damage() -> float:
	return roundf(config.ball_damage * combat.level_scale(level))


func _run_shots(delta: float) -> void:
	for shot in _shots:
		shot["in"] -= delta
	while not _shots.is_empty() and float(_shots[0]["in"]) <= 0.0:
		var shot: Dictionary = _shots.pop_front()
		var from := global_transform * ShipModel.muzzle(shot["gun"], float(shot["side"]))
		var out := ShipDrive.starboard(self) * float(shot["side"])
		Cannonball.shoot(get_parent(), from, shot["to"], config.ball_speed, ball_damage(), generator, water)
		SeaFx.smoke(get_parent(), from, out)
		Sfx.play(self, "cannon", from, 0.0, 0.1)


# --- look ---

## The helmsman stands on the raised deck and moves with the ship.
func _carry_player() -> void:
	player.global_position = model.global_transform * ShipModel.HELM
	player.velocity = Vector3.ZERO
	player.visual.position.y = 0.0
	player.visual.rotation.y = rotation.y
	player.visual.set_action("", 0.0)
	player.visual.animate(get_physics_process_delta_time(), 0.0, true, 0.0, false)


func _build_aim() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.24
	_dot_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dot_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dot_material.render_priority = 1
	box.material = _dot_material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = DOTS * ShipModel.GUNS.size()
	_dots.multimesh = mm
	_dots.top_level = true
	_dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dots)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.5
	ring.outer_radius = 1.85
	ring.rings = 20
	ring.ring_segments = 4
	ring.material = _dot_material
	_mark.mesh = ring
	_mark.scale.y = 0.1
	_mark.top_level = true
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mark)
	_show_aim()


func _show_aim() -> void:
	var on := sailed and not sunk and aim_side != 0
	_dots.visible = on
	_mark.visible = on
	if not on or not is_inside_tree():
		return
	_dot_material.albedo_color = Color(1.0, 0.95, 0.7, 0.9) if loaded(aim_side) else Color(0.6, 0.65, 0.75, 0.4)
	_dots.global_transform = Transform3D.IDENTITY
	_mark.global_position = Vector3(aim_at.x, water + 0.18, aim_at.z)
	var n := 0
	for gun in ShipModel.GUNS.size():
		var from := global_transform * ShipModel.muzzle(gun, float(aim_side))
		var to := _gun_target(gun)
		var time := Cannonball.flight_time(Vector2(to.x - from.x, to.z - from.z).length(), config.ball_speed)
		var v := Cannonball.launch(from, to, time)
		for i in DOTS:
			var t := time * (i + 1.0) / (DOTS + 0.5)
			var at := from + v * t - Vector3(0, 0.5 * Cannonball.GRAVITY * t * t, 0)
			_dots.multimesh.set_instance_transform(n, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * lerpf(0.6, 1.1, t / time)), at))
			n += 1
