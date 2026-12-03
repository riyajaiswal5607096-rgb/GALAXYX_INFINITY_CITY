class_name HeroArmorBuilder
extends RefCounted
## Builds modest, full-coverage 3D futuristic combat armor attached directly
## to Skeleton3D bones so all 4 heroes and all 20 unlockable suits display
## sculpted chest cuirass, protective collar, tactical waist armor & tassets,
## rounded pauldrons, gauntlets, thigh armor, knee guards, shin greaves, and
## Shadow X's sleek stealth cowl & cyber-visor with zero revealing areas.


static func attach_armor(hero: HeroCharacter, skel: Skeleton3D, hero_id: String) -> Node3D:
	if not hero or not skel:
		return null
	for ch in skel.get_children():
		if ch.has_meta("_hero_armor_attach"):
			ch.queue_free()

	var rig := Node3D.new()
	rig.name = "HeroArmorMeta"
	skel.add_child(rig)

	var mat_armor := _make_armor_mat(Color(0.14, 0.17, 0.24), 0.52, 0.40)
	var mat_trim := _make_armor_mat(Color(0.08, 0.10, 0.15), 0.22, 0.68)
	var mat_accent_solid := _make_armor_mat(Color(0.75, 0.85, 0.96), 0.45, 0.35)
	var mat_pri := _make_glow_mat(Color(0.0, 0.92, 1.0), 1.85)
	var mat_sec := _make_glow_mat(Color(1.0, 0.24, 0.65), 1.6)

	rig.set_meta("mat_armor", mat_armor)
	rig.set_meta("mat_trim", mat_trim)
	rig.set_meta("mat_accent_solid", mat_accent_solid)
	rig.set_meta("mat_pri", mat_pri)
	rig.set_meta("mat_sec", mat_sec)
	rig.set_meta("hero_id", hero_id)

	var b_hips := _bone_attach(skel, "Arm_Hips", "DEF-hips")
	var b_abd := _bone_attach(skel, "Arm_Abd", "DEF-spine.001")
	var b_chest := _bone_attach(skel, "Arm_Chest", "DEF-spine.002")
	var b_collar := _bone_attach(skel, "Arm_Collar", "DEF-spine.003")
	var b_head := _bone_attach(skel, "Arm_Head", "DEF-head")

	var b_ua_l := _bone_attach(skel, "Arm_UAL", "DEF-upper_arm.L")
	var b_ua_r := _bone_attach(skel, "Arm_UAR", "DEF-upper_arm.R")
	var b_fa_l := _bone_attach(skel, "Arm_FAL", "DEF-forearm.L")
	var b_fa_r := _bone_attach(skel, "Arm_FAR", "DEF-forearm.R")

	var b_th_l := _bone_attach(skel, "Arm_ThL", "DEF-thigh.L")
	var b_th_r := _bone_attach(skel, "Arm_ThR", "DEF-thigh.R")
	var b_sh_l := _bone_attach(skel, "Arm_ShL", "DEF-shin.L")
	var b_sh_r := _bone_attach(skel, "Arm_ShR", "DEF-shin.R")

	var slim: bool = (hero_id == "frost_guardian" or hero_id == "shadow_x")
	var chest_w: float = 0.275 if slim else 0.305
	var chest_d: float = 0.22 if slim else 0.248

	# 1. FULL-COVERAGE PELVIS / WAIST BELT & HIP TASSETS (Matte armor finish, small waist buckle)
	if b_hips:
		_add_cyl_scaled(b_hips, 0.145 if slim else 0.156, 0.068, Vector3(0.0, 0.032, 0.008), mat_trim, Vector3.ZERO, Vector3(1.06, 1.0, 0.78), 14)
		_add_box(b_hips, Vector3(0.062, 0.036, 0.024), Vector3(0.0, 0.034, 0.122), mat_pri)  # Sleek belt buckle
		# Modest front & back armored tactical skirt/pelvic plates (matte dark armor, non-glowing)
		_add_box(b_hips, Vector3(0.185, 0.135, 0.042), Vector3(0.0, -0.052, 0.104), mat_trim, Vector3(0.10, 0.0, 0.0))
		_add_box(b_hips, Vector3(0.13, 0.105, 0.025), Vector3(0.0, -0.050, 0.116), mat_armor, Vector3(0.10, 0.0, 0.0))
		_add_box(b_hips, Vector3(0.21, 0.13, 0.045), Vector3(0.0, -0.05, -0.098), mat_trim, Vector3(-0.08, 0.0, 0.0))
		# Left & Right armored hip tassets
		for s in [-1.0, 1.0]:
			_add_box(b_hips, Vector3(0.042, 0.155, 0.15), Vector3(s * (0.160 if slim else 0.172), -0.042, 0.005), mat_armor, Vector3(0.0, 0.0, s * -0.14))
			_add_box(b_hips, Vector3(0.014, 0.095, 0.055), Vector3(s * (0.180 if slim else 0.192), -0.042, 0.01), mat_accent_solid, Vector3(0.0, 0.0, s * -0.14))

	# 2. FULL ABDOMINAL ARMOR VEST (Covers midriff cleanly)
	if b_abd:
		_add_cyl_scaled(b_abd, chest_w * 0.45, 0.125, Vector3(0.0, 0.022, 0.006), mat_trim, Vector3.ZERO, Vector3(1.0, 1.0, 0.80), 14)
		_add_box(b_abd, Vector3(chest_w * 0.62, 0.095, 0.032), Vector3(0.0, 0.022, chest_d * 0.44), mat_armor)

	# 3. CHEST CUIRASS, COLLAR GUARD & DORSAL PACK (Covers chest/sternum completely)
	if b_chest:
		_add_cyl_scaled(b_chest, chest_w * 0.50, 0.165, Vector3(0.0, 0.042, 0.010), mat_armor, Vector3.ZERO, Vector3(1.02, 1.0, 0.80), 14)
		_add_box(b_chest, Vector3(chest_w * 0.68, 0.135, 0.05), Vector3(0.0, 0.032, -chest_d * 0.46), mat_trim)  # Back pack

	if b_collar:
		_add_cyl_scaled(b_collar, chest_w * 0.51, 0.145, Vector3(0.0, 0.070, 0.016), mat_armor, Vector3.ZERO, Vector3(1.02, 1.0, 0.78), 14)
		_add_cyl_scaled(b_collar, 0.095, 0.052, Vector3(0.0, 0.155, 0.004), mat_trim, Vector3.ZERO, Vector3(1.0, 1.0, 0.92), 14)
		_add_box(b_collar, Vector3(0.11, 0.022, 0.034), Vector3(0.0, 0.138, 0.096), mat_accent_solid)
		_build_chest_emblem(b_collar, hero_id, chest_d * 0.49 + 0.018, mat_pri, mat_sec, mat_trim, mat_accent_solid)

	# 4. ROUNDED SHOULDER PAULDRONS & UPPER ARM PLATING
	for side_idx in range(2):
		var ua := b_ua_l if side_idx == 0 else b_ua_r
		var sx: float = 1.0 if side_idx == 0 else -1.0
		if ua:
			# Contoured curved pauldron cap
			_add_sphere_scaled(ua, 0.072, Vector3(sx * 0.024, 0.042, 0.0), mat_armor, Vector3(0.95, 0.92, 1.06))
			_add_box(ua, Vector3(0.022, 0.072, 0.075), Vector3(sx * 0.082, 0.045, 0.0), mat_sec if hero_id == "volt_striker" else mat_accent_solid, Vector3(0.0, 0.0, sx * -0.18))
			_add_cyl_scaled(ua, 0.052, 0.13, Vector3(0.0, 0.155, 0.0), mat_trim, Vector3.ZERO, Vector3(1.0, 1.0, 1.0), 10)
			if hero_id == "frost_guardian":
				_add_box(ua, Vector3(0.115, 0.028, 0.11), Vector3(sx * 0.028, 0.088, -0.005), mat_accent_solid, Vector3(0.0, 0.0, sx * -0.32))

	# 5. FOREARM COMBAT GAUNTLETS
	for side_idx in range(2):
		var fa := b_fa_l if side_idx == 0 else b_fa_r
		var sx: float = 1.0 if side_idx == 0 else -1.0
		if fa:
			_add_cyl_scaled(fa, 0.046, 0.17, Vector3(sx * 0.005, 0.13, 0.0), mat_armor, Vector3.ZERO, Vector3(1.0, 1.0, 1.02), 10)
			_add_box(fa, Vector3(0.018, 0.11, 0.036), Vector3(sx * 0.048, 0.13, 0.01), mat_sec if hero_id == "volt_striker" else mat_pri)

	# 6. FULL THIGH TROUSER PLATES + KNEE SHIELDS + SHIN GREAVES
	for side_idx in range(2):
		var th := b_th_l if side_idx == 0 else b_th_r
		var sx: float = 1.0 if side_idx == 0 else -1.0
		if th:
			var tr: float = 0.068 if slim else 0.075
			_add_cyl_scaled(th, tr, 0.28, Vector3(sx * 0.006, 0.18, 0.0), mat_trim, Vector3.ZERO, Vector3(1.0, 1.0, 1.04), 12)
			_add_box(th, Vector3(0.032, 0.21, tr * 1.3), Vector3(sx * (tr * 0.92), 0.18, 0.0), mat_armor)
			_add_box(th, Vector3(0.014, 0.15, 0.028), Vector3(sx * (tr * 1.12), 0.18, 0.012), mat_accent_solid)

		var sh := b_sh_l if side_idx == 0 else b_sh_r
		if sh:
			var sr: float = 0.054 if slim else 0.060
			_add_sphere_scaled(sh, 0.050, Vector3(0.0, 0.025, 0.038), mat_armor, Vector3(0.95, 1.05, 0.85))
			_add_cyl_scaled(sh, sr, 0.26, Vector3(0.0, 0.19, 0.004), mat_armor, Vector3.ZERO, Vector3(0.96, 1.0, 1.02), 10)
			_add_box(sh, Vector3(0.020, 0.18, 0.018), Vector3(0.0, 0.19, sr * 0.98), mat_pri if hero_id != "frost_guardian" else mat_accent_solid)

	# 7. HEADWEAR — SHADOW X CONTOURED STEALTH COWL & VISOR, OTHERS TUCKED EAR COMMS
	if b_head:
		if hero_id == "shadow_x":
			# Full-head sleek cyber-ninja cowl & lower face mask + contoured violet visor
			_add_sphere_scaled(b_head, 0.112, Vector3(0.0, 0.095, -0.008), mat_trim, Vector3(0.95, 1.08, 1.05))
			# Full lower stealth face mask covering nose, mouth & chin cleanly
			_add_cyl_scaled(b_head, 0.094, 0.105, Vector3(0.0, 0.036, 0.024), mat_armor, Vector3(0.08, 0.0, 0.0), Vector3(0.94, 1.0, 1.06), 12)
			# Sleek contoured glowing violet cyber-visor directly across eyes
			_add_cyl_scaled(b_head, 0.098, 0.022, Vector3(0.0, 0.088, 0.026), mat_pri, Vector3.ZERO, Vector3(0.95, 1.0, 1.06), 14)
		else:
			# Close-fitting tactical ear-comms tucked tightly to head sides
			for sx in [-1.0, 1.0]:
				_add_cyl_scaled(b_head, 0.024, 0.020, Vector3(sx * 0.082, 0.062, -0.006), mat_armor, Vector3(0.0, 0.0, PI * 0.5), Vector3.ONE, 10)
				_add_cyl_scaled(b_head, 0.014, 0.022, Vector3(sx * 0.086, 0.062, -0.006), mat_pri, Vector3(0.0, 0.0, PI * 0.5), Vector3.ONE, 8)

	return rig


static func _build_chest_emblem(parent: Node3D, hero_id: String, front_z: float, mat_pri: StandardMaterial3D, mat_sec: StandardMaterial3D, mat_trim: StandardMaterial3D, mat_accent_solid: StandardMaterial3D) -> void:
	match hero_id:
		"hero_nova":
			_add_cyl_scaled(parent, 0.044, 0.024, Vector3(0.0, 0.072, front_z), mat_pri, Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, 6)
			_add_cyl_scaled(parent, 0.056, 0.016, Vector3(0.0, 0.072, front_z - 0.005), mat_trim, Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, 6)
			for s in [-1.0, 1.0]:
				_add_box(parent, Vector3(0.058, 0.014, 0.016), Vector3(s * 0.068, 0.090, front_z), mat_sec, Vector3(0.0, 0.0, s * 0.35))
		"volt_striker":
			for s in [-1.0, 1.0]:
				_add_box(parent, Vector3(0.078, 0.020, 0.020), Vector3(s * 0.048, 0.086, front_z), mat_sec, Vector3(0.0, 0.0, s * 0.48))
				_add_box(parent, Vector3(0.052, 0.014, 0.022), Vector3(s * 0.036, 0.058, front_z + 0.003), mat_pri, Vector3(0.0, 0.0, s * 0.48))
		"frost_guardian":
			_add_box(parent, Vector3(0.056, 0.056, 0.020), Vector3(0.0, 0.078, front_z), mat_pri, Vector3(0.0, 0.0, PI * 0.25))
			_add_box(parent, Vector3(0.074, 0.074, 0.014), Vector3(0.0, 0.078, front_z - 0.005), mat_accent_solid, Vector3(0.0, 0.0, PI * 0.25))
		"shadow_x":
			for ang in [-0.65, 0.65]:
				_add_box(parent, Vector3(0.088, 0.016, 0.020), Vector3(0.0, 0.075, front_z), mat_pri, Vector3(0.0, 0.0, ang))


static func apply_suit_colors(rig: Node3D, hero_id: String, suit_tint: Color, armor_tint: Color, accent_tint: Color, secondary_tint: Color, preset_idx: int) -> void:
	if not rig or not is_instance_valid(rig):
		return
	var mat_armor := rig.get_meta("mat_armor") as StandardMaterial3D
	var mat_trim := rig.get_meta("mat_trim") as StandardMaterial3D
	var mat_accent_solid := rig.get_meta("mat_accent_solid") as StandardMaterial3D
	var mat_pri := rig.get_meta("mat_pri") as StandardMaterial3D
	var mat_sec := rig.get_meta("mat_sec") as StandardMaterial3D

	var base_armor := Color(0.13, 0.16, 0.22)
	var base_trim := Color(0.07, 0.09, 0.14)
	var base_solid_acc := Color(0.28, 0.36, 0.48)
	match hero_id:
		"volt_striker":
			base_armor = Color(0.14, 0.22, 0.36)
			base_trim = Color(0.07, 0.09, 0.14)
			base_solid_acc = Color(0.95, 0.78, 0.18)
		"frost_guardian":
			base_armor = Color(0.86, 0.91, 0.98)
			base_trim = Color(0.24, 0.34, 0.48)
			base_solid_acc = Color(0.66, 0.84, 0.98)
		"shadow_x":
			base_armor = Color(0.11, 0.10, 0.16)
			base_trim = Color(0.06, 0.05, 0.09)
			base_solid_acc = Color(0.38, 0.22, 0.62)

	if mat_armor:
		mat_armor.albedo_color = Color(clampf(base_armor.r * armor_tint.r, 0.0, 1.0), clampf(base_armor.g * armor_tint.g, 0.0, 1.0), clampf(base_armor.b * armor_tint.b, 0.0, 1.0), mat_armor.albedo_color.a)
		mat_armor.metallic = 0.26 if preset_idx == 1 else (0.32 if hero_id == "frost_guardian" else 0.54)
		mat_armor.roughness = 0.66 if preset_idx == 1 else 0.40
	if mat_trim:
		mat_trim.albedo_color = Color(clampf(base_trim.r * suit_tint.r, 0.0, 1.0), clampf(base_trim.g * suit_tint.g, 0.0, 1.0), clampf(base_trim.b * suit_tint.b, 0.0, 1.0), mat_trim.albedo_color.a)
	if mat_accent_solid:
		mat_accent_solid.albedo_color = Color(clampf(base_solid_acc.r * armor_tint.r, 0.0, 1.0), clampf(base_solid_acc.g * armor_tint.g, 0.0, 1.0), clampf(base_solid_acc.b * armor_tint.b, 0.0, 1.0), mat_accent_solid.albedo_color.a)
	if mat_pri:
		mat_pri.albedo_color = Color(accent_tint.r, accent_tint.g, accent_tint.b, mat_pri.albedo_color.a)
		mat_pri.emission = accent_tint
		mat_pri.emission_energy_multiplier = 1.25 if preset_idx == 1 else 1.85
	if mat_sec:
		mat_sec.albedo_color = Color(secondary_tint.r, secondary_tint.g, secondary_tint.b, mat_sec.albedo_color.a)
		mat_sec.emission = secondary_tint
		mat_sec.emission_energy_multiplier = 1.15 if preset_idx == 1 else 1.6


static func set_cloak(rig: Node3D, active: bool, alpha: float = 0.24) -> void:
	if not rig or not is_instance_valid(rig):
		return
	for key in ["mat_armor", "mat_trim", "mat_accent_solid", "mat_pri", "mat_sec"]:
		var m := rig.get_meta(key) as StandardMaterial3D
		if not m:
			continue
		if active:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color.a = alpha
		else:
			m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			m.albedo_color.a = 1.0


static func _bone_attach(skel: Skeleton3D, node_name: String, bone_name: String) -> BoneAttachment3D:
	if skel.find_bone(bone_name) < 0:
		return null
	var ba := BoneAttachment3D.new()
	ba.name = node_name
	ba.bone_name = bone_name
	ba.set_meta("_hero_armor_attach", true)
	skel.add_child(ba)
	return ba


static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _add_cyl_scaled(parent: Node3D, rad: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, segs: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad * 0.94
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _add_sphere_scaled(parent: Node3D, rad: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _make_armor_mat(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	return m


static func _make_glow_mat(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m
