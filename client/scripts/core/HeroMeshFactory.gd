class_name HeroMeshFactory
extends Node3D

var _root_rig: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _torso: Node3D
var _orb_node: Node3D
var _aura_ring: MeshInstance3D
var _idle_phase: float = 0.0
var _walk_phase: float = 0.0
var _hero_id: String = "kael"


static func build(hero_id: String, skin_data: Dictionary) -> HeroMeshFactory:
	var rig := HeroMeshFactory.new()
	rig._construct(hero_id, skin_data)
	return rig


func _construct(hero_id: String, skin_data: Dictionary) -> void:
	_hero_id = hero_id
	var colors: Dictionary = skin_data.get("colors", {})
	var c_primary := Color(str(colors.get("primary", "#9E2A2B")))
	var c_secondary := Color(str(colors.get("secondary", "#3C404D")))
	var c_accent := Color(str(colors.get("accent", "#E6B84C")))
	var c_emissive := Color(str(colors.get("emissive", "#FF5238")))
	var mesh_style := str(skin_data.get("mesh_style", "standard"))

	var mat_primary := _make_mat(c_primary, 0.25 if mesh_style == "standard" else 0.55, 0.45, Color.BLACK, 0.0)
	var mat_secondary := _make_mat(c_secondary, 0.45, 0.4, Color.BLACK, 0.0)
	var mat_accent := _make_mat(c_accent, 0.78, 0.25, c_emissive, 0.35 if mesh_style == "standard" else 0.75)
	var mat_glow := _make_mat(c_emissive, 0.1, 0.2, c_emissive, 1.8)
	var mat_skin := _make_mat(Color("#E8C4A2"), 0.05, 0.65, Color.BLACK, 0.0)

	_root_rig = Node3D.new()
	add_child(_root_rig)

	_torso = Node3D.new()
	_torso.position = Vector3(0, 1.05, 0)
	_root_rig.add_child(_torso)

	# Torso proportions vary by archetype for instant silhouette readability.
	var torso_size := Vector3(0.68, 0.82, 0.42)
	if hero_id == "aegis":
		torso_size = Vector3(0.92, 0.92, 0.58)
	elif hero_id == "lyra":
		torso_size = Vector3(0.56, 0.78, 0.36)
	elif hero_id == "nyx":
		torso_size = Vector3(0.58, 0.76, 0.36)

	_add_box(_torso, torso_size, Vector3.ZERO, mat_primary)
	_add_box(_torso, Vector3(torso_size.x * 0.9, 0.18, torso_size.z * 1.05), Vector3(0, -torso_size.y * 0.36, 0), mat_accent)

	# Head / Helmet / Hood
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.24
	head_mesh.height = 0.48
	var head := MeshInstance3D.new()
	head.mesh = head_mesh
	head.position = Vector3(0, torso_size.y * 0.5 + 0.27, 0)
	head.material_override = mat_secondary if (hero_id == "aegis" or hero_id == "nyx") else mat_skin
	_torso.add_child(head)

	# Glowing Visor / Crown
	_add_box(_torso, Vector3(0.32, 0.09, 0.12), Vector3(0, torso_size.y * 0.5 + 0.30, 0.20), mat_glow)

	# Pauldrons (bigger for Elite/Epic or Tank/Fighter)
	var pauldron_scale := 1.0 if mesh_style == "standard" else (1.28 if mesh_style == "armored" else 1.45)
	for side in [-1.0, 1.0]:
		var px: float = side * (torso_size.x * 0.5 + 0.16)
		_add_box(_torso, Vector3(0.28, 0.24, 0.32) * pauldron_scale, Vector3(px, torso_size.y * 0.34, 0), mat_accent)

	# Cape / Wings for Kael, Lyra, or Epic skins
	if hero_id == "kael" or hero_id == "lyra" or mesh_style == "celestial":
		var cape := _add_box(_torso, Vector3(torso_size.x * 0.92, 0.95, 0.06), Vector3(0, -0.05, -torso_size.z * 0.5 - 0.06), mat_secondary)
		cape.rotation_degrees = Vector3(12, 0, 0)

	# Celestial floating halo ring for Epic skins
	if mesh_style == "celestial":
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.42
		ring_mesh.outer_radius = 0.50
		_aura_ring = MeshInstance3D.new()
		_aura_ring.mesh = ring_mesh
		_aura_ring.position = Vector3(0, torso_size.y * 0.35, -0.32)
		_aura_ring.rotation_degrees = Vector3(90, 0, 0)
		_aura_ring.material_override = mat_glow
		_torso.add_child(_aura_ring)

	# Arms & Legs pivots
	_left_arm = Node3D.new()
	_left_arm.position = Vector3(-torso_size.x * 0.5 - 0.18, torso_size.y * 0.28, 0)
	_torso.add_child(_left_arm)
	_add_box(_left_arm, Vector3(0.20, 0.62, 0.20), Vector3(0, -0.26, 0), mat_secondary)

	_right_arm = Node3D.new()
	_right_arm.position = Vector3(torso_size.x * 0.5 + 0.18, torso_size.y * 0.28, 0)
	_torso.add_child(_right_arm)
	_add_box(_right_arm, Vector3(0.20, 0.62, 0.20), Vector3(0, -0.26, 0), mat_secondary)

	_left_leg = Node3D.new()
	_left_leg.position = Vector3(-torso_size.x * 0.24, 0.62, 0)
	_root_rig.add_child(_left_leg)
	_add_box(_left_leg, Vector3(0.24, 0.62, 0.26), Vector3(0, -0.31, 0), mat_secondary)

	_right_leg = Node3D.new()
	_right_leg.position = Vector3(torso_size.x * 0.24, 0.62, 0)
	_root_rig.add_child(_right_leg)
	_add_box(_right_leg, Vector3(0.24, 0.62, 0.26), Vector3(0, -0.31, 0), mat_secondary)

	# Archetype-specific weapon rigging
	match hero_id:
		"aegis":
			# Tower shield on left arm + heavy war mace on right
			_add_box(_left_arm, Vector3(0.14, 1.05, 0.72), Vector3(-0.14, -0.22, 0.22), mat_accent)
			_add_box(_left_arm, Vector3(0.16, 0.55, 0.28), Vector3(-0.16, -0.22, 0.22), mat_glow)
			_add_box(_right_arm, Vector3(0.10, 0.85, 0.10), Vector3(0, -0.52, 0.28), mat_secondary)
			_add_box(_right_arm, Vector3(0.32, 0.34, 0.32), Vector3(0, -0.52, 0.68), mat_accent)
		"kael":
			# Large greatsword on right arm
			var sword := Node3D.new()
			sword.position = Vector3(0, -0.52, 0.18)
			sword.rotation_degrees = Vector3(55, 0, 0)
			_right_arm.add_child(sword)
			_add_box(sword, Vector3(0.08, 0.35, 0.08), Vector3(0, 0, 0), mat_accent)
			_add_box(sword, Vector3(0.34, 0.08, 0.12), Vector3(0, 0.20, 0), mat_accent)
			_add_box(sword, Vector3(0.14, 1.35, 0.05), Vector3(0, 0.90, 0), mat_glow)
		"lyra":
			# Crystal staff on right arm + floating astral orb
			_add_cylinder(_right_arm, 0.05, 1.75, Vector3(0, -0.15, 0.24), mat_accent)
			_orb_node = Node3D.new()
			_orb_node.position = Vector3(0, 0.86, 0.24)
			_right_arm.add_child(_orb_node)
			var orb := SphereMesh.new()
			orb.radius = 0.18
			orb.height = 0.36
			var orb_inst := MeshInstance3D.new()
			orb_inst.mesh = orb
			orb_inst.material_override = mat_glow
			_orb_node.add_child(orb_inst)
		"vex":
			# Recurve bow on left arm + quiver on back
			_add_box(_torso, Vector3(0.20, 0.62, 0.18), Vector3(0.18, 0.08, -0.24), mat_accent)
			var bow := Node3D.new()
			bow.position = Vector3(-0.08, -0.45, 0.28)
			_left_arm.add_child(bow)
			_add_box(bow, Vector3(0.08, 1.15, 0.10), Vector3(0, 0, 0.16), mat_accent)
			_add_box(bow, Vector3(0.05, 0.05, 0.75), Vector3(0, 0, 0.25), mat_glow)
		"nyx":
			# Twin daggers
			_add_box(_left_arm, Vector3(0.07, 0.10, 0.68), Vector3(0, -0.52, 0.36), mat_glow)
			_add_box(_right_arm, Vector3(0.07, 0.10, 0.68), Vector3(0, -0.52, 0.36), mat_glow)


func animate(delta: float, move_speed: float, attack_timer: float, cast_timer: float) -> void:
	_idle_phase += delta * 2.4
	if _orb_node != null:
		_orb_node.rotation.y += delta * 2.5
		_orb_node.position.y = 0.86 + sin(_idle_phase * 1.4) * 0.08
	if _aura_ring != null:
		_aura_ring.rotation.z += delta * 1.6

	if move_speed > 0.25:
		_walk_phase += delta * (6.0 + move_speed * 0.65)
		var swing := sin(_walk_phase) * 0.55
		_left_leg.rotation.x = swing
		_right_leg.rotation.x = -swing
		_left_arm.rotation.x = -swing * 0.65
		if attack_timer <= 0.0 and cast_timer <= 0.0:
			_right_arm.rotation.x = swing * 0.65
		_torso.position.y = 1.05 + abs(sin(_walk_phase)) * 0.06
	else:
		_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.0, delta * 10.0)
		_right_leg.rotation.x = lerpf(_right_leg.rotation.x, 0.0, delta * 10.0)
		_left_arm.rotation.x = lerpf(_left_arm.rotation.x, sin(_idle_phase) * 0.06, delta * 6.0)
		if attack_timer <= 0.0 and cast_timer <= 0.0:
			_right_arm.rotation.x = lerpf(_right_arm.rotation.x, -sin(_idle_phase) * 0.06, delta * 6.0)
		_torso.position.y = 1.05 + sin(_idle_phase) * 0.03

	if cast_timer > 0.0:
		_right_arm.rotation.x = -1.65
		_left_arm.rotation.x = -1.25
	elif attack_timer > 0.0:
		_right_arm.rotation.x = -1.35 + sin(attack_timer * 18.0) * 0.8


func _make_mat(col: Color, metallic: float, roughness: float, emission: Color, emit_energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = roughness
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emit_energy
	return m


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi
