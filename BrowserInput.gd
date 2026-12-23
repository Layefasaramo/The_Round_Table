extends RefCounted
class_name BrowserInput

static func configure_line_edit(line_edit: LineEdit) -> void:
	line_edit.editable = true
	line_edit.focus_mode = Control.FOCUS_ALL
	line_edit.virtual_keyboard_enabled = true
	line_edit.mouse_filter = Control.MOUSE_FILTER_STOP

static func log_text_flush(source: String, text: String) -> void:
	print("BrowserInput: source=%s text.length()=%d" % [source, text.length()])

static func copy_to_web(text: String) -> void:
	if not OS.has_feature("web"):
		return
	var encoded := JSON.stringify(text)
	var js := "(()=>{const t=%s;try{if(navigator.clipboard&&navigator.clipboard.writeText){navigator.clipboard.writeText(t);return}}catch(e){}const a=document.createElement('textarea');a.value=t;a.style.position='fixed';a.style.opacity='0';document.body.appendChild(a);a.focus();a.select();try{document.execCommand('copy')}finally{document.body.removeChild(a)}})()" % encoded
	JavaScriptBridge.eval(js)
