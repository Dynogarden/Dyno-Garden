class_name SaveBox
extends RefCounted
## Your game as a file: keeping one somewhere safe, or bringing one back (from
## another device, or a friend's). On the web a box of the page's own asks,
## because browsers (iPhones above all) only save, share and open files from a
## real button on the page. Anywhere else it's the computer's own file window.

const JS := """
(function (o, font) {
	if (!window.funkyDinoFont) {
		window.funkyDinoFont = new FontFace('FunkyTitle', 'url(data:font/ttf;base64,' + font + ')');
		window.funkyDinoFont.load().then(function (f) { document.fonts.add(f); });
	}
	var old = document.getElementById('funky-save');
	if (old) old.remove();
	var ink = '#17121f', type = "FunkyTitle, 'Arial Rounded MT Bold', sans-serif";
	var veil = document.createElement('div');
	veil.id = 'funky-save';
	veil.style.cssText = 'position:fixed;inset:0;z-index:50;background:rgba(23,18,31,.45);display:flex;justify-content:center;align-items:center;padding:14px;touch-action:none';
	var box = document.createElement('div');
	box.setAttribute('role', 'dialog');
	box.style.cssText = 'box-sizing:border-box;width:100%;max-width:400px;background:#fff;color:' + ink + ';border:5px solid ' + ink + ';border-radius:32px 13px 32px 13px;padding:20px;font:20px ' + type + ';text-align:center';
	var head = document.createElement('div');
	head.textContent = o.title;
	var note = document.createElement('div');
	note.textContent = o.note;
	note.style.cssText = 'font:17px/1.35 system-ui,sans-serif;color:#5d5468;margin:8px 0 16px;overflow-wrap:anywhere';
	var row = document.createElement('div');
	row.style.cssText = 'display:flex;flex-wrap:wrap;gap:10px;justify-content:center';
	var first = null;
	box.append(head, note, row);
	function pill(word, color, act) {
		var b = document.createElement('button');
		b.type = 'button';
		b.textContent = word;
		b.style.cssText = 'min-height:52px;min-width:120px;padding:0 16px;border:4px solid ' + ink + ';border-radius:22px 10px 22px 10px;background:' + color + ';color:' + ink + ';font:18px ' + type;
		b.onclick = act;
		row.appendChild(b);
		return b;
	}
	function done(kind, text) {
		if (!veil.isConnected) return;
		veil.remove();
		var c = document.querySelector('canvas');
		if (c) c.focus();
		window.funkyDinoFile(kind, text || '');
	}
	if (o.kind === 'save') {
		var blob = new Blob([o.text], { type: 'application/json' });
		var file = null;
		try { file = new File([blob], o.name, { type: 'application/json' }); } catch (e) { }
		pill('Save', '#8fe3b0', function () {
			var a = document.createElement('a'), url = URL.createObjectURL(blob);
			a.href = url;
			a.download = o.name;
			document.body.appendChild(a);
			a.click();
			a.remove();
			setTimeout(function () { URL.revokeObjectURL(url); }, 60000);
			done('saved');
		});
		if (file && navigator.canShare && navigator.canShare({ files: [file] })) {
			pill('Share', '#fbdf72', function () {
				navigator.share({ files: [file], title: 'Funky Dino World' }).then(function () { done('saved'); }, function () { });
			});
		}
	} else if (o.kind === 'code' || o.kind === 'paste') {
		var area = document.createElement('textarea');
		area.id = 'funky-code';
		area.value = o.text;
		area.readOnly = o.kind === 'code';
		area.rows = 4;
		area.spellcheck = false;
		area.setAttribute('autocapitalize', 'off');
		area.setAttribute('autocorrect', 'off');
		area.setAttribute('aria-label', o.title);
		area.style.cssText = 'box-sizing:border-box;display:block;width:100%;margin:0 0 14px;padding:10px 12px;border:4px solid ' + ink + ';border-radius:16px 8px 16px 8px;background:#f4f0f8;color:' + ink + ';font:16px/1.35 system-ui,sans-serif;resize:none;outline:none;touch-action:pan-y';
		note.after(area);
		if (o.kind === 'code') {
			if (navigator.share) pill('Share', '#fbdf72', function () {
				navigator.share({ text: o.text }).then(function () { done('shared'); }, function () { });
			});
			pill('Copy', '#8fe3b0', function () {
				function old() {   // (plain http pages have no clipboard of their own)
					area.focus();
					area.select();
					area.setSelectionRange(0, area.value.length);
					if (document.execCommand('copy')) done('copied');
					else note.textContent = 'Press and hold the words to copy them.';
				}
				if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(o.text).then(function () { done('copied'); }, old);
				else old();
			});
		} else {
			pill('Add', '#8fe3b0', function () {
				if (area.value.trim()) done('pasted', area.value);
				else area.focus();
			});
			if (navigator.clipboard && navigator.clipboard.readText) pill('Paste', '#fbdf72', function () {
				navigator.clipboard.readText().then(function (t) { area.value = t; }, function () { area.focus(); });
			});
			first = area;
		}
	} else {
		var pick = document.createElement('input');
		pick.type = 'file';
		pick.id = 'funky-save-file';
		pick.accept = '.json,application/json';
		pick.style.display = 'none';
		pick.onchange = function () {
			var f = pick.files[0];
			if (!f) return;
			if (f.size > 8000000) { done('opened', 'too big'); return; }
			f.text().then(function (t) { done('opened', t); }, function () { done('opened', ''); });
		};
		box.appendChild(pick);
		pill('Choose file', '#8fe3b0', function () { pick.click(); });
	}
	pill('Cancel', '#8bd7ea', function () { done(''); });
	veil.addEventListener('keydown', function (e) { e.stopPropagation(); if (e.key === 'Escape') done(''); });
	veil.appendChild(box);
	document.body.appendChild(veil);
	(first || row.firstChild).focus();
})(@WHAT, @FONT);
"""

static var _heard: JavaScriptObject     # (kept, or the page's call back would find nothing)


static func file_name() -> String:
	return "funky-dino-world-%s.json" % Time.get_date_string_from_system()


## Offers your game as a file; `then(true)` once it's saved.
static func save(text: String, then: Callable) -> void:
	if OS.has_feature("web"):
		_page({"kind": "save", "title": "Save your game", "note": file_name(), "name": file_name(), "text": text},
			func(kind: String, _t: String): then.call(kind == "saved"))
		return
	DisplayServer.file_dialog_show("Save your game", OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), file_name(), false,
		DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, PackedStringArray(["*.json;Funky Dino World save"]),
		func(ok: bool, paths: PackedStringArray, _filter: int):
			if not ok or paths.is_empty():
				then.call(false)
				return
			var f := FileAccess.open(paths[0], FileAccess.WRITE)
			if f:
				f.store_string(text)
			then.call(f != null))


## Asks for a save file; `then` gets what's in it ("" if none was picked).
static func open(then: Callable) -> void:
	if OS.has_feature("web"):
		_page({"kind": "open", "title": "Load a game", "note": "Pick a save file: funky-dino-world-….json"},
			func(kind: String, t: String): then.call(t if kind == "opened" else ""))
		return
	DisplayServer.file_dialog_show("Load a game", OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), "", false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(["*.json;Funky Dino World save"]),
		func(ok: bool, paths: PackedStringArray, _filter: int):
			then.call(FileAccess.get_file_as_string(paths[0]) if ok and not paths.is_empty() else ""))


## A dino's code to copy or share (DinoCode, Visitors); `then` gets "copied",
## "shared" or "". home: sent from the test server, so the link's no use elsewhere.
static func send_code(who: String, text: String, home: bool, then: Callable) -> void:
	if OS.has_feature("web"):
		var note := "Your friend gets a copy of %s to race. %s stays right here with you." % [who, who]
		if home:
			note += " (This is the test game: its links only work on your own devices at home.)"
		_page({"kind": "code", "title": "Send %s to a friend" % who, "note": note, "text": text}, func(kind: String, _t: String): then.call(kind))
		return
	DisplayServer.clipboard_set(text)
	then.call("copied")


## Asks for a friend's code; `then` gets what was pasted ("" for nothing).
static func ask_code(then: Callable) -> void:
	if OS.has_feature("web"):
		_page({"kind": "paste", "title": "Add a friend's dino", "note": "Paste the message your friend sent you.", "text": ""},
			func(kind: String, t: String): then.call(t if kind == "pasted" else ""))
		return
	then.call(DisplayServer.clipboard_get() if DisplayServer.clipboard_has() else "Copy your friend's message first.")


static func _page(what: Dictionary, then: Callable) -> void:
	_heard = JavaScriptBridge.create_callback(func(args: Array) -> void: then.call(str(args[0]), str(args[1]) if args.size() > 1 else ""))
	JavaScriptBridge.get_interface("window").funkyDinoFile = _heard
	var font: FontFile = load("res://fonts/title.ttf")
	# (the save goes in last, so nothing in it can be taken for one of the marks)
	JavaScriptBridge.eval(JS.replace("@FONT", JSON.stringify(Marshalls.raw_to_base64(font.data))).replace("@WHAT", JSON.stringify(what)), true)
