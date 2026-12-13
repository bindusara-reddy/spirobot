extends Node3D
const F = preload("res://robot/forms.gd")
const NAVY="233253"
const PINE="166353"
const PAPER="ffedc1"
const RED="d73c37"
const WOOD="974a2b"
const GOLD="ffb22b"
var customer
var cat
var pieces = {}
var clipboard
var lamp
var visitor
var scene_id
var empty

func b(x,y,z,w,h,d,c):
	return F.make(self,Vector3(x,y,z),Vector3(w,h,d),c)
func o(x,y,z,w,h,d,c):
	return F.oval(self,Vector3(x,y,z),Vector3(w,h,d),c)
func title(s,x,y,z,size,c):
	var t = Label3D.new()
	t.text=s
	t.pixel_size=size/60.
	t.font_size=60
	t.modulate=Color(c)
	t.outline_size=4
	t.outline_modulate=Color("331e32")
	t.position=Vector3(x,y,z)
	add_child(t)
	return t
func node(x,y,z):
	var p = Node3D.new()
	add_child(p)
	p.position=Vector3(x,y,z)
	return p
func prop(id,x,y,z):
	var p = node(x,y,z)
	pieces[id]=p
	return p

func build(id):
	scene_id=id
	var wall = ["","e6b267","80bfc1","95bcd8","c397a1"][id]
	var accent = ["",PINE,"9b3238","395696","634669"][id]
	b(0,1.7,-1.9,10,5,.12,wall)
	for j in 27:
		b(-4+j*.31,1.95,-1.81,.051,3.8,.02,"f6d29e" if id%2 else "bfdee2")
	b(0,.51,-1.73,9,1.03,.12,accent)
	b(0,1.04,-1.68,9,.095,.18,PAPER)
	for side in [-1,1]:
		b(side*3.22,1.75,.2,.14,4.4,6.1,wall)
		b(side*3.17,.5,.2,.12,1,6.1,accent)
		b(side*3.13,1,.2,.16,.065,6.1,PAPER)
	for j in 18:
		b(0,-.063,-2+j*.34,11,.12,.338,["b97646","d8985e","bf8053"][j%3] if id%2 else ("96a1b7" if j%2 else "c7cfe1"))
	b(0,.009,1.69,4.94,.02,.88,accent)
	b(0,.022,1.69,4.82,.01,.77,GOLD)
	b(0,.033,1.69,4.76,.01,.723,accent)
	for i in 14:
		b(-2.18+i*.335,.04,1.69,.116,.01,.116,"f9cb84").rotation.y=PI/4
	var ground=StaticBody3D.new()
	add_child(ground)
	F.collider(ground,Vector3(0,-.04,0),Vector3(8,.08,7))
	# A visit through a recessed doorway, framed by two fluted jambs.
	var x=1.48
	b(x,1.33,-1.48,1.56,2.67,.22,WOOD)
	b(x,1.32,-1.343,1.38,2.5,.065,"77bde9" if id==1 else "433150")
	for s in [-1,1]:
		b(x+.76*s,1.35,-1.31,.13,2.7,.19,PAPER)
	b(x,2.68,-1.33,1.74,.18,.34,PAPER)
	if id==1:
		for j in 6:
			o(1+j*.21,1.04,-1.27,.48,1+.29*sin(j*2),.17,"79a353")
	# Walnut countertop with bevel strips, brass tacks and recessed paneling.
	b(0,.82,.17,5,.142,.64,WOOD)
	b(0,.899,.17,5.03,.049,.665,"efb772")
	b(0,.807,.491,5,.023,.026,GOLD)
	for j in 5:
		var px=-1.97+j*.986
		b(px,.38,.18,.946,.76,.55,accent)
		b(px,.373,.469,.82,.56,.039,"58344a" if id%2 else NAVY)
		b(px,.373,.492,.76,.506,.027,accent)
		o(px,.634,.53,.07,.064,.058,GOLD)
	customer=node(1.52,0,-.76)
	var uniform=["","3862ae","9b3238","582f66","414359"][id]
	F.turned(customer,Vector3(0,1.32,0),[[.35,-.61],[.41,-.22],[.397,.046],[.3,.19],[.14,.24]],uniform,.72)
	visitor=Node3D.new()
	customer.add_child(visitor)
	visitor.position.y=1.77
	var skin=["","ae5d37","f7b17b","e99353","ffc398"][id]
	F.oval(visitor,Vector3.ZERO,Vector3(.57,.659,.535),skin)
	for side in [-1,1]:
		F.oval(visitor,Vector3(side*.272,-.022,0),Vector3(.107,.144,.093),skin)
		F.oval(visitor,Vector3(side*.106,.052,.22),Vector3(.178,.162,.098),PAPER)
		F.oval(visitor,Vector3(side*.095,.038,.273),Vector3(.057,.088,.031),NAVY)
		F.make(visitor,Vector3(side*.107,.141,.23),Vector3(.201,.034,.043),"472934").rotation.z=side*(.31 if id==4 else -.17)
		F.oval(customer,Vector3(side*.32,1.22,.194),Vector3(.185,.33,.204),skin)
		F.make(customer,Vector3(side*.113,1.403,.243),Vector3(.152,.21,.077),PAPER).rotation.z=-side*.52
	F.oval(visitor,Vector3(0,-.049,.274),Vector3(.123,.128,.111),skin)
	F.oval(visitor,Vector3(0,-.173,.219),Vector3(.123,.03,.054),"632b38")
	F.oval(visitor,Vector3(0,.201,-.019),Vector3(.635,.273,.528),"453146")
	if id<=2:
		F.oval(visitor,Vector3(0,.255,0),Vector3(.674,.322,.594),uniform)
		F.oval(visitor,Vector3(0,.199,.289),Vector3(.596,.04,.379),uniform)
		F.oval(visitor,Vector3(0,.286,.286),Vector3(.12,.114,.03),GOLD)
	else:
		F.make(customer,Vector3(0,1.243,.294),Vector3(.093,.368,.042),RED)
		for s in [-1,1]:
			F.make(visitor,Vector3(.114*s,.034,.28),Vector3(.114,.094,0),NAVY,"ring")
			F.oval(visitor,Vector3(.082*s,-.121,.256),Vector3(.21,.066,.079),"503241").rotation.z=-s*.31
	match id:
		1: porch()
		2: market()
		3: office()
		4: inspection()
	cat=node(1,.09,1.95)
	F.oval(cat,Vector3(0,.098,0),Vector3(.53,.292,.236),"ee8336")
	F.oval(cat,Vector3(-.23,.22,0),Vector3(.31,.284,.264),"ff9735")
	for side in [-1,1]:
		F.make(cat,Vector3(-.23+.097*side,.351,0),Vector3(.006,.124,.112),"f57426","tube")
		F.oval(cat,Vector3(-.23+.066*side,.23,.123),Vector3(.039,.062,.027),NAVY)
		F.oval(cat,Vector3(.17*side,-.018,0),Vector3(.12,.103,.177),PAPER)
	F.oval(cat,Vector3(.283,.236,0),Vector3(.083,.4,.094),"b9592b").rotation.z=-.58

func porch():
	b(-1.31,1.42,-1.234,1.86,2.83,.192,PINE)
	for s in [-1,1]:
		b(-1.31+s*.409,1.49,-1.115,.731,2.31,.09,"257665")
	title("14   ALDER TERRACE",-1.3,2.12,-1.033,.138,PAPER)
	b(-1.31,1.78,-1.071,.84,.166,.072,GOLD)
	b(-1.31,1.78,-1.017,.681,.063,.052,NAVY)
	b(-1.36,1.116,.22,.293,.39,.137,WOOD)
	var lock=prop("lock",-1.36,1.15,.31)
	F.oval(lock,Vector3.ZERO,Vector3(.24,.24,.1),GOLD)
	F.make(lock,Vector3(0,0,.064),Vector3(.053,.19,.045),NAVY)
	var pack=prop("parcel",1.08,1.128,.27)
	F.make(pack,Vector3.ZERO,Vector3(.609,.399,.384),"d88a40")
	F.make(pack,Vector3.ZERO,Vector3(.116,.406,.392),"ffce81")
	F.make(pack,Vector3(.111,.04,.199),Vector3(.232,.151,.006),PAPER)
	for i in 7:
		F.make(pack,Vector3(.045+.022*i,.039,.205),Vector3(.008+.006*(i%2),.083,.006),NAVY)
	clipboard=prop("slip",-.22,1.146,.28)
	F.make(clipboard,Vector3.ZERO,Vector3(.61,.424,.044),WOOD)
	F.make(clipboard,Vector3(0,0,.026),Vector3(.558,.37,.016),PAPER)
	F.make(clipboard,Vector3(0,.18,.041),Vector3(.213,.065,.025),NAVY)
	F.make(clipboard,Vector3(0,-.092,.039),Vector3(.43,.013,.011),NAVY)
	b(-1.894,.931,.3,.67,.024,.4,GOLD)

func market():
	b(-.99,1.454,-1.167,3.229,1.929,.286,PINE)
	title("FRESH   &   LOCAL",-.99,2.228,-.921,.237,PAPER)
	for row in 3:
		b(-.99,.957+row*.369,-.835,3.19,.069,.473,WOOD)
		for j in 10:
			o(-2.41+j*.312,1.129+row*.369,-.802,.272,.252,.267,[RED,GOLD,"82b434"][(j+row*3)%3])
	var fruit=prop("orange",-1.71,1.073,.28)
	F.oval(fruit,Vector3.ZERO,Vector3.ONE*.29,"ff760a")
	F.oval(fruit,Vector3(.058,.141,0),Vector3(.157,.032,.072),PINE).rotation.z=.429
	var milk=prop("milk",-1.043,1.14,.28)
	F.make(milk,Vector3.ZERO,Vector3(.209,.435,.206),PAPER)
	F.make(milk,Vector3.ZERO,Vector3(.214,.213,.21),"4a98cd")
	F.make(milk,Vector3(0,.241,0),Vector3(.15,.15,.2),"66a7dc").rotation.z=PI/4
	var eggs=prop("eggs",-.391,1.002,.28)
	F.make(eggs,Vector3.ZERO,Vector3(.54,.15,.254),"c1c193")
	for i in 3:
		F.oval(eggs,Vector3(-.172+i*.172,.079,0),Vector3(.148,.187,.151),PAPER)
	b(.419,.983,.28,.569,.112,.398,NAVY)
	lamp=b(.419,1.049,.28,.461,.035,.28,RED)
	b(1.56,.962,.272,1.002,.077,.376,RED)
	for j in 12:
		b(1.081+j*.087,1.05,.492,.037,.22,.025,RED)
	b(1.555,1.16,.487,1.022,.042,.043,RED)

func office():
	b(-.97,1.577,-1.113,2.918,1.683,.105,NAVY)
	for j in 14:
		b(-.97,.87+j*.109,-1.01,2.861,.07,.102,"b6d3ee")
	title("EMPLOYEE  OF  THE  MONTH",-.97,2.3,-.841,.136,NAVY)
	for j in 3:
		b(-1.29,.94+j*.036,.32,.714,.03,.341,PAPER).rotation.y=j*.062
	var staple=prop("stapler",-1.29,1.273,.31)
	F.make(staple,Vector3.ZERO,Vector3(.475,.095,.154),RED)
	F.make(staple,Vector3(-.156,-.077,0),Vector3(.078,.119,.132),NAVY)
	b(.21,1.37,.159,.457,.887,.227,"d6e5ef")
	o(.21,1.996,.174,.49,.665,.492,"419ed0")
	b(.21,1.447,.384,.149,.105,.226,"195eaa")
	var glass=prop("cup",-.57,1.082,.28)
	F.make(glass,Vector3.ZERO,Vector3(.201,.301,.154),PAPER,"tube")
	F.make(glass,Vector3.ZERO,Vector3(.197,.089,.197),"549ec2","tube")
	b(1.56,.957,.302,.748,.061,.352,NAVY)
	lamp=b(.21,1.254,.414,.031,.334,.031,"55caff")
	lamp.hide()

func inspection():
	b(-1.6,1.313,-1.201,1.523,2.623,.631,WOOD)
	for s in [-1,1]:
		b(-1.61+.34*s,1.304,-.853,.646,2.397,.094,"b3623c")
		o(-1.61+.082*s,1.42,-.782,.097,.091,.092,GOLD)
	b(-1.609,1.139,.166,.712,.443,.255,NAVY)
	b(-1.609,1.139,.306,.608,.389,.023,"25172d")
	for i in 2:
		var p=prop("spool%d"%i,-.86+.475*i,1.118,.262)
		F.make(p,Vector3.ZERO,Vector3(.183,.218,.183),RED,"tube")
		for s in [-1,1]:
			F.make(p,Vector3.UP*.118*s,Vector3(.298,.05,.298),"91adbc","tube")
	var tea=prop("tea",.31,1.064,.28)
	F.oval(tea,Vector3.ZERO,Vector3(.41,.301,.309),"5da487")
	F.make(tea,Vector3(.218,.063,0),Vector3(.072,.291,.14),PINE,"tube").rotation.z=-.96
	F.oval(tea,Vector3.UP*.15,Vector3(.161,.082,.161),GOLD)
	F.make(self,Vector3(1.139,1.006,.299),Vector3(.24,.154,.168),PAPER,"tube")
	var hand=prop("hand",1.79,1.297,.285)
	F.oval(hand,Vector3.ZERO,Vector3(.211,.252,.23),"ffbe85")
	F.make(hand,Vector3(0,-.051,-.429),Vector3(.167,.198,.814),NAVY)
