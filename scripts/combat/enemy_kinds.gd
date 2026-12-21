class_name EnemyKinds
extends RefCounted
## Makes the right node for a kind of enemy (EnemyType.behaviour).


static func make(type: EnemyType) -> Enemy:
	match type.behaviour:
		"chief":
			return DynamiteChief.new()
		"burrow":
			return Burrower.new()
		"great_worm":
			return GreatWorm.new()
		"shield":
			return ShieldSkeleton.new()
		"ghoul":
			return Ghoul.new()
		"colossus":
			return BoneColossus.new()
	return Enemy.new()
