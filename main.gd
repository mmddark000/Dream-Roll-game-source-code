extends Node3D
## DREAM ROLL v2 - Godot 4.
## Steer: mouse or A/D.  Jump: click / Space (press again in air = double jump once unlocked).
## Dash: Shift or right-click.  Phase: Q.  Slow motion: G.  Skin: B (menu).  Calm mode: C.

const COLS := 5
const TILE_W := 2.0
const TILE_L := 4.0
const AHEAD_ROWS := 40
const BEHIND_ROWS := 4
const BALL_R := 0.5
const GRAVITY := 30.0
const JUMP_V := 12.0
const HALF_W := COLS * TILE_W * 0.5
const MAX_X := HALF_W - 0.6
const DREAM_LEN := 8.0
const ROWS_PER_LEVEL := 150
const LEVELS := 10
const XP_PER_TIER := 250
const MAX_TIER := 12
const GameAudio := preload("res://audio.gd")

enum { EMPTY, FLOOR, ORB, BOOST, BLOCK, SHIELD, CRUMBLE, WALL, MOVER }
enum State { MENU, PLAYING, DEAD }

# One world per level. Soft palettes on purpose (easy on the eyes).
const BIOMES := [
	{"name": "Meadow Dawn", "hue": 0.50, "sat": 0.30, "val": 0.80, "sky": 0.56, "steer": 14.0, "wind": 0.0, "grav": 1.0, "walls": 0.0, "movers": 0.0, "crumble": 0.0, "maxgap": 1, "canyon": false, "decor": 0, "fog": 0.010, "hint": "Roll, collect orbs, chain them!"},
	{"name": "Candy Clouds", "hue": 0.92, "sat": 0.30, "val": 0.82, "sky": 0.86, "steer": 14.0, "wind": 0.0, "grav": 1.0, "walls": 0.0, "movers": 0.0, "crumble": 0.0, "maxgap": 2, "canyon": false, "decor": 0, "fog": 0.010, "hint": "Wider gaps.  NEW: Double Jump (press jump in air)"},
	{"name": "Frozen Lake", "hue": 0.55, "sat": 0.18, "val": 0.85, "sky": 0.54, "steer": 4.5, "wind": 0.0, "grav": 1.0, "walls": 0.15, "movers": 0.0, "crumble": 0.0, "maxgap": 2, "canyon": false, "decor": 1, "fog": 0.012, "hint": "Slippery ice and solid walls.  NEW: Dash (Shift / right-click)"},
	{"name": "Red Canyon", "hue": 0.04, "sat": 0.45, "val": 0.68, "sky": 0.06, "steer": 14.0, "wind": 0.0, "grav": 1.0, "walls": 0.30, "movers": 0.0, "crumble": 0.0, "maxgap": 2, "canyon": true, "decor": 1, "fog": 0.016, "hint": "Narrow canyon - walls block the road"},
	{"name": "Ember Fields", "hue": 0.03, "sat": 0.50, "val": 0.58, "sky": 0.02, "steer": 14.0, "wind": 0.0, "grav": 1.0, "walls": 0.08, "movers": 0.0, "crumble": 0.35, "maxgap": 2, "canyon": false, "decor": 3, "fog": 0.013, "hint": "Dark orange tiles collapse ahead of you"},
	{"name": "Neon Night", "hue": 0.77, "sat": 0.45, "val": 0.60, "sky": 0.72, "steer": 14.0, "wind": 0.0, "grav": 1.0, "walls": 0.10, "movers": 0.20, "crumble": 0.0, "maxgap": 2, "canyon": false, "decor": 1, "fog": 0.014, "hint": "Moving blocks.  NEW: Phase (Q) - ghost through walls"},
	{"name": "Storm Plateau", "hue": 0.60, "sat": 0.22, "val": 0.60, "sky": 0.62, "steer": 9.0, "wind": 9.0, "grav": 1.0, "walls": 0.10, "movers": 0.10, "crumble": 0.10, "maxgap": 2, "canyon": false, "decor": 2, "fog": 0.015, "hint": "A crosswind pushes you around"},
	{"name": "Moon Drift", "hue": 0.66, "sat": 0.15, "val": 0.74, "sky": 0.67, "steer": 14.0, "wind": 0.0, "grav": 0.55, "walls": 0.10, "movers": 0.10, "crumble": 0.0, "maxgap": 3, "canyon": false, "decor": 0, "fog": 0.008, "hint": "Low gravity - floaty jumps, huge gaps"},
	{"name": "Crystal Maze", "hue": 0.45, "sat": 0.45, "val": 0.62, "sky": 0.48, "steer": 12.0, "wind": 0.0, "grav": 1.0, "walls": 0.35, "movers": 0.15, "crumble": 0.15, "maxgap": 2, "canyon": true, "decor": 3, "fog": 0.015, "hint": "Walls, movers and collapsing floors"},
	{"name": "Dream Core", "hue": 0.83, "sat": 0.42, "val": 0.68, "sky": 0.80, "steer": 8.0, "wind": 5.0, "grav": 0.8, "walls": 0.30, "movers": 0.20, "crumble": 0.20, "maxgap": 3, "canyon": false, "decor": 0, "fog": 0.012, "hint": "Everything at once. Final world!"},
]

# Battle pass (free track). Tier N needs N * XP_PER_TIER xp.
const REWARD_NAMES := [
	"Skin: Mint", "Perk: Orb Reach+", "Skin: Sunset", "Perk: Start with Shield",
	"Skin: Violet", "Perk: Score +10%", "Skin: Gold", "Perk: Dream meter fills faster",
	"Skin: Ruby", "Perk: Dash cooldown -1s", "Skin: Ice", "Skin: Rainbow (Legend)",
]
const PERK_TIER := {"reach": 2, "shield": 4, "score": 6, "dream": 8, "dash": 10}
const SKINS := [
	{"name": "Classic", "tier": 0, "ring": Color(0.85, 0.35, 0.6)},
	{"name": "Mint", "tier": 1, "ring": Color(0.35, 0.8, 0.65)},
	{"name": "Sunset", "tier": 3, "ring": Color(0.95, 0.55, 0.3)},
	{"name": "Violet", "tier": 5, "ring": Color(0.6, 0.45, 0.9)},
	{"name": "Gold", "tier": 7, "ring": Color(0.9, 0.75, 0.25)},
	{"name": "Ruby", "tier": 9, "ring": Color(0.85, 0.2, 0.3)},
	{"name": "Ice", "tier": 11, "ring": Color(0.6, 0.85, 1.0)},
	{"name": "Rainbow", "tier": 12, "ring": Color(1, 1, 1)},
]

var state: int = State.MENU
var rows := {}
var next_row := 0
var path_col := 2
var gap_left := 0
var since_gap := 99

var snd: GameAudio
var world: Node3D
var ball: Node3D
var ball_mesh: Node3D
var shield_mesh: Node3D
var phase_mesh: MeshInstance3D
var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D
var psm: ProceduralSkyMaterial
var stars_root: Node3D
var stars_mat: StandardMaterial3D
var ring_mat: StandardMaterial3D
var trail_mat: StandardMaterial3D
var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []

var pos := Vector3(0, BALL_R, -2.0)
var vy := 0.0
var grounded := true
var coyote := 0.0
var jump_buffer := 0.0
var djump_used := false
var over_gap := false
var crashed := false
var target_x := 0.0
var speed := 13.0
var distance := 0.0
var score_f := 0.0
var best := 0
var chain := 0
var chain_timer := 0.0
var dream_meter := 0.0
var dream_time := 0.0
var boost_time := 0.0
var shield := false
var shake := 0.0
var t := 0.0
var dead_t := 0.0
var msg_t := 0.0
var cur_level := 0
var dash_t := 0.0
var dash_cd := 0.0
var phase_t := 0.0
var phase_cd := 0.0
var want_dash := false
var want_phase := false
var calm := false
var slow_motion := false
var day_clock := 0.0
var daylight := 0.72
var night_factor := 0.0
var firework_timer := 0.0
var enemy_spawn_timer := 2.5
var fire_requested := false
var xp := 0
var skin := 0
var sky_top := Color.BLACK
var sky_hor := Color.WHITE

# shared resources
var tile_mesh: BoxMesh
var block_mesh: BoxMesh
var wall_mesh: BoxMesh
var orb_mesh: SphereMesh
var pad_mesh: BoxMesh
var side_mesh: BoxMesh
var pillar_mesh: BoxMesh
var bar_mesh: BoxMesh
var decor_meshes: Array = []
var decor_mats: Array = []
var orb_mat: StandardMaterial3D
var block_mat: StandardMaterial3D
var mover_mat: StandardMaterial3D
var wall_mat: StandardMaterial3D
var pad_mat: StandardMaterial3D
var pad_tile_mat: StandardMaterial3D
var crumble_mat: StandardMaterial3D
var shield_mat: StandardMaterial3D
var gate_mat: StandardMaterial3D

# HUD
var score_lbl: Label
var best_lbl: Label
var chain_lbl: Label
var msg_lbl: Label
var nice_lbl: Label
var nice_t := 0.0
var level_lbl: Label
var ability_lbl: Label
var dream_bar: ProgressBar
var menu_layer: Control
var menu_panel: PanelContainer
var menu_stats_lbl: Label
var menu_skin_btn: Button
var menu_sound_btn: Button


func _ready() -> void:
	randomize()
	snd = GameAudio.new()
	add_child(snd)
	load_save()
	build_env()
	build_assets()
	build_ball()
	cam = Camera3D.new()
	cam.far = 400.0
	cam.fov = 70.0
	add_child(cam)
	cam.current = true
	build_starfield()
	build_hud()
	reset()
	show_menu()
	snd.music(0)


# ---------------------------------------------------------------- helpers

func bio(lv: int) -> Dictionary:
	return BIOMES[lv % BIOMES.size()]


func tier() -> int:
	return mini(floori(float(xp) / XP_PER_TIER), MAX_TIER)


func perk(id: String) -> bool:
	return tier() >= int(PERK_TIER[id])


func add_score(p: float) -> void:
	score_f += p * (1.1 if perk("score") else 1.0)


func multiplier() -> int:
	var m := mini(1 + int(chain / 4.0), 8)
	return m * (2 if dream_time > 0.0 else 1)


# ---------------------------------------------------------------- setup

func build_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	psm = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.65, 0.8)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.012
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_color = Color(1.0, 0.92, 0.85)
	sun.light_energy = 0.7
	sun.shadow_enabled = true
	add_child(sun)
	world = Node3D.new()
	add_child(world)


func build_starfield() -> void:
	stars_root = Node3D.new()
	cam.add_child(stars_root)
	stars_mat = StandardMaterial3D.new()
	stars_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stars_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stars_mat.albedo_color = Color(0.8, 0.9, 1.0, 0.0)
	stars_mat.emission_enabled = true
	stars_mat.emission = Color(0.55, 0.75, 1.0)
	stars_mat.emission_energy_multiplier = 1.5
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.18
	star_mesh.height = 0.36
	star_mesh.radial_segments = 5
	star_mesh.rings = 3
	for i in 90:
		var star := MeshInstance3D.new()
		star.mesh = star_mesh
		star.material_override = stars_mat
		star.position = Vector3(randf_range(-65.0, 65.0), randf_range(-35.0, 45.0), randf_range(-100.0, -135.0))
		star.scale = Vector3.ONE * randf_range(0.7, 1.8)
		stars_root.add_child(star)


func glow_mat(col: Color, energy := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


func build_assets() -> void:
	tile_mesh = BoxMesh.new()
	tile_mesh.size = Vector3(TILE_W - 0.08, 0.4, TILE_L - 0.08)
	block_mesh = BoxMesh.new()
	block_mesh.size = Vector3(1.6, 1.0, 1.2)
	wall_mesh = BoxMesh.new()
	wall_mesh.size = Vector3(1.9, 6.0, 0.8)
	orb_mesh = SphereMesh.new()
	orb_mesh.radius = 0.42
	orb_mesh.height = 0.84
	pad_mesh = BoxMesh.new()
	pad_mesh.size = Vector3(1.4, 0.06, 2.4)
	side_mesh = BoxMesh.new()
	side_mesh.size = Vector3(2.5, 7.0, TILE_L - 0.05)
	pillar_mesh = BoxMesh.new()
	pillar_mesh.size = Vector3(0.5, 6.0, 0.5)
	bar_mesh = BoxMesh.new()
	bar_mesh.size = Vector3(HALF_W * 2.0 + 1.0, 0.3, 0.4)
	var sp := SphereMesh.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(1.5, 3.0, 1.5)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.2
	cone.height = 3.0
	var pr := PrismMesh.new()
	decor_meshes = [sp, bx, cone, pr]
	for b in BIOMES:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color.from_hsv(float(b["hue"]), 0.3, 0.8, 0.2)
		decor_mats.append(m)
	orb_mat = glow_mat(Color(0.95, 0.85, 0.35), 1.1)
	block_mat = glow_mat(Color(0.85, 0.25, 0.5), 0.6)
	mover_mat = glow_mat(Color(0.9, 0.5, 0.2), 0.7)
	wall_mat = StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.32, 0.28, 0.45)
	pad_mat = glow_mat(Color(0.35, 0.85, 0.9), 1.4)
	pad_tile_mat = glow_mat(Color(0.12, 0.4, 0.5), 0.5)
	crumble_mat = glow_mat(Color(0.7, 0.38, 0.2), 0.3)
	shield_mat = glow_mat(Color(0.45, 0.75, 0.95), 1.2)
	gate_mat = glow_mat(Color(0.85, 0.8, 1.0), 0.7)


func build_ball() -> void:
	ball = Node3D.new()
	add_child(ball)
	ball_mesh = Node3D.new()
	ball.add_child(ball_mesh)
	var sph := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = BALL_R
	sm.height = BALL_R * 2.0
	sph.mesh = sm
	sph.material_override = glow_mat(Color(0.9, 0.9, 0.95), 0.2)
	ball_mesh.add_child(sph)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = BALL_R - 0.02
	tm.outer_radius = BALL_R + 0.05
	ring.mesh = tm
	ring.rotation_degrees.x = 90.0
	ring_mat = glow_mat(Color(0.85, 0.35, 0.6), 1.0)
	ring.material_override = ring_mat
	ball_mesh.add_child(ring)
	for s in [1.0, -1.0]:
		var dot := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(0.3, 0.12, 0.3)
		dot.mesh = dm
		dot.position = Vector3(0, BALL_R * s, 0)
		dot.material_override = glow_mat(Color(0.35, 0.8, 0.9), 1.0)
		ball_mesh.add_child(dot)
	shield_mesh = make_shield_model(Color(0.4, 0.8, 1.0))
	ball.add_child(shield_mesh)
	phase_mesh = make_aura(Color(0.75, 0.55, 1.0, 0.35))
	ball.add_child(phase_mesh)
	var tr := CPUParticles3D.new()
	tr.amount = 30
	tr.lifetime = 0.6
	tr.local_coords = false
	tr.direction = Vector3(0, 0.2, 1)
	tr.spread = 25.0
	tr.initial_velocity_min = 1.0
	tr.initial_velocity_max = 3.0
	tr.gravity = Vector3.ZERO
	var pm := SphereMesh.new()
	pm.radius = 0.07
	pm.height = 0.14
	trail_mat = StandardMaterial3D.new()
	trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_mat.albedo_color = Color(0.85, 0.5, 0.75)
	pm.material = trail_mat
	tr.mesh = pm
	ball.add_child(tr)
	apply_skin()


func make_shield_model(col: Color) -> Node3D:
	var shield_root := Node3D.new()
	var shield_color := col
	shield_color.a = 0.72
	var face_material := StandardMaterial3D.new()
	face_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	face_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	face_material.albedo_color = shield_color
	face_material.emission_enabled = true
	face_material.emission = col
	face_material.emission_energy_multiplier = 0.55

	var face := MeshInstance3D.new()
	var face_mesh := PrismMesh.new()
	face_mesh.size = Vector3(1.3, 1.5, 0.16)
	face.mesh = face_mesh
	face.material_override = face_material
	face.position.y = 0.05
	shield_root.add_child(face)

	var rim_material := glow_mat(col.lightened(0.2), 1.5)
	var outline_points := [
		Vector3(0.0, 0.85, 0.0),
		Vector3(0.7, 0.48, 0.0),
		Vector3(0.58, -0.26, 0.0),
		Vector3(0.0, -0.78, 0.0),
		Vector3(-0.58, -0.26, 0.0),
		Vector3(-0.7, 0.48, 0.0),
		Vector3(0.0, 0.85, 0.0),
	]
	for point_index in range(outline_points.size() - 1):
		var start: Vector3 = outline_points[point_index]
		var finish: Vector3 = outline_points[point_index + 1]
		var edge := MeshInstance3D.new()
		var edge_mesh := BoxMesh.new()
		edge_mesh.size = Vector3(0.075, start.distance_to(finish), 0.11)
		edge.mesh = edge_mesh
		edge.material_override = rim_material
		edge.position = (start + finish) * 0.5
		edge.rotation.z = atan2(finish.y - start.y, finish.x - start.x) - PI / 2.0
		shield_root.add_child(edge)

	var emblem := MeshInstance3D.new()
	var emblem_mesh := SphereMesh.new()
	emblem_mesh.radius = 0.19
	emblem_mesh.height = 0.38
	emblem.mesh = emblem_mesh
	emblem.material_override = glow_mat(Color(0.9, 0.98, 1.0), 1.8)
	emblem.position = Vector3(0.0, 0.02, -0.12)
	shield_root.add_child(emblem)
	shield_root.visible = false
	return shield_root


func make_aura(col: Color) -> MeshInstance3D:
	var aura := MeshInstance3D.new()
	var aura_mesh := SphereMesh.new()
	aura_mesh.radius = 0.85
	aura_mesh.height = 1.7
	aura.mesh = aura_mesh
	var aura_material := StandardMaterial3D.new()
	aura_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_material.albedo_color = col
	aura.material_override = aura_material
	aura.visible = false
	return aura


func apply_skin() -> void:
	var c: Color = SKINS[skin]["ring"]
	ring_mat.albedo_color = c
	ring_mat.emission = c
	trail_mat.albedo_color = c.lightened(0.2)


func make_label(parent: Node, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.15, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func make_menu_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 48)
	button.add_theme_font_size_override("font_size", 18)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.20, 0.23, 0.38, 0.96)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 14.0
	normal.content_margin_right = 14.0
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.30, 0.34, 0.54, 1.0)
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.15, 0.18, 0.30, 1.0)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color(0.94, 0.95, 1.0))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	return button


func build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	score_lbl = make_label(layer, 32)
	score_lbl.position = Vector2(24, 14)
	best_lbl = make_label(layer, 20)
	best_lbl.position = Vector2(24, 58)
	chain_lbl = make_label(layer, 36)
	chain_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	chain_lbl.offset_top = 14
	chain_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_lbl = make_label(layer, 22)
	level_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	level_lbl.offset_top = 14
	level_lbl.offset_right = -24
	level_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	msg_lbl = make_label(layer, 25)
	msg_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	msg_lbl.offset_top = 145.0
	msg_lbl.offset_bottom = 390.0
	msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	nice_lbl = make_label(layer, 22)
	nice_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	nice_lbl.offset_top = 82.0
	nice_lbl.offset_bottom = 116.0
	nice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nice_lbl.add_theme_color_override("font_color", Color(0.7, 1.0, 1.0))
	nice_lbl.modulate.a = 0.0
	ability_lbl = make_label(layer, 20)
	ability_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	ability_lbl.offset_left = 24
	ability_lbl.offset_top = -150
	ability_lbl.offset_bottom = -52
	ability_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	dream_bar = ProgressBar.new()
	dream_bar.show_percentage = false
	dream_bar.max_value = 100.0
	dream_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dream_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dream_bar.offset_left = 200
	dream_bar.offset_right = -200
	dream_bar.offset_top = -38
	dream_bar.offset_bottom = -14
	layer.add_child(dream_bar)

	menu_layer = Control.new()
	menu_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(menu_layer)
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.035, 0.025, 0.09, 0.58)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(backdrop)

	menu_panel = PanelContainer.new()
	menu_panel.set_anchors_preset(Control.PRESET_CENTER)
	menu_panel.offset_left = -280.0
	menu_panel.offset_top = -250.0
	menu_panel.offset_right = 280.0
	menu_panel.offset_bottom = 250.0
	menu_panel.custom_minimum_size = Vector2(560, 500)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.075, 0.075, 0.15, 0.97)
	panel_style.border_color = Color(0.55, 0.48, 0.9, 0.75)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(22)
	panel_style.content_margin_left = 32.0
	panel_style.content_margin_right = 32.0
	panel_style.content_margin_top = 25.0
	panel_style.content_margin_bottom = 25.0
	menu_panel.add_theme_stylebox_override("panel", panel_style)
	menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	menu_layer.add_child(menu_panel)

	var menu_content := VBoxContainer.new()
	menu_content.add_theme_constant_override("separation", 13)
	menu_panel.add_child(menu_content)

	var title := make_label(menu_content, 42)
	title.text = "DREAM ROLL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.92, 0.82, 1.0))
	var subtitle := make_label(menu_content, 16)
	subtitle.text = "A dreamy endless run through ten changing worlds"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", Color(0.72, 0.76, 0.9))
	var separator := HSeparator.new()
	menu_content.add_child(separator)
	menu_stats_lbl = make_label(menu_content, 17)
	menu_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_stats_lbl.add_theme_color_override("font_color", Color(0.9, 0.88, 1.0))
	var controls := make_label(menu_content, 15)
	controls.text = "MOVE  A / D or mouse     JUMP  Space or click\nSLOW MOTION  G     SHOOT  F     DASH  Shift\nDAY -> NIGHT, STARS & FIREWORKS     SOUND  M     SKIN  B"
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_theme_color_override("font_color", Color(0.70, 0.75, 0.88))
	var start_button := make_menu_button("START RUN")
	start_button.add_theme_stylebox_override("normal", _menu_button_style(Color(0.40, 0.25, 0.72, 1.0)))
	start_button.add_theme_stylebox_override("hover", _menu_button_style(Color(0.53, 0.35, 0.88, 1.0)))
	start_button.pressed.connect(start_game)
	menu_content.add_child(start_button)
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 12)
	menu_content.add_child(options)
	menu_skin_btn = make_menu_button("")
	menu_skin_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_skin_btn.pressed.connect(cycle_skin)
	options.add_child(menu_skin_btn)
	menu_sound_btn = make_menu_button("")
	menu_sound_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_sound_btn.pressed.connect(_toggle_sound)
	options.add_child(menu_sound_btn)
	menu_layer.visible = false


func _menu_button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(10)
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _toggle_sound() -> void:
	snd.toggle_mute()
	show_menu()


# ---------------------------------------------------------------- level generation

func gen_row(i: int) -> void:
	var lvl := floori(float(i) / ROWS_PER_LEVEL)
	var j := i % ROWS_PER_LEVEL
	var b := bio(lvl)
	var d := clampf((lvl + float(j) / ROWS_PER_LEVEL) / 9.0, 0.0, 1.0)
	var cells: Array = []
	for c in COLS:
		cells.append(FLOOR)
	var extras: Array = []
	if j < 6:
		pass # safe entry rows at the start of every world
	elif gap_left > 0 or (since_gap > 3 and randf() < 0.08 + 0.16 * d):
		if gap_left == 0:
			gap_left = 1
			var mg: int = b["maxgap"]
			if mg > 1 and randf() < 0.25 + 0.4 * d:
				gap_left = randi_range(2, mg)
		gap_left -= 1
		since_gap = 0
		for c in COLS:
			cells[c] = EMPTY
		if randf() < 0.85:
			extras.append([path_col, 2.4])
	else:
		since_gap += 1
		var prev := path_col
		if randf() < 0.4:
			path_col = clampi(path_col + (1 if randf() < 0.5 else -1), 0, COLS - 1)
		if since_gap > 2:
			var hole_p := 0.05 + 0.25 * d
			for c in COLS:
				if c == path_col or c == prev:
					continue
				var k := 2.0 if absi(c - path_col) > 1 else 0.6
				if randf() < hole_p * k:
					cells[c] = EMPTY
			var crumble_p: float = b["crumble"]
			if crumble_p > 0.0:
				for c in COLS:
					if c != path_col and c != prev and cells[c] == FLOOR and randf() < crumble_p * (0.5 + d):
						cells[c] = CRUMBLE
			var wall_p: float = b["walls"]
			if wall_p > 0.0 and randf() < wall_p * (0.4 + 0.6 * d):
				var w := randi_range(1, 3)
				var s := randi_range(0, COLS - w)
				for c in range(s, s + w):
					if c != path_col and c != prev and cells[c] != EMPTY:
						cells[c] = WALL
			if i > 12 and randf() < 0.06 + 0.14 * d:
				var bc := path_col if randf() < 0.4 else randi() % COLS
				if cells[bc] == FLOOR:
					cells[bc] = BLOCK
			var mover_p: float = b["movers"]
			if mover_p > 0.0 and cells[path_col] == FLOOR and randf() < mover_p * (0.4 + 0.6 * d):
				cells[path_col] = MOVER
		if cells[path_col] == FLOOR:
			var r := randf()
			if r < 0.55:
				cells[path_col] = ORB
			elif r < 0.595 and i > 10:
				cells[path_col] = BOOST
			elif r < 0.615 and i > 15:
				cells[path_col] = SHIELD
		var nb := path_col + (1 if randf() < 0.5 else -1)
		if nb >= 0 and nb < COLS and cells[nb] == FLOOR and randf() < 0.12:
			cells[nb] = ORB
	build_row(i, cells, extras)


func set_row_color(mat: StandardMaterial3D, hue: float, sat: float, val: float, i: int) -> void:
	var v := val if i % 2 == 0 else val * 0.82
	mat.albedo_color = Color.from_hsv(fposmod(hue, 1.0), sat, v)
	mat.emission = Color.from_hsv(fposmod(hue, 1.0), sat, 0.6)


func add_item(holder: Node3D, items: Array, type: int, mesh: Mesh, mat: Material, p: Vector3) -> Dictionary:
	var n := Node3D.new()
	n.position = p
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.material_override = mat
	n.add_child(body)

	match type:
		ORB:
			var ring := MeshInstance3D.new()
			var ring_mesh := TorusMesh.new()
			ring_mesh.inner_radius = 0.35
			ring_mesh.outer_radius = 0.41
			ring.mesh = ring_mesh
			ring.material_override = glow_mat(Color(1.0, 0.95, 0.6), 1.7)
			ring.rotation_degrees.x = 90.0
			n.add_child(ring)
		BOOST:
			var core := MeshInstance3D.new()
			var core_mesh := CylinderMesh.new()
			core_mesh.top_radius = 0.12
			core_mesh.bottom_radius = 0.3
			core_mesh.height = 0.8
			core.mesh = core_mesh
			core.material_override = glow_mat(Color(0.55, 1.0, 1.0), 1.6)
			core.position.y = 0.45
			n.add_child(core)
		BLOCK, MOVER:
			var stripe := MeshInstance3D.new()
			var stripe_mesh := BoxMesh.new()
			stripe_mesh.size = Vector3(1.65, 0.12, 1.25)
			stripe.mesh = stripe_mesh
			stripe.material_override = glow_mat(Color(1.0, 0.72, 0.9), 1.0)
			stripe.position.y = 0.18
			n.add_child(stripe)
		WALL:
			var trim := MeshInstance3D.new()
			var trim_mesh := BoxMesh.new()
			trim_mesh.size = Vector3(1.96, 0.16, 0.85)
			trim.mesh = trim_mesh
			trim.material_override = gate_mat
			trim.position.y = 2.85
			n.add_child(trim)

	holder.add_child(n)
	var it := {"type": type, "node": n, "pos": p, "alive": true, "base": p.x, "phase": randf() * TAU}
	items.append(it)
	return it


func add_shield_item(holder: Node3D, items: Array, p: Vector3) -> Dictionary:
	var n := make_shield_model(Color(0.45, 0.78, 1.0))
	n.position = p
	n.scale = Vector3.ONE * 0.62
	n.visible = true
	holder.add_child(n)
	var it := {"type": SHIELD, "node": n, "pos": p, "alive": true, "base": p.x, "phase": randf() * TAU}
	items.append(it)
	return it


func add_box(holder: Node3D, mesh: Mesh, mat: Material, p: Vector3) -> void:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = p
	holder.add_child(n)


func build_row(i: int, cells: Array, extras: Array) -> void:
	var lvl := floori(float(i) / ROWS_PER_LEVEL)
	var b := bio(lvl)
	var holder := Node3D.new()
	world.add_child(holder)
	var hue: float = float(b["hue"]) + float(i % ROWS_PER_LEVEL) * 0.0008
	var sat: float = b["sat"]
	var val: float = b["val"]
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission_energy_multiplier = 0.12
	set_row_color(mat, hue, sat, val, i)
	var zc := -(i * TILE_L + TILE_L * 0.5)
	var items: Array = []
	var tiles: Array = []
	for c in COLS:
		tiles.append(null)
		var ty: int = cells[c]
		if ty == EMPTY:
			continue
		var x := (c - COLS * 0.5 + 0.5) * TILE_W
		var tile := MeshInstance3D.new()
		tile.mesh = tile_mesh
		if ty == BOOST:
			tile.material_override = pad_tile_mat
		elif ty == CRUMBLE:
			tile.material_override = crumble_mat
		else:
			tile.material_override = mat
		tile.position = Vector3(x, -0.2, zc)
		holder.add_child(tile)
		tiles[c] = tile
		match ty:
			ORB:
				add_item(holder, items, ORB, orb_mesh, orb_mat, Vector3(x, 1.0, zc))
			BOOST:
				add_item(holder, items, BOOST, pad_mesh, pad_mat, Vector3(x, 0.05, zc))
			BLOCK:
				add_item(holder, items, BLOCK, block_mesh, block_mat, Vector3(x, 0.5, zc))
			SHIELD:
				add_shield_item(holder, items, Vector3(x, 1.1, zc))
			WALL:
				add_item(holder, items, WALL, wall_mesh, wall_mat, Vector3(x, 3.0, zc))
			MOVER:
				add_item(holder, items, MOVER, block_mesh, mover_mat, Vector3(x, 0.5, zc))
	for e in extras:
		var ex := (int(e[0]) - COLS * 0.5 + 0.5) * TILE_W
		add_item(holder, items, ORB, orb_mesh, orb_mat, Vector3(ex, float(e[1]), zc))
	if bool(b["canyon"]):
		add_box(holder, side_mesh, mat, Vector3(-(HALF_W + 1.4), 3.0, zc))
		add_box(holder, side_mesh, mat, Vector3(HALF_W + 1.4, 3.0, zc))
	if i > 0 and i % ROWS_PER_LEVEL == 0:
		add_box(holder, pillar_mesh, gate_mat, Vector3(-(HALF_W + 0.3), 3.0, zc))
		add_box(holder, pillar_mesh, gate_mat, Vector3(HALF_W + 0.3, 3.0, zc))
		add_box(holder, bar_mesh, gate_mat, Vector3(0, 6.0, zc))
	if randf() < 0.22:
		var side := -1.0 if randf() < 0.5 else 1.0
		var dc := MeshInstance3D.new()
		var di: int = b["decor"]
		dc.mesh = decor_meshes[di]
		dc.material_override = decor_mats[lvl % BIOMES.size()]
		dc.position = Vector3(side * randf_range(14.0, 45.0), randf_range(-6.0, 20.0), zc)
		dc.scale = Vector3.ONE * randf_range(1.5, 6.0)
		dc.rotation = Vector3(randf() * 0.5, randf() * TAU, randf() * 0.5)
		holder.add_child(dc)
	rows[i] = {"cells": cells, "holder": holder, "items": items, "tiles": tiles, "mat": mat,
		"hue": hue, "sat": sat, "val": val, "dropped": false}


func ensure_rows() -> void:
	var r := int(floor(-pos.z / TILE_L))
	while next_row <= r + AHEAD_ROWS:
		gen_row(next_row)
		next_row += 1
	for k in rows.keys():
		if k < r - BEHIND_ROWS:
			free_row(k)


func free_row(k: int) -> void:
	rows[k].holder.queue_free()
	rows.erase(k)


func drop_row(k: int) -> void:
	var row: Dictionary = rows[k]
	row["dropped"] = true
	for c in COLS:
		if row["cells"][c] == CRUMBLE:
			row["cells"][c] = EMPTY
			var n: Node3D = row["tiles"][c]
			if n != null:
				var tw := create_tween()
				tw.tween_property(n, "position:y", -12.0, 0.9)


# ---------------------------------------------------------------- game flow

func reset() -> void:
	for k in rows.keys():
		free_row(k)
	next_row = 0
	path_col = 2
	gap_left = 0
	since_gap = 99
	pos = Vector3(0, BALL_R, -2.0)
	vy = 0.0
	grounded = true
	djump_used = false
	over_gap = false
	crashed = false
	target_x = 0.0
	speed = 13.0
	distance = 0.0
	score_f = 0.0
	chain = 0
	chain_timer = 0.0
	dream_meter = 0.0
	dream_time = 0.0
	boost_time = 0.0
	dash_t = 0.0
	dash_cd = 0.0
	phase_t = 0.0
	phase_cd = 0.0
	want_dash = false
	want_phase = false
	slow_motion = false
	day_clock = 0.0
	daylight = 0.72
	night_factor = 0.0
	firework_timer = 0.0
	enemy_spawn_timer = 2.5
	fire_requested = false
	for enemy in enemies:
		enemy["node"].queue_free()
	enemies.clear()
	for projectile in projectiles:
		projectile["node"].queue_free()
	projectiles.clear()
	cur_level = 0
	shield = perk("shield")
	shake = 0.0
	ball.visible = true
	ball.position = pos
	shield_mesh.visible = shield
	phase_mesh.visible = false
	ball_mesh.scale = Vector3.ONE
	apply_glow()
	var b := bio(0)
	sky_top = Color.from_hsv(float(b["sky"]), 0.55, 0.32)
	sky_hor = Color.from_hsv(fposmod(float(b["sky"]) + 0.05, 1.0), 0.35, 0.72)
	ensure_rows()


func apply_glow() -> void:
	env.glow_enabled = not calm
	env.glow_intensity = 0.6 if dream_time > 0.0 else 0.3


func bp_text() -> String:
	var tr := tier()
	var line := "BATTLE PASS   Tier %d / %d" % [tr, MAX_TIER]
	if tr < MAX_TIER:
		line += "   (%d / %d XP)\nNext: %s" % [xp - tr * XP_PER_TIER, XP_PER_TIER, REWARD_NAMES[tr]]
	else:
		line += "   - COMPLETE"
	line += "\n[B] Skin: %s     [M] Sound: %s" % [SKINS[skin]["name"], "OFF" if snd.muted else "ON"]
	return line


func show_menu() -> void:
	state = State.MENU
	snd.idle = true
	msg_lbl.text = ""
	menu_stats_lbl.text = "BEST SCORE   %d      %s" % [best, bp_text()]
	menu_skin_btn.text = "SKIN  %s  [B]" % SKINS[skin]["name"]
	menu_sound_btn.text = "SOUND  %s  [M]" % ("OFF" if snd.muted else "ON")
	menu_layer.visible = true


func start_game() -> void:
	state = State.PLAYING
	menu_layer.visible = false
	snd.idle = false
	snd.duck(false)
	snd.sfx("start")
	snd.music(0)
	msg_t = 0.0
	msg_lbl.modulate.a = 0.0
	popup("WORLD 1  -  %s\n%s" % [bio(0)["name"], bio(0)["hint"]], Color(0.9, 0.95, 1.0), 3.0)


func die(fell: bool) -> void:
	if state != State.PLAYING:
		return
	state = State.DEAD
	dead_t = 0.0
	shake = 1.0
	crashed = not fell
	snd.idle = true
	snd.duck(true)
	snd.dream(false)
	snd.sfx("fall" if fell else "crash")
	if crashed:
		burst(pos, Color(0.9, 0.4, 0.7), 30)
		ball.visible = false
	var sc := int(score_f)
	var new_best := sc > best
	best = maxi(best, sc)
	if new_best:
		snd.sfx_delayed("levelup", 0.95)
	var gain := int(score_f / 40.0) + cur_level * 100
	var old_t := tier()
	xp += gain
	var new_t := tier()
	save_game()
	var bp := "+%d XP" % gain
	for k in range(old_t, new_t):
		bp += "\nTIER %d UNLOCKED: %s" % [k + 1, REWARD_NAMES[k]]
	msg_lbl.add_theme_color_override("font_color", Color.WHITE)
	msg_lbl.modulate.a = 1.0
	msg_lbl.text = ("FELL INTO THE VOID" if fell else "CRASHED") + "\nSCORE %d%s   -   reached world %d\n\n%s\n\n%s\n\nClick to try again" % [
		sc, "  (NEW BEST!)" if new_best else "", cur_level + 1, bp, bp_text()]


func popup(txt: String, col: Color = Color.WHITE, dur: float = 1.0) -> void:
	msg_lbl.text = txt
	msg_lbl.add_theme_color_override("font_color", col)
	msg_t = dur
	msg_lbl.modulate.a = 1.0


func level_up(lvl: int) -> void:
	cur_level = lvl
	snd.sfx("levelup")
	snd.music(lvl)
	var b := bio(lvl)
	if lvl == LEVELS:
		add_score(2000.0)
		popup("ALL %d WORLDS CLEARED!\nEndless mode - worlds repeat, harder" % LEVELS, Color(1.0, 0.95, 0.7), 4.0)
	else:
		add_score(500.0)
		popup("WORLD %d  -  %s\n%s" % [lvl % LEVELS + 1, b["name"], b["hint"]], Color(0.9, 0.95, 1.0), 3.5)
	shake = maxf(shake, 0.3)


func start_dream() -> void:
	snd.sfx("dream")
	snd.dream(true)
	dream_time = DREAM_LEN
	dream_meter = 100.0
	apply_glow()
	shake = maxf(shake, 0.3)
	popup("DREAM MODE!\nx2 score - orb magnet - unstoppable", Color(1.0, 0.9, 1.0), 1.5)


func end_dream() -> void:
	snd.sfx("dreamend")
	snd.dream(false)
	dream_time = 0.0
	dream_meter = 0.0
	apply_glow()
	for k in rows.keys():
		var rw: Dictionary = rows[k]
		set_row_color(rw["mat"], rw["hue"], rw["sat"], rw["val"], k)


func burst(p: Vector3, col: Color, n: int = 24) -> void:
	var cp := CPUParticles3D.new()
	cp.one_shot = true
	cp.explosiveness = 1.0
	cp.amount = n
	cp.lifetime = 0.7
	cp.direction = Vector3.UP
	cp.spread = 180.0
	cp.initial_velocity_min = 3.0
	cp.initial_velocity_max = 7.0
	cp.gravity = Vector3(0, -12, 0)
	var m := SphereMesh.new()
	m.radius = 0.09
	m.height = 0.18
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	m.material = mat
	cp.mesh = m
	cp.position = p
	add_child(cp)
	cp.emitting = true
	get_tree().create_timer(1.5).timeout.connect(cp.queue_free)


# ---------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and state == State.PLAYING:
		var w := get_viewport().get_visible_rect().size.x
		target_x = clampf(target_x + event.relative.x / w * MAX_X * 2.0, -MAX_X, MAX_X)
	var jump := false
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			jump = state != State.MENU or not menu_panel.get_global_rect().has_point(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			want_dash = true
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if kc == KEY_SPACE or kc == KEY_UP or kc == KEY_W:
			jump = true
		elif kc == KEY_SHIFT:
			want_dash = true
		elif kc == KEY_Q or kc == KEY_E:
			want_phase = true
		elif kc == KEY_G and state == State.PLAYING:
			slow_motion = not slow_motion
			popup("SLOW MOTION %s" % ("ON" if slow_motion else "OFF"), Color(0.8, 0.9, 1.0), 0.9)
		elif kc == KEY_F and state == State.PLAYING:
			fire_requested = true
		elif kc == KEY_C:
			calm = not calm
			apply_glow()
		elif kc == KEY_M:
			snd.toggle_mute()
			if state == State.MENU:
				show_menu()
			elif state == State.PLAYING:
				popup("SOUND OFF" if snd.muted else "SOUND ON", Color.WHITE, 0.8)
		elif kc == KEY_B and state != State.PLAYING:
			cycle_skin()
	if not jump:
		return
	match state:
		State.MENU:
			start_game()
		State.DEAD:
			if dead_t > 0.6:
				reset()
				start_game()
		State.PLAYING:
			jump_buffer = 0.15


func cycle_skin() -> void:
	var n := SKINS.size()
	for step in range(1, n + 1):
		var k := (skin + step) % n
		if tier() >= int(SKINS[k]["tier"]):
			skin = k
			break
	apply_skin()
	save_game()
	if state == State.MENU:
		show_menu()


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	t += delta
	if state == State.PLAYING:
		day_clock += delta
		update_day_night(delta)
		update_play(delta * (0.35 if slow_motion else 1.0))
	elif state == State.DEAD:
		dead_t += delta
		if not crashed:
			vy -= GRAVITY * delta
			pos.y += vy * delta
			ball.position = pos
	else:
		ball_mesh.rotate_x(-delta * 2.0)
	if state != State.PLAYING:
		snd.roll(0.0, false)
	if SKINS[skin]["name"] == "Rainbow":
		var rc := Color.from_hsv(fposmod(t * 0.08, 1.0), 0.5, 0.9)
		ring_mat.albedo_color = rc
		ring_mat.emission = rc
		trail_mat.albedo_color = rc
	update_sky(delta)
	update_camera(delta)
	update_hud(delta)
	if nice_t > 0.0:
		nice_t = maxf(nice_t - delta, 0.0)
		nice_lbl.modulate.a = minf(nice_t * 2.5, 1.0)
	else:
		nice_lbl.modulate.a = 0.0


func update_play(delta: float) -> void:
	var b := bio(cur_level)
	var base := 13.0 + minf(distance / (ROWS_PER_LEVEL * TILE_L) * 1.3, 16.0)
	var m := 1.0
	if boost_time > 0.0:
		boost_time -= delta
		m = 1.5
	if dream_time > 0.0:
		dream_time -= delta
		m = maxf(m, 1.3)
		if dream_time <= 0.0:
			end_dream()

	# abilities
	if want_dash:
		want_dash = false
		if cur_level >= 2 and dash_cd <= 0.0 and dash_t <= 0.0:
			dash_t = 0.35
			dash_cd = 3.5 - (1.0 if perk("dash") else 0.0)
			shake = maxf(shake, 0.2)
			burst(pos, Color(0.6, 0.9, 1.0), 10)
			snd.sfx("dash")
	if want_phase:
		want_phase = false
		if cur_level >= 5 and phase_cd <= 0.0 and phase_t <= 0.0:
			phase_t = 1.3
			phase_cd = 9.0
			snd.sfx("phase")
	dash_cd = maxf(dash_cd - delta, 0.0)
	phase_cd = maxf(phase_cd - delta, 0.0)
	if dash_t > 0.0:
		dash_t -= delta
		m = maxf(m, 2.0)
	if phase_t > 0.0:
		phase_t -= delta
	phase_mesh.visible = phase_t > 0.0
	update_combat(delta)

	speed = lerpf(speed, base * m, (8.0 if dash_t > 0.0 else 3.0) * delta)
	pos.z -= speed * delta
	distance += speed * delta
	add_score(speed * delta * 0.4 * (2.0 if dream_time > 0.0 else 1.0))

	# steering (ice = slow response, wind = drift)
	var kb := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb += 1.0
	target_x = clampf(target_x + kb * 14.0 * delta, -MAX_X, MAX_X)
	var rate: float = b["steer"]
	pos.x = lerpf(pos.x, target_x, 1.0 - exp(-rate * delta))
	var wind: float = b["wind"]
	if wind > 0.0:
		pos.x += wind * sin(t * 0.5) * delta
	pos.x = clampf(pos.x, -MAX_X, MAX_X)

	var r := int(floor(-pos.z / TILE_L))
	var c := clampi(int(floor((pos.x + HALF_W) / TILE_W)), 0, COLS - 1)
	var lvl := floori(float(r) / ROWS_PER_LEVEL)
	if lvl > cur_level:
		level_up(lvl)
	var cell := EMPTY
	if rows.has(r):
		cell = rows[r]["cells"][c]
	if rows.has(r + 4) and not rows[r + 4]["dropped"]:
		drop_row(r + 4)

	# jumping
	jump_buffer = maxf(jump_buffer - delta, 0.0)
	coyote = maxf(coyote - delta, 0.0)
	if grounded:
		coyote = 0.12
	if jump_buffer > 0.0:
		if coyote > 0.0:
			vy = JUMP_V
			grounded = false
			coyote = 0.0
			jump_buffer = 0.0
			burst(pos - Vector3(0, 0.4, 0), Color(0.9, 0.9, 1.0), 6)
			snd.sfx("jump", randf_range(0.96, 1.06))
		elif cur_level >= 1 and not djump_used and not grounded:
			vy = JUMP_V * 0.92
			djump_used = true
			jump_buffer = 0.0
			burst(pos - Vector3(0, 0.4, 0), Color(0.7, 0.85, 1.0), 10)
			snd.sfx("djump")
	vy -= GRAVITY * float(b["grav"]) * delta
	pos.y += vy * delta

	var was_grounded := grounded
	grounded = false
	if cell != EMPTY and vy <= 0.0 and pos.y <= BALL_R and pos.y > -0.3:
		pos.y = BALL_R
		vy = 0.0
		grounded = true
		djump_used = false
		if not was_grounded:
			land()
	if not grounded and cell == EMPTY and pos.y > 0.4:
		over_gap = true

	ball.position = pos
	snd.roll(speed, grounded)
	ball_mesh.rotate_x(-speed * delta / BALL_R)
	ball_mesh.scale = Vector3.ONE * (0.8 if phase_t > 0.0 else 1.0)
	shield_mesh.visible = shield

	update_movers(r)
	check_items()
	ensure_rows()

	chain_timer -= delta
	if chain_timer <= 0.0 and chain > 0:
		chain = 0
	if chain == 0 and dream_time <= 0.0:
		dream_meter = maxf(dream_meter - 3.0 * delta, 0.0)
	if dream_time > 0.0:
		for k in rows.keys():
			var rw: Dictionary = rows[k]
			set_row_color(rw["mat"], rw["hue"] + t * 0.04, rw["sat"], rw["val"], k)
	for k in range(r - 1, r + 12):
		if rows.has(k):
			for it in rows[k]["items"]:
				if it["alive"] and it["type"] == ORB:
					it["node"].rotate_y(delta * 3.0)
	if pos.y < -8.0:
		die(true)


func land() -> void:
	burst(pos - Vector3(0, 0.4, 0), Color(0.9, 0.9, 1.0), 6)
	snd.sfx("land", randf_range(0.9, 1.1), -4.0)
	if over_gap:
		over_gap = false
		chain += 3
		chain_timer = 2.0
		var pts := 50 * multiplier()
		add_score(pts)
		snd.sfx("nice")
		nice_lbl.text = "NICE JUMP  +%d" % pts
		nice_t = 1.2
		nice_lbl.modulate.a = 1.0
		shake = maxf(shake, 0.2)


func update_movers(r: int) -> void:
	for k in range(r - 1, r + 6):
		if not rows.has(k):
			continue
		for it in rows[k]["items"]:
			if it["type"] == MOVER and it["alive"]:
				var p: Vector3 = it["pos"]
				p.x = clampf(float(it["base"]) + sin(t * 1.8 + float(it["phase"])) * 2.2, -MAX_X, MAX_X)
				it["pos"] = p
				it["node"].position = p


func check_items() -> void:
	var r := int(floor(-pos.z / TILE_L))
	for ri in [r - 1, r, r + 1]:
		if not rows.has(ri):
			continue
		for it in rows[ri]["items"]:
			if not it["alive"]:
				continue
			var p: Vector3 = it["pos"]
			var dist := pos.distance_to(p)
			match it["type"]:
				BLOCK, MOVER:
					if absf(pos.x - p.x) < 1.35 and absf(pos.z - p.z) < 1.0 and pos.y < 1.5:
						hit_hazard(it)
				WALL:
					if absf(pos.x - p.x) < 1.3 and absf(pos.z - p.z) < 1.1 and pos.y < 6.5:
						hit_hazard(it)
				ORB:
					var reach := 1.2 + (0.5 if perk("reach") else 0.0)
					if dream_time > 0.0:
						reach = 5.0
					if dist < reach:
						collect_orb(it)
				BOOST:
					if absf(pos.x - p.x) < 1.0 and absf(pos.z - p.z) < 2.0 and pos.y < 1.4:
						it["alive"] = false
						it["node"].visible = false
						boost_time = 2.0
						chain += 2
						chain_timer = 2.0
						shake = maxf(shake, 0.2)
						popup("BOOST!", Color(0.5, 1.0, 1.0), 0.8)
						snd.sfx("boost")
				SHIELD:
					if dist < 1.3:
						it["alive"] = false
						it["node"].visible = false
						shield = true
						popup("SHIELD", Color(0.6, 0.85, 1.0), 0.8)
						snd.sfx("shield")


func hit_hazard(it: Dictionary) -> void:
	var is_wall: bool = it["type"] == WALL
	if dream_time > 0.0:
		smash(it)
		add_score(25.0 * multiplier())
	elif phase_t > 0.0:
		return # ghosting through
	elif not is_wall and (dash_t > 0.0 or boost_time > 0.0):
		smash(it)
		add_score(25.0 * multiplier())
	elif shield:
		shield = false
		chain = 0
		shake = 0.5
		smash(it)
		popup("SHIELD BROKEN", Color(1.0, 0.7, 0.7), 0.9)
		snd.sfx("shieldbreak")
	else:
		die(false)


func smash(it: Dictionary) -> void:
	it["alive"] = false
	it["node"].visible = false
	burst(it["pos"], Color(0.9, 0.4, 0.7), 16)
	snd.sfx("smash", randf_range(0.9, 1.15), -3.0)


func collect_orb(it: Dictionary) -> void:
	it["alive"] = false
	it["node"].visible = false
	chain += 1
	chain_timer = 2.0
	add_score(10.0 * multiplier())
	snd.orb(chain)
	burst(it["pos"], Color(0.95, 0.85, 0.35), 5)
	if dream_time <= 0.0:
		dream_meter = minf(dream_meter + (9.0 if perk("dream") else 7.0), 100.0)
		if dream_meter >= 100.0:
			start_dream()


func update_sky(delta: float) -> void:
	var b := bio(cur_level)
	var sh: float = b["sky"]
	if dream_time > 0.0:
		sh += t * 0.02
	var tt := Color.from_hsv(fposmod(sh, 1.0), 0.55, 0.32).lerp(Color(0.34, 0.58, 0.88), daylight)
	tt = tt.lerp(Color(0.015, 0.025, 0.11), night_factor)
	var hh := Color.from_hsv(fposmod(sh + 0.05, 1.0), 0.35, 0.72).lerp(Color(0.68, 0.82, 0.98), daylight)
	hh = hh.lerp(Color(0.12, 0.16, 0.31), night_factor)
	var k := 1.0 - exp(-0.8 * delta)
	sky_top = sky_top.lerp(tt, k)
	sky_hor = sky_hor.lerp(hh, k)
	psm.sky_top_color = sky_top
	psm.sky_horizon_color = sky_hor
	psm.ground_horizon_color = sky_hor
	psm.ground_bottom_color = sky_hor.darkened(0.25)
	env.fog_light_color = sky_hor.darkened(0.1)
	env.fog_density = lerpf(env.fog_density, float(b["fog"]), k)
	stars_mat.albedo_color.a = night_factor
	sun.light_energy = lerpf(0.08, daylight, 1.0 - night_factor)
	env.ambient_light_energy = lerpf(0.2, 0.7, 1.0 - night_factor)


func update_day_night(delta: float) -> void:
	var phase := fposmod(day_clock, 30.0)
	var target_daylight := 0.0
	if phase < 10.0:
		target_daylight = lerpf(0.72, 1.0, smoothstep(0.0, 10.0, phase))
	elif phase < 16.0:
		target_daylight = 1.0
	elif phase < 21.0:
		target_daylight = 1.0 - smoothstep(16.0, 21.0, phase)
	daylight = lerpf(daylight, target_daylight, 1.0 - exp(-0.7 * delta))

	var target_night := 0.0
	if phase >= 18.0 and phase < 23.0:
		target_night = smoothstep(18.0, 23.0, phase)
	elif phase >= 23.0 and phase < 27.0:
		target_night = 1.0
	elif phase >= 27.0:
		target_night = 1.0 - smoothstep(27.0, 30.0, phase)
	night_factor = lerpf(night_factor, target_night, 1.0 - exp(-0.7 * delta))

	if night_factor > 0.65:
		firework_timer -= delta
		if firework_timer <= 0.0:
			spawn_firework()
			firework_timer = randf_range(1.8, 3.2)


func spawn_firework() -> void:
	var particle := CPUParticles3D.new()
	particle.one_shot = true
	particle.explosiveness = 1.0
	particle.amount = 42
	particle.lifetime = 1.4
	particle.direction = Vector3.UP
	particle.spread = 180.0
	particle.initial_velocity_min = 4.0
	particle.initial_velocity_max = 10.0
	particle.gravity = Vector3(0.0, -3.0, 0.0)
	particle.local_coords = true
	var mesh := SphereMesh.new()
	mesh.radius = 0.09
	mesh.height = 0.18
	var color := Color.from_hsv(randf(), 0.65, 1.0)
	mesh.material = glow_mat(color, 2.0)
	particle.mesh = mesh
	particle.position = Vector3(pos.x + randf_range(-7.0, 7.0), randf_range(13.0, 21.0), pos.z - randf_range(15.0, 35.0))
	add_child(particle)
	particle.emitting = true
	get_tree().create_timer(2.0).timeout.connect(particle.queue_free)


func update_combat(delta: float) -> void:
	if fire_requested:
		fire_requested = false
		spawn_projectile()
	enemy_spawn_timer -= delta
	if enemy_spawn_timer <= 0.0:
		spawn_enemy()
		enemy_spawn_timer = randf_range(3.2, 5.0)

	for i in range(projectiles.size() - 1, -1, -1):
		var projectile: Dictionary = projectiles[i]
		var projectile_pos: Vector3 = projectile["pos"]
		projectile_pos.z -= 55.0 * delta
		projectile["pos"] = projectile_pos
		projectile["node"].position = projectile_pos
		var hit := false
		for enemy_index in range(enemies.size() - 1, -1, -1):
			var enemy: Dictionary = enemies[enemy_index]
			var enemy_pos: Vector3 = enemy["pos"]
			if projectile_pos.distance_to(enemy_pos) < 1.3:
				enemy["hp"] -= 1
				hit = true
				if enemy["hp"] <= 0:
					enemy["node"].queue_free()
					enemies.remove_at(enemy_index)
					add_score(30.0)
					burst(enemy_pos, enemy["color"], 24)
					snd.sfx("smash")
				break
		if hit or projectile_pos.z < pos.z - 90.0:
			projectile["node"].queue_free()
			projectiles.remove_at(i)

	for i in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[i]
		var enemy_pos: Vector3 = enemy["pos"]
		enemy_pos.z += 8.0 * delta
		enemy["pos"] = enemy_pos
		enemy["node"].position = enemy_pos
		enemy["node"].rotate_y(delta * 1.8)
		if absf(enemy_pos.z - pos.z) < 1.2 and absf(enemy_pos.x - pos.x) < 1.0 and absf(enemy_pos.y - pos.y) < 1.5:
			if shield:
				shield = false
				enemy["node"].queue_free()
				enemies.remove_at(i)
				popup("SHIELD BROKEN", Color(1.0, 0.7, 0.7), 0.9)
				snd.sfx("shieldbreak")
				continue
			die(false)
			return
		if enemy_pos.z > pos.z + 5.0:
			enemy["node"].queue_free()
			enemies.remove_at(i)


func spawn_enemy() -> void:
	var enemy_node := Node3D.new()
	var shape := randi_range(0, 2)
	var mesh: Mesh
	match shape:
		0:
			var box := BoxMesh.new()
			box.size = Vector3(1.1, 1.1, 1.1)
			mesh = box
		1:
			var sphere := SphereMesh.new()
			sphere.radius = 0.65
			sphere.height = 1.3
			mesh = sphere
		_:
			var prism := PrismMesh.new()
			prism.size = Vector3(1.2, 1.2, 1.2)
			mesh = prism
	var enemy_color := Color.from_hsv(randf_range(0.005, 0.075), 0.92, 1.0)
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.material_override = glow_mat(Color(0.16, 0.045, 0.025), 0.35)
	enemy_node.add_child(body)

	var core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.38
	core_mesh.height = 0.76
	core.mesh = core_mesh
	core.material_override = glow_mat(Color(1.0, 0.22, 0.025), 2.8)
	enemy_node.add_child(core)

	var crack_material := glow_mat(Color(1.0, 0.38, 0.025), 2.0)
	for crack_index in 3:
		var crack := MeshInstance3D.new()
		var crack_mesh := BoxMesh.new()
		crack_mesh.size = Vector3(0.13, 0.48, 0.035)
		crack.mesh = crack_mesh
		crack.material_override = crack_material
		crack.position = Vector3((float(crack_index) - 1.0) * 0.25, 0.02 + float(crack_index % 2) * 0.24, 0.54)
		crack.rotation.z = float(crack_index - 1) * 0.35
		enemy_node.add_child(crack)

	var halo := MeshInstance3D.new()
	var halo_mesh := TorusMesh.new()
	halo_mesh.inner_radius = 0.78
	halo_mesh.outer_radius = 0.88
	halo.mesh = halo_mesh
	halo.rotation_degrees.x = 65.0
	halo.material_override = glow_mat(Color(1.0, 0.34, 0.035), 2.0)
	enemy_node.add_child(halo)

	var spike_mesh := CylinderMesh.new()
	spike_mesh.top_radius = 0.0
	spike_mesh.bottom_radius = 0.22
	spike_mesh.height = 0.55
	for spike_index in 4:
		var spike := MeshInstance3D.new()
		spike.mesh = spike_mesh
		spike.material_override = glow_mat(Color(0.25, 0.07, 0.025), 0.45)
		var angle := TAU * float(spike_index) / 4.0
		spike.position = Vector3(cos(angle) * 0.56, 0.0, sin(angle) * 0.56)
		spike.rotation.z = PI / 2.0
		spike.rotation.y = -angle
		enemy_node.add_child(spike)

	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.09
	eye_mesh.height = 0.18
	for eye_side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.mesh = eye_mesh
		eye.material_override = glow_mat(Color(1.0, 0.72, 0.08), 2.8)
		eye.position = Vector3(eye_side * 0.2, 0.12, -0.5)
		enemy_node.add_child(eye)

	var enemy_pos := Vector3(randf_range(-MAX_X + 0.8, MAX_X - 0.8), randf_range(1.0, 2.2), pos.z - randf_range(45.0, 60.0))
	enemy_node.position = enemy_pos
	add_child(enemy_node)
	enemies.append({"node": enemy_node, "pos": enemy_pos, "hp": 1, "color": enemy_color})


func spawn_projectile() -> void:
	var projectile_node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.16
	mesh.height = 0.32
	projectile_node.mesh = mesh
	projectile_node.material_override = glow_mat(Color(0.5, 0.9, 1.0), 2.0)
	var projectile_pos := pos + Vector3(0.0, 0.1, -0.8)
	projectile_node.position = projectile_pos
	add_child(projectile_node)
	projectiles.append({"node": projectile_node, "pos": projectile_pos})


func update_camera(delta: float) -> void:
	var target := Vector3(pos.x * 0.6, maxf(pos.y, 0.0) * 0.5 + 3.6, pos.z + 7.0)
	cam.position = cam.position.lerp(target, 1.0 - exp(-8.0 * delta))
	shake = maxf(shake - delta * 2.0, 0.0)
	var amt := 0.0 if calm else shake * 0.2
	cam.h_offset = randf_range(-1.0, 1.0) * amt
	cam.v_offset = randf_range(-1.0, 1.0) * amt
	cam.look_at(Vector3(pos.x * 0.8, 1.0, pos.z - 8.0))
	var tf := 70.0 + (speed - 13.0) * 0.5 + (6.0 if (boost_time > 0.0 or dash_t > 0.0) else 0.0)
	cam.fov = lerpf(cam.fov, tf, 1.0 - exp(-4.0 * delta))


func ability_text() -> String:
	var s := "[G] Slow motion: %s   [F] Shoot\n" % ("ON" if slow_motion else "OFF")
	if cur_level >= 1:
		s += "[Jump in air] Double Jump\n"
	if cur_level >= 2:
		s += "[Shift / Right-click] Dash  " + ("READY" if dash_cd <= 0.0 else "%.1fs" % dash_cd) + "\n"
	if cur_level >= 5:
		s += "[Q] Phase  " + ("READY" if phase_cd <= 0.0 else "%.1fs" % phase_cd)
	return s


func update_hud(delta: float) -> void:
	score_lbl.text = "SCORE  %d" % int(score_f)
	best_lbl.text = "BEST  %d" % best
	if chain > 1 and state == State.PLAYING:
		chain_lbl.text = "CHAIN %d   x%d" % [chain, multiplier()]
	else:
		chain_lbl.text = ""
	var prog := int(fposmod(-pos.z / TILE_L, float(ROWS_PER_LEVEL)) / ROWS_PER_LEVEL * 100.0)
	level_lbl.text = "WORLD %d / %d  -  %s\n%d%%" % [cur_level % LEVELS + 1, LEVELS, bio(cur_level)["name"], prog]
	ability_lbl.text = ability_text() if state == State.PLAYING else ""
	dream_bar.value = (dream_time / DREAM_LEN * 100.0) if dream_time > 0.0 else dream_meter
	if state == State.PLAYING:
		msg_t -= delta
		msg_lbl.modulate.a = clampf(msg_t * 2.0, 0.0, 1.0)


# ---------------------------------------------------------------- save

func load_save() -> void:
	var cf := ConfigFile.new()
	if cf.load("user://save.cfg") == OK:
		best = int(cf.get_value("game", "best", 0))
		xp = int(cf.get_value("game", "xp", 0))
		skin = clampi(int(cf.get_value("game", "skin", 0)), 0, SKINS.size() - 1)
		if tier() < int(SKINS[skin]["tier"]):
			skin = 0


func save_game() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "best", best)
	cf.set_value("game", "xp", xp)
	cf.set_value("game", "skin", skin)
	cf.save("user://save.cfg")
