extends Node3D
## MARKED: kitchen (2.5D side-on) then the white stream world (isometric).
## Walk: A/D (kitchen), WASD or arrows (stream world).  E: talk / use.  Space or Enter or click: next line.  1 2 3: pick.  Esc: quit.
## Dev flags (after --):  --auto  runs the whole thing hands-free   --shots=<folder>  saves screenshots   --dev=free|iso

const Dlg := preload("res://dialogue.gd")
const ART := "res://art/"
const FEET := -4.0
const TABLE_X := 3.2
const SC := 1.45   # kitchen people scale (whole room is in view)
const WALK := [0, 1, 2, 1]
const INK := Color(0.24, 0.15, 0.08)
const INK_NAME := Color(0.42, 0.26, 0.1)
const FACES := {
	"HANNAH": ["hannah_exp_", ["smirk", "bored", "angry", "guilt", "cold"]],
	"MOM": ["mom_exp_", ["warm", "dismiss", "tired"]],
	"DAD": ["dad_exp_", ["absent", "uneasy", "kind"]],
	"MARK": ["mark_exp_", ["neutral", "hopeful", "awkward", "hurt", "angry", "tears", "relief"]],
	"WREN": ["wren_s_", []],
}

signal advance
signal picked(i: int)
signal leave_kitchen

var auto := false
var shots_dir := ""
var dev := ""
var tex_cache := {}
var open_val := 0
var mode := ""
var control_on := false
var waiting := false
var choice_n := 0
var t_all := 0.0
var e_prev := false
var auto_pick := {"react": 0, "hannah": 1, "dad": 0, "mom": 2, "iso": 0}

var env: Environment
var cam_k: Camera3D
var cam_i: Camera3D

# ui
var box: PanelContainer
var name_tag: PanelContainer
var who_lbl: Label
var text_lbl: Label
var face: TextureRect
var choice_box: VBoxContainer
var hint_lbl: Label
var inset: TextureRect
var title_rect: TextureRect
var fade: ColorRect
var end_panel: ColorRect
var strip: Array = []
var strip_t := 0.0

# kitchen
var kitchen: Node3D
var mark: Sprite3D
var mark_ps := 0.0
var walk_acc := 0.0
var hannah: Sprite3D
var hannah_ps := 0.0
var hannah_sits := true
var dad_ps := 0.0
var cam_face: TextureRect
var cam_root: Control
var cam_badge: Label
var mom: Sprite3D
var dad: Sprite3D
var drawing: Sprite3D
var spots := {}
var prompt3d: Sprite3D
var phase := ""
var drawing_seen := false

# iso
var iso: Node3D
var imark: Sprite3D
var wren: Sprite3D
var orbs: Array = []
var thread_mesh: MeshInstance3D
var objs := {}
var vel := Vector3.ZERO
var wren_vel := Vector3.ZERO
var iso_t := 0.0
var story_state := 0   # 0 not yet, 1 running, 2 done
var taut := false
var hint_i := 0
var hint_t := 0.0
var ms_ps_side := 0.0
var ms_ps_front := 0.0
var wren_ps := 0.0
var av_dir := "s"
var wren_dir := "s"
var step_t := 0.0
var shake := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--auto":
			auto = true
		elif a.begins_with("--shots="):
			shots_dir = a.trim_prefix("--shots=")
		elif a.begins_with("--dev="):
			dev = a.trim_prefix("--dev=")
	_setup_actions()
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.05, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	we.environment = env
	add_child(we)
	_build_ui()
	_flow()

# ------------------------------------------------------------------ flow

func _flow() -> void:
	if dev == "":
		await _title()
	if dev != "iso":
		await _kitchen()
	await _stream()
	await _end()

func _title() -> void:
	mode = "title"
	title_rect.visible = true
	title_rect.get_child(0).visible = true
	await snap("title")
	if auto:
		await get_tree().create_timer(0.4).timeout
	else:
		await advance
	title_rect.visible = false
	await _fade(1.0, 0.0)

func _kitchen() -> void:
	mode = "kitchen"
	_build_kitchen()
	cam_k.current = true
	env.background_color = Color(0.07, 0.05, 0.08)
	hint_lbl.text = "A / D  walk"
	await _fade(1.0, 0.0)
	if dev == "free":
		_breakfast_end_state()
		mark.position.x = 3.0
		phase = "free"
		control_on = true
		await snap("free")
	else:
		for l in Dlg.KITCHEN_INTRO:
			await _line(l)
		phase = "approach"
		control_on = true
		await snap("kitchen_walk")
		while mark.position.x < TABLE_X - 5.8:
			if auto:
				mark.position.x += 0.12
			await get_tree().process_frame
		control_on = false
		await _breakfast()
		phase = "free"
		control_on = true
	hint_lbl.text = "A / D  walk     E  talk"
	var done := false
	if auto:
		for id in ["hannah", "dad", "mom"]:
			mark.position.x = spots[id] - 1.0
			await get_tree().process_frame
			if await _talk(id):
				done = true
			await snap("talk_" + id)
	if not done:
		await leave_kitchen
	control_on = false
	await _fade(0.0, 1.0)
	kitchen.queue_free()

func _stream() -> void:
	mode = "iso"
	_build_iso()
	cam_i.current = true
	env.background_color = Color.WHITE
	hint_lbl.text = "WASD / arrows  walk     E  use"
	cam_root.visible = true
	_cam_mood("hopeful")
	await _fade(1.0, 0.0)
	await snap("iso_start")
	for l in Dlg.ISO_INTRO:
		await _line(l)
	control_on = true
	while story_state < 2 or not _door_used:
		await get_tree().process_frame
		if auto and story_state == 2:
			_door_used = true
	control_on = false
	await _fade(0.0, 1.0)
	cam_root.visible = false
	iso.queue_free()

var _door_used := false

func _end() -> void:
	mode = "end"
	hint_lbl.text = ""
	end_panel.visible = true
	await _fade(1.0, 0.0)
	await snap("end")
	if auto:
		await get_tree().create_timer(0.3).timeout
		get_tree().quit()

# ------------------------------------------------------------------ kitchen

func _build_kitchen() -> void:
	kitchen = Node3D.new()
	add_child(kitchen)
	cam_k = Camera3D.new()
	cam_k.fov = 40.0
	cam_k.position = Vector3(0, 0.4, 14)
	kitchen.add_child(cam_k)
	var back := _quad("kitchen_back", 32.5, Vector3(0, 1.75, -3), kitchen)
	var wall_bottom := back.position.y - back.texture.get_height() * back.pixel_size / 2.0
	var wood := _quad("floor_wood", 40.0, Vector3(0, 0, -3.4), kitchen)   # behind the kitchen picture
	wood.position.y = wall_bottom + 1.0 - wood.texture.get_height() * wood.pixel_size / 2.0
	back.name = "back"
	# dining table behind the people (Hannah sits at its left end, Dad at its right end)
	var sit_h := SC * 3.4 / tex("hannah_walk_1").get_height() * tex("hannah_sit_0").get_height()
	var table := _quad("table_mid", 3.0 * 0.74 * sit_h, Vector3(TABLE_X, FEET, -0.7), kitchen)
	table.offset = Vector2(0, table.texture.get_height() / 2.0)
	table.position.y = FEET - 0.3
	# people
	hannah_ps = SC * 3.4 / tex("hannah_walk_1").get_height()
	hannah = _actor("hannah_sit_0", hannah_ps, Vector3(TABLE_X - 2.9, FEET, 0.0))
	mom = _actor("mom_stand_0", SC * 3.7 / tex("mom_stand_0").get_height(), Vector3(7.8, FEET, -0.2))
	mom.flip_h = false
	dad_ps = hannah_ps * tex("hannah_sit_0").get_height() * 1.04 / tex("dad_sit_0").get_height()
	dad = _actor("dad_sit_0", dad_ps, Vector3(TABLE_X + 2.9, FEET, -0.1))
	dad.flip_h = true
	mark_ps = SC * 3.1 / tex("mark_idle").get_height()
	mark = _actor("mark_idle", mark_ps, Vector3(-6.6, FEET, 0.3))
	# foreground objects, closer to the camera than everyone
	var front := _quad("kitchen_front", 5.4 * SC, Vector3(-10.0, FEET - 0.55, 1.6), kitchen)
	front.offset = Vector2(0, 0)
	front.position.y = FEET - 0.75 + front.texture.get_height() * front.pixel_size / 2.0
	var fch := _quad("fg_chair", 3.2, Vector3(13.2, FEET, 2.4), kitchen)
	fch.position.y = FEET - 0.9 + fch.texture.get_height() * fch.pixel_size / 2.0
	for who in [hannah, mom, dad, mark]:
		var sh := _shadow(kitchen, SC * (1.6 if who != hannah else 2.4), false)
		sh.set_meta("who", who)
		shadows.append(sh)
	prompt3d = _glow()
	prompt3d.pixel_size = 0.012
	kitchen.add_child(prompt3d)
	spots = {"hannah": TABLE_X - 2.9, "mom": 7.8, "dad": TABLE_X + 2.9}

func _breakfast_end_state() -> void:
	hannah_sits = false
	_leave_chair()
	_frame(hannah, "hannah_walk_1", hannah_ps)
	hannah.position.x = 9.8
	spots["hannah"] = 9.8

func _breakfast() -> void:
	await _walk_to(mark, "mark_walk_", mark_ps, TABLE_X - 4.7, 2.2, "mark_idle")
	mark.flip_h = false
	await snap("breakfast")
	for l in Dlg.BREAKFAST:
		await _line(l)
	var r := await _choose(Dlg.REACT["prompt"], Dlg.REACT["options"], "react")
	var opt: Dictionary = Dlg.REACT["options"][r]
	open_val += int(opt.get("open", 0))
	for l in opt["reply"]:
		await _line(l)
	# Hannah leaves, the drawing stays behind
	hannah_sits = false
	_leave_chair()
	_frame(hannah, "hannah_walk_1", hannah_ps)
	await _walk_to(hannah, "hannah_walk_", hannah_ps, 9.8, 2.6, "hannah_walk_1")
	hannah.flip_h = false
	spots["hannah"] = 9.8

## Hannah gets up: her chair and table stay where they are, with the drawing on the table.
func _leave_chair() -> void:
	_drop_drawing(Vector3(hannah.position.x + 1.6, FEET + 0.5 * tex("hannah_sit_0").get_height() * hannah_ps, 0.1))

func _drop_drawing(pos: Vector3) -> void:
	var img := Image.create(180, 130, false, Image.FORMAT_RGBA8)
	img.fill(Color("fbf6e8"))
	for i in 9:
		img.fill_rect(Rect2i(14 + i * 17, 14 + (i * 37) % 80, 14, 30), [Color("d8584a"), Color("4a8fd8"), Color("e0b53c"), Color("5aa86b")][i % 4])
	img.generate_mipmaps()
	drawing = Sprite3D.new()
	drawing.texture = ImageTexture.create_from_image(img)
	drawing.pixel_size = 0.0028
	drawing.position = pos
	spots["drawing"] = pos.x
	drawing.rotation.z = -0.08
	kitchen.add_child(drawing)

func _walk_to(s: Sprite3D, prefix: String, ps: float, x: float, speed: float, idle: String) -> void:
	var acc := 0.0
	while absf(s.position.x - x) > 0.05:
		var dt := get_process_delta_time()
		var dir := signf(x - s.position.x)
		s.position.x += dir * minf(speed * dt, absf(x - s.position.x))
		acc += speed * dt
		s.flip_h = dir < 0.0
		_frame(s, prefix + str(WALK[int(acc / 0.45) % WALK.size()]), ps)
		await get_tree().process_frame
	_frame(s, idle, ps)

func _kitchen_process(dt: float) -> void:
	# eating animation, idle breathing
	if hannah_sits and hannah != null:
		_frame(hannah, "hannah_sit_%d" % (int(t_all / 1.1) % 3), hannah_ps)
	for sh in shadows:
		var w := sh.get_meta("who") as Sprite3D
		sh.position = Vector3(w.position.x + (0.5 * SC if w == hannah and hannah_sits else 0.0), FEET + 0.02, w.position.z + 0.05)
	mom.scale.y = 1.0 + sin(t_all * 1.6) * 0.006
	_frame(dad, "dad_sit_%d" % (int(t_all / 1.4 + 1.0) % 3), dad_ps)
	if control_on:
		var dir := _axis_x()
		if dir != 0.0:
			mark.position.x = clampf(mark.position.x + dir * 2.4 * dt, -9.0, 8.6)
			walk_acc += 2.4 * dt
			mark.flip_h = dir < 0.0
			_frame(mark, "mark_walk_%d" % WALK[int(walk_acc / 0.45) % WALK.size()], mark_ps)
		else:
			_frame(mark, "mark_idle", mark_ps)
	var cx := clampf(mark.position.x * 0.7, -5.0, 5.0)
	cam_k.position.x = lerpf(cam_k.position.x, cx, 1.0 - exp(-3.0 * dt))
	# talk prompt
	var near := _nearest_spot()
	prompt3d.visible = control_on and phase == "free" and near != ""
	if prompt3d.visible:
		var tx: float = spots[near]
		var top := FEET + SC * 4.4
		if near == "drawing":
			top = FEET + SC * 2.2
		prompt3d.position = Vector3(tx, top + sin(t_all * 4.0) * 0.08, 0.6)
		prompt3d.scale = Vector3.ONE * (1.0 + sin(t_all * 5.0) * 0.12)
		if _e_pressed():
			_interact(near)

func _nearest_spot() -> String:
	var best := ""
	var bd := 1.6
	for k in spots:
		var d := absf(mark.position.x - float(spots[k]))
		if d < bd:
			bd = d
			best = k
	return best

func _interact(id: String) -> void:
	control_on = false
	_frame(mark, "mark_idle", mark_ps)
	mark.flip_h = float(spots[id]) < mark.position.x
	if id == "drawing":
		if not drawing_seen:
			drawing_seen = true
			open_val += 1
		for l in Dlg.DRAWING:
			await _line(l)
		control_on = true
		return
	var leaving := await _talk(id)
	if leaving:
		leave_kitchen.emit()
	else:
		control_on = true

## Returns true when the conversation ended the scene.
func _talk(id: String) -> bool:
	var d: Dictionary = Dlg.TALK[id]
	var i := await _choose(d["prompt"], d["options"], id)
	var o: Dictionary = d["options"][i]
	open_val += int(o.get("open", 0))
	for l in o["reply"]:
		await _line(l)
	return bool(o.get("exit", false))

# ------------------------------------------------------------------ stream world

func _scr(sx: float, sy: float) -> Vector3:
	return Vector3(1, 0, -1).normalized() * sx + Vector3(-1, 0, -1).normalized() * sy

func _build_iso() -> void:
	iso = Node3D.new()
	add_child(iso)
	cam_i = Camera3D.new()
	cam_i.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam_i.size = 7.5
	iso.add_child(cam_i)
	cam_i.look_at_from_position(Vector3(10, 10, 10), Vector3.ZERO)
	# white floor with a faint grid
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(90, 90)
	floor_mesh.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color.WHITE
	floor_mesh.material_override = fm
	iso.add_child(floor_mesh)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	for i in range(-40, 41):
		st.add_vertex(Vector3(i, 0.01, -40))
		st.add_vertex(Vector3(i, 0.01, 40))
		st.add_vertex(Vector3(-40, 0.01, i))
		st.add_vertex(Vector3(40, 0.01, i))
	var grid := MeshInstance3D.new()
	grid.mesh = st.commit()
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color("e6e8ef")
	grid.material_override = gm
	iso.add_child(grid)
	# Mark
	ms_ps_front = 2.2 / tex("av_s_0").get_height()
	imark = _billboard("av_s_0", ms_ps_front, Vector3.ZERO)
	wren_ps = 1.5 / tex("wren_s_0").get_width()
	wren = _billboard("wren_s_0", wren_ps, _scr(-1.6, -0.8))
	# objects
	objs = {
		"lamp": _prop("iso_lamp", 1.7, _scr(-4.5, 3.0)),
		"gift": _prop("iso_gift", 1.0, _scr(5.0, 1.5)),
		"heart": _prop("iso_heart", 1.1, _scr(-3.0, -4.5)),
		"door": _prop("iso_door", 3.4, _scr(6.5, 7.5)),
	}
	if open_val < 2:
		(objs["heart"] as Sprite3D).modulate = Color(0.55, 0.55, 0.6, 1.0)
	for i in 4:
		var o := _billboard("orb_%d" % i, 0.4 / tex("orb_%d" % i).get_height(), Vector3.ZERO)
		o.offset = Vector2(0, tex("orb_%d" % i).get_height() / 2.0)
		orbs.append(o)
	# the thread
	thread_mesh = MeshInstance3D.new()
	thread_mesh.mesh = ImmediateMesh.new()
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.albedo_color = Color("ffcf6a")
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	thread_mesh.material_override = tm
	thread_mesh.extra_cull_margin = 50.0
	iso.add_child(thread_mesh)
	av_shadow = _shadow(iso, 1.1, true)
	wren_shadow = _shadow(iso, 0.8, true)
	for k in objs:
		var o := objs[k] as Sprite3D
		var sh := _shadow(iso, 1.3 if k == "door" else 0.9, true)
		sh.position = Vector3(o.position.x, 0.02, o.position.z)
	prompt3d = _glow()
	prompt3d.pixel_size = 0.01
	iso.add_child(prompt3d)

## A soft warm light that floats over whatever Mark can talk to or use (same glow as the thread).
func _glow() -> Sprite3D:
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for j in 96:
		for i in 96:
			var d := Vector2(i - 47.5, j - 47.5).length() / 47.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			var core := clampf(1.0 - d * 2.6, 0.0, 1.0)
			img.set_pixel(i, j, Color(1.0, 0.82 + 0.16 * core, 0.42 + 0.5 * core, a * a * 0.9 + core * 0.1))
	img.generate_mipmaps()
	var s := Sprite3D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.visible = false
	s.render_priority = 5
	return s

var shadow_tex: ImageTexture
var av_shadow: Sprite3D
var wren_shadow: Sprite3D
var shadows: Array = []

## A soft blob shadow lying on the ground (flat = iso world) or squashed facing the camera (kitchen).
func _shadow(parent: Node, w: float, flat: bool) -> Sprite3D:
	if shadow_tex == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for j in 64:
			for i in 64:
				var d := Vector2(i - 31.5, j - 31.5).length() / 31.5
				img.set_pixel(i, j, Color(0.25, 0.2, 0.15, clampf(1.0 - d, 0.0, 1.0) * 0.55))
		img.generate_mipmaps()
		shadow_tex = ImageTexture.create_from_image(img)
	var sh := Sprite3D.new()
	sh.texture = shadow_tex
	sh.pixel_size = w / 64.0
	if flat:
		sh.rotation_degrees.x = -90.0
	else:
		sh.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sh.scale = Vector3(1.0, 0.28, 1.0)
	sh.shaded = false
	sh.render_priority = -1
	parent.add_child(sh)
	return sh

func _billboard(name: String, ps: float, pos: Vector3) -> Sprite3D:
	var s := _actor(name, ps, pos, iso)
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	return s

func _prop(name: String, h: float, pos: Vector3) -> Sprite3D:
	return _billboard(name, h / tex(name).get_height(), pos)

func _iso_process(dt: float) -> void:
	iso_t += dt
	var input := Vector2(_axis_x(), _axis_y())
	var moving := control_on and input != Vector2.ZERO
	vel = Vector3.ZERO
	if moving:
		var v := (Vector3(1, 0, -1).normalized() * input.x + Vector3(-1, 0, -1).normalized() * -input.y).normalized()
		vel = v * 3.4
		imark.position += vel * dt
		imark.position.x = clampf(imark.position.x, -24.0, 24.0)
		imark.position.z = clampf(imark.position.z, -24.0, 24.0)
	_animate_mark(input, moving, dt)
	_animate_wren(dt)
	av_shadow.position = Vector3(imark.position.x, 0.02, imark.position.z)
	wren_shadow.position = Vector3(wren.position.x, 0.02, wren.position.z)
	wren_shadow.scale = Vector3.ONE * (0.8 - (wren.position.y - 0.3) * 0.5)
	cam_face.pivot_offset = cam_face.size / 2.0
	cam_face.rotation = sin(t_all * 1.3) * 0.025
	cam_face.scale = Vector2.ONE * (1.04 + sin(t_all * 2.1) * 0.012)
	cam_badge.text = "%d" % (212 + int(t_all * 0.7) % 9 + (30 if story_state == 1 else 0))
	# orbs circle Mark's head
	for i in orbs.size():
		var a := t_all * 0.9 + i * TAU / orbs.size()
		(orbs[i] as Sprite3D).position = imark.position + Vector3(cos(a) * 1.25, 2.55 + sin(a * 1.7) * 0.18, sin(a) * 1.25)
	_draw_thread()
	var target := imark.position + Vector3(10, 10, 10)
	if shake > 0.0:
		shake = maxf(0.0, shake - dt)
		target += Vector3(sin(t_all * 60.0), 0, cos(t_all * 53.0)) * shake * 0.5
	cam_i.position = cam_i.position.lerp(target, 1.0 - exp(-6.0 * dt))
	if story_state == 2:
		var door := objs["door"] as Sprite3D
		door.scale = Vector3.ONE * (1.0 + sin(t_all * 3.0) * 0.04)
	# use things
	var near := ""
	var bd := 1.7
	for k in objs:
		var d := imark.position.distance_to((objs[k] as Sprite3D).position)
		if d < bd:
			bd = d
			near = k
	prompt3d.visible = control_on and near != ""
	if prompt3d.visible:
		var p := (objs[near] as Sprite3D).position
		prompt3d.position = p + Vector3(0, 2.2 + sin(t_all * 4.0) * 0.1, 0)
		prompt3d.scale = Vector3.ONE * (1.0 + sin(t_all * 5.0) * 0.12)
		if _e_pressed():
			_use(near)
	# Mark guides aloud when the player drifts
	if control_on and story_state != 1:
		hint_t += dt
		if hint_t > 14.0:
			hint_t = 0.0
			hint_lbl.text = "MARK: " + Dlg.ISO_HINTS[hint_i % Dlg.ISO_HINTS.size()]
			hint_i += 1
		elif hint_t > 6.0 and hint_lbl.text.begins_with("MARK:"):
			hint_lbl.text = "WASD / arrows  walk     E  use"
	# the Wren scene starts after a while, or after the first thing Mark touches
	if control_on and story_state == 0 and iso_t > (1.5 if auto else 28.0):
		_story()

const DIRS := ["e", "ne", "n", "nw", "w", "sw", "s", "se"]

## Eight-way facing from a screen-space direction (x right, y up).
func _dir8(sx: float, up: float) -> String:
	var a := rad_to_deg(atan2(up, sx))
	return DIRS[posmod(int(roundf(a / 45.0)), 8)]

func _animate_mark(input: Vector2, moving: bool, dt: float) -> void:
	var s := imark
	if not moving:
		s.position.y = 0.0
		_frame(s, "av_%s_0" % av_dir, ms_ps_front)
		return
	step_t += dt * 3.4
	av_dir = _dir8(input.x, -input.y)   # W (input.y = -1) is up on screen
	_frame(s, "av_%s_%d" % [av_dir, 1 + int(step_t / 0.35) % 4], ms_ps_front)
	s.position.y = absf(sin(step_t * 5.0)) * 0.05

func _animate_wren(dt: float) -> void:
	var goal := imark.position + _scr(-1.5, -0.7)
	if story_state == 1 or taut:
		goal = imark.position + _scr(-2.2, -0.2)
	var before := wren.position
	var flat := before
	flat.y = 0.0
	var np := flat.lerp(goal, 1.0 - exp(-2.6 * dt))
	var hover := 0.3 + sin(t_all * 3.0) * 0.1
	wren.position = Vector3(np.x, hover, np.z)
	var vv := (np - flat) / maxf(dt, 0.0001)
	var sx := vv.dot(Vector3(1, 0, -1).normalized())
	var sy := vv.dot(Vector3(-1, 0, -1).normalized())
	if vv.length() > 0.35:
		wren_dir = _dir8(sx, sy)
		_frame(wren, "wren_%s_%d" % [wren_dir, int(t_all * 7.0) % 5], wren_ps)
	else:
		_frame(wren, "wren_%s_%d" % [wren_dir, int(t_all * 4.0) % 5], wren_ps)

func _draw_thread() -> void:
	var a := imark.position + Vector3(0, 0.75, 0)
	var b := wren.position + Vector3(0, 0.35, 0)
	var d := a.distance_to(b)
	var sag := 0.0 if taut else clampf(1.1 - d * 0.3, 0.05, 1.0)
	var up := cam_i.global_transform.basis.y
	var w := 0.035 if not taut else 0.055
	var im := thread_mesh.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 25:
		var t := i / 24.0
		var p := a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0)
		im.surface_add_vertex(p + up * w)
		im.surface_add_vertex(p - up * w)
	im.surface_end()

func _use(id: String) -> void:
	control_on = false
	var lines: Array
	match id:
		"lamp":
			lines = Dlg.ISO_OBJECTS["lamp"]
		"gift":
			lines = Dlg.ISO_OBJECTS["gift"]
		"heart":
			lines = Dlg.ISO_OBJECTS["heart_open" if open_val >= 2 else "heart_shut"]
		_:
			lines = Dlg.ISO_OBJECTS["door_open" if story_state == 2 else "door_shut"]
	for l in lines:
		await _line(l)
	if id == "door" and story_state == 2:
		_door_used = true
		return
	control_on = true
	if story_state == 0 and (id == "lamp" or id == "gift"):
		_story()

func _story() -> void:
	if story_state != 0:
		return
	story_state = 1
	control_on = false
	await snap("story_start")
	for l in Dlg.ISO_STORY:
		await _line(l)
	await snap("story_choice")
	var r := await _choose(Dlg.ISO_REACT["prompt"], Dlg.ISO_REACT["options"], "iso")
	var opt: Dictionary = Dlg.ISO_REACT["options"][r]
	open_val += int(opt.get("open", 0))
	taut = r == 1
	for l in opt["reply"]:
		await _line(l)
	await snap("story_end")
	for l in Dlg.ISO_AFTER:
		await _line(l)
	story_state = 2
	if r == 2:
		taut = false
	control_on = true
	hint_lbl.text = "WASD / arrows  walk     E  use     (the door has lit up)"

# ------------------------------------------------------------------ lines, choices, art strips

## One line of dialogue: shows the portrait, plays an art strip if the line has an event, waits for the player.
func _line(l: Array) -> void:
	var who: String = l[0]
	var mood: String = l[2] if l.size() > 2 else ""
	var ev: String = l[3] if l.size() > 3 else ""
	if ev == "flick":
		_flick()
	elif ev != "":
		_strip_play(ev)
		if ev == "bully_2":
			shake = 0.45
	if shots_dir != "" and ev != "" and ev != "flick":
		get_tree().create_timer(0.1).timeout.connect(func(): snap("ev_" + ev))
	await say(who, l[1], mood)
	_strip_stop()

func _flick() -> void:
	var tw := create_tween()
	var x0 := mark.position.x
	for i in 4:
		tw.tween_property(mark, "position:x", x0 + (0.09 if i % 2 == 0 else -0.09), 0.05)
	tw.tween_property(mark, "position:x", x0, 0.05)

func say(who: String, text: String, mood := "") -> void:
	who_lbl.text = who
	name_tag.visible = who != ""
	text_lbl.text = text
	var f := _face(who, mood)
	if who == "MARK":
		_cam_mood(mood)
	face.texture = f
	face.visible = f != null
	choice_box.visible = false
	box.visible = true
	if auto:
		await get_tree().create_timer(0.18).timeout
	else:
		waiting = true
		await advance
		waiting = false
	box.visible = false

func _choose(prompt: String, options: Array, key: String) -> int:
	who_lbl.text = ""
	name_tag.visible = false
	text_lbl.text = prompt
	face.visible = false
	for c in choice_box.get_children():
		c.queue_free()
	for i in options.size():
		var b := Button.new()
		b.text = "%d   %s" % [i + 1, options[i]["text"]]
		b.add_theme_font_size_override("font_size", 22)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for st in ["normal", "hover", "pressed", "focus"]:
			var bs := StyleBoxTexture.new()
			bs.texture = tex("ui_opt")
			bs.texture_margin_left = 60
			bs.texture_margin_right = 60
			bs.texture_margin_top = 40
			bs.texture_margin_bottom = 40
			bs.content_margin_left = 54
			bs.content_margin_right = 40
			bs.content_margin_top = 6
			bs.content_margin_bottom = 6
			if st == "hover" or st == "focus":
				bs.modulate_color = Color(1.1, 1.06, 0.95)
			elif st == "pressed":
				bs.modulate_color = Color(0.92, 0.85, 0.75)
			b.add_theme_stylebox_override(st, bs)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, INK)
		b.pressed.connect(picked.emit.bind(i))
		choice_box.add_child(b)
	choice_box.visible = true
	box.visible = true
	choice_n = options.size()
	var pick: int
	if auto:
		await snap("choice_" + key)
		await get_tree().create_timer(0.18).timeout
		pick = int(auto_pick.get(key, 0))
	else:
		pick = await picked
	choice_n = 0
	choice_box.visible = false
	box.visible = false
	return pick

func _face(who: String, mood: String) -> Texture2D:
	if not FACES.has(who):
		return null
	var f: Array = FACES[who]
	var i: int = (f[1] as Array).find(mood)
	return tex(str(f[0]) + str(maxi(i, 0)))

const MARKS := ["neutral", "hopeful", "awkward", "hurt", "angry", "tears", "relief"]

## The webcam popup (top-left) shows Mark with his headset, in the mood of the current line.
func _cam_mood(mood: String) -> void:
	if cam_face == null:
		return
	var i := MARKS.find(mood)
	if i >= 0:
		cam_face.texture = tex("mark_hs_%d" % i)

const EVENT_ART := {
	"bully_0": "wi_0", "bully_1": "wi_3", "bully_2": "wi_4", "bully_3": "wi_4", "bully_4": "wi_1", "bully_5": "wi_4",
	"comfort_0": "wi_1", "comfort_1": "wi_2", "comfort_2": "wi_2",
}

func _strip_play(ev: String) -> void:
	strip.clear()
	if EVENT_ART.has(ev):
		strip.append(tex(EVENT_ART[ev]))
		inset.texture = strip[0]
		inset.visible = true

func _strip_stop() -> void:
	strip.clear()
	inset.visible = false

# ------------------------------------------------------------------ per-frame + input

func _process(dt: float) -> void:
	t_all += dt
	if pad != null:
		pad.visible = control_on and not box.visible
		for b in pad_vert:
			(b as TouchScreenButton).visible = mode == "iso"
	if strip.size() > 0:
		inset.texture = strip[int(t_all * 5.0) % strip.size()]
	if mode == "kitchen" and mark != null and kitchen != null and is_instance_valid(kitchen):
		_kitchen_process(dt)
	elif mode == "iso" and iso != null and is_instance_valid(iso):
		_iso_process(dt)

func _e_pressed() -> bool:
	return Input.is_action_just_pressed("use")

func _axis_x() -> float:
	return Input.get_axis("mv_left", "mv_right")

func _axis_y() -> float:
	return Input.get_axis("mv_up", "mv_down")

func _setup_actions() -> void:
	var map := {
		"mv_left": [KEY_A, KEY_LEFT], "mv_right": [KEY_D, KEY_RIGHT],
		"mv_up": [KEY_W, KEY_UP], "mv_down": [KEY_S, KEY_DOWN], "use": [KEY_E],
	}
	for a in map:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in map[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.physical_keycode == KEY_ESCAPE:
			get_tree().quit()
		var k: int = ev.physical_keycode
		if choice_n > 0 and k >= KEY_1 and k < KEY_1 + choice_n:
			picked.emit(k - KEY_1)
			return
		if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
			_next()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_next()

func _next() -> void:
	if mode == "title" or waiting:
		advance.emit()

# ------------------------------------------------------------------ small helpers

func tex(n: String) -> ImageTexture:
	if tex_cache.has(n):
		return tex_cache[n]
	var img: Image = null
	if ResourceLoader.exists(ART + n + ".png"):
		var res := load(ART + n + ".png") as Texture2D
		if res != null:
			img = res.get_image()
	if img == null:
		img = Image.load_from_file(ProjectSettings.globalize_path(ART + n + ".png"))
	if img == null:
		push_error("missing art: " + n)
		img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 0, 1, 0.5))
	img.convert(Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	tex_cache[n] = t
	return t

func _quad(n: String, width: float, pos: Vector3, parent: Node) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex(n)
	s.pixel_size = width / s.texture.get_width()
	s.position = pos
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(s)
	return s

## A sprite standing on its feet: position is where the feet touch the floor.
func _actor(n: String, ps: float, pos: Vector3, parent: Node = null) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.position = pos
	(parent if parent != null else kitchen).add_child(s)
	_frame(s, n, ps)
	return s

func _frame(s: Sprite3D, n: String, ps: float) -> void:
	var t := tex(n)
	if s.texture != t:
		s.texture = t
	s.pixel_size = ps
	s.offset = Vector2(0, t.get_height() / 2.0)

func _fade(from_a: float, to_a: float) -> void:
	fade.modulate.a = from_a
	var tw := create_tween()
	tw.tween_property(fade, "modulate:a", to_a, 0.5 if not auto else 0.05)
	await tw.finished

func snap(name: String) -> void:
	if shots_dir == "":
		return
	for i in 4:
		await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(shots_dir)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots_dir, name])

# ------------------------------------------------------------------ ui

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	# strip inset (bully / comfort art)
	inset = TextureRect.new()
	inset.anchor_left = 0.58
	inset.anchor_right = 0.98
	inset.anchor_top = 0.04
	inset.anchor_bottom = 0.56
	inset.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	inset.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	inset.visible = false
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(inset)
	# Mark's webcam popup (top-left): live view of Mark with his headset
	var cw := 330.0
	var ft := tex("webcam_frame")
	cam_root = Control.new()
	cam_root.position = Vector2(22, 18)
	cam_root.size = Vector2(cw, cw * ft.get_height() / ft.get_width())
	cam_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cam_root.visible = false
	ui.add_child(cam_root)
	var cbg := ColorRect.new()
	cbg.color = Color("efe2c4")
	cbg.anchor_left = 0.07
	cbg.anchor_right = 0.93
	cbg.anchor_top = 0.17
	cbg.anchor_bottom = 0.93
	cbg.clip_contents = true
	cbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cam_root.add_child(cbg)
	cam_face = TextureRect.new()
	cam_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	cam_face.texture = tex("mark_hs_0")
	cam_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cam_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cam_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cbg.add_child(cam_face)
	var cf := TextureRect.new()
	cf.set_anchors_preset(Control.PRESET_FULL_RECT)
	cf.texture = ft
	cf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cf.stretch_mode = TextureRect.STRETCH_SCALE
	cf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cam_root.add_child(cf)
	cam_badge = Label.new()
	cam_badge.anchor_left = 0.73
	cam_badge.anchor_right = 0.93
	cam_badge.anchor_top = 0.045
	cam_badge.anchor_bottom = 0.15
	cam_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cam_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cam_badge.add_theme_font_size_override("font_size", 14)
	cam_badge.add_theme_color_override("font_color", INK)
	cam_badge.text = "212"
	cam_root.add_child(cam_badge)
	# dialogue box
	box = PanelContainer.new()
	box.anchor_left = 0.07
	box.anchor_right = 0.93
	box.anchor_top = 0.63
	box.anchor_bottom = 0.975
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxTexture.new()
	sb.texture = tex("ui_box")
	sb.texture_margin_left = 120
	sb.texture_margin_right = 120
	sb.texture_margin_top = 80
	sb.texture_margin_bottom = 80
	sb.content_margin_left = 110
	sb.content_margin_right = 110
	sb.content_margin_top = 74
	sb.content_margin_bottom = 62
	box.add_theme_stylebox_override("panel", sb)
	box.visible = false
	ui.add_child(box)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(hb)
	face = TextureRect.new()
	face.custom_minimum_size = Vector2(130, 130)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(face)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	name_tag = PanelContainer.new()
	name_tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	name_tag.custom_minimum_size = Vector2(230, 56)
	name_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nsb := StyleBoxTexture.new()
	nsb.texture = tex("ui_name")
	nsb.texture_margin_left = 44
	nsb.texture_margin_right = 44
	nsb.texture_margin_top = 30
	nsb.texture_margin_bottom = 30
	nsb.content_margin_left = 30
	nsb.content_margin_right = 30
	nsb.content_margin_top = 8
	nsb.content_margin_bottom = 8
	name_tag.add_theme_stylebox_override("panel", nsb)
	vb.add_child(name_tag)
	who_lbl = Label.new()
	who_lbl.add_theme_font_size_override("font_size", 22)
	who_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who_lbl.add_theme_color_override("font_color", INK_NAME)
	name_tag.add_child(who_lbl)
	text_lbl = Label.new()
	text_lbl.add_theme_font_size_override("font_size", 26)
	text_lbl.add_theme_color_override("font_color", INK)
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(text_lbl)
	choice_box = VBoxContainer.new()
	choice_box.visible = false
	vb.add_child(choice_box)
	# hint line
	hint_lbl = Label.new()
	hint_lbl.anchor_top = 1.0
	hint_lbl.anchor_bottom = 1.0
	hint_lbl.offset_left = 22
	hint_lbl.offset_top = -40
	hint_lbl.add_theme_font_size_override("font_size", 20)
	hint_lbl.add_theme_color_override("font_color", Color(0.4, 0.4, 0.45))
	hint_lbl.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
	hint_lbl.add_theme_constant_override("outline_size", 6)
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hint_lbl)
	# title
	title_rect = TextureRect.new()
	title_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_rect.texture = tex("title_card")
	title_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	title_rect.visible = false
	title_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(title_rect)
	var go := Label.new()
	go.text = "Press Enter"
	go.anchor_left = 0.5
	go.anchor_right = 0.5
	go.anchor_top = 0.92
	go.offset_left = -80
	go.add_theme_font_size_override("font_size", 26)
	go.add_theme_color_override("font_outline_color", Color.BLACK)
	go.add_theme_constant_override("outline_size", 8)
	title_rect.add_child(go)
	# end card
	end_panel = ColorRect.new()
	end_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_panel.color = Color("120d14")
	end_panel.visible = false
	end_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(end_panel)
	var tl := Label.new()
	tl.text = Dlg.END_TITLE + "\n\n" + Dlg.END_TEXT + "\n\nEsc  quit"
	tl.set_anchors_preset(Control.PRESET_FULL_RECT)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tl.add_theme_font_size_override("font_size", 36)
	end_panel.add_child(tl)
	_build_touch(ui)
	# fade
	fade = ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color.BLACK
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.modulate.a = 0.0
	ui.add_child(fade)

# ------------------------------------------------------------------ phone controls

var pad: Node2D
var pad_vert: Array = []

func _build_touch(ui: CanvasLayer) -> void:
	if not DisplayServer.is_touchscreen_available():
		return
	pad = Node2D.new()
	ui.add_child(pad)
	var defs := [
		["mv_left", Vector2(24, 720), "l", false], ["mv_right", Vector2(184, 720), "r", false],
		["mv_up", Vector2(1260, 600), "u", true], ["mv_down", Vector2(1260, 760), "d", true],
		["use", Vector2(1440, 700), "e", false],
	]
	for d in defs:
		var b := TouchScreenButton.new()
		b.texture_normal = _pad_tex(d[2])
		b.action = d[0]
		b.position = d[1]
		b.passby_press = true
		if d[2] == "e":
			var l := Label.new()
			l.text = "E"
			l.position = Vector2(50, 36)
			l.add_theme_font_size_override("font_size", 52)
			l.add_theme_color_override("font_color", INK)
			b.add_child(l)
		pad.add_child(b)
		if d[3]:
			pad_vert.append(b)

func _pad_tex(kind: String) -> ImageTexture:
	var n := 130
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n / 2.0, n / 2.0)
	for j in n:
		for i in n:
			var p := Vector2(i, j) - c
			var d := p.length()
			var col := Color(0, 0, 0, 0)
			if d < 62.0:
				col = Color(1.0, 0.95, 0.82, 0.5)
				if d > 56.0:
					col = Color(0.82, 0.62, 0.3, 0.75)
				var q := p
				match kind:
					"l": q = Vector2(-p.x, p.y)
					"u": q = Vector2(-p.y, p.x)
					"d": q = Vector2(p.y, p.x)
				# arrow pointing right: x in [-14, 20], half height shrinks to the tip
				if kind != "e" and q.x > -16.0 and q.x < 22.0 and absf(q.y) < (22.0 - q.x) * 0.8:
					col = Color(0.42, 0.26, 0.1, 0.9)
			img.set_pixel(i, j, col)
	return ImageTexture.create_from_image(img)
