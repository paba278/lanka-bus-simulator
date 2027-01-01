extends SceneTree
## Prepares the people for fast drawing: godot --headless --path . --script res://tools/bake.gd
## Each character becomes one surface on 23 bones (fingers and face are folded into hand and head in a relaxed pose),
## seated and standing copies become plain meshes, and the animations are collected in two libraries.

const KEEP := ["Bip01", "Pelvis", "Spine", "Spine1", "Spine2", "Neck", "Head", "L Clavicle", "L UpperArm", "L Forearm", "L Hand", "R Clavicle", "R UpperArm", "R Forearm", "R Hand",
	"L Thigh", "L Calf", "L Foot", "L Toe0", "R Thigh", "R Calf", "R Foot", "R Toe0"]
const ANIMS := {"idle_neutral_01": "idle", "idle_neutral_03": "idle2", "walk_neutral": "walk", "sit_chair_breathe_01": "sit", "gestic_talk_neutral_01": "talk", "wave_01": "wave",
	"run_neutral": "run", "run_fast_01": "sprint", "cell_phone_talk_01": "phone", "gestic_talk_angry_01": "angry", "gestic_listen_sad_01": "sad", "gestic_listen_neutral_01": "listen",
	"gestic_talk_sad_01": "sorry", "crouch_gestic": "kneel", "walk_injured": "limp", "sit_stand_up_chair_01": "rise"}
const MOVING := ["walk", "run", "sprint", "limp"]
const STILLS := {"sit": ["Male_Adult_08", "Female_Adult_02", "Male_Adult_14", "Female_Adult_05", "Business_Male_06", "Male_Adult_02", "Male_Adult_06", "Male_Adult_10", "Police_Male_01"],
	"idle": ["Male_Adult_14", "Female_Adult_05", "Business_Male_06"], "idle2": ["Male_Adult_20"]}
const FLIP := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3.ZERO)
const OUT := "res://assets/baked/"

var libs := {}
var relax := {}

func full(n: String) -> String: return n if n == "Bip01" else "Bip01 " + n

func _init() -> void:
	for female in [false, true]: libs[female] = library(female)
	for f in DirAccess.get_files_at("res://assets/people"):
		if f.ends_with(".fbx"): character(f.get_basename())
	quit()

func clip(file: String) -> Array:
	var src: Node = load("res://assets/anim/%s.fbx" % file).instantiate()
	var ap: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
	return [src, src.find_children("*", "Skeleton3D", true, false)[0], ap.get_animation(ap.get_animation_list()[0])]

func library(female: bool) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	for f in ANIMS:
		var file := "m_" + (f as String)
		if female and ResourceLoader.exists("res://assets/anim/f_%s.fbx" % f): file = "f_" + f
		if not ResourceLoader.exists("res://assets/anim/%s.fbx" % file): file = "f_" + f
		var c := clip(file)
		var sk: Skeleton3D = c[1]
		var from: Animation = c[2]
		var a := Animation.new()
		a.length = from.length
		a.loop_mode = Animation.LOOP_NONE if ANIMS[f] == "rise" else Animation.LOOP_LINEAR
		var seen := {}
		for t in from.get_track_count():
			var bone := str(from.track_get_path(t)).get_slice(":", 1)
			if ANIMS[f] == "idle" and from.track_get_type(t) == Animation.TYPE_ROTATION_3D and not female: relax[bone] = from.track_get_key_value(t, 0)
			if not bone.trim_prefix("Bip01 ") in KEEP: continue
			if from.track_get_type(t) == Animation.TYPE_POSITION_3D:
				if bone != "Bip01": continue
			elif from.track_get_type(t) != Animation.TYPE_ROTATION_3D: continue
			from.copy_track(t, a)
			var n := a.get_track_count() - 1
			if from.track_get_type(t) == Animation.TYPE_ROTATION_3D: seen[bone] = true
			elif ANIMS[f] in MOVING:
				# Steps on the spot; the game moves the person at this speed.
				var last: Vector3 = a.track_get_key_value(n, a.track_get_key_count(n) - 1)
				var first: Vector3 = a.track_get_key_value(n, 0)
				var span := a.track_get_key_time(n, a.track_get_key_count(n) - 1)
				a.set_meta("speed", absf(last.z - first.z) / span)
				for k in a.track_get_key_count(n):
					var p: Vector3 = a.track_get_key_value(n, k)
					a.track_set_key_value(n, k, Vector3(p.x, p.y, p.z - lerpf(first.z, last.z, a.track_get_key_time(n, k) / span)))
		for b in KEEP:
			var bn := full(b)
			if seen.has(bn): continue
			var n := a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(n, "Skeleton3D:" + bn)
			a.rotation_track_insert_key(n, 0.0, sk.get_bone_rest(sk.find_bone(bn)).basis.get_rotation_quaternion())
		a.optimize(0.02, 0.02, 3)
		print("  ", file, " as ", ANIMS[f], ": %.1f s" % a.length, "" if not a.has_meta("speed") else ", %.2f m/s" % a.get_meta("speed"))
		lib.add_animation(ANIMS[f], a)
		c[0].free()
	ResourceSaver.save(lib, OUT + ("anim_f.res" if female else "anim_m.res"), ResourceSaver.FLAG_COMPRESS)
	return lib

func character(who: String) -> void:
	var src: Node = load("res://assets/people/%s.fbx" % who).instantiate()
	var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	var sk: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	var n := sk.get_bone_count()
	# Global transforms with the kept bones at rest and the others relaxed.
	var rest := []
	var bent := []
	var owner_of := []
	for i in n:
		var p := sk.get_bone_parent(i)
		var r := sk.get_bone_rest(i)
		var kept: bool = sk.get_bone_name(i).trim_prefix("Bip01 ") in KEEP
		var l := r
		if not kept and relax.has(sk.get_bone_name(i)) and sk.get_bone_name(i).contains("Finger"): l = Transform3D(Basis(relax[sk.get_bone_name(i)]).scaled(r.basis.get_scale()), r.origin)
		rest.append(r if p < 0 else rest[p] * r)
		bent.append(l if p < 0 else bent[p] * l)
		owner_of.append(KEEP.find(sk.get_bone_name(i).trim_prefix("Bip01 ")) if kept else owner_of[p])
	var skin := mi.skin
	var bind_bone := []
	var move := []
	var worst := 0.0
	for i in skin.get_bind_count():
		var bi := skin.get_bind_bone(i)
		if bi < 0: bi = sk.find_bone(skin.get_bind_name(i))
		bind_bone.append(bi)
		move.append(bent[bi] * skin.get_bind_pose(i))
		if sk.get_bone_name(bi).trim_prefix("Bip01 ") in KEEP: worst = maxf(worst, ((rest[bi] * skin.get_bind_pose(i)).origin).length())
	var V := PackedVector3Array(); var N := PackedVector3Array(); var T := PackedFloat32Array(); var U := PackedVector2Array(); var I := PackedInt32Array()
	var B := PackedInt32Array(); var W := PackedFloat32Array(); var X := PackedInt32Array()
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s)
		var name := m.resource_name if m else ""
		if not Atlas.PEOPLE.has(name):
			print("  left out ", who, " ", name)
			continue
		var cell: Array = Atlas.PEOPLE[name]
		var a := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var tt: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var per := bo.size() / v.size()
		var base := V.size()
		for i in v.size():
			var p := Vector3.ZERO; var q := Vector3.ZERO; var t := Vector3.ZERO
			var t0 := Vector3(tt[i * 4], tt[i * 4 + 1], tt[i * 4 + 2])
			var sum := {}
			for k in per:
				var ww := w[i * per + k]
				if ww <= 0.0: continue
				var x: Transform3D = move[bo[i * per + k]]
				p += x * v[i] * ww; q += x.basis * nn[i] * ww; t += x.basis * t0 * ww
				var o: int = owner_of[bind_bone[bo[i * per + k]]]
				sum[o] = sum.get(o, 0.0) + ww
			V.append(p); N.append(q.normalized()); t = t.normalized()
			T.append_array(PackedFloat32Array([t.x, t.y, t.z, tt[i * 4 + 3]]))
			U.append(Vector2(cell[1], cell[2]) + uv[i].clamp(Vector2.ZERO, Vector2.ONE) * Vector2(cell[3], cell[4]))
			var ids := sum.keys()
			ids.sort_custom(func(x, y) -> bool: return sum[x] > sum[y])
			var total := 0.0
			for k in mini(4, ids.size()): total += sum[ids[k]]
			var head := false
			for k in 4:
				B.append(ids[k] if k < ids.size() else 0)
				W.append(sum[ids[k]] / total if k < ids.size() else 0.0)
				if k < ids.size() and KEEP[ids[k]] == "Head" and sum[ids[k]] / total > 0.4: head = true
			X.append(int(cell[0]) | (255 << 8 if head else 0))
		for i in a[Mesh.ARRAY_INDEX]: I.append(base + i)
	var body := Node3D.new(); body.name = "Body"; body.rotation.y = PI
	var out := Skeleton3D.new(); out.name = "Skeleton3D"
	var sn := Skin.new()
	for k in KEEP.size():
		var i := sk.find_bone(full(KEEP[k]))
		out.add_bone(full(KEEP[k]))
		var p := sk.get_bone_parent(i)
		while p >= 0 and not sk.get_bone_name(p).trim_prefix("Bip01 ") in KEEP: p = sk.get_bone_parent(p)
		if p >= 0: out.set_bone_parent(k, KEEP.find(sk.get_bone_name(p).trim_prefix("Bip01 ")))
		out.set_bone_rest(k, rest[i] if p < 0 else (rest[p] as Transform3D).affine_inverse() * rest[i])
		sn.add_bind(k, (rest[i] as Transform3D).affine_inverse())
	out.reset_bone_poses()
	var arr := surface(V, N, T, U, I, X)
	arr[Mesh.ARRAY_BONES] = B; arr[Mesh.ARRAY_WEIGHTS] = W
	var me := MeshInstance3D.new(); me.name = "M"
	me.mesh = lods(arr, 0.12)
	me.skin = sn
	body.add_child(out); out.add_child(me)
	me.skeleton = NodePath("..")
	var ap := AnimationPlayer.new(); ap.name = "AP"
	body.add_child(ap)
	for c in [out, me, ap]: c.owner = body
	var ps := PackedScene.new()
	ps.pack(body)
	ResourceSaver.save(ps, OUT + who + ".scn", ResourceSaver.FLAG_COMPRESS)
	# Still copies.
	var lib: AnimationLibrary = libs[who.contains("Female")]
	var note := ""
	for pose in STILLS:
		if not who in STILLS[pose]: continue
		var a: Animation = lib.get_animation(pose)
		for t in a.get_track_count():
			var b := out.find_bone(str(a.track_get_path(t)).get_slice(":", 1))
			if a.track_get_type(t) == Animation.TYPE_ROTATION_3D: out.set_bone_pose_rotation(b, a.rotation_track_interpolate(t, 1.0))
			else: out.set_bone_pose_position(b, a.position_track_interpolate(t, 1.0))
		var g := []
		for k in KEEP.size():
			var l := out.get_bone_pose(k)
			g.append(l if out.get_bone_parent(k) < 0 else g[out.get_bone_parent(k)] * l)
		var x := []
		for k in KEEP.size(): x.append(FLIP * g[k] * sn.get_bind_pose(k))
		var v2 := V.duplicate(); var n2 := N.duplicate(); var t2 := T.duplicate()
		for i in V.size():
			var p := Vector3.ZERO; var q := Vector3.ZERO; var t := Vector3.ZERO
			for k in 4:
				var ww := W[i * 4 + k]
				if ww <= 0.0: continue
				var xx: Transform3D = x[B[i * 4 + k]]
				p += xx * V[i] * ww; q += xx.basis * N[i] * ww; t += xx.basis * Vector3(T[i * 4], T[i * 4 + 1], T[i * 4 + 2]) * ww
			v2[i] = p; n2[i] = q.normalized(); t = t.normalized()
			t2[i * 4] = t.x; t2[i * 4 + 1] = t.y; t2[i * 4 + 2] = t.z
		ResourceSaver.save(lods(surface(v2, n2, t2, U, I, X), 0.3), OUT + "%s_%s.res" % [who, pose], ResourceSaver.FLAG_COMPRESS)
		var h: Transform3D = FLIP * g[KEEP.find("Head")]
		note += " %s head (%.2f, %.2f, %.2f)" % [pose, h.origin.x, h.origin.y, h.origin.z]
	print(who, ": ", V.size(), " points ", I.size() / 3, " triangles, bind error %.4f" % worst, note)
	body.free()
	src.free()

func surface(v, n, t, u, i, x) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TANGENT] = t; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_INDEX] = i; a[Mesh.ARRAY_CUSTOM0] = x.to_byte_array()
	return a

func lods(a: Array, least: float) -> ArrayMesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	im.generate_lods(60.0, 0.0, [])
	return im.get_mesh()
