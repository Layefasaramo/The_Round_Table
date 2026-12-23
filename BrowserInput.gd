extends RefCounted
class_name BrowserInput

static var _web_bridge_initialized := false
static var _web_callback
static var _active_line_edit: WeakRef

static func configure_line_edit(line_edit: LineEdit) -> void:
	line_edit.editable = true
	line_edit.focus_mode = Control.FOCUS_ALL
	line_edit.virtual_keyboard_enabled = true
	line_edit.mouse_filter = Control.MOUSE_FILTER_STOP
	if _is_mobile_web():
		_initialize_web_bridge()
		if not line_edit.focus_entered.is_connected(_on_line_edit_focus_entered):
			line_edit.focus_entered.connect(_on_line_edit_focus_entered.bind(line_edit))
		if not line_edit.focus_exited.is_connected(_on_line_edit_focus_exited):
			line_edit.focus_exited.connect(_on_line_edit_focus_exited.bind(line_edit))

static func _is_mobile_web() -> bool:
	if not OS.has_feature("web"):
		return false
	var js := """(()=>('ontouchstart' in window) || (navigator.maxTouchPoints > 0) || /Android|iPhone|iPad|iPod/i.test(navigator.userAgent))()"""
	return bool(JavaScriptBridge.eval(js))

static func _initialize_web_bridge() -> void:
	if _web_bridge_initialized:
		return
	_web_callback = JavaScriptBridge.create_callback(_on_web_input_event)
	var window = JavaScriptBridge.get_interface("window")
	window.__roundTableGodotInputCallback = _web_callback
	var js := """
	(()=>{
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
			form.style.pointerEvents = 'none';
			const input = document.createElement('input');
			input.id = 'round-table-mobile-input';
			input.type = 'text';
			input.autocomplete = 'off';
			input.autocorrect = 'on';
			input.autocapitalize = 'sentences';
			input.spellcheck = true;
			form.appendChild(input);
			document.body.appendChild(form);
			const send = (source) => window.__roundTableGodotInputCallback([source, input.value]);
			input.addEventListener('input', () => send('input'));
			input.addEventListener('compositionend', () => send('compositionend'));
			input.addEventListener('change', () => send('change'));
			input.addEventListener('blur', () => send('blur'));
			input.addEventListener('keydown', (event) => {
				if (event.key === 'Enter') {
					event.preventDefault();
					send('text_submitted');
					input.blur();
				}
			});
			form.addEventListener('submit', (event) => {
				event.preventDefault();
				send('text_submitted');
				input.blur();
			});
		}
	})();
	"""
	JavaScriptBridge.eval(js)
	_web_bridge_initialized = true

static func _on_line_edit_focus_entered(line_edit: LineEdit) -> void:
	if not _is_mobile_web():
		return
	_flush_active_line_edit("focus_switch")
	_active_line_edit = weakref(line_edit)
	var encoded_text := JSON.stringify(line_edit.text)
	JavaScriptBridge.eval("""(()=>{const el=document.getElementById('round-table-mobile-input'); if(el){el.value=%s; el.focus(); el.setSelectionRange(el.value.length,el.value.length);}})()""" % encoded_text)

static func _on_line_edit_focus_exited(line_edit: LineEdit) -> void:
	if not _is_mobile_web():
		return
	var current := _active_line_edit.get_ref() if _active_line_edit != null else null
	if current == line_edit:
		_flush_active_line_edit("blur")
		JavaScriptBridge.eval("""(()=>{const el=document.getElementById('round-table-mobile-input'); if(el){el.blur();}})()""")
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
	line_edit.text = text
	log_text_flush(source, text)
	if source == "text_submitted":
		line_edit.text_submitted.emit(text)

static func log_text_flush(source: String, text: String) -> void:
	print("BrowserInput: source=%s text.length()=%d" % [source, text.length()])

static func copy_to_web(text: String) -> void:
	if not OS.has_feature("web"):
		return
	var encoded := JSON.stringify(text)
	var js := "(()=>{const t=%s;try{if(navigator.clipboard&&navigator.clipboard.writeText){navigator.clipboard.writeText(t);return}}catch(e){}const a=document.createElement('textarea');a.value=t;a.style.position='fixed';a.style.opacity='0';document.body.appendChild(a);a.focus();a.select();try{document.execCommand('copy')}finally{document.body.removeChild(a)}})()" % encoded
	JavaScriptBridge.eval(js)
