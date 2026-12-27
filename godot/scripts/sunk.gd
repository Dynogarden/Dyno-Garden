class_name Sunk
## Makes a model show down a hole (shaders/sunk.gdshaderinc): the bronto and
## whoever's riding him, coming up out of the garden's hole or the garage's
## floor (lift.gd). Its meshes get copies of their usual shaders with that added.

static var _made := {}
static var _ready_now := false


## Dresses everything under `root` for it. Gives back the materials, for `at`.
static func dress(root: Node) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for mi in Look.meshes(root):
		if mi.material_override is StandardMaterial3D and not mi.name.begins_with("GroundShadow"):   # (eyes)
			mi.material_override = Look.flat(mi.material_override.albedo_color)
		if not mi.material_override is ShaderMaterial:
			continue
		var m: Material = Look.own(mi)
		while m is ShaderMaterial:
			var s := _shader(m.shader)
			if s:
				m.shader = s
				out.append(m)
			m = m.next_pass
	return out


## Where the opening is, and how wide (from its middle; 0: no hole).
static func at(mats: Array[ShaderMaterial], p: Vector3, r: float, square := false) -> void:
	for m in mats:
		m.set_shader_parameter("sunk_at", p)
		m.set_shader_parameter("sunk_r", r)
		m.set_shader_parameter("sunk_square", square)


static func _shader(s: Shader) -> Shader:
	if _made.has(s):
		return _made[s]
	var c := s.code
	var i := c.find("void fragment() {")
	if i < 0 or c.contains("DEPTH ="):
		_made[s] = null
		return null
	var start := c.find("{", i) + 1
	var end := start
	var deep := 1
	while deep > 0:
		deep += int(c[end] == "{") - int(c[end] == "}")
		end += 1
	end -= 1
	c = c.substr(0, end) + "\tfloat sunk_k = mix(0.03, 1.0, exp(-sunk / sunk_dark));\n\tALBEDO *= sunk_k;\n\tEMISSION *= sunk_k;\n" + c.substr(end)
	c = c.substr(0, start) + "\n\tvec2 sunk_z = IN_SHADOW_PASS ? vec2(FRAGCOORD.z, 0.0) : sink(VERTEX, SCREEN_UV, FRAGCOORD.z, %s, CAMERA_POSITION_WORLD, INV_VIEW_MATRIX, VIEW_MATRIX, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);\n\tDEPTH = sunk_z.x;\n\tsunk = sunk_z.y;" % ("true" if c.contains("cull_front") else "false") + c.substr(start)
	c = c.replace("smoothstep(0.35, 0.5, ATTENUATION)", "max(step(0.0001, sunk), smoothstep(0.35, 0.5, ATTENUATION))")   # (the ground's shadow would make a line round it)
	var top := c.find(";", c.find("render_mode")) + 1
	c = c.substr(0, top) + "\n#include \"res://shaders/sunk.gdshaderinc\"\n" + c.substr(top)
	var made := Shader.new()
	made.code = c
	_made[s] = made
	_made[made] = made
	return made


## Draws everything the ride needs once, too small to see, so the graphics
## chip has it ready. Otherwise each thing holds the game up for a moment
## when it first appears, and on phones that's most of a second. (hole.gd does
## this as the garden opens, once there's a Dino Storage.)
static func warm(garden: Node, at_once := false) -> void:
	if _ready_now:
		return
	_ready_now = true
	var all := Node3D.new()
	all.position = Vector3(0, 0, -4.0)
	all.scale = Vector3.ONE * 0.002
	garden.camera.add_child(all)
	var looks: Array[Material] = [Look.skin(), Look.flat(Color.WHITE, 2.0)]
	for path in ["hole", "spot_beam"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % path)
		_made["keep " + path] = m.shader
		looks.append(m)
	for i in looks.size() + 2:
		var mi := MeshInstance3D.new()
		mi.mesh = BoxMesh.new()
		mi.material_override = looks[i % looks.size()]
		var own := Node3D.new()
		own.position.x = i * 1.5
		own.add_child(mi)
		all.add_child(own)
		if i >= looks.size():
			dress(own)
	for kind in [[true, true], [true, false], [false, false]]:   # ("!", Zzz, words painted on the walls)
		all.add_child(WarmUp.words(kind[0], kind[1]))
	for c in all.get_children():
		c.visible = at_once
	for c in all.get_children() if not at_once else []:   # (one at a time, so the game never stops for long)
		await garden.get_tree().create_timer(0.4).timeout
		if not is_instance_valid(all) or not is_instance_valid(garden):
			return
		c.visible = true
	await garden.get_tree().create_timer(0.4).timeout
	if is_instance_valid(all):
		all.queue_free()
