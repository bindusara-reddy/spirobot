extends Node2D

const ART=preload("res://art/cover.png")
const HEAD=preload("res://art/Bangers-Regular.ttf")
const TYPE=preload("res://art/BarlowCondensed-SemiBold.ttf")
const PAPER=Color("ffe8ba")
const NAVY=Color("0a1b32")
const MENU=["Play","Chapters","Controls","Quit"]
const LIST=preload("res://story/chores.gd").CHAPTERS
const KEYS=["W A S D     Walk       Shift     Slow down","Hold left click or E     Grab and drag","Q or right click     Switch hands","R / F or wheel     Raise or lower","Space     Tuck arms       Tab     Redress","T     Drag feet with left and right click","Esc     Chapters       M     Sound","Backspace     Retry       Enter     Next"]
var page=0
var index=0
var starting=false
var sound=preload("res://story/foley.gd").new()

func _ready():
	add_child(sound)
	sound.muted=get_tree().get_meta("quiet",false)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level=") or arg in ["--photo","--replay","--test-kitchen","--check-story"]:
			start(0)
			return
		if arg=="--cover-photo":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../cover_view.png"))
			get_tree().quit()

func start(level):
	starting=true
	get_tree().set_meta("chapter",level)
	get_tree().call_deferred("change_scene_to_file","res://kitchen/morning.tscn")

func show_page(n):
	page=n
	index=0
	queue_redraw()

func menu_items():
	return ["Play","Chapters","Controls"] if OS.has_feature("web") else MENU

func choose():
	if page==2 or (page==1 and index==5):show_page(0)
	elif page==1:start(index)
	elif index==0:start(0)
	elif index==3 and not OS.has_feature("web"):get_tree().quit()
	else:show_page(index)

func row(i):
	return Rect2(44,436+i*61,244,59) if page==0 else Rect2(55,147+i*79 if page==1 else 597,361,65)

func _input(e):
	if starting:return
	var count=[menu_items().size(),6,1][page]
	var old=index
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		for i in count:
			if row(i).has_point(e.position):
				index=i
				if e is InputEventMouseButton and e.pressed and e.button_index==1:choose()
				break
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_UP,KEY_W:index=posmod(index-1,count)
			KEY_DOWN,KEY_S:index=posmod(index+1,count)
			KEY_ENTER,KEY_SPACE:choose()
			KEY_ESCAPE:show_page(0)
	if index!=old:
		sound.play_note(348,513,.075)
		queue_redraw()

func label(x,y,s,size,font=HEAD,c=PAPER):
	draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func _draw():
	draw_texture_rect(ART,Rect2(0,0,1152,720),false)
	if page:
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(624,0),Vector2(440,720),Vector2(0,720)]),NAVY)
		label(56,97,MENU[page],68)
	if page==2:
		for j in KEYS.size():label(56,166+j*53,KEYS[j],25,TYPE)
	var items=menu_items() if page==0 else (LIST+["Back"] if page==1 else ["Back"])
	for i in items.size():
		var r=row(i)
		var base=r.position
		if i==index:
			var w=218 if not page else 369
			draw_colored_polygon(PackedVector2Array([base+Vector2(-14,7),base+Vector2(w,0),base+Vector2(w-20,54),base+Vector2(-21,57)]),Color("da4220"))
		label(base.x+10,base.y+44,items[i],36 if page else 41)
