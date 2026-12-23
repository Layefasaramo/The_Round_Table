extends RefCounted
class_name BrowserInput

static var _web_bridge_initialized := false
static var _web_callback
static var _web_window
static var _active_line_edit: WeakRef
static var _debug_label: Label
static var _dom_focus_owned := false

static func configure_line_edit(line_edit: LineEdit) -> void:
	line_edit.editable = true
	line_edit.focus_mode = Control.FOCUS_ALL
	line_edit.virtual_keyboard_enabled = true
	line_edit.mouse_filter = Control.MOUSE_FILTER_STOP
	if _is_mobile_web():
		_initialize_web_bridge()
		if not line_edit.has_meta("browser_input_bridge_connected"):
			line_edit.focus_entered.connect(_on_line_edit_focus_entered.bind(line_edit))
			line_edit.focus_exited.connect(_on_line_edit_focus_exited.bind(line_edit))
			line_edit.set_meta("browser_input_bridge_connected", true)

static func _is_mobile_web() -> bool:
	if not OS.has_feature("web"):
		return false
	var js := """(()=>('ontouchstart' in window) || (navigator.maxTouchPoints > 0) || /Android|iPhone|iPad|iPod/i.test(navigator.userAgent))()"""
	return bool(JavaScriptBridge.eval(js))

static func _initialize_web_bridge() -> void:
	if _web_bridge_initialized:
		return
	_web_callback = JavaScriptBridge.create_callback(_on_web_input_event)
	_web_window = JavaScriptBridge.get_interface("window")
	_web_window.__roundTableGodotInputCallback = _web_callback
	var js := """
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
			const send = (source) => { report(source === 'input' ? 'dom_input' : source === 'compositionend' ? 'dom_compositionend' : source === 'submit' ? 'dom_submit' : source, input.value); window.__roundTableGodotInputCallback([source, input.value]); };
			input.addEventListener('focus', () => send('dom_focus'));
			input.addEventListener('input', () => send('input'));
			input.addEventListener('compositionend', () => send('compositionend'));
			input.addEventListener('change', () => send('change'));
			input.addEventListener('blur', () => send('blur'));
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
		report('bridge_attached');
	})();
	"""
	JavaScriptBridge.eval(js)
	_web_bridge_initialized = true

static func _on_line_edit_focus_entered(line_edit: LineEdit) -> void:
	if not _is_mobile_web():
		return
	var current := _active_line_edit.get_ref() if _active_line_edit != null else null
	if current == line_edit:
		return
	_flush_active_line_edit("focus_switch")
	_active_line_edit = weakref(line_edit)
	_dom_focus_owned = true
	_ensure_debug_label(line_edit)
	var encoded_text := JSON.stringify(line_edit.text)
	var rect := line_edit.get_global_rect()
	var viewport_size := line_edit.get_viewport_rect().size
	var encoded_rect := JSON.stringify([rect.position.x, rect.position.y, rect.size.x, rect.size.y, viewport_size.x, viewport_size.y])
	JavaScriptBridge.eval("""(()=>{const el=document.getElementById('round-table-mobile-input'); const canvas=document.querySelector('canvas'); const p=%s; if(el){const c=canvas ? canvas.getBoundingClientRect() : {left:0,top:0,width:p[4],height:p[5]}; el.value=%s; el.style.left=(c.left+p[0]*c.width/p[4])+'px'; el.style.top=(c.top+p[1]*c.height/p[5])+'px'; el.style.width=(p[2]*c.width/p[4])+'px'; el.style.height=(p[3]*c.height/p[5])+'px'; el.focus(); el.setSelectionRange(el.value.length,el.value.length);}})()""" % [encoded_rect, encoded_text])

static func _on_line_edit_focus_exited(line_edit: LineEdit) -> void:
	if not _is_mobile_web():
		return
	if _dom_focus_owned:
		return
	var current := _active_line_edit.get_ref() if _active_line_edit != null else null
	if current == line_edit:
		_flush_active_line_edit("blur")
		JavaScriptBridge.eval("""(()=>{const el=document.getElementById('round-table-mobile-input'); if(el){el.blur();}})()""")
		_active_line_edit = null

static func release_mobile_focus() -> void:
	if not _is_mobile_web():
		return
	_flush_active_line_edit("blur")
	JavaScriptBridge.eval("""(()=>{const el=document.getElementById('round-table-mobile-input'); if(el){el.blur();}})()""")
	_dom_focus_owned = false
	_active_line_edit = null

static func _flush_active_line_edit(source: String) -> void:
	if _active_line_edit == null or _active_line_edit.get_ref() == null:
		return
	JavaScriptBridge.eval("""(()=>{const el=document.getElementById('round-table-mobile-input'); if(el && window.__roundTableGodotInputCallback){window.__roundTableGodotInputCallback(['%s',el.value]);}})()""" % source)

static func _on_web_input_event(args: Array) -> void:
	if args.size() < 2 or _active_line_edit == null:
		return
	var line_edit := _active_line_edit.get_ref()
	if line_edit == null or not is_instance_valid(line_edit):
		return
	var source := str(args[0])
	var text := str(args[1])
	if line_edit.text != text:
		line_edit.text = text
	log_text_flush(source, text)
	_set_debug_label("%s(%d)" % [source, text.length()])
	if source == "blur":
		_dom_focus_owned = false
	if source == "submit":
		line_edit.text_submitted.emit(text)

static func _ensure_debug_label(line_edit: LineEdit) -> void:
	if _debug_label != null and is_instance_valid(_debug_label):
		return
	var tree := line_edit.get_tree()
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
	var encoded := JSON.stringify(text)
	var js := "(()=>{const t=%s;try{if(navigator.clipboard&&navigator.clipboard.writeText){navigator.clipboard.writeText(t);return}}catch(e){}const a=document.createElement('textarea');a.value=t;a.style.position='fixed';a.style.opacity='0';document.body.appendChild(a);a.focus();a.select();try{document.execCommand('copy')}finally{document.body.removeChild(a)}})()" % encoded
	JavaScriptBridge.eval(js)
