class_name NameBox
extends RefCounted
## A text box of the web page's own, for typing a name on phones and tablets:
## iPhones and iPads only bring up their keyboard for one of those, never for
## a box drawn by the game. It's dressed like the game's own boxes. With a
## real keyboard (or not on the web) the dino card has its own box instead.

const JS := """
(function (title, value, most, font) {
	if (!window.funkyDinoFont) {
		window.funkyDinoFont = new FontFace('FunkyTitle', 'url(data:font/ttf;base64,' + font + ')');
		window.funkyDinoFont.load().then(function (f) { document.fonts.add(f); });
	}
	var old = document.getElementById('funky-name');
	if (old) old.remove();
	var ink = '#17121f', type = "FunkyTitle, 'Arial Rounded MT Bold', sans-serif";
	var veil = document.createElement('div');
	veil.id = 'funky-name';
	veil.style.cssText = 'position:fixed;inset:0;z-index:50;background:rgba(23,18,31,.45);display:flex;justify-content:center;align-items:flex-start;padding:max(9vh,calc(env(safe-area-inset-top) + 14px)) 14px 0;touch-action:none';
	var box = document.createElement('form');
	box.style.cssText = 'box-sizing:border-box;width:100%;max-width:380px;background:#fff;color:' + ink + ';border:5px solid ' + ink + ';border-radius:32px 13px 32px 13px;padding:18px;font:18px ' + type;
	var head = document.createElement('label');
	head.textContent = title;
	head.htmlFor = 'funky-name-text';
	var text = document.createElement('input');
	text.id = 'funky-name-text';
	text.value = value;
	text.maxLength = most;
	text.autocomplete = 'off';
	text.setAttribute('autocorrect', 'off');
	text.setAttribute('autocapitalize', 'words');
	text.setAttribute('enterkeyhint', 'done');
	text.spellcheck = false;
	text.style.cssText = 'box-sizing:border-box;display:block;width:100%;margin:12px 0 14px;padding:11px 14px;border:4px solid ' + ink + ';border-radius:16px 8px 16px 8px;background:#f4f0f8;color:' + ink + ';font:24px ' + type + ';text-align:center;outline:none';
	var row = document.createElement('div');
	row.style.cssText = 'display:flex;gap:12px;justify-content:center';
	function pill(word, color, kind) {
		var b = document.createElement('button');
		b.type = kind;
		b.textContent = word;
		b.style.cssText = 'min-height:50px;min-width:118px;border:4px solid ' + ink + ';border-radius:22px 10px 22px 10px;background:' + color + ';color:' + ink + ';font:18px ' + type;
		row.appendChild(b);
		return b;
	}
	function done(name) {
		if (!veil.isConnected) return;
		text.blur();
		veil.remove();
		var c = document.querySelector('canvas');
		if (c) c.focus();
		window.funkyDinoNamed(name);
	}
	pill('Save', '#8fe3b0', 'submit');
	pill('Cancel', '#8bd7ea', 'button').onclick = function () { done(''); };
	box.onsubmit = function (e) { e.preventDefault(); done(text.value); };
	box.addEventListener('keydown', function (e) { e.stopPropagation(); if (e.key === 'Escape') done(''); });
	veil.addEventListener('pointerdown', function (e) { if (e.target === veil) e.preventDefault(); });
	box.append(head, text, row);
	veil.appendChild(box);
	document.body.appendChild(veil);
	text.focus();
	text.select();
})(@TITLE, @VALUE, @MOST, @FONT);
"""

static var _heard: JavaScriptObject     # (kept, or the page's call back would find nothing)


## Is this the way to ask here? (The web game, played by touch.)
static func wanted() -> bool:
	return OS.has_feature("web") and (Screen.touch or OS.has_feature("web_ios") or OS.has_feature("web_android"))


## Asks for a name; `then` gets what was typed ("" if they changed their mind).
static func ask(title: String, value: String, then: Callable) -> void:
	_heard = JavaScriptBridge.create_callback(func(args: Array) -> void: then.call(String(args[0]) if args.size() > 0 and args[0] != null else ""))
	JavaScriptBridge.get_interface("window").funkyDinoNamed = _heard
	var font: FontFile = load("res://fonts/title.ttf")
	JavaScriptBridge.eval(JS.replace("@FONT", JSON.stringify(Marshalls.raw_to_base64(font.data))).replace("@MOST", str(DinoData.NAME_MAX)) \
		.replace("@VALUE", JSON.stringify(value)).replace("@TITLE", JSON.stringify(title)), true)
