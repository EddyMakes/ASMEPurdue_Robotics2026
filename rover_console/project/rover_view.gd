extends SubViewportContainer

const ROVER := preload("res://assets/rover.glb")
const WHEEL_RADIUS := 0.12
const HALF_TRACK := 0.385
const DEFAULT_ORBIT := Vector2(2.21, .51)
const MIN_ZOOM := .65
const MAX_ZOOM := 2.7

var rover: Node3D
var camera: Camera3D
var world: Node3D
var route: Node3D
var wheels: Array[Node3D] = []
var route_kind := "forward"
var orbit := DEFAULT_ORBIT
var view_mode := "Orbit"
var zoom := 1.0
var dragging := false
var viewport: SubViewport
signal mode_changed(mode: String)

func _ready() -> void:
	stretch = true
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_DRAG
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.scaling_3d_scale = 1.35
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("#111419")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#e0e7f8")
	sky.ambient_light_energy = .69
	var env := WorldEnvironment.new()
	env.environment = sky
	world.add_child(env)
	light(Vector3(-54, -40, 0), Color("#fff4de"), .57, true)
	light(Vector3(-34, 145, 0), Color("#c2d7ff"), .48, false)
	light(Vector3(-16, 40, 0), Color("#fff3e4"), .18, false)
	var plane := PlaneMesh.new()
	plane.size = Vector2(300,300)
	var grid := ShaderMaterial.new()
	grid.shader = preload("res://ground.gdshader")
	surface(plane, Vector3(0,-.003,0),grid,world)
	route = Node3D.new()
	world.add_child(route)
	rover = ROVER.instantiate() as Node3D
	world.add_child(rover)
	for side in ["Left","Right"]:
		for i in range(1,4):
			wheels.append(rover.find_child("Wheel_%s_%d" % [side,i],true,false))
	# Soft contact shading keeps the tire contact patches legible from any angle.
	var umbra := PlaneMesh.new()
	umbra.size = Vector2(1.28,1.72)
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://shadow.gdshader")
	surface(umbra,Vector3(0,.003,0),shade,rover)
	camera = Camera3D.new()
	camera.fov = 38.0
	camera.near = .025
	camera.far = 130
	world.add_child(camera)
	camera.current = true
	resized.connect(place_camera)
	mouse_exited.connect(func(): dragging = false)
	apply_pose(Vector3.ZERO,0)

func light(angles: Vector3, color: Color, energy: float, shadow: bool) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = angles
	sun.light_color = color
	sun.light_energy = energy
	sun.shadow_enabled = shadow
	sun.shadow_bias = .065
	sun.shadow_normal_bias = .65
	sun.directional_shadow_max_distance = 9.0
	world.add_child(sun)

func surface(mesh: Mesh, at: Vector3, material: Material, parent: Node3D) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.position = at
	obj.material_override = material
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj

func show_route(kind: String, distance: float) -> void:
	route_kind = kind
	for child in route.get_children():
		route.remove_child(child)
		child.queue_free()
	var track := PlaneMesh.new()
	track.size = Vector2(3.2, 3.2 if kind == "turn" else distance+1.6)
	var route_mat := ShaderMaterial.new()
	route_mat.shader = preload("res://track.gdshader")
	route_mat.set_shader_parameter("area",track.size)
	route_mat.set_shader_parameter("turn",kind == "turn")
	route_mat.set_shader_parameter("length_m",distance)
	var path := surface(track, Vector3.ZERO, route_mat, route)
	if kind != "turn":
		var reverse := kind == "reverse"
		path.position.z = distance * (.5 if reverse else -.5)
		path.rotation.y = PI if reverse else 0.0
	if view_mode != "Orbit":
		set_mode(view_mode)

func apply_pose(position_world: Vector3, yaw: float) -> void:
	if not is_instance_valid(rover):
		return
	rover.position = position_world
	rover.rotation.y = yaw
	for i in range(wheels.size()):
		var roll := (position_world.z + yaw * HALF_TRACK * (1 if i < 3 else -1)) / WHEEL_RADIUS
		wheels[i].rotation.x = roll
	place_camera()

func set_mode(mode: String) -> void:
	view_mode = mode
	zoom = 1
	match mode:
		"Orbit": orbit = DEFAULT_ORBIT
		"Follow": orbit = Vector2(PI if route_kind == "reverse" else 0.0, .45)
		"Top": orbit = Vector2(0.0, PI/2 - .001)
	place_camera()
	mode_changed.emit(mode)

func change_zoom(multiplier: float) -> void:
	zoom = clampf(zoom*multiplier, MIN_ZOOM, MAX_ZOOM)
	place_camera()

func place_camera() -> void:
	if not is_instance_valid(camera):
		return
	var distance := (4.8 if view_mode == "Top" else (3.65 if view_mode == "Follow" else 2.91))
	distance *= zoom * maxf(1, size.y / maxf(1, size.x) * 1.1)
	var angle := orbit.x
	var target := rover.position + Vector3(0,.425,0)
	if view_mode == "Follow":
		angle += rover.rotation.y
		target -= rover.basis.z * (-.46 if route_kind == "reverse" else .46)
	var offset := Vector3(sin(angle)*cos(orbit.y),sin(orbit.y),cos(angle)*cos(orbit.y))
	camera.position = target + offset * distance
	camera.look_at(target, Vector3.UP)

func rotate_view(motion: Vector2) -> void:
	if view_mode != "Orbit":
		if view_mode == "Follow":
			orbit.x += rover.rotation.y
		view_mode = "Orbit"
		mode_changed.emit(view_mode)
	orbit.x -= motion.x * .007
	orbit.y = clampf(orbit.y + motion.y * .006, .11, 1.56)
	place_camera()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			if event.double_click:
				set_mode("Orbit")
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			change_zoom(.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.11)
	elif event is InputEventMouseMotion and dragging and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		rotate_view(event.relative)
	elif event is InputEventMagnifyGesture:
		change_zoom(1.0 / maxf(event.factor, .1))
	elif event is InputEventPanGesture:
		rotate_view(event.delta * 2.0)
