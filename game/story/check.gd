extends RefCounted

var g
var c
func step(pixel, down=true, dt=.016):
	g.cursor=pixel
	c.play(dt,down,false)

func aim(pos,down=true,dt=.016):
	step(g.cam.unproject_position(pos),down,dt)

func reach(pos):
	g.actor.position.x=clampf(pos.x-.36,-3.8,3.8)
	if g.chapter==2: g.actor.position.z=pos.z+.75
	var to_p := Vector2(pos.x - g.actor.position.x, pos.z - g.actor.position.z)
	if to_p.length() > 0.05:
		g.actor.rotation.y = atan2(to_p.x, to_p.y)

func grab():
	var p=c.focus()
	reach(p)
	aim(p,false)
	aim(p)
	assert(g.holding)

func carry(p,n=80):
	var start=c.focus()
	if g.chapter==2: p.y=1.199
	for i in n:
		var goal=start.lerp(p,float(i+1)/n)
		reach(goal)
		aim(goal,true,.023)
	aim(p,true,.45)

func deliver():
	carry(c.drop_zone())
	aim(c.focus(),false)

func run(game):
	g=game
	g.actor.active_arm=1
	c=g.chores
	assert(g.chapter>0)
	match g.chapter:
		1:
			grab()
			var center=g.cursor
			for i in 16:
				step(center+Vector2.RIGHT.rotated(.2*i)*25)
			assert(c.index==1)
			grab()
			deliver()
			assert(c.index==2)
			grab()
			center=g.cursor
			for i in 55:
				step(center+Vector2(34*sin(i*.47),8*cos(i)))
			assert(c.index==3)
			grab()
			deliver()
		2:
			for i in 3:
				assert(c.index==i)
				grab()
				carry(c.drop_zone(),175 if i==2 else 90)
				assert(c.scanned)
				deliver()
		3:
			grab()
			var center=g.cursor
			for i in 3:
				step(center+Vector2.DOWN*51)
				step(center)
			assert(c.index==1)
			grab()
			carry(c.drop_zone())
			aim(c.drop_zone(),true,1.62)
			assert(c.index==2)
			grab()
			deliver()
			assert(c.index==3)
			grab()
			center=g.cursor
			for i in 4:
				step(center+Vector2.RIGHT*(120 if i%2==0 else 0))
		4:
			for i in 2:
				grab()
				deliver()
				assert(c.index==i+1)
			grab()
			carry(c.drop_zone())
			aim(c.drop_zone(),true,1.63)
			assert(c.index==3)
			grab()
			var center=g.cursor
			for i in 151:
				if g.stage==5: break
				step(center+Vector2.UP*sin((i+2)*.016*4.8)*24.66)
	assert(g.stage==5 and not g.lost)
	print("PASS: ",c.CHAPTERS[g.chapter]," peak ",g.peak)
	g.get_tree().quit()
