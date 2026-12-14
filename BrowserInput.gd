extends RefCounted
class_name BrowserInput

static func configure_line_edit(line_edit: LineEdit) -> void:
	line_edit.virtual_keyboard_enabled = true
	if not line_edit.gui_input.is_connected(_on_line_edit_gui_input.bind(line_edit)):
		line_edit.gui_input.connect(_on_line_edit_gui_input.bind(line_edit))

static func paste_from_web(line_edit: LineEdit) -> void:
	if not OS.has_feature("web"):
		return
	var callback := JavaScriptBridge.create_callback(func(args: Array):
		if args.is_empty():
			return
		var pasted := str(args[0])
		if not pasted.is_empty():
			line_edit.insert_text_at_caret(pasted)
			line_edit.grab_focus()
	)
	var callback_text := str(callback)
	var js := "(async()=>{try{const t=await navigator.clipboard.readText();%s(t)}catch(e){%s(window.prompt('Paste text here','')||'')}})()" % [callback_text, callback_text]
	JavaScriptBridge.eval(js)

static func copy_to_web(text: String) -> void:
	if not OS.has_feature("web"):
		return
	var encoded := JSON.stringify(text)
	var js := "(()=>{const t=%s;try{if(navigator.clipboard&&navigator.clipboard.writeText){navigator.clipboard.writeText(t);return}}catch(e){}const a=document.createElement('textarea');a.value=t;a.style.position='fixed';a.style.opacity='0';document.body.appendChild(a);a.focus();a.select();try{document.execCommand('copy')}finally{document.body.removeChild(a)}})()" % encoded
	JavaScriptBridge.eval(js)

static func _on_line_edit_gui_input(event: InputEvent, line_edit: LineEdit) -> void:
	if not OS.has_feature("web") or not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.keycode != KEY_V or (not key_event.ctrl_pressed and not key_event.meta_pressed):
		return
	if DisplayServer.clipboard_get().is_empty():
		paste_from_web(line_edit)
		line_edit.accept_event()
