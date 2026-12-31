extends Control

# Abstract territory-control game: no weapons, attacks, damage, or tactical simulation.
const CLASSES := {
	"КОМАНДА": {"cost": 150, "speed": 54.0, "influence": 1},
	"ТРАНСПОРТ": {"cost": 420, "speed": 82.0, "influence": 1},
	"РАЗВЕДКА": {"cost": 280, "speed": 96.0, "influence": 1},
	"СВЯЗЬ": {"cost": 360, "speed": 42.0, "influence": 2},
	"ЗАЩИТА": {"cost": 390, "speed": 34.0, "influence": 2}
}
const QUESTIONS := [
	"Что важнее: неприятная правда или удобная ложь?",
	"Можно ли восстановить доверие после серьёзной ошибки?",
	"Что сложнее: попросить прощения или простить?",
	"Всегда ли честность лучше молчания?"
]
const MATCH_SECONDS := 600.0

var credits := 1000
var ai_credits := 1000
var elapsed := 0.0
var income_clock := 0.0
var question_clock := 30.0
var ai_clock := 12.0
var game_running := false
var groups: Array[Dictionary] = []
var points: Array[Dictionary] = []
var selected := -1
var rng := RandomNumberGenerator.new()
var board: Control
var credits_label: Label
var timer_label: Label
var status_label: Label
var question_panel: PanelContainer
var player_score := 0
var ai_score := 0

func _ready() -> void:
	rng.randomize()
	_show_menu()

func _process(delta: float) -> void:
	if not game_running:
		return
	elapsed += delta
	income_clock += delta
	question_clock -= delta
	ai_clock -= delta
	if income_clock >= 20.0:
		income_clock -= 20.0
		credits += 100
		ai_credits += 100
		_status("Пассивный доход: +100 кредитов")
	if question_clock <= 0.0:
		question_clock = 42.0
		_show_question()
	if ai_clock <= 0.0:
		ai_clock = 18.0
		_ai_buy()
	_move_groups(delta)
	_capture_points(delta)
	_score_points()
	_update_hud()
	if elapsed >= MATCH_SECONDS or player_score >= 100 or ai_score >= 100:
		_finish_match()
	if is_instance_valid(board):
		board.queue_redraw()

func _show_menu() -> void:
	_clear()
	game_running = false
	var bg := ColorRect.new()
	bg.color = Color("101610")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 280)
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	var title := Label.new()
	title.text = "WAR ECONOMY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color("d5dfc2"))
	box.add_child(title)
	var sub := Label.new()
	sub.text = "ЭКОНОМИКА • ТЕРРИТОРИИ • СТРАТЕГИЯ"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var start := _button("НАЧАТЬ МАТЧ", 24)
	start.pressed.connect(_start_match)
	box.add_child(start)
	var note := Label.new()
	note.text = "Абстрактная стратегия контроля территории. Без боевых действий."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)

func _start_match() -> void:
	_clear()
	credits = 1000
	ai_credits = 1000
	elapsed = 0.0
	income_clock = 0.0
	question_clock = 30.0
	ai_clock = 12.0
	groups.clear()
	selected = -1
	player_score = 0
	ai_score = 0
	points = [
		{"at": Vector2(0.32, 0.34), "owner": 0, "progress": 0.0, "name": "СЕВЕР"},
		{"at": Vector2(0.50, 0.68), "owner": 0, "progress": 0.0, "name": "ЦЕНТР"},
		{"at": Vector2(0.68, 0.34), "owner": 0, "progress": 0.0, "name": "ВОСТОК"}
	]
	game_running = true
	_build_ui()
	_status("Матч начался. Займите нейтральные точки.")

func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	var top := PanelContainer.new()
	top.custom_minimum_size.y = 58
	top.add_theme_stylebox_override("panel", _style(Color("1c261d")))
	root.add_child(top)
	var row := HBoxContainer.new()
	top.add_child(row)
	credits_label = Label.new()
	row.add_child(credits_label)
	timer_label = Label.new()
	row.add_child(timer_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var menu := _button("В МЕНЮ", 15)
	menu.pressed.connect(_show_menu)
	row.add_child(menu)
	board = Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_map)
	board.gui_input.connect(_map_input)
	root.add_child(board)
	var bottom := PanelContainer.new()
	bottom.custom_minimum_size.y = 132
	bottom.add_theme_stylebox_override("panel", _style(Color("1c261d")))
	root.add_child(bottom)
	var col := VBoxContainer.new()
	bottom.add_child(col)
	var shop := HBoxContainer.new()
	col.add_child(shop)
	for key in CLASSES:
		var b := _button("%s\n%d CR" % [key, CLASSES[key].cost], 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 62
		b.pressed.connect(_buy.bind(key))
		shop.add_child(b)
	status_label = Label.new()
	col.add_child(status_label)
	_update_hud()

func _draw_map() -> void:
	if not is_instance_valid(board):
		return
	var s := board.size
	board.draw_rect(Rect2(Vector2.ZERO, s), Color("344234"))
	for x in range(0, int(s.x), 48):
		board.draw_line(Vector2(x, 0), Vector2(x, s.y), Color(0.8, 0.85, 0.75, 0.07))
	for y in range(0, int(s.y), 48):
		board.draw_line(Vector2(0, y), Vector2(s.x, y), Color(0.8, 0.85, 0.75, 0.07))
	board.draw_rect(Rect2(18, s.y * 0.5 - 45, 70, 90), Color("52634a"))
	board.draw_rect(Rect2(s.x - 88, s.y * 0.5 - 45, 70, 90), Color("704b43"))
	for p in points:
		var pos: Vector2 = p.at * s
		var c := Color("a18c52")
		if p.owner == 1: c = Color("a9c77d")
		elif p.owner == 2: c = Color("c77b70")
		board.draw_circle(pos, 24, c)
		board.draw_arc(pos, 30, 0, TAU, 32, Color.WHITE, 2)
		board.draw_string(ThemeDB.fallback_font, pos + Vector2(-30, 44), p.name, HORIZONTAL_ALIGNMENT_LEFT, 90, 12, Color.WHITE)
	for i in range(groups.size()):
		var g := groups[i]
		var c := Color("a9c77d") if g.side == 1 else Color("c77b70")
		board.draw_circle(g.pos, 11, c)
		if i == selected:
			board.draw_arc(g.pos, 19, 0, TAU, 32, Color("f0d47a"), 2.5)

func _map_input(event: InputEvent) -> void:
	if not game_running:
		return
	var pos := Vector2.ZERO
	var pressed := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		pressed = true
	elif event is InputEventScreenTouch and event.pressed:
		pos = event.position
		pressed = true
	if not pressed:
		return
	var previous_selected := selected
	var found := -1
	for i in range(groups.size()):
		if groups[i].side == 1 and groups[i].pos.distance_to(pos) < 25:
			found = i
			break
	if found >= 0:
		selected = found
		_status("Выбрана группа: " + groups[selected].kind)
	elif previous_selected >= 0 and previous_selected < groups.size():
		selected = previous_selected
		groups[selected].target = pos
		_status("Группа направлена к выбранной области.")
	else:
		selected = -1
		_status("Сначала выберите свою группу.")
	board.queue_redraw()

func _buy(kind: String) -> void:
	if credits < CLASSES[kind].cost or _count(1) >= 30:
		_status("Недостаточно кредитов или достигнут лимит групп.")
		return
	credits -= CLASSES[kind].cost
	var start := Vector2(110, board.size.y * 0.5 + rng.randf_range(-70, 70))
	groups.append({"kind": kind, "side": 1, "pos": start, "target": _nearest_point(start), "speed": CLASSES[kind].speed, "influence": CLASSES[kind].influence})
	_status("Добавлена группа: " + kind)
	_update_hud()

func _ai_buy() -> void:
	if _count(2) >= 30:
		return
	var options: Array[String] = []
	for kind in CLASSES:
		if ai_credits >= CLASSES[kind].cost:
			options.append(kind)
	if options.is_empty():
		return
	var kind := options[rng.randi_range(0, options.size() - 1)]
	ai_credits -= CLASSES[kind].cost
	var start := Vector2(board.size.x - 110, board.size.y * 0.5 + rng.randf_range(-70, 70))
	groups.append({"kind": kind, "side": 2, "pos": start, "target": _nearest_point(start), "speed": CLASSES[kind].speed, "influence": CLASSES[kind].influence})

func _move_groups(delta: float) -> void:
	for i in range(groups.size()):
		var g := groups[i]
		var offset: Vector2 = g.target - g.pos
		if offset.length() > 5:
			g.pos += offset.normalized() * g.speed * delta
		else:
			g.target = _nearest_point(g.pos, true)
		groups[i] = g

func _nearest_point(from: Vector2, include_owned := false) -> Vector2:
	var best := board.size * 0.5
	var best_d := INF
	for p in points:
		if not include_owned and p.owner != 0:
			continue
		var candidate: Vector2 = p.at * board.size
		var d := from.distance_to(candidate)
		if d < best_d:
			best_d = d
			best = candidate
	return best

func _capture_points(delta: float) -> void:
	for p in points:
		var pos: Vector2 = p.at * board.size
		var player_power := 0
		var ai_power := 0
		for g in groups:
			if g.pos.distance_to(pos) <= 68:
				if g.side == 1: player_power += g.influence
				else: ai_power += g.influence
		if player_power > ai_power and player_power > 0:
			p.progress = minf(p.progress + delta, 5.0)
			if p.progress >= 5.0: p.owner = 1
		elif ai_power > player_power and ai_power > 0:
			p.progress = maxf(p.progress - delta, -5.0)
			if p.progress <= -5.0: p.owner = 2
		elif player_power == 0 and ai_power == 0:
			p.progress = move_toward(p.progress, 0.0, delta * 0.25)

func _score_points() -> void:
	player_score = 0
	ai_score = 0
	for p in points:
		if p.owner == 1: player_score += 10
		elif p.owner == 2: ai_score += 10

func _count(side: int) -> int:
	var n := 0
	for g in groups:
		if g.side == side: n += 1
	return n

func _show_question() -> void:
	if is_instance_valid(question_panel):
		question_panel.queue_free()
	question_panel = PanelContainer.new()
	question_panel.set_anchors_preset(Control.PRESET_CENTER)
	question_panel.position = Vector2(-240, -110)
	question_panel.custom_minimum_size = Vector2(480, 220)
	question_panel.add_theme_stylebox_override("panel", _style(Color("202b21")))
	add_child(question_panel)
	var col := VBoxContainer.new()
	question_panel.add_child(col)
	var q := Label.new()
	q.text = QUESTIONS[rng.randi_range(0, QUESTIONS.size() - 1)]
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(q)
	var row := HBoxContainer.new()
	col.add_child(row)
	for answer in ["Согласен", "Не согласен", "Зависит"]:
		var b := _button(answer, 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_answer_question)
		row.add_child(b)

func _answer_question() -> void:
	credits += 100
	_status("Ответ принят: +100 кредитов.")
	if is_instance_valid(question_panel): question_panel.queue_free()
	question_panel = null
	_update_hud()

func _finish_match() -> void:
	game_running = false
	var result := "ПОБЕДА" if player_score > ai_score else "ПОРАЖЕНИЕ" if ai_score > player_score else "НИЧЬЯ"
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-210, -85)
	panel.custom_minimum_size = Vector2(420, 170)
	panel.add_theme_stylebox_override("panel", _style(Color("202b21")))
	add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	var title := Label.new()
	title.text = result
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	col.add_child(title)
	var score := Label.new()
	score.text = "Ваш счёт: %d | ИИ: %d" % [player_score, ai_score]
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(score)
	var b := _button("В ГЛАВНОЕ МЕНЮ", 16)
	b.pressed.connect(_show_menu)
	col.add_child(b)

func _update_hud() -> void:
	if is_instance_valid(credits_label): credits_label.text = "КРЕДИТЫ: %d   |   КОНТРОЛЬ: %d   " % [credits, player_score]
	if is_instance_valid(timer_label):
		var left := maxi(0, int(MATCH_SECONDS - elapsed))
		timer_label.text = "%02d:%02d" % [left / 60, left % 60]

func _status(message: String) -> void:
	if is_instance_valid(status_label): status_label.text = message

func _button(text_value: String, size: int) -> Button:
	var b := Button.new()
	b.text = text_value
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", _style(Color("354433")))
	b.add_theme_stylebox_override("hover", _style(Color("4a5b43")))
	return b

func _style(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.corner_radius_top_left = 8
	s.corner_radius_top_right = 8
	s.corner_radius_bottom_left = 8
	s.corner_radius_bottom_right = 8
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func _clear() -> void:
	for child in get_children():
		child.queue_free()
	board = null
	credits_label = null
	timer_label = null
	status_label = null
	question_panel = null
