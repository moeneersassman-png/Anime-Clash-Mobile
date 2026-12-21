extends Node2D

# Anime Clash Mobile - visual pass 0.4
# Original characters and effects; optimized procedural 2D rendering for mobile.

const FLOOR_Y := 570.0
const LEFT_EDGE := 70.0
const RIGHT_EDGE := 1210.0
const MENU_PRACTICE := Rect2(420, 390, 440, 82)
const MENU_FIGHT := Rect2(420, 495, 440, 82)
const BUTTONS := {
	"left": Rect2(35, 575, 92, 92),
	"right": Rect2(235, 575, 92, 92),
	"jump": Rect2(1050, 575, 92, 92),
	"guard": Rect2(1150, 575, 92, 92),
	"light": Rect2(850, 575, 88, 88),
	"heavy": Rect2(950, 475, 88, 88),
	"ki": Rect2(950, 625, 88, 88)
}

var player_x := 350.0
var enemy_x := 930.0
var player_y := FLOOR_Y
var enemy_y := FLOOR_Y
var player_health := 100.0
var enemy_health := 100.0
var player_ki := 0.0
var enemy_ki := 0.0
var player_facing := 1.0
var enemy_facing := -1.0
var player_attack_time := 0.0
var enemy_attack_time := 0.0
var player_attack_power := 0.0
var enemy_attack_power := 0.0
var player_guard := false
var player_airborne := false
var player_velocity_y := 0.0
var enemy_flash := 0.0
var player_flash := 0.0
var held := {}
var touch_actions := {}
var message := "FIRST STRIKE"
var message_time := 2.0
var round_over := false
var hit_sparks: Array[Dictionary] = []
var ambient_time := 0.0
var combo_count := 0
var combo_timer := 0.0
var player_sprite: Sprite2D
var enemy_sprite: Sprite2D
var player_texture: Texture2D
var enemy_texture: Texture2D
var player_animations: Dictionary = {}
var player_anim_name := ""
var player_frame_size := Vector2(512, 682)
var player_sprite_scale := 0.38
var player_anim_frame := 0
var player_anim_clock := 0.0
var player_anim_fps := 8.0
var player_anim_loop := true
var player_anim_done := false
var player_moving := false
var screen_state := "menu"
var practice_mode := false

func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)
	set_process(true)
	set_process_input(true)
	randomize()
	player_texture = load("res://assets/characters/kairo_sprites.png") as Texture2D
	enemy_texture = load("res://assets/characters/vex_sprites.png") as Texture2D
	_load_player_animations()
	var idle_texture: Texture2D = player_animations.get("idle", player_texture) as Texture2D
	# All supplied Kairo sheets are four horizontal frames. Derive the frame
	# dimensions from the real texture instead of relying on a hard-coded crop.
	if idle_texture != null:
		player_frame_size = Vector2(float(idle_texture.get_width()) / 4.0, float(idle_texture.get_height()))
	player_sprite_scale = 0.38
	player_sprite = _make_fighter_sprite(idle_texture, player_frame_size, player_sprite_scale)
	player_sprite.material = _make_chroma_material()
	player_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	enemy_sprite = _make_fighter_sprite(enemy_texture)
	add_child(player_sprite)
	add_child(enemy_sprite)
	player_sprite.visible = false
	enemy_sprite.visible = false
	_set_player_animation("idle", true, 5.0)
	_update_fighter_sprites()

func _load_player_animations() -> void:
	var paths := {
		"idle": "res://assets/characters/kairo/IMG-20261221-WA9107.jpg",
		"walk": "res://assets/characters/kairo/IMG-20261221-WA3257.jpg",
		"jump": "res://assets/characters/kairo/IMG-20261221-WA0565.jpg",
		"light": "res://assets/characters/kairo/IMG-20261221-WA7042.jpg",
		"heavy": "res://assets/characters/kairo/IMG-20261221-WA5225.jpg",
		"ki": "res://assets/characters/kairo/IMG-20261221-WA8249.jpg",
		"guard": "res://assets/characters/kairo/IMG-20261221-WA2548.jpg",
		"hit": "res://assets/characters/kairo/IMG-20261221-WA2548.jpg",
		"ko": "res://assets/characters/kairo/IMG-20261221-WA9945.jpg"
	}
	for animation_name in paths:
		var animation_texture := load(paths[animation_name]) as Texture2D
		if animation_texture != null:
			player_animations[animation_name] = animation_texture

func _make_chroma_material() -> ShaderMaterial:
	var chroma_shader := Shader.new()
	chroma_shader.code = """
shader_type canvas_item;

uniform float key_threshold = 0.16;
uniform float key_softness = 0.24;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float green_strength = tex.g - max(tex.r, tex.b);
	float keep_alpha = 1.0 - smoothstep(key_threshold, key_threshold + key_softness, green_strength);
	COLOR = vec4(tex.rgb, tex.a * keep_alpha) * COLOR;
}
"""
	var material := ShaderMaterial.new()
	material.shader = chroma_shader
	return material

func _make_fighter_sprite(sheet: Texture2D, frame_size: Vector2 = Vector2(256, 341), sprite_scale: float = 0.78) -> Sprite2D:
	var fighter := Sprite2D.new()
	fighter.texture = sheet
	fighter.region_enabled = true
	fighter.region_rect = Rect2(Vector2.ZERO, frame_size)
	fighter.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fighter.scale = Vector2.ONE * sprite_scale
	fighter.centered = true
	fighter.z_index = 1
	return fighter

func _set_player_animation(animation_name: String, should_loop: bool, fps: float) -> void:
	if not player_animations.has(animation_name) or player_sprite == null:
		return
	if player_anim_name == animation_name and player_anim_loop == should_loop:
		return
	player_anim_name = animation_name
	player_anim_frame = 0
	player_anim_clock = 0.0
	player_anim_fps = fps
	player_anim_loop = should_loop
	player_anim_done = false
	player_sprite.texture = player_animations[animation_name] as Texture2D
	# Recalculate each sheet's frame size so every pose uses the same four-frame layout.
	var animation_texture := player_sprite.texture
	player_frame_size = Vector2(float(animation_texture.get_width()) / 4.0, float(animation_texture.get_height()))
	player_sprite.region_rect = Rect2(Vector2.ZERO, player_frame_size)
	player_sprite.scale = Vector2.ONE * player_sprite_scale

func _update_player_animation(delta: float) -> void:
	var desired := "idle"
	if round_over and player_health <= 0.0:
		desired = "ko"
	elif player_flash > 0.0:
		desired = "hit"
	elif player_attack_time > 0.0:
		desired = player_anim_name if player_anim_name in ["light", "heavy", "ki"] else "light"
	elif player_guard:
		desired = "guard"
	elif player_airborne:
		desired = "jump"
	elif player_moving:
		desired = "walk"

	if desired != player_anim_name:
		var should_loop := desired in ["idle", "walk", "jump", "guard", "ko"]
		var fps := 5.0
		match desired:
			"walk": fps = 10.0
			"jump": fps = 8.0
			"guard": fps = 6.0
			"light": fps = 12.0
			"heavy": fps = 9.0
			"ki": fps = 8.0
			"hit": fps = 14.0
			"ko": fps = 5.0
		_set_player_animation(desired, should_loop, fps)

	if player_anim_done:
		return
	player_anim_clock += delta
	var frame_duration := 1.0 / maxf(player_anim_fps, 1.0)
	while player_anim_clock >= frame_duration:
		player_anim_clock -= frame_duration
		if player_anim_frame < 3:
			player_anim_frame += 1
		elif player_anim_loop:
			player_anim_frame = 0
		else:
			player_anim_done = true
			break

func _update_fighter_sprites() -> void:
	if player_sprite == null or enemy_sprite == null:
		return
	# Anchor Kairo by his feet, not by the center of each pose image.
	# This keeps his boots planted on the arena floor through every animation.
	player_sprite.position = Vector2(player_x, player_y - (player_frame_size.y * player_sprite_scale * 0.5))
	enemy_sprite.position = Vector2(enemy_x, enemy_y - 133)
	player_sprite.flip_h = player_facing < 0.0
	enemy_sprite.flip_h = enemy_facing < 0.0
	player_sprite.region_rect = Rect2(player_anim_frame * player_frame_size.x, 0, player_frame_size.x, player_frame_size.y)
	var enemy_frame := 2 if enemy_attack_time > 0.12 else 0
	enemy_sprite.region_rect = Rect2(enemy_frame * 256, 0, 256, 341)

func _process(delta: float) -> void:
	ambient_time += delta
	if screen_state == "menu":
		queue_redraw()
		return
	if round_over:
		queue_redraw()
		return
	message_time = maxf(0.0, message_time - delta)
	combo_timer = maxf(0.0, combo_timer - delta)
	if combo_timer <= 0.0:
		combo_count = 0
	player_attack_time = maxf(0.0, player_attack_time - delta)
	enemy_attack_time = maxf(0.0, enemy_attack_time - delta)
	player_flash = maxf(0.0, player_flash - delta)
	enemy_flash = maxf(0.0, enemy_flash - delta)
	for i in range(hit_sparks.size() - 1, -1, -1):
		var spark: Dictionary = hit_sparks[i]
		spark.life -= delta
		spark.pos += spark.vel * delta
		spark.vel *= 0.91
		if spark.life <= 0.0:
			hit_sparks.remove_at(i)
		else:
			hit_sparks[i] = spark

	var left := Input.is_key_pressed(KEY_A) or held.has("left")
	var right := Input.is_key_pressed(KEY_D) or held.has("right")
	player_guard = Input.is_key_pressed(KEY_SHIFT) or held.has("guard")
	if left:
		player_x -= 340.0 * delta
	if right:
		player_x += 340.0 * delta
	player_x = clampf(player_x, LEFT_EDGE, RIGHT_EDGE)
	player_moving = left != right
	player_facing = 1.0 if player_x < enemy_x else -1.0

	if (Input.is_key_pressed(KEY_SPACE) or held.has("jump")) and not player_airborne:
		player_velocity_y = -690.0
		player_airborne = true
	if player_airborne:
		player_y += player_velocity_y * delta
		player_velocity_y += 1650.0 * delta
		if player_y >= FLOOR_Y:
			player_y = FLOOR_Y
			player_velocity_y = 0.0
			player_airborne = false

	if touch_actions.has("light") and player_attack_time <= 0.0:
		attack_player(0.13)
		touch_actions.erase("light")
	if touch_actions.has("heavy") and player_attack_time <= 0.0:
		attack_player(0.24)
		touch_actions.erase("heavy")
	if touch_actions.has("ki") and player_attack_time <= 0.0 and player_ki >= 20.0:
		player_ki -= 20.0
		attack_player(0.34)
		message = "KI BURST!"
		message_time = 0.65
		touch_actions.erase("ki")

	if practice_mode and enemy_health <= 0.0:
		enemy_health = 100.0
		enemy_flash = 0.0
		message = "DUMMY RESET!"
		message_time = 0.8
	if not practice_mode:
		_cpu_update(delta)
	_resolve_hits()
	_update_player_animation(delta)
	_update_fighter_sprites()
	if not practice_mode and (player_health <= 0.0 or enemy_health <= 0.0):
		round_over = true
		message = "YOU WIN!" if enemy_health <= 0.0 else "DEFEATED"
		message_time = 99.0
		if player_health <= 0.0:
			_set_player_animation("ko", true, 5.0)
	queue_redraw()

func attack_player(power: float) -> void:
	player_attack_time = 0.30 if power < 0.2 else 0.48
	player_attack_power = power
	if power >= 0.30:
		_set_player_animation("ki", false, 8.0)
	elif power >= 0.20:
		_set_player_animation("heavy", false, 9.0)
	else:
		_set_player_animation("light", false, 12.0)

func _cpu_update(delta: float) -> void:
	var distance := absf(enemy_x - player_x)
	enemy_facing = -1.0 if enemy_x > player_x else 1.0
	if distance > 145.0:
		enemy_x -= signf(enemy_x - player_x) * 175.0 * delta
	elif enemy_attack_time <= 0.0 and randf() < delta * 1.25:
		enemy_attack_time = 0.42
		enemy_attack_power = 0.13 if randf() < 0.7 else 0.23
	enemy_x = clampf(enemy_x, LEFT_EDGE, RIGHT_EDGE)

func _resolve_hits() -> void:
	var distance := absf(enemy_x - player_x)
	if player_attack_time > 0.12 and player_attack_time < 0.24 and distance < 165.0:
		if enemy_flash <= 0.0:
			enemy_health = maxf(0.0, enemy_health - player_attack_power * 100.0)
			player_ki = minf(100.0, player_ki + 8.0)
			enemy_flash = 0.22
			combo_count += 1
			combo_timer = 1.1
			message = "IMPACT!"
			message_time = 0.35
			_spawn_sparks(Vector2(enemy_x, enemy_y - 105), Color(0.55, 0.88, 1.0))
	if enemy_attack_time > 0.12 and enemy_attack_time < 0.30 and distance < 145.0:
		if player_flash <= 0.0 and not player_guard:
			player_health = maxf(0.0, player_health - enemy_attack_power * 100.0)
			enemy_flash = 0.18
			player_flash = 0.22
			message = "COUNTER!"
			message_time = 0.35
			_spawn_sparks(Vector2(player_x, player_y - 105), Color(1.0, 0.45, 0.25))

func _spawn_sparks(origin: Vector2, tint: Color) -> void:
	for i in range(12):
		var angle := TAU * float(i) / 12.0 + randf_range(-0.16, 0.16)
		var speed := randf_range(170.0, 430.0)
		hit_sparks.append({"pos": origin, "vel": Vector2(cos(angle), sin(angle)) * speed, "life": randf_range(0.12, 0.28), "tint": tint})

func _input(event: InputEvent) -> void:
	if screen_state == "menu":
		if event is InputEventScreenTouch and event.pressed:
			_handle_menu_press(event.position)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_handle_menu_press(event.position)
		elif event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
				_start_game(false)
			elif event.keycode == KEY_P:
				_start_game(true)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_J:
			touch_actions["light"] = true
		elif event.keycode == KEY_K:
			touch_actions["heavy"] = true
		elif event.keycode == KEY_L:
			touch_actions["ki"] = true
	if event is InputEventScreenTouch:
		if event.pressed:
			var action := _button_at(event.position)
			if action != "":
				held[action] = true
				if action in ["light", "heavy", "ki"]:
					touch_actions[action] = true
		else:
			held.clear()
	elif event is InputEventScreenDrag:
		var action := _button_at(event.position)
		if action != "":
			held[action] = true
	if event is InputEventMouseButton and event.pressed:
		var action := _button_at(event.position)
		if action != "":
			held[action] = true
			if action in ["light", "heavy", "ki"]:
				touch_actions[action] = true
	elif event is InputEventMouseButton and not event.pressed:
		held.clear()

func _handle_menu_press(point: Vector2) -> void:
	if MENU_PRACTICE.has_point(point):
		_start_game(true)
	elif MENU_FIGHT.has_point(point):
		_start_game(false)

func _start_game(use_practice: bool) -> void:
	practice_mode = use_practice
	screen_state = "fight"
	round_over = false
	player_x = 350.0
	enemy_x = 930.0
	player_y = FLOOR_Y
	enemy_y = FLOOR_Y
	player_health = 100.0
	enemy_health = 100.0
	player_ki = 0.0
	enemy_ki = 0.0
	player_attack_time = 0.0
	enemy_attack_time = 0.0
	player_flash = 0.0
	enemy_flash = 0.0
	player_airborne = false
	player_velocity_y = 0.0
	combo_count = 0
	combo_timer = 0.0
	held.clear()
	touch_actions.clear()
	message = "PRACTICE MODE" if practice_mode else "FIGHT!"
	message_time = 1.5
	player_sprite.visible = true
	enemy_sprite.visible = true
	_set_player_animation("idle", true, 5.0)
	_update_fighter_sprites()

func _button_at(point: Vector2) -> String:
	for action in BUTTONS:
		if BUTTONS[action].has_point(point):
			return action
	return ""

func _draw() -> void:
	if screen_state == "menu":
		_draw_menu()
		return
	_draw_stage()
	_draw_energy_effects()
	_draw_sparks()
	_draw_hud()
	_draw_controls()
	if message_time > 0.0:
		var font := ThemeDB.fallback_font
		var scale := 1.0 + (1.0 - minf(message_time, 1.0)) * 0.08
		draw_set_transform(Vector2(640, 270), 0.0, Vector2(scale, scale))
		draw_string(font, Vector2(-230, 0), message, HORIZONTAL_ALIGNMENT_CENTER, 460, 48, Color(1.0, 0.94, 0.68))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if combo_count > 1 and combo_timer > 0.0:
		draw_string(ThemeDB.fallback_font, Vector2(675, 335), str(combo_count) + " HIT COMBO", HORIZONTAL_ALIGNMENT_LEFT, 260, 26, Color(0.55, 0.9, 1.0))

func _draw_menu() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.012, 0.018, 0.052))
	for i in range(22):
		var y := float(i) * 34.0
		draw_rect(Rect2(0, y, 1280, 17), Color(0.025, 0.055, 0.12, 0.42))
	var pulse := 0.5 + 0.5 * sin(ambient_time * 2.0)
	draw_circle(Vector2(640, 245), 220.0 + pulse * 16.0, Color(0.08, 0.32, 0.68, 0.08))
	draw_circle(Vector2(640, 245), 155.0 + pulse * 10.0, Color(0.12, 0.48, 0.92, 0.10))
	draw_arc(Vector2(640, 260), 245.0, 0.15, PI - 0.15, 90, Color(0.15, 0.65, 1.0, 0.45), 3.0)
	draw_arc(Vector2(640, 260), 260.0, PI + 0.2, TAU - 0.2, 90, Color(0.85, 0.18, 0.34, 0.38), 3.0)
	draw_string(ThemeDB.fallback_font, Vector2(0, 180), "ANIME", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.55, 0.82, 1.0))
	draw_string(ThemeDB.fallback_font, Vector2(0, 255), "CLASH", HORIZONTAL_ALIGNMENT_CENTER, 1280, 82, Color(0.96, 0.98, 1.0))
	draw_string(ThemeDB.fallback_font, Vector2(0, 292), "M O B I L E", HORIZONTAL_ALIGNMENT_CENTER, 1280, 18, Color(0.55, 0.72, 0.92))
	_draw_menu_button(MENU_PRACTICE, "PRACTICE", Color(0.08, 0.38, 0.72), Color(0.42, 0.82, 1.0))
	_draw_menu_button(MENU_FIGHT, "FIGHT", Color(0.55, 0.10, 0.20), Color(1.0, 0.42, 0.48))
	draw_string(ThemeDB.fallback_font, Vector2(0, 625), "CHOOSE YOUR MODE", HORIZONTAL_ALIGNMENT_CENTER, 1280, 18, Color(0.48, 0.62, 0.78))
	draw_string(ThemeDB.fallback_font, Vector2(0, 680), "PRACTICE  [P]     |     FIGHT  [ENTER]", HORIZONTAL_ALIGNMENT_CENTER, 1280, 15, Color(0.30, 0.42, 0.58))

func _draw_menu_button(rect: Rect2, label: String, fill: Color, edge: Color) -> void:
	draw_rect(Rect2(rect.position + Vector2(0, 7), rect.size), Color(0.0, 0.0, 0.0, 0.42))
	draw_rect(rect, Color(0.018, 0.035, 0.075, 0.96))
	draw_rect(Rect2(rect.position + Vector2(4, 4), rect.size - Vector2(8, 8)), fill)
	draw_rect(rect, edge, false, 3.0)
	draw_string(ThemeDB.fallback_font, Vector2(rect.position.x, rect.position.y + 51), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 34, Color.WHITE)

func _draw_stage() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.018, 0.027, 0.075))
	# Distant sky glow and layered mountains.
	for i in range(18):
		var t := float(i) / 18.0
		draw_rect(Rect2(0, 120 + i * 17, 1280, 18), Color(0.035 + t * 0.025, 0.055 + t * 0.018, 0.13 + t * 0.035, 0.42))
	var sun_pos := Vector2(1010, 180)
	draw_circle(sun_pos, 112, Color(0.18, 0.34, 0.62, 0.10))
	draw_circle(sun_pos, 78, Color(0.30, 0.52, 0.82, 0.14))
	draw_circle(sun_pos, 53, Color(0.45, 0.66, 0.92, 0.22))
	for i in range(7):
		var x := float(i) * 215.0 - 65.0
		var peak := 270.0 + float((i * 43) % 95)
		var mountain := PackedVector2Array([Vector2(x - 140, 480), Vector2(x + 15, peak), Vector2(x + 165, 480), Vector2(x + 270, 500), Vector2(x - 140, 500)])
		draw_colored_polygon(mountain, Color(0.055 + float(i % 2) * 0.018, 0.09, 0.18 + float(i % 3) * 0.025))
	# Ruined skyline silhouettes.
	for i in range(13):
		var bx := float(i) * 112.0
		var bh := 70.0 + float((i * 37) % 105)
		draw_rect(Rect2(bx, 490.0 - bh, 76, bh), Color(0.025, 0.045, 0.085))
		for w in range(3):
			for h in range(3):
				if (i + w + h) % 3 != 0:
					draw_rect(Rect2(bx + 12 + w * 19, 500 - bh + h * 27, 7, 10), Color(0.20, 0.38, 0.55, 0.42))
	# Arena floor with perspective grid.
	draw_rect(Rect2(0, FLOOR_Y, 1280, 150), Color(0.025, 0.045, 0.085))
	draw_rect(Rect2(0, FLOOR_Y, 1280, 5), Color(0.16, 0.62, 0.92, 0.8))
	draw_line(Vector2(0, FLOOR_Y + 2), Vector2(1280, FLOOR_Y + 2), Color(0.55, 0.82, 1.0, 0.55), 1.5)
	for i in range(17):
		var x := float(i) * 80.0 - 160.0
		draw_line(Vector2(640, FLOOR_Y), Vector2(x, 720), Color(0.12, 0.28, 0.42, 0.42), 1.3)
	for i in range(1, 5):
		var y := FLOOR_Y + float(i * i) * 8.0
		draw_line(Vector2(0, y), Vector2(1280, y), Color(0.10, 0.22, 0.35, 0.35), 1.0)
	# Foreground vignette.
	draw_rect(Rect2(0, 0, 1280, 8), Color(0.01, 0.015, 0.04, 0.7))
	draw_rect(Rect2(0, 712, 1280, 8), Color(0.01, 0.015, 0.04, 0.7))

func _draw_energy_effects() -> void:
	var pulse := 0.5 + 0.5 * sin(ambient_time * 5.0)
	for fighter_x in [player_x, enemy_x]:
		var aura_color := Color(0.15, 0.62, 1.0, 0.10) if fighter_x == player_x else Color(1.0, 0.22, 0.12, 0.09)
		draw_arc(Vector2(fighter_x, FLOOR_Y - 90), 46.0 + pulse * 9.0, PI, TAU, 28, aura_color, 8.0)
	if player_attack_time > 0.0:
		var origin := Vector2(player_x + player_facing * 50.0, player_y - 105)
		draw_arc(origin, 66.0, -0.9, 0.9, 22, Color(0.45, 0.9, 1.0, 0.85), 7.0)
		draw_arc(origin, 84.0, -0.75, 0.75, 22, Color(0.18, 0.55, 1.0, 0.48), 3.0)

func _draw_fighter(x: float, y: float, primary: Color, dark: Color, direction: float, attack: float, flash: float, guarding: bool, is_player: bool) -> void:
	var bob := sin(ambient_time * 5.0 + x * 0.01) * 3.0
	var center := Vector2(x, y - 91 + bob)
	var lean := direction * (13.0 if attack > 0.0 else 0.0)
	var skin := Color(0.96, 0.70, 0.54)
	var outline := Color(0.012, 0.018, 0.04)
	if flash > 0.0:
		primary = Color(1.0, 1.0, 1.0)
		skin = Color.WHITE
	# Ground shadow.
	draw_set_transform(Vector2(x, y + 3), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 47.0, Color(0.0, 0.0, 0.0, 0.42))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Back leg and boot.
	_draw_limb(center + Vector2(-12, 45), center + Vector2(-28, 82), dark, outline, 17.0)
	_draw_limb(center + Vector2(13, 45), center + Vector2(27, 81), primary.darkened(0.25), outline, 18.0)
	draw_line(center + Vector2(-35, 83), center + Vector2(-12, 83), outline, 13.0)
	draw_line(center + Vector2(18, 83), center + Vector2(43, 83), outline, 13.0)
	# Torso silhouette, gi panels and belt.
	var torso := PackedVector2Array([center + Vector2(-25 + lean, -42), center + Vector2(20 + lean, -43), center + Vector2(29, 12), center + Vector2(18, 49), center + Vector2(-20, 49), center + Vector2(-31, 12)])
	draw_colored_polygon(torso, outline)
	var inner := PackedVector2Array([center + Vector2(-21 + lean, -39), center + Vector2(17 + lean, -39), center + Vector2(24, 10), center + Vector2(14, 43), center + Vector2(-16, 43), center + Vector2(-25, 10)])
	draw_colored_polygon(inner, primary)
	draw_colored_polygon(PackedVector2Array([center + Vector2(-3, -35), center + Vector2(8, -34), center + Vector2(2, 34), center + Vector2(-8, 34)]), primary.lightened(0.34))
	draw_rect(Rect2(center.x - 23, center.y + 27, 46, 8), dark)
	draw_line(center + Vector2(-21, 38), center + Vector2(20, 38), Color(1.0, 0.82, 0.42), 3.0)
	# Shoulder, arms and fists.
	_draw_limb(center + Vector2(-21, -25), center + Vector2(-42, 8), primary.darkened(0.18), outline, 19.0)
	draw_circle(center + Vector2(-43, 10), 10, skin)
	var fist_end := center + Vector2(direction * (67.0 if attack > 0.0 else 33.0), -5.0 if guarding else 21.0)
	_draw_limb(center + Vector2(20, -24), fist_end, primary, outline, 21.0)
	draw_circle(fist_end, 12, outline)
	draw_circle(fist_end, 8, skin)
	# Neck and face.
	draw_rect(Rect2(center.x - 10, center.y - 57, 20, 22), skin)
	draw_circle(center + Vector2(0, -68), 24, outline)
	draw_circle(center + Vector2(0, -69), 21, skin)
	# Hair silhouette: sharp anime spikes.
	var hair := PackedVector2Array([
		center + Vector2(-24, -69), center + Vector2(-34, -92), center + Vector2(-17, -86),
		center + Vector2(-15, -111), center + Vector2(-2, -92), center + Vector2(7, -119),
		center + Vector2(15, -91), center + Vector2(31, -103), center + Vector2(25, -75),
		center + Vector2(19, -58), center + Vector2(-20, -57)
	])
	draw_colored_polygon(hair, Color(0.025, 0.035, 0.075) if is_player else Color(0.10, 0.025, 0.035))
	draw_polyline(PackedVector2Array([hair[0], hair[1], hair[2], hair[3], hair[4], hair[5], hair[6], hair[7]]), primary.lightened(0.45), 3.0)
	# Eyes, brows and face shadow.
	draw_line(center + Vector2(direction * 5, -71), center + Vector2(direction * 17, -69), outline, 3.0)
	draw_circle(center + Vector2(direction * 12, -68), 2.8, Color(0.02, 0.025, 0.04))
	draw_line(center + Vector2(direction * 5, -76), center + Vector2(direction * 18, -79), outline, 3.0)
	draw_line(center + Vector2(-12, -55), center + Vector2(8, -52), Color(0.65, 0.32, 0.28), 1.5)
	# Character-specific shoulder emblem.
	draw_circle(center + Vector2(-13, -20), 5.0, Color(1.0, 0.83, 0.38))
	if guarding:
		draw_arc(center + Vector2(direction * 38, 0), 51.0, -1.25, 1.25, 28, Color(0.42, 0.84, 1.0, 0.9), 6.0)
		draw_arc(center + Vector2(direction * 38, 0), 60.0, -1.1, 1.1, 28, Color(0.18, 0.55, 1.0, 0.4), 3.0)

func _draw_limb(a: Vector2, b: Vector2, fill: Color, edge: Color, width: float) -> void:
	draw_line(a, b, edge, width + 6.0, true)
	draw_line(a, b, fill, width, true)
	draw_circle(a, width * 0.5, fill)
	draw_circle(b, width * 0.5, fill)

func _draw_sparks() -> void:
	for spark in hit_sparks:
		var alpha: float = clampf(spark.life / 0.28, 0.0, 1.0)
		var pos: Vector2 = spark.pos
		var vel: Vector2 = spark.vel
		var tint: Color = spark.tint
		draw_line(pos, pos - vel.normalized() * 18.0, Color(tint.r, tint.g, tint.b, alpha), 3.0)
		draw_circle(pos, 3.0 * alpha, Color(1.0, 0.96, 0.82, alpha))

func _draw_hud() -> void:
	# Angular top frame.
	draw_rect(Rect2(34, 23, 520, 78), Color(0.012, 0.025, 0.06, 0.88))
	draw_rect(Rect2(726, 23, 520, 78), Color(0.012, 0.025, 0.06, 0.88))
	draw_rect(Rect2(34, 23, 520, 3), Color(0.15, 0.72, 1.0))
	draw_rect(Rect2(726, 23, 520, 3), Color(1.0, 0.28, 0.18))
	draw_string(ThemeDB.fallback_font, Vector2(55, 48), "KAIRO", HORIZONTAL_ALIGNMENT_LEFT, 180, 24, Color(0.72, 0.91, 1.0))
	draw_string(ThemeDB.fallback_font, Vector2(1225, 48), "VEX", HORIZONTAL_ALIGNMENT_RIGHT, 180, 24, Color(1.0, 0.74, 0.68))
	draw_rect(Rect2(55, 58, 478, 24), Color(0.11, 0.045, 0.08))
	draw_rect(Rect2(55, 58, 478 * player_health / 100.0, 24), Color(0.10, 0.85, 0.58))
	draw_rect(Rect2(747, 58, 478, 24), Color(0.11, 0.045, 0.08))
	draw_rect(Rect2(747 + 478 * (1.0 - enemy_health / 100.0), 58, 478 * enemy_health / 100.0, 24), Color(1.0, 0.27, 0.20))
	draw_string(ThemeDB.fallback_font, Vector2(640, 39), "ROUND 01", HORIZONTAL_ALIGNMENT_CENTER, 150, 17, Color(0.75, 0.84, 1.0))
	draw_string(ThemeDB.fallback_font, Vector2(640, 63), "VS", HORIZONTAL_ALIGNMENT_CENTER, 80, 23, Color(1.0, 0.86, 0.55))
	# Ki gauges.
	draw_string(ThemeDB.fallback_font, Vector2(56, 119), "ENERGY", HORIZONTAL_ALIGNMENT_LEFT, 80, 15, Color(0.45, 0.82, 1.0))
	draw_rect(Rect2(120, 107, 260, 10), Color(0.04, 0.10, 0.18))
	draw_rect(Rect2(120, 107, 260 * player_ki / 100.0, 10), Color(0.12, 0.66, 1.0))
	draw_string(ThemeDB.fallback_font, Vector2(1224, 119), "CPU", HORIZONTAL_ALIGNMENT_RIGHT, 80, 15, Color(1.0, 0.56, 0.42))
	draw_rect(Rect2(900, 107, 324, 10), Color(0.10, 0.055, 0.08))
	draw_rect(Rect2(900, 107, 324 * enemy_ki / 100.0, 10), Color(1.0, 0.34, 0.18))

func _draw_controls() -> void:
	for action in BUTTONS:
		var rect: Rect2 = BUTTONS[action]
		var active := held.has(action)
		var center := rect.get_center()
		var radius := rect.size.x * 0.46
		var base := Color(0.10, 0.34, 0.55, 0.78) if active else Color(0.015, 0.045, 0.095, 0.72)
		var edge := Color(0.58, 0.91, 1.0, 0.95) if active else Color(0.22, 0.62, 0.88, 0.8)
		draw_circle(center, radius + 5.0, Color(0.015, 0.025, 0.055, 0.65))
		draw_circle(center, radius, base)
		draw_arc(center, radius, 0.0, TAU, 40, edge, 3.0)
		draw_arc(center, radius - 7.0, 0.3, 2.8, 20, Color(edge.r, edge.g, edge.b, 0.35), 1.5)
		var label: String = action.to_upper()
		var font_size := 16 if action.length() < 5 else 13
		draw_string(ThemeDB.fallback_font, center + Vector2(-28, 6), label, HORIZONTAL_ALIGNMENT_CENTER, 56, font_size, Color.WHITE)
