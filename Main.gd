extends Node3D

# ----------------------------------------------------------------
# Configuration
# ----------------------------------------------------------------
@export var move_speed: float = 5.0          # Walking speed
@export var sprint_speed: float = 10.0       # Sprinting speed (Shift)
@export var mouse_sensitivity: float = 0.002 # Mouse look sensitivity
@export var jump_velocity: float = 6.5       # Jump impulse
@export var gravity: float = 39.2            # Gravity (m/s^2)
@export var terrain_size: int = 64           # Grid size (terrain_size x terrain_size quads)
@export var terrain_scale: float = 3.0       # World-space spacing between vertices
@export var height_scale: float = 6.0        # Vertical multiplier for noise

# ----------------------------------------------------------------
# Tree models (built with Sculta, exported as .glb)
# ----------------------------------------------------------------
var tree_pine = preload("res://assets/models/pine.glb")
var tree_oak = preload("res://assets/models/oak.glb")
var tree_birch = preload("res://assets/models/birch.glb")
var tree_spruce = preload("res://assets/models/spruce.glb")

# Tree shader for procedural bark/foliage variation
var tree_shader = preload("res://tree.gdshader")

# Trunk height per tree type (for correct ground placement after Z-up->Y-up rotation)
var trunk_heights: Dictionary = {
	"pine": 5.0,
	"oak": 4.0,
	"birch": 5.0,
	"spruce": 5.5,
}

var tree_types: Array = [
	{"scene": tree_pine, "name": "pine", "trunk_height": 5.0},
	{"scene": tree_oak, "name": "oak", "trunk_height": 4.0},
	{"scene": tree_birch, "name": "birch", "trunk_height": 5.0},
	{"scene": tree_spruce, "name": "spruce", "trunk_height": 5.5},
]

# ----------------------------------------------------------------
# Node references
# ----------------------------------------------------------------
var player: CharacterBody3D
var camera: Camera3D
var velocity: Vector3 = Vector3.ZERO

# ----------------------------------------------------------------
# Initialization
# ----------------------------------------------------------------
func _ready() -> void:
	# Capture the mouse for first-person look
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	# --- Player (CharacterBody3D) ---
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(0, 8, 0)
	add_child(player)

	# Collision capsule for the player
	var collision = CollisionShape3D.new()
	var shape = CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.7
	collision.shape = shape
	player.add_child(collision)

	# --- Camera (first-person eye) ---
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.position = Vector3(0, 1.6, 0)  # eye height
	camera.fov = 75.0
	player.add_child(camera)

	# --- Directional light (sun) ---
	var light = DirectionalLight3D.new()
	light.name = "SunLight"
	light.position = Vector3(15, 25, 15)
	light.look_at(Vector3(0, 0, 0))
	# Disable shadows for web compatibility
	light.shadow_enabled = false
	light.energy = 1.2
	add_child(light)

	# --- Ambient light (fill so nothing goes fully black) ---
	var ambient = AmbientLight3D.new()
	ambient.name = "AmbientLight"
	ambient.energy = 0.5
	add_child(ambient)

	# --- WorldEnvironment (sky/background so it's not black) ---
	var env = WorldEnvironment.new()
	env.name = "Environment"
	var env_res = Environment.new()
	env_res.background_color = Color(0.53, 0.81, 0.92, 1.0)  # Sky blue
	env_res.ambient_light_color = Color(0.6, 0.6, 0.6, 1.0)
	env_res.ambient_light_energy = 0.4
	env.environment = env_res
	add_child(env)

	# --- Simple floor collision ---
	var floor = StaticBody3D.new()
	floor.name = "Floor"
	var floor_col = CollisionShape3D.new()
	var floor_shape = PlaneShape.new()
	floor_shape.normal = Vector3.UP
	floor_shape.d = 0.0
	floor_col.shape = floor_shape
	floor.add_child(floor_col)
	add_child(floor)

	# --- Generate procedural terrain ---
	_generate_terrain()

	# --- Scatter trees across the terrain ---
	_scatter_trees()

	print("Wildlands ready. WASD to move, Shift to sprint, mouse to look.")

# ----------------------------------------------------------------
# Input — mouse look
# ----------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		# Yaw: rotate the player body around Y
		player.rotate_y(-event.relative.x * mouse_sensitivity)
		# Pitch: rotate the camera around X, clamped to avoid flipping
		camera.rotate_x(-event.relative.y * mouse_sensitivity)
		camera.rotation.x = clamp(camera.rotation.x, -PI / 2.0, PI / 2.0)

# ----------------------------------------------------------------
# Physics — first-person movement with sprint
# ----------------------------------------------------------------
func _physics_process(delta: float) -> void:
	# Determine speed (sprint when Shift is held)
	var speed: float = move_speed
	if Input.is_key_pressed(KEY_SHIFT):
		speed = sprint_speed

	# Read WASD input
	var input_dir: Vector2 = Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
	)
	input_dir = input_dir.normalized()

	# Build target velocity in the player's local space, then transform to world
	var target_velocity: Vector3 = Vector3.ZERO
	if input_dir != Vector2.ZERO:
		target_velocity += player.transform.basis * Vector3(input_dir.x, 0.0, input_dir.y) * speed

	# Apply gravity when not on floor
	if not player.is_on_floor():
		velocity.y -= gravity * delta

	# Keep horizontal velocity from input, apply vertical (gravity/jump)
	velocity.x = target_velocity.x
	velocity.z = target_velocity.z

	player.velocity = velocity
	player.move_and_slide()

# ----------------------------------------------------------------
# Procedural terrain generation (ArrayMesh via SurfaceTool)
# ----------------------------------------------------------------
func _generate_terrain() -> void:
	var noise = OpenSimplexNoise.new()
	noise.seed = 42
	noise.octaves = 5
	noise.period = 96.0
	noise.persistence = 0.55
	noise.lacunarity = 2.0

	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	var gs: int = terrain_size
	var half: float = gs / 2.0
	var scale: float = terrain_scale

	# ---- Vertices + colors ----
	for x in range(gs + 1):
		for z in range(gs + 1):
			var wx: float = (x - half) * scale
			var wz: float = (z - half) * scale

			var h: float = _get_height(noise, wx, wz)

			surface.add_vertex(Vector3(wx, h, wz))
			surface.add_color(_height_to_color(h))

	# ---- Indices (two triangles per quad) ----
	for x in range(gs):
		for z in range(gs):
			var v0: int = x * (gs + 1) + z
			var v1: int = v0 + (gs + 1)
			var v2: int = v0 + 1
			var v3: int = v1 + 1

			surface.add_index(v0)
			surface.add_index(v2)
			surface.add_index(v1)

			surface.add_index(v1)
			surface.add_index(v2)
			surface.add_index(v3)

	surface.create_normals()
	surface.create_tangents()
	var mesh: ArrayMesh = surface.create_mesh()

	var instance = MeshInstance3D.new()
	instance.name = "Terrain"
	instance.mesh = mesh

	# Procedural material (height-based texturing)
	var material = ShaderMaterial.new()
	material.shader = load("res://terrain.gdshader")
	instance.material_override = material

	add_child(instance)

	print("Terrain generated: %d x %d grid" % [gs + 1, gs + 1])

# ----------------------------------------------------------------
# Scatter trees across the terrain with collision
# ----------------------------------------------------------------
func _scatter_trees() -> void:
	var noise = OpenSimplexNoise.new()
	noise.seed = 42
	noise.octaves = 5
	noise.period = 96.0
	noise.persistence = 0.55
	noise.lacunarity = 2.0

	var gs: int = terrain_size
	var half: float = gs / 2.0
	var scale: float = terrain_scale
	var num_trees: int = 60
	var min_tree_dist: float = 6.0
	var min_player_dist: float = 12.0
	var placed: Array[Vector2] = []


	for i in range(num_trees * 4):  # Try up to 4x to place all trees
		if placed.size() >= num_trees:
			break

		var rx: float = randf_range(-half * scale, half * scale)
		var rz: float = randf_range(-half * scale, half * scale)
		var pos: Vector2 = Vector2(rx, rz)

		# Check distance from player start
		if pos.distance_to(Vector2.ZERO) < min_player_dist:
			continue

		# Check distance from other trees
		var too_close: bool = false
		for p in placed:
			if pos.distance_to(p) < min_tree_dist:
				too_close = true
				break
		if too_close:
			continue

		# Get terrain height at this position
		var h: float = _get_height(noise, rx, rz)

		# Don't place trees in water or shallow water
		if h < 1.0:
			continue

		# Pick random tree type
		var tree_info = tree_types[randi_range(0, tree_types.size() - 1)]
		var tree_scene = tree_info["scene"]
		var tree_name = tree_info["name"]
		var trunk_h = tree_info["trunk_height"]
		var tree_instance = tree_scene.instantiate()
		tree_instance.name = "Tree_%d" % i

		# Random scale variation
		var scale_var: float = randf_range(0.85, 1.15)
		tree_instance.scale = Vector3(scale_var, scale_var, scale_var)

		# Rotate from Sculta's Z-up to Godot's Y-up
		tree_instance.rotation = Vector3(-PI / 2.0, 0.0, 0.0)

		# Position at terrain height — trunk base sits on ground
		# After Z-up->Y-up rotation, trunk base is at local y = -trunk_h/2
		tree_instance.position = Vector3(rx, h + trunk_h / 2.0 * scale_var, rz)

		# Apply procedural tree shader
		var tree_mat = ShaderMaterial.new()
		tree_mat.shader = tree_shader
		tree_instance.material_override = tree_mat

		# --- Collision body for the tree ---
		var tree_body = StaticBody3D.new()
		tree_body.name = "TreeCollision_%d" % i

		# Trunk collision (cylinder)
		var trunk_col = CollisionShape3D.new()
		var trunk_shape = CylinderShape3D.new()
		trunk_shape.radius = 0.3 * scale_var
		trunk_shape.height = trunk_h * scale_var
		trunk_col.shape = trunk_shape
		trunk_col.position = Vector3(0, trunk_h / 2.0 * scale_var, 0)
		tree_body.add_child(trunk_col)

		# Foliage collision (sphere, positioned above trunk)
		var foliage_col = CollisionShape3D.new()
		var foliage_shape = SphereShape3D.new()
		foliage_shape.radius = 1.6 * scale_var
		foliage_col.shape = foliage_shape
		foliage_col.position = Vector3(0, trunk_h / 2.0 * scale_var + 2.0 * scale_var, 0)
		tree_body.add_child(foliage_col)

		add_child(tree_instance)
		add_child(tree_body)
		placed.append(pos)

	print("Scattered %d trees across the terrain" % placed.size())

# ----------------------------------------------------------------
# Height function — noise mountains + carved rivers
# ----------------------------------------------------------------
func _get_height(noise: OpenSimplexNoise, x: float, z: float) -> float:
	# Base mountain noise
	var n: float = noise.get_noise_2d(x * 0.04, z * 0.04)
	var h: float = n * height_scale

	# Add finer detail for rocky variation
	var n2: float = noise.get_noise_2d(x * 0.16, z * 0.16)
	h += n2 * 1.5

	# --- Rivers: carve channels along curved lines ---
	# River A: sinuous curve across the map
	var half: float = terrain_size / 2.0
	var river_a: float = _distance_to_curve(x, z, Vector2(-half, -half), Vector2(half, half), 4.0 * sin(x * 0.03))
	if river_a < 2.5:
		h -= (2.5 - river_a) * 1.8

	# River B: crossing curve
	var river_b: float = _distance_to_curve(x, z, Vector2(-half, half), Vector2(half, -half), 3.0 * cos(z * 0.04))
	if river_b < 2.0:
		h -= (2.0 - river_b) * 1.6

	return max(h, 0.0)

# Distance from point (wx, wz) to a curve defined by endpoints a, b
func _distance_to_curve(wx: float, wz: float, a: Vector2, b: Vector2, offset: float) -> float:
	var dir: Vector2 = (b - a).normalized()
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var to_point: Vector2 = Vector2(wx, wz) - a
	var t: float = clamp(to_point.dot(dir), 0.0, (b - a).length())
	var closest: Vector2 = a + dir * t + perp * offset
	return (Vector2(wx, wz) - closest).length()

# ----------------------------------------------------------------
# Color by height (vertex colors + shader reference)
# ----------------------------------------------------------------
func _height_to_color(h: float) -> Color:
	if h < 0.2:
		return Color(0.08, 0.30, 0.60, 1.0)   # deep water
	elif h < 0.8:
		return Color(0.20, 0.55, 0.35, 1.0)   # shallow / sand
	elif h < 2.2:
		return Color(0.30, 0.65, 0.25, 1.0)   # grass
	elif h < 5.0:
		return Color(0.45, 0.40, 0.30, 1.0)   # dirt
	elif h < 9.0:
		return Color(0.55, 0.55, 0.50, 1.0)   # rock
	else:
		return Color(0.90, 0.90, 0.88, 1.0)   # snow
