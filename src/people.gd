class_name People
## Realistic people (Microsoft Rocketbox), prepared by tools/bake.gd.

const MEN := ["Male_Adult_02", "Male_Adult_06", "Male_Adult_08", "Male_Adult_10", "Male_Adult_14", "Male_Adult_20", "Business_Male_06"]
const WOMEN := ["Female_Adult_02", "Female_Adult_05", "Female_Adult_06", "Female_Adult_09", "Female_Adult_15", "Business_Female_03"]
const RIDERS := ["Male_Adult_08", "Male_Adult_14", "Male_Adult_02", "Male_Adult_06", "Male_Adult_10"]
## The player's own driver, who appears nowhere else.
const DRIVER := "Male_Adult_15"
## Drivers to choose from: name, model, how hard they punch, pitch of the voice.
const DRIVERS := [["Sunil", "Male_Adult_15", 1.0, 1.0], ["Kamal", "Male_Adult_10", 1.25, 0.93], ["Nimal", "Business_Male_06", 0.9, 1.06], ["Kumari", "Female_Adult_15", 1.1, 1.0]]
const CONDUCTOR := "Male_Adult_20"
const TRAFFIC := "Police_Male_05"
const POLICE := "Police_Male_01"
## Middle of the head of a seated man.
const RIDER_HEAD := Vector3(0.01, 1.335, -0.01)

## Bones, in the order the baking tool writes them.
enum {ROOT, PELVIS, SPINE, SPINE1, SPINE2, NECK, HEAD, L_CLAVICLE, L_ARM, L_FOREARM, L_HAND, R_CLAVICLE, R_ARM, R_FOREARM, R_HAND,
	L_THIGH, L_CALF, L_FOOT, L_TOE, R_THIGH, R_CALF, R_FOOT, R_TOE}

static var _scenes := {}
static var _still := {}

static func library(female: bool) -> AnimationLibrary:
	return load("res://assets/baked/anim_%s.res" % ("f" if female else "m"))

## Node that faces -z like everything else in the game.
static func make(who: String) -> Node3D:
	if not _scenes.has(who):
		var s: PackedScene = load("res://assets/baked/%s.scn" % who)
		_scenes[who] = s
	var body: Node3D = _scenes[who].instantiate()
	var mi: MeshInstance3D = body.get_node("Skeleton3D/M")
	mi.material_override = Mats.shared("people")
	var ap: AnimationPlayer = body.get_node("AP")
	ap.add_animation_library("", library(who.contains("Female")))
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return body

static func random_name(r: RandomNumberGenerator) -> String:
	return MEN[r.randi() % MEN.size()] if r.randf() < 0.55 else WOMEN[r.randi() % WOMEN.size()]

## Someone frozen in a pose, as a plain mesh.
static func still(who: String, pose: String) -> Mesh:
	var key := who + "_" + pose
	if not _still.has(key):
		var m: ArrayMesh = load("res://assets/baked/%s.res" % key)
		m.surface_set_material(0, Mats.shared("people"))
		_still[key] = m
	return _still[key]
