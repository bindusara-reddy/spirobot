extends RefCounted
# Drive ordinary movement and pointer inputs at the physics rate.
var elapsed=0.
var previous=-1
var time=0.
var tilting := false

func tilt_button(g, pressed: bool):
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	event.position = g.cursor
	g._input(event)
	tilting = pressed

func drag_pot(g, pixels: float):
	var event = InputEventMouseMotion.new()
	event.relative = Vector2(0, pixels)
	g._input(event)

func sample(g,dt):
	elapsed+=dt
	if previous!=g.stage:
		print("Replay stage ",g.stage," at ",elapsed," policy steps ",g.policy_calls," spills ",g.spills)
		previous=g.stage
		time=0.
	time+=dt
	var move=Vector2.ZERO
	var down=false
	var pos=g.item().position+Vector3.UP*.09
	var r=g.room
	match g.stage:
		0:
			down = time > .6 and time < 2.45
			if down and time > .76 and g.actor.position.x < -.97:
				move.x = .55
			var t = smoothstep(.77, 1.82, time)
			pos=Vector3(-1.477,1.09,.34).lerp(r.pad+Vector3.UP*.174,t)+Vector3.UP*.31*sin(t*PI)
		1:
			if g.actor.position.x < .16: move.x = .9
			if g.actor.position.z > 1.04: move.y = -.31
			down=time>1.23
			pos=Vector3(.619,1.50-.34*smoothstep(1.32,1.78,time),.472)
		2: pos=r.pot.position+Vector3.UP*.19
		3:
			down=time>.38
			pos=Vector3(.23,1.123,.395).lerp(g.goal()+Vector3.UP*.1,smoothstep(.52,1.32,time))
			if time > 1.68 and not tilting:
				tilt_button(g, true)
			if tilting:
				drag_pot(g, -dt * 400 if g.fill >= g.FULL_MUG else dt * 320)
		4:
			if tilting:
				tilt_button(g, false)
			down=time>.6 and time<3.69
			var t=smoothstep(.75,3.19,time)
			if time>1. and g.actor.position.x<1.19:move.x=.69
			if time>1. and g.actor.position.z<1.68:move.y=.39
			pos=(r.pad+Vector3.UP*.115).lerp(r.tray+Vector3.UP*.216,t)
			if t>.94:pos=r.tray
	g.cursor=g.cam.unproject_position(pos)
	if elapsed>18 or g.lost:
		print("Replay failed ",g.stage," ",g.warning," ",g.actor.position," ",g.holding," ",pos)
		g.get_tree().quit(1)
	return [move,down]
