extends Control
class_name SketchUI

const BrowserInputScript = preload("res://BrowserInput.gd")

signal deal_prompt_requested(prompt_text: String, duration_sec: int)
signal reveal_scores_requested()
signal next_round_requested()
signal finish_game_requested()
signal vote_cast(target_peer_id: int)
signal return_lobby_requested()

const COL_BG_WOOD := Color("#5B371C")
const COL_WOOD_DARK := Color("#3D2310")
const COL_WOOD_RIM := Color("#784A27")
const COL_CREAM_CARD := Color("#F7EEDB")
const COL_CREAM_SOFT := Color("#EFE0C4")
const COL_INK := Color("#23160D")
const COL_MUTED := Color("#6E5039")
const COL_CORAL := Color("#E25A3B")
const COL_GOLD := Color("#D99B26")
const COL_TEAL := Color("#1E8C7A")

const BRUSH_COLORS: Array[Color] = [
	Color("#23160D"),
	Color("#E25A3B"),
	Color("#1E8C7A"),
	Color("#5B5CE6"),
	Color("#D99B26")
]

var title_label: Label
var subtitle_label: Label
var prompt_pill_label: Label
var timer_pill_label: Label
var status_label: Label

var prompt_card_label: Label
var prompt_image: TextureRect
var draw_surface: _SketchCanvasControl

var host_controls_row: HBoxContainer
var prompt_input: LineEdit
var _latest_prompt_text := ""
var prompt_set_btn: Button
var duration_spin: SpinBox
var deal_prompt_btn: Button
var reveal_btn: Button

var back_lobby_btn: Button
var next_round_btn: Button

var left_scores_vbox: VBoxContainer
var right_scores_vbox: VBoxContainer

var reveal_overlay: PanelContainer
var reveal_grid: HBoxContainer
var game_over_overlay: PanelContainer
var game_over_list: VBoxContainer
var game_over_winner_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG_WOOD
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center_disc := _SketchTableArt.new()
	center_disc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center_disc)

	# Header
	var header := VBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 4)
	_set_rect_anchors(header, 0.12, 0.015, 0.88, 0.145)
	add_child(header)

	title_label = Label.new()
	title_label.text = "Sketch Battle"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 28)
	title_label.add_theme_color_override("font_color", COL_CREAM_CARD)
	header.add_child(title_label)

	subtitle_label = Label.new()
	subtitle_label.text = "Choose a word. Everyone draws."
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.add_theme_font_size_override("font_size", 13)
	subtitle_label.add_theme_color_override("font_color", COL_CREAM_SOFT)
	header.add_child(subtitle_label)

	var pills := HBoxContainer.new()
	pills.alignment = BoxContainer.ALIGNMENT_CENTER
	pills.add_theme_constant_override("separation", 8)
	header.add_child(pills)

	var p_pill := PanelContainer.new()
	p_pill.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 10, COL_WOOD_DARK, 1, 14, 4))
	pills.add_child(p_pill)

	prompt_pill_label = Label.new()
	prompt_pill_label.text = "Waiting..."
	prompt_pill_label.add_theme_font_size_override("font_size", 13)
	prompt_pill_label.add_theme_color_override("font_color", COL_INK)
	p_pill.add_child(prompt_pill_label)

	var t_pill := PanelContainer.new()
	t_pill.add_theme_stylebox_override("panel", _make_box(COL_GOLD, 10, COL_WOOD_DARK, 1, 12, 4))
	pills.add_child(t_pill)

	timer_pill_label = Label.new()
	timer_pill_label.text = "45s"
	timer_pill_label.add_theme_font_size_override("font_size", 13)
	timer_pill_label.add_theme_color_override("font_color", COL_INK)
	t_pill.add_child(timer_pill_label)

	# Main Play Stage: Target Card + Player Drawing Canvas
	var stage := HBoxContainer.new()
	stage.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_theme_constant_override("separation", 18)
	_set_rect_anchors(stage, 0.16, 0.165, 0.84, 0.72)
	add_child(stage)

	# Target Reference Card
	var ref_card := PanelContainer.new()
	ref_card.custom_minimum_size = Vector2(210, 260)
	ref_card.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 14, COL_WOOD_DARK, 2, 12, 10))
	stage.add_child(ref_card)

	var ref_vbox := VBoxContainer.new()
	ref_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	ref_vbox.add_theme_constant_override("separation", 8)
	ref_card.add_child(ref_vbox)

	var ref_cap := Label.new()
	ref_cap.text = "Draw This"
	ref_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ref_cap.add_theme_font_size_override("font_size", 13)
	ref_cap.add_theme_color_override("font_color", COL_MUTED)
	ref_vbox.add_child(ref_cap)

	var ref_box := Control.new()
	ref_box.custom_minimum_size = Vector2(180, 180)
	ref_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ref_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ref_vbox.add_child(ref_box)

	prompt_card_label = Label.new()
	prompt_card_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt_card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_card_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_card_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_card_label.add_theme_font_size_override("font_size", 22)
	prompt_card_label.add_theme_color_override("font_color", COL_INK)
	prompt_card_label.text = "Waiting for prompt"
	ref_box.add_child(prompt_card_label)

	prompt_image = TextureRect.new()
	prompt_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prompt_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	prompt_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_image.visible = false
	ref_box.add_child(prompt_image)

	# Drawing Canvas Card
	var draw_card := PanelContainer.new()
	draw_card.custom_minimum_size = Vector2(310, 260)
	draw_card.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 14, COL_WOOD_DARK, 2, 10, 10))
	stage.add_child(draw_card)

	var draw_vbox := VBoxContainer.new()
	draw_vbox.add_theme_constant_override("separation", 8)
	draw_card.add_child(draw_vbox)

	var canvas_frame := PanelContainer.new()
	canvas_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_frame.add_theme_stylebox_override("panel", _make_box(Color("#FAF2E1"), 8, COL_WOOD_DARK, 2, 0, 0))
	draw_vbox.add_child(canvas_frame)

	draw_surface = _SketchCanvasControl.new()
	draw_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas_frame.add_child(draw_surface)

	# Brush Palette + Undo / Clear
	var tools_row := HBoxContainer.new()
	tools_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tools_row.add_theme_constant_override("separation", 6)
	draw_vbox.add_child(tools_row)

	for col in BRUSH_COLORS:
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(24, 24)
		swatch.add_theme_stylebox_override("normal", _make_box(col, 12, COL_WOOD_DARK, 1, 0, 0))
		swatch.add_theme_stylebox_override("hover", _make_box(col, 12, Color.WHITE, 2, 0, 0))
		swatch.add_theme_stylebox_override("pressed", _make_box(col, 12, Color.WHITE, 2, 0, 0))
		swatch.pressed.connect(func(): draw_surface.brush_color = col)
		tools_row.add_child(swatch)

	var undo_btn := _make_pill_button("Undo", COL_CREAM_SOFT, COL_INK, 12)
	undo_btn.pressed.connect(func(): draw_surface.undo())
	tools_row.add_child(undo_btn)

	var clear_btn := _make_pill_button("Clear", COL_CORAL, Color.WHITE, 12)
	clear_btn.pressed.connect(func(): draw_surface.clear_strokes())
	tools_row.add_child(clear_btn)

	# Side Scoreboards (Left & Right)
	left_scores_vbox = VBoxContainer.new()
	left_scores_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	left_scores_vbox.add_theme_constant_override("separation", 8)
	_set_rect_anchors(left_scores_vbox, 0.03, 0.20, 0.15, 0.80)
	add_child(left_scores_vbox)

	right_scores_vbox = VBoxContainer.new()
	right_scores_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	right_scores_vbox.add_theme_constant_override("separation", 8)
	_set_rect_anchors(right_scores_vbox, 0.85, 0.20, 0.97, 0.80)
	add_child(right_scores_vbox)

	# Host Controls Row
	host_controls_row = HBoxContainer.new()
	host_controls_row.alignment = BoxContainer.ALIGNMENT_CENTER
	host_controls_row.add_theme_constant_override("separation", 8)
	host_controls_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_set_rect_anchors(host_controls_row, 0.14, 0.74, 0.86, 0.82)
	add_child(host_controls_row)

	prompt_input = LineEdit.new()
	prompt_input.custom_minimum_size = Vector2(220, 36)
	_style_line_edit(prompt_input, "Type a word or phrase...")
	BrowserInputScript.configure_line_edit(prompt_input)
	prompt_input.text_changed.connect(_on_prompt_text_changed)
	prompt_input.text_submitted.connect(_on_prompt_text_submitted)
	prompt_input.focus_exited.connect(_on_prompt_focus_exited)
	host_controls_row.add_child(prompt_input)

	prompt_set_btn = _make_pill_button("Set", COL_CREAM_SOFT, COL_INK, 13)
	prompt_set_btn.pressed.connect(_on_deal_prompt_pressed)
	host_controls_row.add_child(prompt_set_btn)

	duration_spin = SpinBox.new()
	duration_spin.min_value = 15
	duration_spin.max_value = 90
	duration_spin.step = 5
	duration_spin.value = 45
	duration_spin.custom_minimum_size = Vector2(72, 36)
	host_controls_row.add_child(duration_spin)

	deal_prompt_btn = _make_pill_button("Generate Image", COL_GOLD, COL_INK, 13)
	deal_prompt_btn.pressed.connect(_on_deal_prompt_pressed)
	host_controls_row.add_child(deal_prompt_btn)

	reveal_btn = _make_pill_button("Reveal & Score", COL_TEAL, Color.WHITE, 13)
	reveal_btn.pressed.connect(func(): reveal_scores_requested.emit())
	host_controls_row.add_child(reveal_btn)

	# Footer Bar
	var footer_panel := PanelContainer.new()
	footer_panel.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 14, COL_WOOD_DARK, 1, 14, 6))
	_set_rect_anchors(footer_panel, 0.14, 0.84, 0.86, 0.925)
	add_child(footer_panel)

	var footer_row := HBoxContainer.new()
	footer_row.alignment = BoxContainer.ALIGNMENT_CENTER
	footer_row.add_theme_constant_override("separation", 12)
	footer_panel.add_child(footer_row)

	back_lobby_btn = _make_pill_button("Back to Lobby", COL_CREAM_SOFT, COL_INK, 13)
	back_lobby_btn.pressed.connect(func(): return_lobby_requested.emit())
	footer_row.add_child(back_lobby_btn)

	next_round_btn = _make_pill_button("New Round", COL_CORAL, Color.WHITE, 13)
	next_round_btn.pressed.connect(func(): next_round_requested.emit())
	footer_row.add_child(next_round_btn)

	status_label = Label.new()
	status_label.text = ""
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", COL_CREAM_CARD)
	_set_rect_anchors(status_label, 0.12, 0.935, 0.88, 0.985)
	add_child(status_label)

	# Reveal & Voting Overlay
	reveal_overlay = PanelContainer.new()
	reveal_overlay.visible = false
	reveal_overlay.add_theme_stylebox_override("panel", _make_box(Color(0.16, 0.09, 0.04, 0.94), 16, COL_GOLD, 2, 16, 14))
	_set_rect_anchors(reveal_overlay, 0.10, 0.14, 0.90, 0.84)
	add_child(reveal_overlay)

	var rev_vbox := VBoxContainer.new()
	rev_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	rev_vbox.add_theme_constant_override("separation", 10)
	reveal_overlay.add_child(rev_vbox)

	var rev_title := Label.new()
	rev_title.text = "Round Reveal — Vote for the Best Drawing"
	rev_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rev_title.add_theme_font_size_override("font_size", 20)
	rev_title.add_theme_color_override("font_color", COL_CREAM_CARD)
	rev_vbox.add_child(rev_title)

	reveal_grid = HBoxContainer.new()
	reveal_grid.alignment = BoxContainer.ALIGNMENT_CENTER
	reveal_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reveal_grid.add_theme_constant_override("separation", 14)
	rev_vbox.add_child(reveal_grid)

	var rev_close_row := HBoxContainer.new()
	rev_close_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rev_vbox.add_child(rev_close_row)

	var rev_next_btn := _make_pill_button("Add Points & Next Round", COL_CORAL, Color.WHITE, 14)
	rev_next_btn.pressed.connect(func(): next_round_requested.emit())
	rev_close_row.add_child(rev_next_btn)

	var finish_btn := _make_pill_button("Finish Game", COL_GOLD, COL_INK, 14)
	finish_btn.pressed.connect(func(): finish_game_requested.emit())
	rev_close_row.add_child(finish_btn)

	_build_game_over_overlay()

func _build_game_over_overlay() -> void:
	game_over_overlay = PanelContainer.new()
	game_over_overlay.visible = false
	game_over_overlay.add_theme_stylebox_override("panel", _make_box(Color(0.16, 0.09, 0.04, 0.97), 16, COL_GOLD, 2, 18, 14))
	_set_rect_anchors(game_over_overlay, 0.16, 0.12, 0.84, 0.88)
	add_child(game_over_overlay)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	game_over_overlay.add_child(vb)

	var title := Label.new()
	title.text = "Sketch Results"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", COL_GOLD)
	vb.add_child(title)

	game_over_winner_label = Label.new()
	game_over_winner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_over_winner_label.add_theme_font_size_override("font_size", 16)
	game_over_winner_label.add_theme_color_override("font_color", COL_CREAM_CARD)
	vb.add_child(game_over_winner_label)

	game_over_list = VBoxContainer.new()
	game_over_list.add_theme_constant_override("separation", 6)
	game_over_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(game_over_list)

	var back_btn := _make_pill_button("Back to Lobby", COL_CORAL, Color.WHITE, 14)
	back_btn.pressed.connect(func(): return_lobby_requested.emit())
	vb.add_child(back_btn)

func _style_line_edit(le: LineEdit, placeholder_text: String = "") -> void:
	BrowserInputScript.configure_line_edit(le)
	if placeholder_text != "":
		le.placeholder_text = placeholder_text
	le.editable = true
	le.context_menu_enabled = true
	le.caret_blink = true
	le.caret_blink_interval = 0.5
	le.caret_force_displayed = true
	le.add_theme_stylebox_override("normal", _make_box(COL_CREAM_CARD, 8, COL_WOOD_DARK, 1, 10, 4))
	le.add_theme_stylebox_override("focus", _make_box(Color.WHITE, 8, COL_WOOD_DARK, 2, 10, 4))
	le.add_theme_color_override("font_color", COL_INK)
	le.add_theme_color_override("font_placeholder_color", COL_MUTED)
	le.add_theme_color_override("caret_color", Color("#111111"))

func _on_deal_prompt_pressed() -> void:
	prompt_input.release_focus()
	var current_text := prompt_input.text
	var txt := current_text if not current_text.strip_edges().is_empty() else _latest_prompt_text
	txt = txt.strip_edges()
	BrowserInputScript.log_text_flush("button", txt)
	var dur := int(duration_spin.value)
	deal_prompt_requested.emit(txt, dur)

func _on_prompt_text_changed(new_text: String) -> void:
	_latest_prompt_text = new_text
	BrowserInputScript.log_text_flush("text_changed", new_text)
	print("SketchUI: prompt text_changed text='%s'" % new_text)

func _on_prompt_text_submitted(submitted_text: String) -> void:
	_latest_prompt_text = submitted_text
	if prompt_input.text != submitted_text:
		prompt_input.text = submitted_text
	BrowserInputScript.log_text_flush("text_submitted", submitted_text)
	print("SketchUI: prompt text_submitted text='%s'" % submitted_text)
	_on_deal_prompt_pressed()

func _on_prompt_focus_exited() -> void:
	var flushed_text := prompt_input.text
	if not flushed_text.strip_edges().is_empty():
		_latest_prompt_text = flushed_text
	BrowserInputScript.log_text_flush("blur", flushed_text if not flushed_text.is_empty() else _latest_prompt_text)

func configure_for_host(is_host: bool) -> void:
	host_controls_row.visible = is_host
	next_round_btn.visible = is_host

func set_prompt_info(prompt_text: String, _source_label: String) -> void:
	var clean_prompt := prompt_text.strip_edges()
	if clean_prompt.is_empty():
		clean_prompt = "Waiting..."
	prompt_pill_label.text = clean_prompt

func set_timer(seconds_left: float) -> void:
	timer_pill_label.text = "%ds" % int(ceil(maxf(0.0, seconds_left)))

func set_status(msg: String) -> void:
	status_label.text = msg

func set_prompt_card(prompt_text: String) -> void:
	var clean_prompt := prompt_text.strip_edges()
	if clean_prompt.is_empty():
		clean_prompt = "something"
	prompt_card_label.text = "Draw: %s" % clean_prompt

func set_prompt_image(image: Image, prompt_text: String, source_label: String) -> void:
	set_prompt_info(prompt_text, source_label)
	if prompt_image == null:
		return
	if image == null or image.is_empty() or DisplayServer.get_name() == "headless":
		prompt_image.texture = null
		prompt_image.visible = false
		prompt_card_label.visible = true
		if source_label.strip_edges() == "Loading":
			prompt_card_label.text = "Loading..."
		elif source_label.strip_edges() == "Waiting":
			prompt_card_label.text = "Waiting..."
		else:
			set_prompt_card(prompt_text)
		return
	prompt_image.texture = ImageTexture.create_from_image(image)
	prompt_image.visible = true
	prompt_card_label.visible = false

func clear_canvas() -> void:
	if draw_surface != null:
		draw_surface.clear_strokes()

func set_drawing_enabled(enabled: bool) -> void:
	if draw_surface != null:
		draw_surface.drawing_enabled = enabled

func export_drawing_png_buffer() -> PackedByteArray:
	if draw_surface == null:
		return PackedByteArray()
	var w: int = maxi(128, int(draw_surface.size.x))
	var h: int = maxi(128, int(draw_surface.size.y))
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color("#FAF2E1"))
	draw_surface.render_to_image(img)
	return img.save_png_to_buffer()

func update_scoreboard(players: Dictionary) -> void:
	for c in left_scores_vbox.get_children():
		c.queue_free()
	for c in right_scores_vbox.get_children():
		c.queue_free()

	var idx := 0
	for pid in players:
		var p: Dictionary = players[pid]
		var pname := str(p.get("name", "Player"))
		var pscore := int(p.get("score", 0))
		var card := _make_player_badge(pname, pscore, idx == 0)
		if idx % 2 == 0:
			left_scores_vbox.add_child(card)
		else:
			right_scores_vbox.add_child(card)
		idx += 1

func _make_player_badge(pname: String, pscore: int, is_host_slot: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 10, COL_WOOD_DARK, 1, 10, 6))

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var nl := Label.new()
	nl.text = pname
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.add_theme_font_size_override("font_size", 13)
	nl.add_theme_color_override("font_color", COL_CORAL if is_host_slot else Color("#4E54C8"))
	vb.add_child(nl)

	var sl := Label.new()
	sl.text = "%d pts" % pscore
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl.add_theme_font_size_override("font_size", 12)
	sl.add_theme_color_override("font_color", COL_INK)
	vb.add_child(sl)

	return panel

func show_reveal(entries: Array, my_peer_id: int) -> void:
	game_over_overlay.visible = false
	for c in reveal_grid.get_children():
		c.queue_free()

	for entry_var in entries:
		if typeof(entry_var) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_var
		var pid: int = int(entry.get("peer_id", 0))
		var pname: String = str(entry.get("name", "Player"))
		var sim_pct: int = int(entry.get("similarity_pct", 0))
		var votes: int = int(entry.get("votes", 0))
		var r_pts: int = int(entry.get("round_points", 0))
		var png_bytes: PackedByteArray = entry.get("png_bytes", PackedByteArray())

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(210, 265)
		card.add_theme_stylebox_override("panel", _make_box(COL_CREAM_CARD, 12, COL_WOOD_DARK, 2, 10, 10))
		reveal_grid.add_child(card)

		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var name_lbl := Label.new()
		name_lbl.text = pname
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", COL_INK)
		vb.add_child(name_lbl)

		var tex_rect := TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(160, 130)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not png_bytes.is_empty():
			var img := Image.new()
			if img.load_png_from_buffer(png_bytes) == OK:
				tex_rect.texture = ImageTexture.create_from_image(img)
		vb.add_child(tex_rect)

		var stat_lbl := Label.new()
		stat_lbl.text = "Match: %d%% | Votes: %d\n+%d pts" % [sim_pct, votes, r_pts]
		stat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stat_lbl.add_theme_font_size_override("font_size", 12)
		stat_lbl.add_theme_color_override("font_color", COL_MUTED)
		vb.add_child(stat_lbl)

		if pid != my_peer_id:
			var vote_btn := _make_pill_button("Vote Best", COL_TEAL, Color.WHITE, 12)
			vote_btn.pressed.connect(func(): vote_cast.emit(pid))
			vb.add_child(vote_btn)
		else:
			var self_lbl := Label.new()
			self_lbl.text = "(Your Sketch)"
			self_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			self_lbl.add_theme_font_size_override("font_size", 11)
			self_lbl.add_theme_color_override("font_color", COL_MUTED)
			vb.add_child(self_lbl)

	reveal_overlay.visible = true

func hide_reveal() -> void:
	reveal_overlay.visible = false

func show_game_over(players: Dictionary) -> void:
	reveal_overlay.visible = false
	for child in game_over_list.get_children():
		child.queue_free()

	var standings: Array[Dictionary] = []
	for pid in players:
		var p: Dictionary = players[pid]
		standings.append({
			"name": str(p.get("name", "Player")),
			"sketch": int(p.get("sketch_score", 0)),
			"total": int(p.get("score", 0))
		})
	standings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["sketch"]) > int(b["sketch"])
	)

	if standings.is_empty():
		game_over_winner_label.text = "No scores recorded."
	else:
		game_over_winner_label.text = "Sketch Champion: %s (%d pts)" % [standings[0]["name"], standings[0]["sketch"]]
	for i in range(standings.size()):
		var row := Label.new()
		row.text = "#%d  %s   Sketch: %d pts   Total: %d pts" % [i + 1, standings[i]["name"], standings[i]["sketch"], standings[i]["total"]]
		row.add_theme_font_size_override("font_size", 15)
		row.add_theme_color_override("font_color", COL_CREAM_CARD)
		game_over_list.add_child(row)
	game_over_overlay.visible = true

func _make_pill_button(txt: String, bg_col: Color, fg_col: Color, f_size: int) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.add_theme_font_size_override("font_size", f_size)
	btn.add_theme_color_override("font_color", fg_col)
	btn.add_theme_color_override("font_hover_color", fg_col)
	btn.add_theme_color_override("font_pressed_color", fg_col)
	btn.add_theme_stylebox_override("normal", _make_box(bg_col, 8, COL_WOOD_DARK, 1, 14, 6))
	btn.add_theme_stylebox_override("hover", _make_box(bg_col.lightened(0.08), 8, COL_WOOD_DARK, 2, 14, 6))
	btn.add_theme_stylebox_override("pressed", _make_box(bg_col.darkened(0.1), 8, COL_WOOD_DARK, 2, 14, 6))
	return btn

func _make_box(bg: Color, radius: int, border: Color, border_w: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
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
	ctrl.offset_left = 0
	ctrl.offset_top = 0
	ctrl.offset_right = 0
	ctrl.offset_bottom = 0

class _SketchCanvasControl extends Control:
	var brush_color: Color = Color("#23160D")
	var brush_width: float = 4.0
	var drawing_enabled: bool = true

	var _strokes: Array[Dictionary] = []
	var _active_stroke: Dictionary = {}

	func _gui_input(event: InputEvent) -> void:
		if not drawing_enabled:
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_handle_pointer(mb.position, mb.pressed)
		elif event is InputEventScreenTouch:
			var touch := event as InputEventScreenTouch
			_handle_pointer(touch.position, touch.pressed)
		elif (event is InputEventMouseMotion or event is InputEventScreenDrag) and not _active_stroke.is_empty():
			var pointer_position: Vector2 = event.position
			var pts: PackedVector2Array = _active_stroke["points"]
			if pts.is_empty() or pts[pts.size() - 1].distance_to(pointer_position) >= 2.0:
				pts.append(pointer_position)
				_active_stroke["points"] = pts
				queue_redraw()

	func _handle_pointer(pointer_position: Vector2, pressed: bool) -> void:
		if pressed:
			_active_stroke = {
				"color": brush_color,
				"width": brush_width,
				"points": PackedVector2Array([pointer_position])
			}
			_strokes.append(_active_stroke)
			queue_redraw()
		else:
			_active_stroke = {}

	func _draw() -> void:
		for s in _strokes:
			var col: Color = s["color"]
			var w: float = float(s["width"])
			var pts: PackedVector2Array = s["points"]
			if pts.size() == 1:
				draw_circle(pts[0], w * 0.5, col)
			elif pts.size() > 1:
				draw_polyline(pts, col, w, true)

	func undo() -> void:
		if not _strokes.is_empty():
			_strokes.pop_back()
			queue_redraw()

	func clear_strokes() -> void:
		_strokes.clear()
		_active_stroke = {}
		queue_redraw()

	func render_to_image(img: Image) -> void:
		for s in _strokes:
			var col: Color = s["color"]
			var radius: int = maxi(1, int(float(s["width"]) * 0.5))
			var pts: PackedVector2Array = s["points"]
			if pts.size() == 1:
				_stamp_circle(img, int(pts[0].x), int(pts[0].y), radius, col)
			else:
				for i in range(pts.size() - 1):
					_draw_seg(img, int(pts[i].x), int(pts[i].y), int(pts[i + 1].x), int(pts[i + 1].y), radius, col)

	func _draw_seg(img: Image, x0: int, y0: int, x1: int, y1: int, r: int, col: Color) -> void:
		var dx: int = int(abs(float(x1 - x0)))
		var dy: int = int(abs(float(y1 - y0)))
		var sx: int = 1 if x0 < x1 else -1
		var sy: int = 1 if y0 < y1 else -1
		var err: int = dx - dy
		while true:
			_stamp_circle(img, x0, y0, r, col)
			if x0 == x1 and y0 == y1:
				break
			var e2: int = 2 * err
			if e2 > -dy:
				err -= dy
				x0 += sx
			if e2 < dx:
				err += dx
				y0 += sy

	func _stamp_circle(img: Image, cx: int, cy: int, r: int, col: Color) -> void:
		for oy in range(-r, r + 1):
			for ox in range(-r, r + 1):
				if ox * ox + oy * oy <= r * r:
					var px := cx + ox
					var py := cy + oy
					if px >= 0 and px < img.get_width() and py >= 0 and py < img.get_height():
						img.set_pixel(px, py, col)

class _SketchTableArt extends Control:
	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.34
		draw_circle(center, radius, Color("#6C4121"))
		draw_arc(center, radius, 0.0, TAU, 96, Color("#3D2310"), 3.0, true)
		draw_arc(center, radius * 0.82, 0.0, TAU, 96, Color("#784A27"), 2.0, true)
