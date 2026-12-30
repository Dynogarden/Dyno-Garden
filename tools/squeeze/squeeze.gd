extends SceneTree
## Makes a web build a smaller download: Godot packs every model in slices of 4 KB, which packs badly; this packs
## each one again as a single piece (a third smaller, and exactly the same once unpacked, which is checked).
##   godot --headless --path tools/squeeze --script squeeze.gd -- <the build's folder> [a folder to remember packed pieces in]
## Prints SQUEEZED when it worked. If anything looks different from what it knows, it leaves the build as it is.

const Z := FileAccess.COMPRESSION_ZSTD
const PACK := 0x43504447      # "GDPC": the game's data (index.pck), format 4 (Godot 4.8)
const SQUEEZED := 0x43435352  # "RSCC": a packed resource in it
const HEAD := 112             # the pack starts with this many bytes about itself

var _jobs: Array[Dictionary] = []
var _cache := ""


func _initialize() -> void:
	var problem := _run(OS.get_cmdline_user_args())
	if problem != "":
		printerr("NOT SQUEEZED: ", problem)
	quit(1 if problem != "" else 0)


func _run(args: PackedStringArray) -> String:
	if args.is_empty():
		return "say which build's folder"
	var pack := args[0].path_join("index.pck")
	var page := args[0].path_join("index.html")
	if args.size() > 1:
		_cache = args[1]
		DirAccess.make_dir_recursive_absolute(_cache)
	var f := FileAccess.open(pack, FileAccess.READ)
	if f == null or not FileAccess.file_exists(page):
		return "no index.pck and index.html in " + args[0]
	var before := f.get_length()
	var head := f.get_buffer(HEAD)
	if head.decode_u32(0) != PACK or head.decode_u32(4) != 4 or head.decode_u32(20) != 2 or head.decode_u64(24) != HEAD:
		return "the pack isn't in the format this knows (a new Godot?)"
	f.seek(head.decode_u64(32))
	var files: Array[Dictionary] = []
	for i in f.get_32():
		var name := f.get_buffer(f.get_32())
		files.append({"name": name, "at": f.get_64(), "size": f.get_64(), "md5": f.get_buffer(16), "flags": f.get_32()})
	for e in files:
		f.seek(HEAD + e.at)
		e.data = f.get_buffer(e.size)
		var b: PackedByteArray = e.data
		if b.size() > 64 and b.decode_u32(0) == SQUEEZED and b.decode_u32(4) == Z:
			_jobs.append(e)
	f.close()
	if _jobs.is_empty():
		return "nothing in it to squeeze"
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_squeeze, _jobs.size()))
	for e in _jobs:
		if e.has("problem"):
			return "%s %s" % [e.name.get_string_from_utf8(), e.problem]
	var fresh := pack + ".new"
	var out := FileAccess.open(fresh, FileAccess.WRITE)
	if out == null:
		return "can't write " + fresh
	out.store_buffer(head)
	for e in files:
		_line_up(out)
		e.at = out.get_position() - HEAD
		out.store_buffer(e.data)
	_line_up(out)
	head.encode_u64(32, out.get_position())
	out.store_32(files.size())
	for e in files:
		out.store_32(e.name.size())
		out.store_buffer(e.name)
		out.store_64(e.at)
		out.store_64(e.data.size())
		out.store_buffer(e.md5)
		out.store_32(e.flags)
	var after := out.get_position()
	out.seek(0)
	out.store_buffer(head)
	var trouble := out.get_error()
	out.close()
	# The page says how big the pack is (for the loading bar).
	var html := FileAccess.get_file_as_string(page)
	var was := "\"index.pck\":%d" % before
	if trouble != OK or html.count(was) != 1:
		DirAccess.remove_absolute(fresh)
		return "couldn't write it all" if trouble != OK else "the page doesn't say how big the pack is"
	DirAccess.remove_absolute(pack)
	if DirAccess.rename_absolute(fresh, pack) != OK:
		return "couldn't put the new pack in place"
	var w := FileAccess.open(page, FileAccess.WRITE)
	w.store_string(html.replace(was, "\"index.pck\":%d" % after))
	w.close()
	print("SQUEEZED %d of %d files: %.1f MB, was %.1f MB (%.1f s)" % [_jobs.size(), files.size(), after / 1e6, before / 1e6, Time.get_ticks_msec() / 1e3])
	return ""


## One resource (these run side by side): unpacked slice by slice, packed whole, and unpacked again to be sure.
func _squeeze(i: int) -> void:
	var e := _jobs[i]
	var b: PackedByteArray = e.data
	var kept := _cache.path_join(_md5(b).hex_encode()) if _cache != "" else ""
	if kept != "" and FileAccess.file_exists(kept):
		var old := FileAccess.get_file_as_bytes(kept)
		if old.size() > 16 and _md5(old.slice(16)) == old.slice(0, 16):   # (not one cut off halfway)
			e.md5 = old.slice(0, 16)
			e.data = old.slice(16)
			return
	var slice := b.decode_u32(8)
	var total := b.decode_u32(12)
	var slices := total / slice + 1
	var at := 16 + 4 * slices
	var raw := PackedByteArray()
	for k in slices:
		var packed := b.decode_u32(16 + 4 * k)
		var want := mini(slice, total - k * slice)
		if want > 0:
			raw.append_array(b.slice(at, at + packed).decompress(want, Z))
		at += packed
	if raw.size() != total:
		e.problem = "didn't unpack"
		return
	var z := raw.compress(Z)
	if z.decompress(total, Z) != raw:
		e.problem = "came out different"
		return
	var h := PackedByteArray()
	h.resize(20)
	for v in [[0, SQUEEZED], [4, Z], [8, total + 1], [12, total], [16, z.size()]]:   # (one slice, big enough for all of it)
		h.encode_u32(v[0], v[1])
	h.append_array(z)
	h.append_array("RSCC".to_ascii_buffer())
	if h.size() < b.size():
		e.data = h
	e.md5 = _md5(e.data)
	if kept != "":
		var w := FileAccess.open(kept, FileAccess.WRITE)
		if w:
			w.store_buffer(e.md5)
			w.store_buffer(e.data)


func _md5(b: PackedByteArray) -> PackedByteArray:
	var c := HashingContext.new()
	c.start(HashingContext.HASH_MD5)
	c.update(b)
	return c.finish()


func _line_up(out: FileAccess) -> void:
	while out.get_position() % 32:
		out.store_8(0)
