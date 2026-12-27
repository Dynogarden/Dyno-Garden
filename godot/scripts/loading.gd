class_name Loading
## The loading screen in browsers: a baby blob hopping and fluttering while something big gets ready. It
## belongs to the web page (web_shell/loading.js), so it keeps moving while the game is too
## busy to draw. It's there from the start, until the garden's complete (garden._open_up),
## and comes back for trips that would make the game stop (`over`): the first one to the
## Stadium, to Dino Storage, to a garden, and into a race that isn't ready yet. On computers without a browser
## there's nothing to wait for, so none of this does anything there.

const FADE_S := 0.2        # until it covers everything
const CALM_MS := 120       # a picture drawn quicker than this is a smooth one…
const CALM_FRAMES := 5     # …and this many in a row means it's ready
const MOST_FRAMES := 24    # but slow phones aren't kept waiting for ever

static var up := OS.has_feature("web")   # it's covering the game now


## Does `work` behind the loading screen, and waits until it's all drawn smoothly.
static func over(work: Callable, words := "Loading") -> void:
	if not OS.has_feature("web"):
		work.call()
		return
	if up:   # (already on the way somewhere)
		return
	up = true
	JavaScriptBridge.eval("window.fdwLoading && fdwLoading.show(%s)" % JSON.stringify(words), true)
	var tree := Engine.get_main_loop() as SceneTree
	await tree.create_timer(FADE_S, true, false, true).timeout
	await work.call()
	await smooth()
	lift()


static func smooth() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var calm := 0
	var last := Time.get_ticks_msec()
	for i in MOST_FRAMES:
		await tree.process_frame
		var now := Time.get_ticks_msec()
		calm = calm + 1 if now - last < CALM_MS else 0
		last = now
		if calm >= CALM_FRAMES:
			return


static func lift() -> void:
	if up:
		up = false
		JavaScriptBridge.eval("window.fdwLoading && fdwLoading.hide()", true)
