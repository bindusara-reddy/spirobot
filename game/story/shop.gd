extends Node3D
const F=preload("res://robot/forms.gd")
const JAM="a22d44"
const DARK="26374a"
const MINT="64b29e"
const PINE="185548"
const CREAM="ffedc1"
const WOOD="b97646"
var bins=[]
var cart
var wall
var props=[]
var room
var shoppers=[]
var rollers=[]
var rotor=0.
var rng=RandomNumberGenerator.new()

func block(p,s,c,pivot=self):
	return F.make(pivot,p,s,c)
func bin(p,size):
	F.collider(wall,p,size)
	bins.append(Rect2(p.x-size.x/2,p.z-size.z/2,size.x,size.z))
func fixture(p,size,c):
	block(p,size,c)
	bin(p,size)
func loose(p,fruit):
	var ball=RigidBody3D.new()
	add_child(ball)
	ball.position=p
	ball.mass=.17
	ball.physics_material_override=PhysicsMaterial.new()
	ball.physics_material_override.bounce=.38
	ball.angular_damp=1.87
	ball.collision_layer=16
	ball.collision_mask=1+8+16
	var col=CollisionShape3D.new()
	col.shape=SphereShape3D.new()
	col.shape.radius=.119
	ball.add_child(col)
	F.oval(ball,Vector3.ZERO,Vector3.ONE*.237,fruit)
	F.oval(ball,Vector3(.048,.114,0),Vector3(.119,.02,.048),PINE)
	props.append(ball)
func add_cart():
	cart=RigidBody3D.new()
	add_child(cart)
	cart.mass=2.1
	cart.position=Vector3(.15,.55,1.56)
	cart.rotation.y=.51
	cart.angular_damp=3
	cart.linear_damp=1.5
	cart.collision_layer=16
	cart.collision_mask=1+8+16
	cart.axis_lock_angular_x=true
	cart.axis_lock_angular_z=true
	F.collider(cart,Vector3(0,-.091,0),Vector3(.69,.92,.93))
	block(Vector3(0,-.24,0),Vector3(.69,.063,.94),DARK,cart)
	for s in [-1,1]:
		for k in [-1,1]:
			var wheel=F.make(cart,Vector3(.281*s,-.444,k*.39),Vector3(.204,.078,.204),DARK,"tube")
			wheel.rotation.z=PI/2
			block(Vector3(.28*s,-.291,k*.39),Vector3(.046,.277,.046),"bbc6ca",cart)
		for h in 4:
			block(Vector3(.341*s,h*.12-.135,0),Vector3(.037,.032,.96),MINT,cart)
			block(Vector3(0,h*.12-.135,.46*s),Vector3(.683,.034,.038),MINT,cart)
		for j in 9:
			block(Vector3(.337*s,.003,j*.111-.445),Vector3(.025,.45,.021),MINT,cart)
		for j in 6:
			block(Vector3(j*.118-.296,.003,.465*s),Vector3(.021,.45,.021),MINT,cart)
		block(Vector3(.324*s,.204,.507),Vector3(.029,.43,.03),DARK,cart).rotation.x=.36
	block(Vector3(0,.407,.586),Vector3(.79,.076,.09),JAM,cart)
	F.oval(cart,Vector3(.09,-.02,-.16),Vector3(.417,.436,.483),"61a94a")
	block(Vector3(-.175,0,.192),Vector3(.208,.5,.221),CREAM,cart).rotation.z=.16
func shelf(x):
	fixture(Vector3(x,1.15,-2.74),Vector3(2.17,2.31,.29),PINE)
	for row in 4:
		block(Vector3(x,.41+row*.482,-2.43),Vector3(2.235,.097,.62),CREAM)
		block(Vector3(x,.418+row*.482,-2.099),Vector3(2.235,.061,.03),JAM)
		for j in 9:
			if rng.randf()<.135:continue
			var h=.31+rng.randf_range(-.082,.089)
			var p=Vector3(x-.924+j*.229,.466+row*.482+h/2,-2.306+rng.randf_range(-.09,.066))
			var c=[MINT,"ed963c","f4c143",JAM,"447ab6"][posmod(row+floori(j/3)+roundi(x),5)]
			if row%2:
				F.make(self,p,Vector3(.182,h,.182),c,"tube")
				F.make(self,p,Vector3(.189,h*.46,.19),CREAM,"tube")
				F.make(self,p+Vector3.UP*h/2,Vector3(.187,.039,.187),DARK,"tube")
			else:
				block(p,Vector3(.194,h,.192),c)
				F.oval(self,p+Vector3(0,.044,.096),Vector3(.134,.116,.013),CREAM)
				block(p+Vector3(0,-.071,.097),Vector3(.124,.022,.01),DARK)
func crate(x,z,color):
	fixture(Vector3(x,.43,z),Vector3(1.163,.86,1.03),WOOD)
	for side in [-1,1]:
		for k in 4:
			block(Vector3(x,.245*k+.14,z+.52*side),Vector3(1.21,.21,.048),"d89758")
			block(Vector3(x+.581*side,.245*k+.14,z),Vector3(.045,.21,1.071),"bf8053")
		for s in [-1,1]:
			block(Vector3(x+.577*s,.488,z+.536*side),Vector3(.071,.969,.072),WOOD)
	for j in 24:
		var p=Vector3(x+(j%6-2.5)*.179,.952+rng.randf_range(.0,.042),z+(floori(j/6.)-1.5)*.208)
		p+=Vector3(rng.randf_range(-.034,.034),.085 if j%6 in [2,3] else .0,rng.randf_range(-.038,.038))
		F.oval(self,p,Vector3(.181,.182,.188)*rng.randf_range(.92,1.13),color)
		F.oval(self,p+Vector3(.03,.096,0),Vector3(.084,.017,.041),PINE).rotation.z=.47
	block(Vector3(x,.677,z+.554),Vector3(.551,.314,.046),DARK)
	room.title("2 for 1",x,.68,z+.581,.119,CREAM)
func build(r):
	room=r
	rng.seed=758
	wall=StaticBody3D.new()
	add_child(wall)
	block(Vector3(0,1.623,-3.037),Vector3(12,5,.1),"c9debe")
	block(Vector3(0,2.59,-2.948),Vector3(12,.539,.063),PINE)
	block(Vector3(0,3.94,.2),Vector3(14,.12,13),CREAM)
	room.title("F R E S H     •     P A N T R Y",-.499,2.6,-2.87,.26,CREAM)
	for i in 13:
		for j in 12:
			block(Vector3((i-6)*.793,-.04,-3.01+j*.792),Vector3(.787,.08,.787),"d2e6ce" if (i+j)%2 else "e4e0c7")
	for i in 4: shelf(-3.471+i*2.331)
	for side in [-1,1]:
		block(Vector3(4.57*side,1.72,1.),Vector3(.21,4.42,10),"f2c25d")
		block(Vector3(4.43*side,1.251,1.),Vector3(.111,2.51,10),MINT)
		for j in 4:
			block(Vector3(1.731*side,3.801,-2+j*2),Vector3(1.477,.12,.52),"ffffe4")
			block(Vector3(4.34*side,1.367,-2+j*2),Vector3(.147,1.986,1.773),DARK)
			block(Vector3(4.239*side,1.367,-2+j*2),Vector3(.054,1.876,1.645),"acd7da")
			for k in 5:
				block(Vector3(4.15*side,.55+k*.394,-2+j*2),Vector3(.32,.051,1.66),CREAM)
	crate(-2.55,-.93,"e3ad2b")
	crate(-3.74,-.93,"cc4939")
	crate(-3.74,.17,"91b843")
	fixture(Vector3(-3.48,.468,2.31),Vector3(1.071,.936,1.668),MINT)
	for j in 5:
		for k in 2:
			var p=Vector3(-3.8+.331*k,1.16,1.71+.285*j)
			block(p,Vector3(.252,.473,.234),CREAM)
			block(p,Vector3(.262,.238,.242),"4d8389")
			block(p+Vector3.UP*.253,Vector3(.181,.181,.219),CREAM).rotation.z=.785
	room.title("DAIRY",-3.5,.649,3.161,.143,PINE)
	fixture(Vector3(2.382,.414,-.544),Vector3(3.3,.852,.98),JAM)
	block(Vector3(2.392,.864,-.527),Vector3(3.428,.116,1.053),CREAM)
	block(Vector3(1.716,.936,-.584),Vector3(1.844,.079,.815),DARK)
	for j in 10:
		rollers.append(block(Vector3(.862+j*.184,.977,-.587),Vector3(.013,.013,.72),"506375"))
	room.title("EXPRESS   03",2.204,.565,-.024,.174,CREAM)
	block(Vector3(3.511,1.69,-1),Vector3(.061,1.61,.052),DARK)
	block(Vector3(3.51,2.461,-1),Vector3(.694,.585,.108),JAM)
	room.title("03",3.51,2.473,-.924,.378,CREAM)
	r.customer.position=Vector3(2.69,0,-1.42)
	var stand=Vector3(.05,.453,3.53)
	fixture(stand,Vector3(1.76,.919,.91),WOOD)
	block(stand+Vector3.UP*.459,Vector3(1.83,.085,.953),CREAM)
	for j in 3:
		block(stand+Vector3(j*.42-.43,.561,-.196),Vector3(.412,.152,.246),"dabe88")
	room.title("FREE RANGE",.05,.691,4.001,.145,CREAM)
	r.pieces.orange.position=Vector3(-2.21,1.166,-.695)
	r.pieces.milk.position=Vector3(-3.071,1.17,2.306)
	r.pieces.eggs.position=Vector3(.14,1.032,3.774)
	for p in [Vector3(-.867,.239,.392),Vector3(-1.69,.264,1.947),Vector3(.718,.2,2.81),Vector3(2.451,.32,1.97),Vector3(-.684,.3,2.16)]:
		loose(p,["fb932b","d9382b","72a14b"][rng.randi_range(0,2)])
	add_cart()

func update(g,dt):
	var p=g.actor.position
	for zone in bins:
		var area=zone.grow(.297)
		var q=Vector2(p.x,p.z)
		if area.has_point(q):
			var d=q-area.get_center()
			if abs(d.x)/area.size.x>abs(d.y)/area.size.y:
				p.x=area.end.x if d.x>0 else area.position.x
			else:
				p.z=area.end.y if d.y>0 else area.position.y
	g.actor.position=p
	for part in props+[cart]:
		if part.freeze: continue
		var v=part.position-p
		v.y=0
		if v.length()<(.72 if part==cart else .39):
			part.apply_central_force((v.normalized()+g.actor.velocity*.5)*(18 if part==cart else 2))
			if part==cart and g.actor.velocity.length()>.94 and g.alarm==0:
				g.noise()
				g.notice("The cart has a squeaky wheel!")
	for bar in rollers:
		bar.position.x=.862+fposmod(bar.position.x-.862+dt*.24,1.84)
