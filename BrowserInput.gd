extends RefCounted
class_name BrowserInput

static var _web_bridge_initialized := false
static var _web_callback
static var _web_window: JavaScriptObject
static var _active_line_edit: WeakRef
static var _debug_label: Label
static var _dom_focus_owned := false
static var _native_prompt_open := false
static var _native_prompt_cooldown_until_ms: int = 0

static func configure_line_edit(line_edit: LineEdit) -> void:
	line_edit.editable = true
	line_edit.focus_mode = Control.FOCUS_ALL
	line_edit.virtual_keyboard_enabled = true
	line_edit.mouse_filter = Control.MOUSE_FILTER_STOP
	if _is_mobile_web():
		if not line_edit.has_meta("browser_input_bridge_connected"):
			line_edit.focus_entered.connect(_on_line_edit_focus_entered.bind(line_edit))
			line_edit.focus_exited.connect(_on_line_edit_focus_exited.bind(line_edit))
			line_edit.set_meta("browser_input_bridge_connected", true)

static func _is_mobile_web() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios")

static func _open_native_mobile_prompt(line_edit: LineEdit) -> void:
	var now_ms: int = Time.get_ticks_msec()
	if _native_prompt_open or now_ms < _native_prompt_cooldown_until_ms:
		return
	_native_prompt_open = true
	var prompt_title: String = "Enter text"
	if line_edit.placeholder_text.strip_edges() != "":
		prompt_title = line_edit.placeholder_text
	var encoded_title: String = JSON.stringify(prompt_title)
	var encoded_value: String = JSON.stringify(line_edit.text)
	var result: Variant = JavaScriptBridge.eval("window.prompt(%s, %s)" % [encoded_title, encoded_value], true)
	if result == null:
		_native_prompt_open = false
		_native_prompt_cooldown_until_ms = Time.get_ticks_msec() + 500
		return
	var value: String = str(result)
	if line_edit.text != value:
		line_edit.text = value
	log_text_flush("native_prompt", value)
	line_edit.release_focus()
	line_edit.text_submitted.emit(value)
	_native_prompt_open = false
	_native_prompt_cooldown_until_ms = Time.get_ticks_msec() + 500

static func _initialize_web_bridge() -> void:
	if _web_bridge_initialized:
		return
	_web_callback = JavaScriptBridge.create_callback(_on_web_input_event)
	_web_window = JavaScriptBridge.get_interface("window")
	_web_window.__roundTableGodotInputCallback = _web_callback
	var js: String = """
	(()=>{
		const report = (source, value='') => {
			const message = value.length === undefined ? source : `${source}(${value.length})`;
			console.log('[RoundTable mobile input] ' + message);
			let debug = document.getElementById('round-table-mobile-input-debug');
			if (!debug) {
				debug = document.createElement('div');
				debug.id = 'round-table-mobile-input-debug';
				debug.style.position = 'fixed';
				debug.style.left = '8px';
				debug.style.bottom = '8px';
				debug.style.zIndex = '2147483647';
				debug.style.padding = '4px 6px';
				debug.style.background = 'rgba(0,0,0,.8)';
				debug.style.color = '#7CFF7C';
				debug.style.font = '12px monospace';
				document.body.appendChild(debug);
			}
			debug.textContent = message;
		};
		let form = document.getElementById('round-table-mobile-input-form');
		if (!form) {
			form = document.createElement('form');
			form.id = 'round-table-mobile-input-form';
			form.style.position = 'fixed';
			form.style.left = '0';
			form.style.top = '0';
			form.style.width = '1px';
			form.style.height = '1px';
			form.style.opacity = '0.01';
			form.style.zIndex = '2147483647';
			form.style.pointerEvents = 'auto';
			const input = document.createElement('input');
			input.id = 'round-table-mobile-input';
			input.type = 'text';
			input.autocomplete = 'off';
			input.autocorrect = 'on';
			input.autocapitalize = 'sentences';
			input.spellcheck = true;
			input.style.fontSize = '16px';
			input.style.boxSizing = 'border-box';
			input.style.width = '1px';
			input.style.height = '1px';
			form.appendChild(input);
			document.body.appendChild(form);
		const send = (source) => { report(source === 'input' ? 'dom_input' : source === 'compositionend' ? 'dom_compositionend' : source === 'submit' ? 'dom_submit' : source, input.value); if (source === 'submit') console.log('[RoundTable mobile input] input_value_len=' + input.value.length); window.__roundTableGodotInputCallback([source, input.value]); };
			input.addEventListener('focus', () => send('dom_focus'));
			input.addEventListener('input', () => send('input'));
			input.addEventListener('compositionend', () => send('compositionend'));
			input.addEventListener('change', () => send('change'));
			input.addEventListener('blur', () => {
				if (window.__roundTableKeepFocus) {
					setTimeout(() => { if (window.__roundTableKeepFocus) input.focus(); }, 0);
					return;
				}
				send('blur');
			});
			input.addEventListener('keydown', (event) => {
				if (event.key === 'Enter') {
					event.preventDefault();
					send('submit');
					input.blur();
				}
			});
			form.addEventListener('submit', (event) => {
				event.preventDefault();
				send('submit');
				input.blur();
			});
		}
		window.__roundTableKeepFocus = false;
		report('bridge_attached');
	})();
	"""
	JavaScriptBridge.eval(js)
	_web_bridge_initialized = true

static func _on_line_edit_focus_entered(line_edit: LineEdit) -> void:
	if not _is_mobile_web():
		return
	_open_native_mobile_prompt(line_edit)

static func _on_line_edit_focus_exited(line_edit: LineEdit) -> void:
	if not _is_mobile_web():
		return

static func release_mobile_focus() -> void:
	if not _is_mobile_web():
		return
	_flush_active_line_edit("blur")
	JavaScriptBridge.eval("""(()=>{window.__roundTableKeepFocus=false; const el=document.getElementById('round-table-mobile-input'); if(el){el.blur();}})()""")
	_dom_focus_owned = false
	_active_line_edit = null

static func _flush_active_line_edit(source: String) -> void:
	if _active_line_edit == null or _active_line_edit.get_ref() == null:
		return
	JavaScriptBridge.eval("""(()=>{const el=document.getElementById('round-table-mobile-input'); if(el && window.__roundTableGodotInputCallback){window.__roundTableGodotInputCallback(['%s',el.value]);}})()""" % source)

static func _on_web_input_event(args: Array) -> void:
	if args.size() < 2 or _active_line_edit == null:
		return
	var line_edit: LineEdit = _active_line_edit.get_ref() as LineEdit
	if line_edit == null or not is_instance_valid(line_edit):
		return
	var source: String = str(args[0])
	var text: String = str(args[1])
	if line_edit.text != text:
		line_edit.text = text
	log_text_flush(source, text)
	_set_debug_label("%s(%d)" % [source, text.length()])
	if source == "blur":
		_dom_focus_owned = false
	if source == "submit":
		print("BrowserInput: input_value_len=%d" % text.length())
		line_edit.text_submitted.emit(text)

static func _ensure_debug_label(line_edit: LineEdit) -> void:
	if _debug_label != null and is_instance_valid(_debug_label):
		return
	var tree: SceneTree = line_edit.get_tree()
	if tree == null:
		return
	_debug_label = Label.new()
	_debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_label.position = Vector2(8, 8)
	_debug_label.z_index = 1000
	tree.root.add_child(_debug_label)
	_set_debug_label("dom_focus(0)")

static func _set_debug_label(message: String) -> void:
	if _debug_label != null and is_instance_valid(_debug_label):
		_debug_label.text = message

static func log_text_flush(source: String, text: String) -> void:
	print("BrowserInput: source=%s text.length()=%d" % [source, text.length()])

static func copy_to_web(text: String) -> void:
	if not OS.has_feature("web"):
		return
	var encoded: String = JSON.stringify(text)
	var js: String = "(()=>{const t=%s;try{if(navigator.clipboard&&navigator.clipboard.writeText){navigator.clipboard.writeText(t);return}}catch(e){}const a=document.createElement('textarea');a.value=t;a.style.position='fixed';a.style.opacity='0';document.body.appendChild(a);a.focus();a.select();try{document.execCommand('copy')}finally{document.body.removeChild(a)}})()" % encoded
	JavaScriptBridge.eval(js)
