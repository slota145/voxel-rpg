class_name PirateShip
extends SeaFoe
## A pirate ship: sails around its place in the sea; when the player's ship comes near it closes in, turns its side
## to it and circles, firing broadsides (red rings on the water show where the balls will fall).

const PATROL := 26.0
## Keeps about this far (m) while circling.
const CIRCLE := 23.0
## Gives up this far from home, or when the ship is farther than notice_range times this.
const LEASH := 190.0
const LOSE := 1.7
const RIPPLE := 0.14

var drive := ShipDrive.new()
var model: ShipModel
var chasing := false
var _load := 2.0
var _shots: Array[Dictionary] = []
## Which way it circles (1: the player at its port side).
var _turn := 1.0
var _angle := randf() * TAU
var _gone := 0.0


func _build() -> void:
	bar_height = 14.0
	bar_width = 4.0
	model = ShipModel.create(true)
	add_child(model)
	drive.setup(generator, load("res://data/sea/ship.tres"))
	drive.top_speed = type.speed
	rotation.y = randf() * TAU
	_turn = 1.0 if randf() < 0.5 else -1.0


func struck_by(at: Vector3) -> bool:
	return ShipModel.hull_has(global_transform.affine_inverse() * at, 0.45)


func aim_point() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)


func _on_hit(at: Vector3) -> void:
	SeaFx.splinters(get_parent(), at, water)
	Sfx.play(self, "wood_break", at, -2.0, 0.12)
	model.kick(-signf((global_transform.affine_inverse() * at).x) * 0.7)
	chasing = true


func _on_death() -> void:
	_shots.clear()
	velocity = Vector3.ZERO
	model.sink()
	SeaFx.splash(get_parent(), global_position, 2.4)
	Sfx.play(self, "explosion", global_position, -4.0)


func _physics_process(delta: float) -> void:
	model.speed = drive.speed
	model.rudder = drive.rudder
	if is_dead():
		_gone += delta
		if _gone > ShipModel.SINK_TIME:
			queue_free()
		return
	var to := to_ship()
	var dist := to.length()
	var far_home := Vector2(global_position.x - home.x, global_position.z - home.z).length()
	if chasing:
		if not hunting() or dist > type.notice_range * LOSE or far_home > LEASH:
			chasing = false
			_calm_down()
	elif hunting() and dist < type.notice_range and far_home < LEASH * 0.7:
		chasing = true
		_bar.show()
	var want: Vector3
	var sails := 0.4
	if chasing:
		want = _fight_course(to, dist)
		sails = 1.0 if dist > CIRCLE * 1.6 else 0.75
	else:
		_angle += delta * 0.08 * _turn
		want = home + Vector3(cos(_angle), 0, sin(_angle)) * PATROL - global_position
		want.y = 0.0
	want = _safe(want.normalized())
	var off := ShipDrive.bow(self).signed_angle_to(want, Vector3.UP)
	var before := position
	drive.step(self, delta, sails, clampf(-off * 1.8, -1.0, 1.0))
	velocity = (position - before) / maxf(delta, 0.0001)
	model.sails = sails
	_load = maxf(0.0, _load - delta)
	if chasing and _load <= 0.0 and dist < type.attack_range:
		var side := ShipDrive.starboard(self).dot(to.normalized())
		if absf(side) > 0.8:
			_broadside(1 if side > 0.0 else -1)
	_run_shots(delta)
	update_bar()


## Comes near, then sails across the player's bow and around.
func _fight_course(to: Vector3, dist: float) -> Vector3:
	var towards := to.normalized()
	var across := towards.rotated(Vector3.UP, PI * 0.5 * _turn)
	var k := clampf((dist - CIRCLE) / 14.0, -1.0, 1.0)
	return across.lerp(towards * signf(k), absf(k) * 0.9)


## The nearest course to the wanted one with water ahead.
func _safe(want: Vector3) -> Vector3:
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3]:
		var dir := want.rotated(Vector3.UP, a)
		if deep(global_position + dir * 12.0, 1.4) and deep(global_position + dir * 22.0, 1.4):
			return dir
	return -want


func _broadside(side: int) -> void:
	_load = type.cooldown
	var dist := to_ship().length()
	var time := Cannonball.flight_time(dist, type.projectile_speed)
	var ahead := ship.global_position + ship.velocity * time * 0.8
	for i in ShipModel.GUNS.size():
		var spread := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (1.2 + dist * 0.07)
		var at := ahead + ShipDrive.bow(ship) * (i - 1) * 3.0 + spread
		at.y = water
		_shots.append({"in": 0.35 + RIPPLE * i, "gun": i, "side": side, "to": at})
	model.kick(float(side))


func _run_shots(delta: float) -> void:
	for shot in _shots:
		shot["in"] -= delta
	while not _shots.is_empty() and float(_shots[0]["in"]) <= 0.0:
		var shot: Dictionary = _shots.pop_front()
		if not hunting():
			continue
		var from := global_transform * ShipModel.muzzle(shot["gun"], float(shot["side"]))
		var to: Vector3 = shot["to"]
		Cannonball.shoot(get_parent(), from, to, type.projectile_speed, hit_damage(), generator, water, ship)
		WaterMark.ring(get_parent(), to, 1.7, Cannonball.flight_time(Vector2(to.x - from.x, to.z - from.z).length(), type.projectile_speed))
		SeaFx.smoke(get_parent(), from, ShipDrive.starboard(self) * float(shot["side"]))
		Sfx.play(self, "cannon", from, -2.0, 0.12)
