extends Control
class_name LobbyUI

const BrowserInputScript = preload("res://BrowserInput.gd")

signal host_requested(player_name: String)
signal join_requested(player_name: String, target_ip: String)
signal copy_code_requested
signal game_selected(game_id: String)
signal start_game_requested(game_id: String)

const TABLE_IMAGE_PATH := "res://assets/tableimage.png"

const COL_WOOD_BG := Color("#6E3E1E")
const COL_WOOD_DARK := Color("#3B1E0C")
const COL_WOOD_LIGHT := Color("#A86B3E")
const COL_CREAM := Color("#F4E3C3")
const COL_CREAM_CARD := Color("#FAF0DC")
const COL_INK := Color("#23160D")
const COL_MUTED := Color("#6E5442")
const COL_CORAL := Color("#E56343")
const COL_TEAL := Color("#1E8E7A")
const COL_GOLD := Color("#D99626")
const COL_VIOLET := Color("#6D5CE6")
const COL_GREEN := Color("#2E8B47")

var header_title_label: Label
var header_sub_label: Label
var room_ip_label: Label
var status_label: Label

var top_left_token: PanelContainer
var top_left_initial: Label
var top_right_token: PanelContainer
var top_right_initial: Label

var left_seats_vbox: VBoxContainer
var right_seats_vbox: VBoxContainer

var trivia_btn: Button
var sketch_btn: Button
var word_btn: Button
var start_game_btn: Button
var join_seat_btn: Button
var host_btn: Button
var copy_btn: Button

var name_input: LineEdit
var ip_input: LineEdit
var name_set_btn: Button
var _latest_name_text := ""
var _latest_ip_text := ""

var selected_game := "trivia"
var _is_room_leader := false

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh_mode_buttons()

func _make_box(
	bg: Color,
	radius: int = 16,
	border_col: Color = COL_WOOD_DARK,
	border_w: int = 2,
	pad_x: int = 12,
	pad_y: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if border_w > 0:
		sb.border_color = border_col
		sb.set_border_width_all(border_w)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

func _set_rect_anchors(ctrl: Control, l: float, t: float, r: float, b: float) -> void:
	ctrl.anchor_left = l
	ctrl.anchor_top = t
	ctrl.anchor_right = r
	ctrl.anchor_bottom = b
	ctrl.offset_left = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_bottom = 0.0

func _set_centered_box(ctrl: Control, cx: float, cy: float, w: float, h: float) -> void:
	ctrl.anchor_left = cx
	ctrl.anchor_top = cy
	ctrl.anchor_right = cx
	ctrl.anchor_bottom = cy
	ctrl.offset_left = -w * 0.5
	ctrl.offset_top = -h * 0.5
	ctrl.offset_right = w * 0.5
	ctrl.offset_bottom = h * 0.5

func _style_line_edit(le: LineEdit, placeholder_txt: String) -> void:
	BrowserInputScript.configure_line_edit(le)
	le.placeholder_text = placeholder_txt
	le.editable = true
	le.context_menu_enabled = true
	le.caret_blink = true
	le.caret_blink_interval = 0.5
	le.caret_force_displayed = true
	le.add_theme_stylebox_override("normal", _make_box(COL_CREAM_CARD, 8, COL_WOOD_DARK, 1, 10, 4))
	le.add_theme_stylebox_override("focus", _make_box(Color.WHITE, 8, COL_TEAL, 2, 10, 4))
	le.add_theme_color_override("font_color", COL_INK)
	le.add_theme_color_override("font_placeholder_color", COL_MUTED)
	le.add_theme_color_override("caret_color", Color("#111111"))

func _read_name_text(source: String) -> String:
	BrowserInputScript.release_mobile_focus()
	name_input.release_focus()
	var current_text := name_input.text
	var value := current_text if not current_text.strip_edges().is_empty() else _latest_name_text
	BrowserInputScript.log_text_flush(source, value)
	return value.strip_edges()

func _read_ip_text(source: String) -> String:
	BrowserInputScript.release_mobile_focus()
	ip_input.release_focus()
	var current_text := ip_input.text
	var value := current_text if not current_text.strip_edges().is_empty() else _latest_ip_text
	BrowserInputScript.log_text_flush(source, value)
	return value.strip_edges()

func _on_name_text_changed(new_text: String) -> void:
	_latest_name_text = new_text
	BrowserInputScript.log_text_flush("text_changed", new_text)

func _on_name_text_submitted(submitted_text: String) -> void:
	_latest_name_text = submitted_text
	BrowserInputScript.log_text_flush("text_submitted", submitted_text)
	_on_name_set_pressed()

func _on_name_focus_exited() -> void:
	var flushed_text := name_input.text
	if not flushed_text.strip_edges().is_empty():
		_latest_name_text = flushed_text
	BrowserInputScript.log_text_flush("blur", flushed_text if not flushed_text.is_empty() else _latest_name_text)

func _on_ip_text_changed(new_text: String) -> void:
	_latest_ip_text = new_text
	BrowserInputScript.log_text_flush("text_changed", new_text)

func _on_ip_text_submitted(submitted_text: String) -> void:
	_latest_ip_text = submitted_text
	BrowserInputScript.log_text_flush("text_submitted", submitted_text)

func _on_ip_focus_exited() -> void:
	var flushed_text := ip_input.text
	if not flushed_text.strip_edges().is_empty():
		_latest_ip_text = flushed_text
	BrowserInputScript.log_text_flush("blur", flushed_text if not flushed_text.is_empty() else _latest_ip_text)

func _on_name_set_pressed() -> void:
	var value := _read_name_text("button")
	if not value.is_empty():
		_latest_name_text = value
		if name_input.text != value:
			name_input.text = value
		Network.local_player_name = value

func _on_host_button_pressed() -> void:
	host_requested.emit(_read_name_text("button"))

func _on_join_button_pressed() -> void:
	join_requested.emit(_read_name_text("button"), _read_ip_text("button"))

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = COL_WOOD_BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := Control.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# --- TOP TITLE HEADER ---
	var title_box := VBoxContainer.new()
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_theme_constant_override("separation", 1)
	_set_rect_anchors(title_box, 0.18, 0.01, 0.82, 0.12)
	root.add_child(title_box)

	header_title_label = Label.new()
	header_title_label.text = "A Round Table"
	header_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_title_label.add_theme_font_size_override("font_size", 36)
	header_title_label.add_theme_color_override("font_color", COL_CREAM_CARD)
	title_box.add_child(header_title_label)

	header_sub_label = Label.new()
	header_sub_label.text = "Choose a game, take a seat, and play."
	header_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_sub_label.add_theme_font_size_override("font_size", 14)
	header_sub_label.add_theme_color_override("font_color", COL_CREAM)
	title_box.add_child(header_sub_label)

	# --- CENTRAL TABLE ARTWORK STAGE ---
	var stage := Control.new()
	_set_rect_anchors(stage, 0.16, 0.12, 0.84, 0.85)
	root.add_child(stage)

	if ResourceLoader.exists(TABLE_IMAGE_PATH):
		var table_tex := TextureRect.new()
		table_tex.texture = load(TABLE_IMAGE_PATH)
		table_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		table_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		table_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		table_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.add_child(table_tex)

	# Top-left & top-right circular tokens seated on the upper table rim
	top_left_token = PanelContainer.new()
	top_left_token.add_theme_stylebox_override("panel", _make_box(COL_CORAL, 23, COL_WOOD_DARK, 3, 2, 2))
	_set_centered_box(top_left_token, 0.325, 0.175, 46, 46)
	stage.add_child(top_left_token)

	top_left_initial = Label.new()
	top_left_initial.text = "A"
	top_left_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_left_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_left_initial.add_theme_font_size_override("font_size", 18)
	top_left_initial.add_theme_color_override("font_color", Color.WHITE)
	top_left_token.add_child(top_left_initial)

	top_right_token = PanelContainer.new()
	top_right_token.add_theme_stylebox_override("panel", _make_box(COL_VIOLET, 23, COL_WOOD_DARK, 3, 2, 2))
	_set_centered_box(top_right_token, 0.675, 0.175, 46, 46)
	stage.add_child(top_right_token)

	top_right_initial = Label.new()
	top_right_initial.text = "T"
	top_right_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_right_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_right_initial.add_theme_font_size_override("font_size", 18)
	top_right_initial.add_theme_color_override("font_color", Color.WHITE)
	top_right_token.add_child(top_right_initial)

	# Game Modes balanced inside the upper cream crescent
	trivia_btn = Button.new()
	trivia_btn.text = "Trivia"
	trivia_btn.add_theme_font_size_override("font_size", 12)
	trivia_btn.pressed.connect(
		func():
			set_selected_game("trivia")
			game_selected.emit("trivia")
	)
	_set_centered_box(trivia_btn, 0.36, 0.305, 76, 34)
	stage.add_child(trivia_btn)

	sketch_btn = Button.new()
	sketch_btn.text = "Sketch"
	sketch_btn.add_theme_font_size_override("font_size", 12)
	sketch_btn.pressed.connect(
		func():
			set_selected_game("sketch")
			game_selected.emit("sketch")
	)
	_set_centered_box(sketch_btn, 0.50, 0.285, 76, 34)
	stage.add_child(sketch_btn)

	word_btn = Button.new()
	word_btn.text = "Word"
	word_btn.add_theme_font_size_override("font_size", 12)
	word_btn.pressed.connect(
		func():
			set_selected_game("word")
			game_selected.emit("word")
	)
	_set_centered_box(word_btn, 0.64, 0.305, 76, 34)
	stage.add_child(word_btn)

	# Center "Start game" medallion button dead-center on the compass dial
	start_game_btn = Button.new()
	start_game_btn.text = "Start\ngame"
	start_game_btn.add_theme_font_size_override("font_size", 14)
	start_game_btn.add_theme_stylebox_override("normal", _make_box(COL_CREAM_CARD, 37, COL_WOOD_DARK, 3, 4, 4))
	start_game_btn.add_theme_stylebox_override("hover", _make_box(COL_CORAL, 37, COL_WOOD_DARK, 3, 4, 4))
	start_game_btn.add_theme_stylebox_override("disabled", _make_box(COL_CREAM, 37, COL_MUTED, 2, 4, 4))
	start_game_btn.add_theme_color_override("font_color", COL_INK)
	start_game_btn.add_theme_color_override("font_disabled_color", COL_MUTED)
	start_game_btn.pressed.connect(func(): start_game_requested.emit(selected_game))
	_set_centered_box(start_game_btn, 0.50, 0.50, 74, 74)
	stage.add_child(start_game_btn)

	# Moved down to sit above the lower 1..10 dial without crowding the center medallion
	var rules_box := VBoxContainer.new()
	rules_box.alignment = BoxContainer.ALIGNMENT_CENTER
	rules_box.add_theme_constant_override("separation", 2)
	_set_centered_box(rules_box, 0.50, 0.73, 175, 48)
	stage.add_child(rules_box)

	var rules_lbl := Label.new()
	rules_lbl.text = "Party Rounds"
	rules_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rules_lbl.add_theme_font_size_override("font_size", 12)
	rules_lbl.add_theme_color_override("font_color", COL_CREAM_CARD)
	rules_box.add_child(rules_lbl)

	var ip_row := HBoxContainer.new()
	ip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ip_row.add_theme_constant_override("separation", 5)
	rules_box.add_child(ip_row)

	room_ip_label = Label.new()
	room_ip_label.text = "127.0.0.1"
	room_ip_label.add_theme_font_size_override("font_size", 12)
	room_ip_label.add_theme_color_override("font_color", COL_CREAM_CARD)
	ip_row.add_child(room_ip_label)

	copy_btn = Button.new()
	copy_btn.text = "Copy"
	copy_btn.add_theme_font_size_override("font_size", 11)
	copy_btn.add_theme_stylebox_override("normal", _make_box(COL_CREAM_CARD, 8, COL_WOOD_DARK, 1, 7, 2))
	copy_btn.add_theme_stylebox_override("hover", _make_box(COL_GOLD, 8, COL_WOOD_DARK, 1, 7, 2))
	copy_btn.add_theme_color_override("font_color", COL_INK)
	copy_btn.pressed.connect(func(): copy_code_requested.emit())
	ip_row.add_child(copy_btn)

	# --- LEFT & RIGHT PLAYER SEAT CARDS ---
	left_seats_vbox = VBoxContainer.new()
	left_seats_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	left_seats_vbox.add_theme_constant_override("separation", 14)
	_set_rect_anchors(left_seats_vbox, 0.02, 0.25, 0.18, 0.80)
	root.add_child(left_seats_vbox)

	right_seats_vbox = VBoxContainer.new()
	right_seats_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	right_seats_vbox.add_theme_constant_override("separation", 14)
	_set_rect_anchors(right_seats_vbox, 0.82, 0.25, 0.98, 0.80)
	root.add_child(right_seats_vbox)

	# --- BOTTOM HOST / JOIN BAR ---
	var seat_bar := PanelContainer.new()
	seat_bar.add_theme_stylebox_override("panel", _make_box(COL_CREAM, 14, COL_WOOD_DARK, 2, 12, 6))
	_set_rect_anchors(seat_bar, 0.10, 0.87, 0.90, 0.945)
	root.add_child(seat_bar)

	var bar_hbox := HBoxContainer.new()
	bar_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_hbox.add_theme_constant_override("separation", 8)
	seat_bar.add_child(bar_hbox)

	name_input = LineEdit.new()
	name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_line_edit(name_input, "Your name")
	name_input.text_changed.connect(_on_name_text_changed)
	name_input.text_submitted.connect(_on_name_text_submitted)
	name_input.focus_exited.connect(_on_name_focus_exited)
	bar_hbox.add_child(name_input)

	ip_input = LineEdit.new()
	ip_input.text = "wss://the-round-table-obr1.onrender.com"
	ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_line_edit(ip_input, "wss://your-app.up.railway.app")
	ip_input.text_changed.connect(_on_ip_text_changed)
	ip_input.text_submitted.connect(_on_ip_text_submitted)
	ip_input.focus_exited.connect(_on_ip_focus_exited)
	bar_hbox.add_child(ip_input)

	name_set_btn = Button.new()
	name_set_btn.text = "Set Name"
	name_set_btn.custom_minimum_size = Vector2(86, 32)
	name_set_btn.pressed.connect(_on_name_set_pressed)
	bar_hbox.add_child(name_set_btn)

	host_btn = Button.new()
	host_btn.text = "Host Table"
	host_btn.custom_minimum_size = Vector2(102, 32)
	host_btn.add_theme_stylebox_override("normal", _make_box(COL_GOLD, 10, COL_WOOD_DARK, 2, 10, 3))
	host_btn.add_theme_stylebox_override("hover", _make_box(COL_GOLD.lightened(0.12), 10, COL_WOOD_DARK, 2, 10, 3))
	host_btn.add_theme_color_override("font_color", COL_INK)
	host_btn.pressed.connect(_on_host_button_pressed)
	bar_hbox.add_child(host_btn)
	host_btn.visible = false
	host_btn.disabled = true

	join_seat_btn = Button.new()
	join_seat_btn.text = "Join Table"
	join_seat_btn.custom_minimum_size = Vector2(102, 32)
	join_seat_btn.add_theme_stylebox_override("normal", _make_box(COL_TEAL, 10, COL_WOOD_DARK, 2, 10, 3))
	join_seat_btn.add_theme_stylebox_override("hover", _make_box(COL_TEAL.lightened(0.12), 10, COL_WOOD_DARK, 2, 10, 3))
	join_seat_btn.add_theme_color_override("font_color", Color.WHITE)
	join_seat_btn.pressed.connect(_on_join_button_pressed)
	bar_hbox.add_child(join_seat_btn)

	status_label = Label.new()
	status_label.text = ""
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 13)
	status_label.add_theme_color_override("font_color", COL_CREAM)
	_set_rect_anchors(status_label, 0.08, 0.95, 0.92, 0.99)
	root.add_child(status_label)

func _refresh_mode_buttons() -> void:
	if trivia_btn != null:
		var sel := (selected_game == "trivia")
		trivia_btn.add_theme_stylebox_override("normal", _make_box(COL_CORAL if sel else COL_CREAM_CARD, 14, COL_WOOD_DARK, 2, 10, 5))
		trivia_btn.add_theme_color_override("font_color", Color.WHITE if sel else COL_INK)
	if sketch_btn != null:
		var sel := (selected_game == "sketch")
		sketch_btn.add_theme_stylebox_override("normal", _make_box(COL_TEAL if sel else COL_CREAM_CARD, 14, COL_WOOD_DARK, 2, 10, 5))
		sketch_btn.add_theme_color_override("font_color", Color.WHITE if sel else COL_INK)
	if word_btn != null:
		var sel := (selected_game == "word" or selected_game == "word_scramble")
		word_btn.add_theme_stylebox_override("normal", _make_box(COL_GOLD if sel else COL_CREAM_CARD, 14, COL_WOOD_DARK, 2, 10, 5))
		word_btn.add_theme_color_override("font_color", COL_INK)

func _make_seat_card(player_name: String, badge_text: String, token_color: Color, is_host: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(106, 96)
	card.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 14, COL_WOOD_DARK, 2, 8, 8))

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	var token := PanelContainer.new()
	token.custom_minimum_size = Vector2(36, 36)
	token.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	token.add_theme_stylebox_override("panel", _make_box(token_color, 18, COL_WOOD_DARK, 2, 4, 4))
	vbox.add_child(token)

	var init_lbl := Label.new()
	var clean := player_name.strip_edges()
	init_lbl.text = clean.left(1).to_upper() if not clean.is_empty() else "?"
	init_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	init_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	init_lbl.add_theme_font_size_override("font_size", 16)
	init_lbl.add_theme_color_override("font_color", Color.WHITE)
	token.add_child(init_lbl)

	var name_lbl := Label.new()
	name_lbl.text = clean if not clean.is_empty() else "Open Seat"
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", COL_INK)
	vbox.add_child(name_lbl)

	var role_lbl := Label.new()
	role_lbl.text = badge_text
	role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_lbl.add_theme_font_size_override("font_size", 12)
	role_lbl.add_theme_color_override("font_color", COL_GREEN if is_host else COL_MUTED)
	vbox.add_child(role_lbl)

	return card

# --- PUBLIC API FOR lobby.gd ---

func set_selected_game(game_id: String) -> void:
	selected_game = game_id
	_refresh_mode_buttons()

func set_room_info(ip_text: String, _hint_text: String = "") -> void:
	if room_ip_label != null:
		room_ip_label.text = ip_text

func set_connection_state(connected: bool, is_host: bool) -> void:
	start_game_btn.visible = is_host
	start_game_btn.disabled = not (connected and is_host)
	if host_btn != null:
		host_btn.disabled = connected
	if join_seat_btn != null:
		join_seat_btn.disabled = connected
	if not connected:
		header_sub_label.text = "Gather 'round the digital table."
	elif is_host:
		header_sub_label.text = "You are hosting the table."
	else:
		header_sub_label.text = "Seated at the table — waiting for host."

func set_status(message: String) -> void:
	if status_label != null:
		status_label.text = message

func set_room_leader(is_leader: bool) -> void:
	_is_room_leader = is_leader
	for button in [trivia_btn, sketch_btn, word_btn]:
		if button != null:
			button.disabled = not is_leader
	if start_game_btn != null:
		start_game_btn.visible = is_leader

func update_players(players: Dictionary, host_id: int = 1) -> void:
	for child in left_seats_vbox.get_children():
		child.queue_free()
	for child in right_seats_vbox.get_children():
		child.queue_free()

	var palette := [COL_CORAL, COL_VIOLET, COL_TEAL, COL_GOLD]
	var idx := 0
	var initials: Array[String] = []

	for id in players:
		var p_var: Variant = players[id]
		if typeof(p_var) != TYPE_DICTIONARY:
			continue
		var p: Dictionary = p_var
		var pid := int(id)
		var is_host := pid == host_id
		var p_name: String = str(p.get("name", "Player")).strip_edges()
		var initial := p_name.left(1).to_upper() if not p_name.is_empty() else "P"
		initials.append(initial)
		var col: Color = palette[idx % palette.size()]
		var seat := _make_seat_card(p_name, "Host" if is_host else "Ready", col, is_host)

		if idx % 2 == 0:
			left_seats_vbox.add_child(seat)
		else:
			right_seats_vbox.add_child(seat)
		idx += 1

	top_left_initial.text = initials[0] if initials.size() > 0 else "A"
	top_right_initial.text = initials[1] if initials.size() > 1 else "T"

	if players.is_empty():
		left_seats_vbox.add_child(_make_seat_card("Seat 1", "Host", COL_CORAL, true))
		right_seats_vbox.add_child(_make_seat_card("Seat 2", "Open", COL_TEAL, false))

func reset_lobby(local_ip: String = "") -> void:
	selected_game = "trivia"
	_refresh_mode_buttons()

	if name_input != null:
		name_input.text = ""
	if ip_input != null:
		ip_input.text = local_ip

	set_room_info(local_ip, "")
	set_status("")
	set_connection_state(false, false)

	if host_btn != null:
		host_btn.disabled = false
	if join_seat_btn != null:
		join_seat_btn.disabled = false

	update_players({}, 1)
