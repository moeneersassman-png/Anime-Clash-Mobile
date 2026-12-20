extends Node2D

const FLOOR_Y := 570.0
const LEFT_EDGE := 70.0
const RIGHT_EDGE := 1210.0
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

func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)
	set_process(true)
	set_process_input(true)

func _process(delta: float) -> void:
	if round_over:
		queue_redraw()
		return
	message_time = maxf(0.0, message_time - delta)
	player_attack_time = maxf(0.0, player_attack_time - delta)
	enemy_attack_time = maxf(0.0, enemy_attack_time - delta)
	player_flash = maxf(0.0, player_flash - delta)
	enemy_flash = maxf(0.0, enemy_flash - delta)

	var left := Input.is_key_pressed(KEY_A) or held.has("left")
	var right := Input.is_key_pressed(KEY_D) or held.has("right")
	player_guard = Input.is_key_pressed(KEY_SHIFT) or held.has("guard")
	if left:
		player_x -= 340.0 * delta
	if right:
		player_x += 340.0 * delta
	player_x = clampf(player_x, LEFT_EDGE, RIGHT_EDGE)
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

	_cpu_update(delta)
	_resolve_hits()
	if player_health <= 0.0 or enemy_health <= 0.0:
		round_over = true
		message = "YOU WIN!" if enemy_health <= 0.0 else "DEFEATED"
		message_time = 99.0
	queue_redraw()

func attack_player(power: float) -> void:
	player_attack_time = 0.30 if power < 0.2 else 0.48
	player_attack_power = power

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
			message = "HIT!"
			message_time = 0.35
	if enemy_attack_time > 0.12 and enemy_attack_time < 0.30 and distance < 145.0:
		if player_flash <= 0.0 and not player_guard:
			player_health = maxf(0.0, player_health - enemy_attack_power * 100.0)
			enemy_flash = 0.18
			player_flash = 0.22
			message = "COUNTER!"
			message_time = 0.35

func _input(event: InputEvent) -> void:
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

func _button_at(point: Vector2) -> String:
	for action in BUTTONS:
		if BUTTONS[action].has_point(point):
			return action
	return ""

func _draw() -> void:
	_draw_stage()
	_draw_fighter(player_x, player_y, 1.0, Color(0.10, 0.78, 1.0), Color(0.035, 0.12, 0.28), player_facing, player_attack_time, player_flash, player_guard)
	_draw_fighter(enemy_x, enemy_y, -1.0, Color(1.0, 0.30, 0.20), Color(0.28, 0.035, 0.08), enemy_facing, enemy_attack_time, enemy_flash, false)
	_draw_hud()
	_draw_controls()
	if message_time > 0.0:
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(540, 270), message, HORIZONTAL_ALIGNMENT_CENTER, 200, 42, Color(1.0, 0.92, 0.55))

func _draw_stage() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.035, 0.055, 0.13))
	draw_circle(Vector2(1040, 145), 78, Color(0.16, 0.24, 0.42, 0.75))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 430), Vector2(180, 260), Vector2(360, 430), Vector2(590, 245), Vector2(850, 430), Vector2(1060, 285), Vector2(1280, 430), Vector2(1280, 600), Vector2(0, 600)]), Color(0.075, 0.12, 0.22))
	draw_rect(Rect2(0, FLOOR_Y, 1280, 150), Color(0.10, 0.12, 0.18))
	draw_line(Vector2(0, FLOOR_Y), Vector2(1280, FLOOR_Y), Color(0.28, 0.65, 0.85), 3.0)
	for i in range(13):
		var x := float(i) * 110.0
		draw_line(Vector2(x, FLOOR_Y + 8), Vector2(x - 75, 720), Color(0.18, 0.25, 0.34, 0.6), 1.0)

func _draw_fighter(x: float, y: float, facing: float, primary: Color, dark: Color, direction: float, attack: float, flash: float, guarding: bool) -> void:
	var bob := sin(Time.get_ticks_msec() * 0.006 + x) * 3.0
	var center := Vector2(x, y - 88 + bob)
	var lean := 0.0
	if attack > 0.0:
		lean = direction * 10.0
	if flash > 0.0:
		primary = Color.WHITE
	_draw_ellipse(center + Vector2(0, 87), Vector2(42, 9), Color(0, 0, 0, 0.35))
	draw_colored_polygon(PackedVector2Array([center + Vector2(-23, 8), center + Vector2(23, 8), center + Vector2(29, 55), center + Vector2(-28, 55)]), dark)
	draw_line(center + Vector2(-13, 50), center + Vector2(-24, 82), primary, 13.0)
	draw_line(center + Vector2(13, 50), center + Vector2(24, 82), primary, 13.0)
	draw_line(center + Vector2(-22, 17), center + Vector2(-34, 43), primary, 14.0)
	var arm_end := center + Vector2(direction * (62.0 if attack > 0.0 else 31.0), -2.0 if guarding else 27.0)
	draw_line(center + Vector2(20, 17), arm_end, primary, 15.0)
	draw_circle(arm_end, 10, Color(0.95, 0.78, 0.63))
	draw_colored_polygon(PackedVector2Array([center + Vector2(-23 + lean, -42), center + Vector2(22 + lean, -42), center + Vector2(27, 15), center + Vector2(-25, 15)]), primary)
	draw_circle(center + Vector2(0, -57), 23, Color(0.95, 0.73, 0.56))
	draw_colored_polygon(PackedVector2Array([center + Vector2(-24, -61), center + Vector2(-17, -91), center + Vector2(-3, -78), center + Vector2(5, -99), center + Vector2(14, -76), center + Vector2(25, -86), center + Vector2(21, -49)]), dark)
	draw_circle(center + Vector2(direction * 8, -57), 3.0, Color(0.04, 0.05, 0.08))
	if guarding:
		draw_arc(center + Vector2(direction * 38, 0), 46.0, -1.2, 1.2, 24, Color(0.35, 0.8, 1.0, 0.8), 5.0)

func _draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	draw_circle(center, radii.x, color)

func _draw_hud() -> void:
	draw_string(ThemeDB.fallback_font, Vector2(70, 48), "KAIRO  /  PLAYER", HORIZONTAL_ALIGNMENT_LEFT, 300, 24, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(910, 48), "VEX  /  CPU", HORIZONTAL_ALIGNMENT_RIGHT, 300, 24, Color.WHITE)
	draw_rect(Rect2(70, 62, 500, 25), Color(0.18, 0.08, 0.12))
	draw_rect(Rect2(70, 62, 500 * player_health / 100.0, 25), Color(0.12, 0.82, 0.54))
	draw_rect(Rect2(710, 62, 500, 25), Color(0.18, 0.08, 0.12))
	draw_rect(Rect2(710 + 500 * (1.0 - enemy_health / 100.0), 62, 500 * enemy_health / 100.0, 25), Color(0.95, 0.25, 0.22))
	draw_string(ThemeDB.fallback_font, Vector2(70, 115), "KI", HORIZONTAL_ALIGNMENT_LEFT, 40, 18, Color(0.45, 0.85, 1.0))
	draw_rect(Rect2(105, 99, 260, 12), Color(0.08, 0.12, 0.2))
	draw_rect(Rect2(105, 99, 260 * player_ki / 100.0, 12), Color(0.15, 0.65, 1.0))
	draw_string(ThemeDB.fallback_font, Vector2(600, 45), "1 VS 1 TRAINING", HORIZONTAL_ALIGNMENT_CENTER, 180, 18, Color(0.7, 0.78, 0.9))

func _draw_controls() -> void:
	for action in BUTTONS:
		var rect: Rect2 = BUTTONS[action]
		var active := held.has(action)
		var color := Color(0.18, 0.48, 0.72, 0.72) if active else Color(0.07, 0.13, 0.23, 0.62)
		draw_circle(rect.get_center(), rect.size.x * 0.48, color)
		draw_arc(rect.get_center(), rect.size.x * 0.48, 0.0, TAU, 36, Color(0.55, 0.78, 1.0, 0.75), 3.0)
		var label: String = action.to_upper()
		draw_string(ThemeDB.fallback_font, rect.get_center() + Vector2(-25, 7), label, HORIZONTAL_ALIGNMENT_CENTER, 50, 17, Color.WHITE)
