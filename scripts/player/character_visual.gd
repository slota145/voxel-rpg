class_name CharacterVisual
extends Node3D
## The look of a character: head and body, with hands and feet floating beside it (no arms or legs, GDD 4).
## Animation is done in code: feet step, hands swing, the body bobs and leans. Parts are in player.tscn.
## Fighting poses (set_action) are laid over the walking: swings, the block, the roll, falling down.
## Every kind of weapon swings its own way (weapon_style): swords slash and thrust, axes chop diagonally,
## hammers bash and slam, two-handed weapons swing wider and slower, two weapons alternate hands, bare fists
## punch. A swing draws back, hangs, speeds up into the blow and carries through (see _attack_pose);
## a glowing trail follows the blade.
## Worn items (set_equipment) show as weapon models in the hands, a helmet, and armour colours.

## Swing family by weapon kind.
const STYLE_OF := {"sword": "blade", "axe": "axe", "hammer": "hammer"}
## Where swings circle around, relative to each hand's rest (in front of the chest).
## (Out to the side and forward, so swings pass clear of the head and the body does not hide them.)
const CHEST_R := Vector3(-0.4, 0.14, -0.2)
const CHEST_L := Vector3(0.4, 0.14, -0.2)
## Held weapons are drawn bigger than their item models (one-handed, two-handed), so swings read well.
const WEAPON_SCALE := 1.3
const WEAPON_SCALE_BIG := 1.45
## Overhead swings tilt a little outwards (over the shoulder, past the head): plane angle of a slam.
const OVERHEAD := PI * 0.5 + 0.5

## Steps per metre walked.
const STEP_RATE := 1.35
const SMOOTH := 14.0

## Height of the point the character rolls around (in the visual's own units).
const ROLL_PIVOT := 0.5
## Resting tilt of the sword: blade up and a little forward.
const SWORD_REST := -0.45

## Fighting pose: "", light1..light3, heavy, block, dodge, dead; and how far it is (0..1).
var action := ""
var action_t := 0.0
var _phase := 0.0
var _time := 0.0
var _base: Dictionary = {}  # part -> starting position
var _worn: Array[Node3D] = []
## The main weapon needs both hands; the other hand holds a shield.
var two_handed := false
var shield := false
## A tool in the hand instead of the weapons while gathering: "ore" (pickaxe), "wood" (hatchet), "" = none.
var tool := ""
var _weapon_models: Array[Node3D] = []
var _tool_model: Node3D
## How the main weapon swings: blade, axe, hammer or fist; dual: a weapon in the other hand too.
var weapon_style := "fist"
var dual := false
## How the weapon in the other hand swings (dual): blade, axe or hammer.
var _off_style := "blade"
## Weapon length from the hand (m), for the trail.
var _reach_r := 0.0
var _reach_l := 0.0
var _trail_r: WeaponTrail
var _trail_l: WeaponTrail
## Set by the swing pose: which hand swings now (the trail follows it).
var _swinging_r := false
var _swinging_l := false
## How close the blow is to landing (0..1): the trail grows wider and brighter with it.
var _blow := 0.0
## The swing whoosh: played once per move, when the weapon starts speeding up.
var _whoosh_move := ""
var _whoosh_t := 0.0
var _whooshed := false
## Which variant of the current move plays (picked at random when a move starts); variant_override >= 0
## forces one (tools, tests).
var _variant := 0
var variant_override := -1
## The current move runs backwards (from and to swapped) to avoid repeating the last direction.
var _reversed := false
## Direction the last move's weapon travelled (to avoid two blows the same way in a row).
var _last_dir := Vector3.ZERO
## Diagonal cuts are this steep (radians from flat): about 26 degrees.
const SLANT := 0.45
## Weapon tips are kept at least this high above the feet (visual units), so blades don't sink into the ground.
const TIP_CLEARANCE := 0.12
## Two blows whose directions are closer than this (dot product) count as "the same way".
const SAME_WAY := 0.6

@onready var _body: Node3D = %Body
@onready var _head: Node3D = %Head
@onready var _hand_l: Node3D = %HandL
@onready var _hand_r: Node3D = %HandR
@onready var _foot_l: Node3D = %FootL
@onready var _foot_r: Node3D = %FootR


func _ready() -> void:
	for part: Node3D in [_body, _head, _hand_l, _hand_r, _foot_l, _foot_r]:
		_base[part] = part.position
	_trail_r = WeaponTrail.new()
	add_child(_trail_r)
	_trail_l = WeaponTrail.new()
	add_child(_trail_l)


## Shows the worn items (GDD 8): weapons and shield in the hands, helmet or hood, armour colours on the body,
## hands and feet, an amulet on the chest. inventory null: bare-handed, plain clothes.
func set_equipment(inventory: Inventory) -> void:
	for node: Node in _worn:
		node.queue_free()
	_worn.clear()
	_weapon_models.clear()
	two_handed = false
	shield = false
	dual = false
	weapon_style = "fist"
	_reach_r = 0.0
	_reach_l = 0.0
	var config := inventory.config if inventory else null
	var main := inventory.worn(ItemBase.Slot.WEAPON) if inventory else null
	var off := inventory.worn(ItemBase.Slot.OFFHAND) if inventory else null
	var weapon := ItemModels.held(main, config) if main else null
	if weapon:
		two_handed = main.is_two_handed()
		weapon.position = Vector3(0, 0.02, 0)
		weapon.scale = Vector3.ONE * (WEAPON_SCALE_BIG if two_handed else WEAPON_SCALE)
		_wear(_hand_r, weapon)
		_weapon_models.append(weapon)
		weapon_style = STYLE_OF.get(main.base.kind, "blade")
		_reach_r = 0.95 * (1.35 * WEAPON_SCALE_BIG if two_handed else WEAPON_SCALE)
		var trail_color := main.legend.color if main.legend else Color(1.0, 0.97, 0.85)
		_trail_r.color = Color(trail_color, 0.6 if main.legend else 0.45)
	var other := ItemModels.held(off, config) if off else null
	if other:
		shield = off.base.is_shield()
		other.position = Vector3(-0.06, 0.0, -0.1) if shield else Vector3(0, 0.02, 0)
		if not shield:
			other.scale = Vector3.ONE * WEAPON_SCALE
		_wear(_hand_l, other)
		_weapon_models.append(other)
		dual = not shield
		if dual:
			_off_style = STYLE_OF.get(off.base.kind, "blade")
			_reach_l = 0.95 * WEAPON_SCALE
			_trail_l.color = Color(off.legend.color if off.legend else Color(1.0, 0.97, 0.85), 0.45)
	var head := inventory.worn(ItemBase.Slot.HEAD) if inventory else null
	if head:
		var c := ItemModels.main_color(head, config)
		var m := ItemModels._material(c, 0.5 if head.base.kind == "helmet" else 0.9)
		if head.base.kind == "helmet":
			_wear(_head, _piece(Vector3(0.72, 0.24, 0.66), Vector3(0, 0.27, 0.02), m))
			_wear(_head, _piece(Vector3(0.06, 0.3, 0.5), Vector3(-0.35, 0.06, 0.04), m))
			_wear(_head, _piece(Vector3(0.06, 0.3, 0.5), Vector3(0.35, 0.06, 0.04), m))
			_wear(_head, _piece(Vector3(0.07, 0.24, 0.04), Vector3(0, 0.1, -0.3), m))
		else:
			_wear(_head, _piece(Vector3(0.74, 0.28, 0.68), Vector3(0, 0.26, 0.03), m))
			_wear(_head, _piece(Vector3(0.74, 0.5, 0.14), Vector3(0, 0.06, 0.3), m))
			_wear(_head, _piece(Vector3(0.06, 0.4, 0.6), Vector3(-0.36, 0.08, 0.05), m))
			_wear(_head, _piece(Vector3(0.06, 0.4, 0.6), Vector3(0.36, 0.08, 0.05), m))
	var chest := inventory.worn(ItemBase.Slot.CHEST) if inventory else null
	_recolor(_body, ItemModels.main_color(chest, config) if chest else Color.TRANSPARENT)
	if chest and chest.base.kind == "plate":
		var m := ItemModels._material(ItemModels.main_color(chest, config), 0.45)
		_wear(_body, _piece(Vector3(0.24, 0.1, 0.46), Vector3(-0.32, 0.22, 0), m))
		_wear(_body, _piece(Vector3(0.24, 0.1, 0.46), Vector3(0.32, 0.22, 0), m))
	elif chest and chest.base.kind == "robe":
		var m := ItemModels._material(ItemModels.main_color(chest, config), 0.9)
		_wear(_body, _piece(Vector3(0.66, 0.18, 0.46), Vector3(0, -0.3, 0), m))
	var hands := inventory.worn(ItemBase.Slot.HANDS) if inventory else null
	for hand: Node3D in [_hand_l, _hand_r]:
		_recolor(hand, ItemModels.main_color(hands, config) if hands else Color.TRANSPARENT)
		hand.scale = Vector3.ONE * (1.15 if hands and hands.base.kind == "gauntlets" else 1.0)
	var feet := inventory.worn(ItemBase.Slot.FEET) if inventory else null
	for foot: Node3D in [_foot_l, _foot_r]:
		_recolor(foot, ItemModels.main_color(feet, config) if feet else Color.TRANSPARENT)
		foot.scale = Vector3.ONE * (1.12 if feet and feet.base.kind == "greaves" else 1.0)
	var amulet := inventory.worn(ItemBase.Slot.AMULET) if inventory else null
	if amulet:
		var gem := ItemModels._material(ItemModels.main_color(amulet, config), 0.2)
		gem.emission_enabled = true
		gem.emission = gem.albedo_color
		gem.emission_energy_multiplier = 0.4
		_wear(_body, _piece(Vector3(0.1, 0.1, 0.04), Vector3(0, 0.12, -0.23), gem))


## Takes a tool into the hand for gathering (the weapons are put away meanwhile); "" puts it back.
func set_tool(kind: String) -> void:
	if kind == tool:
		return
	tool = kind
	if is_instance_valid(_tool_model):
		_tool_model.queue_free()
	_tool_model = null
	for model in _weapon_models:
		if is_instance_valid(model):
			model.visible = kind.is_empty()
	if kind != "ore" and kind != "wood":
		return
	_tool_model = Node3D.new()
	var wood := _material(Color(0.55, 0.38, 0.22), 0.9)
	var metal := _material(Color(0.62, 0.64, 0.68), 0.4)
	_box(_tool_model, Vector3(0.06, 0.66, 0.06), Vector3(0, 0.28, 0), wood)
	if kind == "ore":
		_box(_tool_model, Vector3(0.08, 0.08, 0.5), Vector3(0, 0.58, -0.02), metal)
		_box(_tool_model, Vector3(0.06, 0.06, 0.12), Vector3(0, 0.56, -0.3), metal)
	else:
		_box(_tool_model, Vector3(0.05, 0.2, 0.22), Vector3(0, 0.52, -0.12), metal)
	for node in _tool_model.find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).layers = 2
	_hand_r.add_child(_tool_model)


func _wear(parent: Node3D, node: Node3D) -> void:
	parent.add_child(node)
	_worn.append(node)


func _piece(size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	m.mesh = mesh
	m.position = at
	m.layers = 2
	return m


## Gives a part the colour of what is worn on it (TRANSPARENT: back to its own colour).
func _recolor(part: Node3D, color: Color) -> void:
	var mesh := part as MeshInstance3D
	if mesh == null:
		return
	if color == Color.TRANSPARENT:
		mesh.material_override = null
	else:
		mesh.material_override = _material(color, 0.6)


static func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)


## Sets the fighting pose shown over the walking ("" for none) and how far it is (0..1).
func set_action(value: String, t: float) -> void:
	action = value
	action_t = clampf(t, 0.0, 1.0)


## speed: horizontal metres per second; vertical_speed: up is positive.
func animate(delta: float, speed: float, on_floor: bool, vertical_speed: float, swimming: bool) -> void:
	_time += delta
	_phase = fmod(_phase + delta * speed * STEP_RATE * TAU / 2.0, TAU * 2.0)
	var k := clampf(speed / 7.5, 0.0, 1.0)  # 0 standing .. 1 running
	var s := sin(_phase)
	var breathe := sin(_time * 2.2) * 0.012 * (1.0 - k)
	var bob := absf(s) * 0.06 * k + breathe
	var targets := {}
	if swimming:
		var stroke := sin(_time * 5.0)
		targets[_body] = Vector3(0, 0.02, 0)
		targets[_hand_l] = Vector3(-0.05, 0.08 + stroke * 0.06, -0.25 + stroke * 0.15)
		targets[_hand_r] = Vector3(0.05, 0.08 - stroke * 0.06, -0.25 - stroke * 0.15)
		targets[_foot_l] = Vector3(0, 0.15, 0.2 + stroke * 0.1)
		targets[_foot_r] = Vector3(0, 0.15, 0.2 - stroke * 0.1)
	elif not on_floor:
		var rising := clampf(vertical_speed / 8.0, -1.0, 1.0)
		targets[_body] = Vector3(0, 0.03, 0)
		targets[_hand_l] = Vector3(-0.06, 0.22 + 0.1 * rising, -0.05)
		targets[_hand_r] = Vector3(0.06, 0.22 + 0.1 * rising, -0.05)
		targets[_foot_l] = Vector3(0, 0.12, -0.1)
		targets[_foot_r] = Vector3(0, 0.06, 0.14)
	else:
		var stride := 0.3 * k + 0.12 * minf(speed, 1.0) * (1.0 - k)
		targets[_body] = Vector3(0, bob, 0)
		targets[_foot_l] = Vector3(0, maxf(0.0, cos(_phase)) * 0.14 * minf(1.0, speed), -s * stride)
		targets[_foot_r] = Vector3(0, maxf(0.0, -cos(_phase)) * 0.14 * minf(1.0, speed), s * stride)
		targets[_hand_l] = Vector3(0, bob + breathe, s * stride * 0.8)
		targets[_hand_r] = Vector3(0, bob + breathe, -s * stride * 0.8)
	targets[_head] = targets[_body]
	var hand_r := Basis(Vector3.RIGHT, SWORD_REST)
	var hand_l := Basis(Vector3.BACK, -0.3) * Basis(Vector3.RIGHT, SWORD_REST) if dual else Basis.IDENTITY
	var lean := -0.15 * k if on_floor else 0.0
	var twist := 0.0
	var roll := 0.0
	var fast := false  # swings follow exactly, not smoothed
	var snap := false  # attacks: hands follow even closer, so the blow is not blunted
	var t := action_t
	var chest := Vector3(0.12, 0.05, -0.05)  # relative to the right hand's rest
	match action:
		"light1", "light2", "light3", "heavy":
			var pose := _attack_pose(action, t)
			for part: Node3D in pose.targets:
				targets[part] = pose.targets[part]
			hand_r = pose.hand_r
			hand_l = pose.hand_l
			twist = pose.twist
			lean = pose.lean
			fast = true
			snap = true
		"block":
			targets[_hand_r] = Vector3(-0.2, 0.12, -0.3)
			hand_r = Basis(Vector3.BACK, 1.15)
			targets[_hand_l] = Vector3(0.2, 0.06, -0.28)
			lean = 0.05
		"dodge":
			roll = -TAU * (1.0 - pow(1.0 - t, 2.0))
			for part: Node3D in [_hand_l, _hand_r]:
				targets[part] = Vector3(0, -0.1, -0.15)
			targets[_foot_l] = Vector3(0, 0.25, -0.1)
			targets[_foot_r] = Vector3(0, 0.25, -0.1)
			fast = true
		"dead":
			roll = PI * 0.5 * minf(1.0, t * 3.0)
			fast = true
		"gather_ore", "gather_wood":
			# raise the tool behind the head, then strike down, again and again
			var p := fmod(_time, 0.8) / 0.8
			var a := lerpf(-1.5, 0.75, sin(p / 0.62 * PI * 0.5)) if p < 0.62 else lerpf(0.75, -1.75, minf(1.0, (p - 0.62) / 0.12))
			var swing := Basis(Vector3.RIGHT, a)
			if action == "gather_wood":
				swing = Basis(Vector3.FORWARD, 0.7) * swing
			targets[_hand_r] = Vector3(-0.15, 0.12, -0.1) + swing * Vector3(0, 0.3, 0)
			hand_r = swing
			targets[_hand_l] = (targets[_hand_r] as Vector3) + _base[_hand_r] - _base[_hand_l] + swing * Vector3(0, -0.14, 0)
			lean = -0.18 if action == "gather_ore" else -0.08
			fast = true
		"gather_herb":
			var pick := sin(_time * 6.0) * 0.05
			targets[_body] = Vector3(0, -0.16, 0)
			targets[_head] = Vector3(0, -0.18, -0.04)
			targets[_hand_l] = Vector3(0.1, -0.28 + pick, -0.32)
			targets[_hand_r] = Vector3(-0.1, -0.28 - pick, -0.32)
			targets[_foot_l] = Vector3(0, 0.04, 0.05)
			targets[_foot_r] = Vector3(0, 0.04, -0.08)
			lean = -0.35
	var stanced := action == "" and not swimming and tool.is_empty() and weapon_style != "fist"
	if stanced:
		var st := _stance(sin(_phase) * 0.06 * k, (targets[_body] as Vector3).y)
		targets[_hand_r] = st.r
		hand_r = st.hand_r
		if st.has("l"):
			targets[_hand_l] = st.l
			hand_l = st.hand_l
	if shield and action == "block":
		targets[_hand_l] = Vector3(0.3, 0.14, -0.34)
		targets[_hand_r] = Vector3(-0.05, 0.0, 0.05)
		hand_r = Basis(Vector3.RIGHT, SWORD_REST)
	if two_handed and not stanced and action != "dodge" and action != "dead" and not action.begins_with("gather"):
		# both hands on the grip
		var grip: Vector3 = _base[_hand_r] + (targets.get(_hand_r, Vector3.ZERO) as Vector3)
		targets[_hand_l] = grip + hand_r * Vector3(0, -0.24, 0) - (_base[_hand_l] as Vector3)
	if not action.begins_with("light") and action != "heavy":
		_swinging_r = false
		_swinging_l = false
		_blow = 0.0
		_whoosh_move = ""
	var w := 1.0 - exp(-SMOOTH * delta)
	var wf := 1.0 - exp(-SMOOTH * (5.0 if snap else 3.0) * delta) if fast else w
	for part: Node3D in targets:
		var weight := wf if part == _hand_r or part == _hand_l else w
		part.position = part.position.lerp(_base[part] + targets[part], weight)
	_hand_r.basis = _hand_r.basis.orthonormalized().slerp(hand_r, wf)
	_hand_l.basis = _hand_l.basis.orthonormalized().slerp(hand_l, w)
	if action != "dodge" and action != "dead" and tool.is_empty():
		var heads := weapon_style == "axe" or weapon_style == "hammer"
		# two weapons lowered at rest: a head needs less room than in a swing (it slants down like a blade)
		var head_room := 0.1 if stanced and dual else 0.15
		_keep_above_ground(_hand_r, _reach_r, TIP_CLEARANCE + (head_room if heads else 0.0))
		_keep_above_ground(_hand_l, _reach_l if dual else 0.0, TIP_CLEARANCE + (head_room if _off_style != "blade" else 0.0))
	_body.rotation.x = lerp_angle(_body.rotation.x, lean, w)
	# kept within -PI..PI: after a full spin the body stops at "one turn", which is the same as facing forward
	_body.rotation.y = wrapf(lerp_angle(_body.rotation.y, twist, wf), -PI, PI)
	_head.rotation.x = _body.rotation.x * 0.5
	# the head turns half as far as a small twist, but goes all the way round with a spin
	_head.rotation.y = _body.rotation.y - 0.5 * sin(_body.rotation.y)
	# rolling and falling turn the whole character around a point at its middle
	if action == "dodge" or action == "dead":
		rotation.x = roll
	else:
		rotation.x = lerp_angle(rotation.x, 0.0, wf)
	var pivot := Vector3(0, ROLL_PIVOT, 0)
	var turned := Basis(Vector3.RIGHT, rotation.x) * pivot
	position.x = 0.0
	position.z = 0.0
	position += Basis(Vector3.UP, rotation.y) * (pivot - turned) * scale.x
	_update_trails()


## How the weapons are held at rest (standing and walking), per kind (like a fighter ready for a fight):
## a one-handed sword or axe raised upright before the chest, a hammer on the shoulder, a shield before the
## body, two weapons low with the blades out to the sides, a great sword upright in both hands, a great axe
## across the body with its head over the shoulder, a great hammer low with its head near the ground.
## sway: walking back and forth; lift: the body's bob. Returns {r, hand_r} and for a busy other hand {l, hand_l}
## (offsets from the hands' rests and turns).
func _stance(sway: float, lift: float) -> Dictionary:
	var up := Vector3(0, lift, 0)
	var result := {}
	var r := Vector3.ZERO
	var dir := Vector3.UP
	var edge := Vector3.FORWARD
	var grip := 0.0  # two hands: where the other hand holds, along the handle from this one
	match [weapon_style, two_handed]:
		["blade", false], ["axe", false]:
			r = Vector3(0.0, 0.14, -0.26)
			dir = Vector3(0.3, 1.0, -0.2)
		["hammer", false]:
			r = Vector3(-0.08, 0.1, -0.2)
			dir = Vector3(0.35, 0.75, 0.55)
			edge = Vector3(0.0, 1.0, -0.6)
		["blade", true]:
			r = Vector3(-0.3, 0.06, -0.34)
			dir = Vector3(0.1, 1.0, -0.5)
			grip = -0.24
		["axe", true]:
			r = Vector3(-0.12, -0.06, -0.28)
			dir = Vector3(-0.7, 0.7, -0.2)
			edge = Vector3(-1.0, 0.2, -0.6)
			grip = 0.4
		["hammer", true]:
			r = Vector3(-0.1, -0.04, -0.36)
			dir = Vector3(0.75, -0.25, -0.6)
			edge = Vector3(0.0, -1.0, 0.0)
			grip = -0.24
	if dual:
		# hands a little up, wrists bent: the blades slant down towards the ground, out and forward
		r = Vector3(0.0, 0.12, -0.12)
		dir = Vector3(0.75, -0.5, -0.45)
	if weapon_style == "blade" or dual:
		edge = _edge_of(weapon_style, dir)
	r += up + Vector3(0, 0, -sway)
	result.r = r
	result.hand_r = _aim(dir, edge)
	if grip != 0.0:
		var hand: Vector3 = _base[_hand_r] + r + (result.hand_r as Basis).y * grip
		result.l = hand - (_base[_hand_l] as Vector3)
		result.hand_l = Basis.IDENTITY
	elif dual:
		result.l = Vector3(-r.x, r.y, r.z + 2.0 * sway)
		var m := Basis.from_scale(Vector3(-1, 1, 1))
		result.hand_l = m * _aim(dir, _edge_of(_off_style, dir)) * m
	elif shield:
		# the shield before the left half of the body, turned a little outwards
		result.l = Vector3(0.24, 0.1, -0.32) + up + Vector3(0, 0, sway * 0.5)
		result.hand_l = Basis(Vector3.UP, 0.3)
	return result


## Where a weapon held along dir shows its edge at rest: a blade its edge (not its flat) to the front and the
## ground; a lowered axe or hammer its head down.
static func _edge_of(style: String, dir: Vector3) -> Vector3:
	return dir.cross(Vector3.UP) if style == "blade" or dir.y >= 0.0 else Vector3.DOWN


## A hand turn that points the held weapon along dir, with its edge (or head's face, the weapon's -z) towards
## edge as far as it can.
static func _aim(dir: Vector3, edge: Vector3) -> Basis:
	var y := dir.normalized()
	var z := -(edge - y * y.dot(edge))
	z = z.normalized() if z.length() > 0.001 else Vector3.BACK
	return Basis(y.cross(z), y, z)


## Tilts a held weapon up just enough that its tip stays above the ground under the feet (y = 0 here):
## the weapon keeps pointing the same way around, only its downward slope is limited.
func _keep_above_ground(hand: Node3D, reach: float, clearance: float) -> void:
	if reach <= 0.0:
		return
	var d := hand.basis.y.normalized()
	if hand.position.y + d.y * reach >= clearance:
		return
	# at most level: a hand already low lays the weapon flat instead of pointing it up
	var m := clampf((clearance - hand.position.y) / reach, -1.0, 0.0)
	var flat := Vector3(d.x, 0.0, d.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector3(0, 0, -1)
	var want := flat * sqrt(1.0 - m * m) + Vector3(0, m, 0)
	var axis := d.cross(want)
	if axis.length() < 0.0001:
		return
	hand.basis = Basis(axis.normalized(), d.angle_to(want)) * hand.basis


## Feeds the trails with where the blades are while they swing.
func _update_trails() -> void:
	if _trail_r == null:
		return
	for side in 2:
		var trail := _trail_r if side == 0 else _trail_l
		var hand := _hand_r if side == 0 else _hand_l
		var reach := _reach_r if side == 0 else _reach_l
		var on := (_swinging_r if side == 0 else _swinging_l) and reach > 0.0 and tool.is_empty()
		if on:
			var xf := hand.global_transform
			trail.record(xf * Vector3(0, reach * 0.3, 0), xf * Vector3(0, reach, 0), _blow)
		else:
			trail.stop()


## A swing pose at a moment t (0..1) of the move, for the current weapon style. Returns
## {targets: part -> offset, hand_r, hand_l: Basis, twist, lean}.
## The rhythm gives the blow its weight: the weapon is drawn back (the body coils first), hangs for a moment,
## then speeds up all the way to the target, which it reaches exactly when the hit lands (impact); it carries on
## a little past it (or bounces back off the ground after a slam) and settles. The body dips and leans into
## the blow at the impact, heavier weapons more.
func _attack_pose(move: String, t: float) -> Dictionary:
	if move != _whoosh_move or t < _whoosh_t:
		# a new move: pick its variant, the whoosh is still to come
		_whoosh_move = move
		_whooshed = false
		_pick_variant(move)
	_whoosh_t = t
	var sw := _swing_of(move)
	var heavy := move == "heavy"
	var weight := (1.6 if heavy else 1.0) * (1.3 if two_handed or weapon_style == "hammer" else 1.0)
	var result := {"targets": {}, "hand_r": Basis(Vector3.RIGHT, SWORD_REST), "hand_l": Basis.IDENTITY,
		"twist": 0.0, "lean": float(sw.get("lean", -0.12))}
	var impact := PlayerCombat.impact_of(move)
	# the swing itself is short; heavy weapons take a little longer to get going
	var swing_start := maxf(0.06, impact - (0.1 if heavy else 0.15) * (1.25 if weight > 1.2 and not heavy else 1.0))
	var coil := 0.0  # 0..1 into the wind-up (a little more while hanging at the top)
	var e := 0.0  # 0..1 from the wind-up to the target
	var o := 0.0  # follow-through after the impact: 0 at the impact, up to 1, settling back a bit
	var reach := 0.75 - 0.15 * minf(1.0, weight - 1.0)  # part of the wind-up spent drawing back; the rest hangs
	if t < swing_start:
		var k := t / swing_start
		coil = sin(minf(1.0, k / reach) * PI * 0.5) + 0.06 * maxf(0.0, (k - reach) / (1.0 - reach))
	else:
		coil = 1.06
		var u := clampf((t - swing_start) / (impact - swing_start), 0.0, 1.0)
		e = u * u  # speeding up: fastest when it lands
		if t > impact:
			var f := (t - impact) / (1.0 - impact)
			o = sin(minf(1.0, f / 0.3) * PI * 0.5) - 0.4 * smoothstep(0.3, 1.0, f)
	var after := o > 0.0 or t > impact
	var left: bool = sw.get("left", false)
	var both: bool = sw.get("both", false)
	var swinging := t >= swing_start and t < impact + (1.0 - impact) * 0.3
	_swinging_r = swinging and (not left or both)
	_swinging_l = swinging and (left or both)
	# the blow: the body dips and leans in around the impact
	var blow := smoothstep(swing_start + (impact - swing_start) * 0.4, impact, t) * (1.0 - smoothstep(impact, impact + (1.0 - impact) * 0.7, t))
	_blow = blow
	# the whoosh starts while the weapon hangs, so it is loudest when the blow lands
	if not _whooshed and t >= swing_start * 0.75:
		_whooshed = true
		var weighty := heavy or two_handed or weapon_style == "hammer"
		Sfx.play(self, "swish_heavy" if weighty else "swish_light", null,
			(-3.0 if weighty else -5.0) - (3.0 if weapon_style == "fist" else 0.0), 0.08)
	var spin: float = sw.get("spin", 0.0)
	# a spin is mostly done at the impact and finishes during the follow-through
	var spin_e := e * 0.8 + (0.2 * smoothstep(0.0, 0.5, (t - impact) / (1.0 - impact)) if after else 0.0)
	var spin_a := TAU * spin * spin_e
	var hop: float = sw.get("hop", 0.0)
	# a jump that lands with the blow
	var up := hop * sin(clampf((t - swing_start * 0.5) / (impact - swing_start * 0.5), 0.0, 1.0) * PI) if hop > 0.0 else 0.0
	var dip := -0.05 * weight * blow
	var hands := {}
	if sw.get("thrust", false):
		# a straight stab: pull back, then drive forward and a bit past
		var back := Vector3(0.0, 0.05, 0.25)
		var out := Vector3(-0.05, 0.08, -0.72)
		var pos := back * coil if t < swing_start else back.lerp(out, e) + Vector3(0, 0, -0.08) * o
		var aim := Basis(Vector3.RIGHT, -PI * 0.5)
		hands[0] = [CHEST_R + pos, aim]
		if both:
			hands[1] = [CHEST_L + Vector3(-pos.x, pos.y, pos.z), aim]
		result.twist = 0.25 * coil if t < swing_start else lerpf(0.25, -0.2, sqrt(e))
	else:
		var plane := Basis.from_euler(sw.get("plane", Vector3.ZERO))
		var from: float = sw.get("from", -1.3)
		var to: float = sw.get("to", 1.3)
		var rest: float = sw.get("rest", 0.0)
		var dir := signf(to - from)
		var over: float = sw.get("over", 0.35)
		var a := lerpf(rest, from, coil) if t < swing_start else lerpf(from, to, e) + over * dir * o
		var r: float = sw.get("radius", 0.42)
		var turn := plane * Basis(Vector3.UP, a)
		var grip := turn * Basis(Vector3.RIGHT, -PI * 0.5)
		var style := _off_style if sw.get("left", false) and not sw.get("both", false) else weapon_style
		if style == "axe" or style == "hammer":
			# the axe blade and the hammer face (the weapon's -z) lead the swing
			grip = turn * Basis(Vector3(0, -dir, 0), Vector3(0, 0, -1), Vector3(dir, 0, 0))
		var at: Vector3 = sw.get("at", Vector3.ZERO)
		hands[0] = [CHEST_R + at + turn * Vector3(0, 0, -r), grip]
		if both:
			# the other hand mirrors the swing (crossing blades)
			var m := Basis.from_scale(Vector3(-1, 1, 1))
			var turn_l := m * turn * m
			hands[1] = [CHEST_L + Vector3(-at.x, at.y, at.z) + turn_l * Vector3(0, 0, -r), m * grip * m]
		# the body leads: it coils further back and turns through faster than the arms
		var body_a := lerpf(rest, from * 1.15, coil) if t < swing_start else lerpf(from * 1.15, to, sqrt(e)) + over * dir * o * 0.5
		result.twist = body_a * float(sw.get("twist", 0.25))
	if left and not both:
		# a left-hand swing: mirror the right-hand pose
		var m := Basis.from_scale(Vector3(-1, 1, 1))
		var p: Vector3 = hands[0][0]
		var b: Basis = hands[0][1]
		hands = {1: [Vector3(-p.x, p.y, p.z), m * b * m]}
		result.twist = -float(result.twist)
	var spin_b := Basis(Vector3.UP, spin_a)
	var t_parts: Dictionary = result.targets
	var lift := Vector3(0, up + dip, 0)
	if hands.has(0):
		t_parts[_hand_r] = _spun(hands[0][0], _base[_hand_r], spin_b) + lift
		result.hand_r = spin_b * (hands[0][1] as Basis)
	else:
		# the resting weapon points forward and out, away from the head
		t_parts[_hand_r] = _spun(Vector3(-0.12, 0.0, -0.05), _base[_hand_r], spin_b) + lift
		result.hand_r = spin_b * Basis(Vector3.BACK, 0.4) * Basis(Vector3.RIGHT, -0.9)
	if hands.has(1):
		t_parts[_hand_l] = _spun(hands[1][0], _base[_hand_l], spin_b) + lift
		result.hand_l = spin_b * (hands[1][1] as Basis)
	else:
		t_parts[_hand_l] = _spun(Vector3(0.14, 0.0, -0.12), _base[_hand_l], spin_b) + lift
		result.hand_l = spin_b * (Basis(Vector3.BACK, -0.4) * Basis(Vector3.RIGHT, -0.9) if dual else Basis.IDENTITY)
	for part: Node3D in [_body, _head]:
		t_parts[part] = lift
	for part: Node3D in [_foot_l, _foot_r]:
		t_parts[part] = Vector3(0, up, 0)
	# the feet step into the swing: the front foot lands with the blow
	var step := float(sw.get("step", 0.12)) * smoothstep(swing_start * 0.7, impact, t)
	t_parts[_foot_l] = (t_parts[_foot_l] as Vector3) + Vector3(0, 0, -step)
	t_parts[_foot_r] = (t_parts[_foot_r] as Vector3) + Vector3(0, 0, step * 0.6)
	if spin != 0.0:
		result.twist = spin_a
	if hop > 0.0:
		t_parts[_foot_l] = (t_parts[_foot_l] as Vector3) + Vector3(0, 0.12 * up / hop, 0)
		t_parts[_foot_r] = (t_parts[_foot_r] as Vector3) + Vector3(0, 0.12 * up / hop, 0)
	# leaning back while drawing the weapon, then into the blow
	result.lean = float(result.lean) + 0.1 * minf(coil, 1.0) * (1.0 - e) - 0.16 * weight * blow
	return result


## True when the move hits the ground from above (it bounces back off it).
func slams(move: String) -> bool:
	if not (move.begins_with("light") or move == "heavy"):
		return false
	return float(_swing_of(move).get("over", 0.35)) < 0.0


## A hand position (offset from its rest) turned with the body around the character's middle.
static func _spun(offset: Vector3, base: Vector3, spin: Basis) -> Vector3:
	var at := base + offset
	return spin * Vector3(at.x, at.y, at.z) - base


## How a move swings for the current weapon (the variant picked for it): plane (euler of the swing circle),
## from/to angles, radius, at (shift of the circle's centre), twist, lean, step; over (how far past the target
## it carries on, in radians; below 0 = bounces back, for slams); thrust (a stab), spin (turns of the body),
## hop (a jump), left (the other hand), both (both hands mirrored).
## The timing comes from the move itself (PlayerCombat.impact_of).
func _swing_of(move: String) -> Dictionary:
	var variants := _variants_of(move)
	var sw: Dictionary = variants[_variant % variants.size()]
	if _reversed:
		sw = sw.duplicate()
		sw.from = sw.to
		sw.to = variants[_variant % variants.size()].from
	return sw


## Picks the variant of a new move at random, but never one whose weapon travels the same way as the last
## move's did; when every variant would, a cut is played backwards instead (slams and spins may repeat).
func _pick_variant(move: String) -> void:
	_reversed = false
	if variant_override >= 0:
		_variant = variant_override
		return
	var variants := _variants_of(move)
	var fresh: Array[int] = []
	for i in variants.size():
		if _direction_of(variants[i]).dot(_last_dir) < SAME_WAY:
			fresh.append(i)
	if not fresh.is_empty():
		_variant = fresh[randi() % fresh.size()]
	else:
		# every variant goes the same way as the last blow: play a cut backwards (stabs, spins and slams can't be)
		var cuts: Array[int] = []
		for i in variants.size():
			if _reversible(variants[i]):
				cuts.append(i)
		_variant = cuts[randi() % cuts.size()] if not cuts.is_empty() else randi() % variants.size()
		_reversed = _reversible(variants[_variant])
	_last_dir = _direction_of(_swing_of(move))


static func _reversible(sw: Dictionary) -> bool:
	return not sw.get("thrust", false) and sw.get("spin", 0.0) == 0.0 and float(sw.get("over", 0.35)) >= 0.0


## Which way a swing moves the weapon: from where its hand starts to where it lands (character space),
## normalised. Stabs count by the hand that stabs; spins are their own kind.
func _direction_of(sw: Dictionary) -> Vector3:
	var left: bool = sw.get("left", false) and not sw.get("both", false)
	if sw.get("spin", 0.0) != 0.0:
		return Vector3.UP
	if sw.get("thrust", false):
		return Vector3(0.7 if left else -0.7, 0, -0.7)
	var plane := Basis.from_euler(sw.get("plane", Vector3.ZERO))
	var r: float = sw.get("radius", 0.42)
	var start := plane * Basis(Vector3.UP, float(sw.get("from", -1.3))) * Vector3(0, 0, -r)
	var end := plane * Basis(Vector3.UP, float(sw.get("to", 1.3))) * Vector3(0, 0, -r)
	var d := (end - start).normalized()
	return Vector3(-d.x, d.y, d.z) if left else d


## The ways a move can swing for the current weapon. Each weapon has its own combo: blades cut quickly
## from side to side, axes chop along steep diagonals, hammers sweep wide and flat or smash from above.
func _variants_of(move: String) -> Array[Dictionary]:
	var big := two_handed
	var r := 0.58 if big else 0.52
	if weapon_style == "fist":
		match move:
			"light1": return [{"thrust": true, "step": 0.1}]
			"light2": return [{"thrust": true, "left": true, "step": 0.1}]
			"light3": return [
				{"plane": Vector3(0, 0, OVERHEAD), "from": 1.2, "to": -1.4, "radius": 0.42, "lean": 0.1, "hop": 0.12},
				_cut("flat_out_in", 0.15, 0.42, {"lean": 0.1, "twist": 0.5})]
			_: return [{"plane": Vector3(0, 0, OVERHEAD), "from": -2.3, "to": 1.0, "over": -0.18,
				"both": true, "radius": 0.48, "lean": -0.3, "hop": 0.3}]
	if dual:
		match move:
			"light1": return [_cut("down_out_in", SLANT, r), _cut("flat_out_in", 0.15, r)]
			"light2": return [_cut("down_out_in", SLANT, r, {"left": true}), _cut("flat_out_in", 0.15, r, {"left": true})]
			"light3": return [
				_cut("down_out_in", 0.95, r, {"both": true, "lean": -0.25, "step": 0.2}),
				_cut("flat_out_in", 0.2, r, {"both": true, "lean": -0.2, "step": 0.2})]
			_: return [{"plane": Vector3(0, 0, 0.25), "from": -1.9, "to": -1.2,
				"both": true, "spin": 1.0, "radius": 0.55, "lean": -0.05}]
	var slam := {"plane": Vector3(0, 0, OVERHEAD), "from": -2.3, "to": 1.0, "over": -0.18, "radius": r,
		"lean": -0.32, "step": 0.2, "twist": 0.0}
	match weapon_style:
		"axe":
			match move:
				"light1": return [_cut("down_out_in", 0.7, r), _cut("down_out_in", 0.55, r, {"lean": -0.2})]
				"light2": return [_cut("down_in_out", 0.65, r), _cut("flat_in_out", 0.2, r)]
				"light3": return [slam, _cut("down_in_out", 1.0, r, {"lean": -0.3, "step": 0.2})]
				_: return [{"plane": Vector3(0, 0, OVERHEAD - 0.1), "from": -2.4, "to": 1.05, "over": -0.18, "radius": r + 0.04,
					"lean": -0.35, "hop": 0.45, "twist": 0.0, "step": 0.25}]
		"hammer":
			match move:
				"light1": return [_cut("flat_out_in", 0.1, r, {"twist": 0.35}), _cut("flat_out_in", 0.3, r, {"twist": 0.35})]
				"light2": return [_cut("flat_in_out", 0.15, r, {"twist": 0.35}),
					_cut("up_in_out", 0.5, r, {"twist": 0.3})]
				"light3": return [slam, _cut("down_out_in", 0.8, r, {"lean": -0.3, "step": 0.2})]
				_: return [{"plane": Vector3(0, 0, OVERHEAD - 0.1), "from": -2.4, "to": 1.0, "over": -0.18, "radius": r + 0.04,
					"lean": -0.4, "hop": 0.6, "twist": 0.0, "step": 0.25}]
	# blades
	match move:
		"light1": return [_cut("down_out_in", SLANT, r), _cut("flat_out_in", 0.15, r)]
		"light2": return [_cut("down_in_out", SLANT, r), _cut("up_in_out", 0.4, r)]
		"light3":
			if big:
				return [slam, _cut("down_out_in", 1.0, r, {"lean": -0.3, "step": 0.2})]
			return [{"thrust": true, "lean": -0.28, "step": 0.28},
				_cut("down_out_in", 1.0, r, {"lean": -0.25, "step": 0.22})]
	return [{"plane": Vector3(0, 0, 0.2), "from": -1.9, "to": -1.2, "radius": r + 0.05,
		"spin": 1.0, "lean": -0.08, "step": 0.15}]


## A cut along a tilted circle. kind: down_out_in (from high on the weapon's side down across the body),
## down_in_out (from high across the body down and out), up_in_out (rising back), flat_out_in, flat_in_out
## (sweeps); slant: tilt from flat (radians); extra: more swing settings.
static func _cut(kind: String, slant: float, radius: float, extra := {}) -> Dictionary:
	var sw := {"radius": radius}
	match kind:
		"down_out_in", "flat_out_in":
			sw.merge({"plane": Vector3(0, 0, -slant), "from": 1.45, "to": -1.3})
		"up_in_out":
			sw.merge({"plane": Vector3(0, 0, -slant), "from": -1.5, "to": 1.4})
		"down_in_out", "flat_in_out":
			# starts across the body, in front of the face: the circle sits a bit further forward
			sw.merge({"plane": Vector3(0, 0, slant), "from": -1.45, "to": 1.3, "at": Vector3(0, 0, -0.18)})
	sw.merge(extra, true)
	return sw
