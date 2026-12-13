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
var elbow
var visitor
var scene_id
var shop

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
	var ground=StaticBody3D.new()
	add_child(ground)
	F.collider(ground,Vector3(0,-.06,1.5),Vector3(12,.12,11))
	if id!=2:
		backdrop(id,wall,accent)
	customer=node(1.52,0,-.76)
	var uniform=["","3862ae","9b3238","582f66","414359"][id]
	F.turned(customer,Vector3(0,1.32,0),[[.35,-.61],[.41,-.22],[.397,.046],[.3,.19],[.14,.24]],uniform,.72)
	visitor=Node3D.new()
	customer.add_child(visitor)
	visitor.position.y=1.77
	var skin=["","ae5d37","f7b17b","e99353","ffc398"][id]
	F.oval(visitor,Vector3.ZERO,Vector3(.57,.659,.535),skin)
	for side in [-1,1]:
		F.make(customer,Vector3(.168*side,.449,0),Vector3(.226,.852,.174),NAVY,"tube")
		F.oval(customer,Vector3(.168*side,.087,.073),Vector3(.246,.176,.4),"35283c")
		F.oval(customer,Vector3(.397*side,1.287,.05),Vector3(.195,.412,.208),uniform).rotation.z=.216*side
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
	cat.visible=id in [1,4]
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
	var fruit=prop("orange",-1.71,1.073,.28)
	F.oval(fruit,Vector3.ZERO,Vector3(.282,.269,.288),"ff760a")
	F.make(fruit,Vector3(0,.129,0),Vector3(.026,.046,.028),WOOD,"tube")
	var sticker = F.oval(fruit,Vector3(-.052,.026,.13),Vector3(.071,.046,.018),PAPER)
	sticker.rotation.z = -.27
	F.oval(fruit,Vector3(.058,.141,0),Vector3(.157,.032,.072),PINE).rotation.z=.429
	var milk=prop("milk",-1.043,1.14,.28)
	F.make(milk,Vector3.ZERO,Vector3(.209,.435,.206),PAPER)
	F.make(milk,Vector3.ZERO,Vector3(.214,.213,.21),"4a98cd")
	F.make(milk,Vector3(0,.215,0),Vector3(.142,.142,.206),"66a7dc").rotation.z=PI/4
	F.make(milk,Vector3(0,.322,0),Vector3(.076,.027,.205),"e4f3ef")
	F.oval(milk,Vector3(0,-.01,.11),Vector3(.11,.093,.01),PAPER)
	for i in 3:
		F.make(milk,Vector3(0,-.128-i*.022,.108),Vector3(.127-i*.021,.008,.006),NAVY)
	var eggs=prop("eggs",-.391,1.002,.28)
	F.make(eggs,Vector3.ZERO,Vector3(.54,.15,.254),"c1c193")
	for i in 3:
		F.oval(eggs,Vector3(-.172+i*.172,.079,0),Vector3(.148,.187,.151),PAPER)
	b(1.369,1.015,-.514,.572,.082,.59,NAVY)
	lamp=b(1.369,1.066,-.514,.472,.027,.42,RED)
	b(2.816,.962,-.436,1.002,.077,.376,RED)
	for j in 12:
		b(2.337+j*.087,1.05,-.216,.037,.22,.025,RED)
	b(2.811,1.16,-.221,1.022,.042,.043,RED)
	shop=preload("res://story/shop.gd").new()
	add_child(shop)
	shop.build(self)

func office():
	b(-.97,1.577,-1.113,2.918,1.683,.105,NAVY)
	for j in 14:
		b(-.97,.87+j*.109,-1.01,2.861,.07,.102,"b6d3ee")
	title("VANE   &   SONS",1.72,2.225,-1.54,.12,NAVY)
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
	elbow=b(1.82,1.25,-.197,.167,.198,1,NAVY)
	F.make(hand,Vector3(0,0,-.127),Vector3(.188,.212,.103),PAPER)

func table(x,z,width,depth,height,col):
	b(x,height-.051,z,width,.102,depth,col)
	for s in [-1,1]:
		for k in [-1,1]:
			b(x+(width/2-.1)*s,height/2-.05,z+(depth/2-.09)*k,.107,height-.1,.116,WOOD).rotation.z=s*.058

func backdrop(id,wall,accent):
	b(0,-.116,2,14,.174,13,"683b34")
	for i in 30:
		b(0,-.042,-2.68+i*.325,13,.081,.323,["b97646","d8985e","bf8053"][i%3] if id!=3 else "9fadc1")
	for s in [-1,1]:
		b(3.97*s,1.95,2,.125,4.5,10,wall)
		b(3.86*s,.526,2,.113,1.074,10,accent)
		b(3.782*s,1.064,2,.125,.09,10,PAPER)
	if id==1:
		# Porch with open garden on the right, parcel bench and a narrow hall table.
		b(-1.931,1.79,-1.566,4.15,3.62,.164,wall)
		for i in 13:
			b(-1.976,.259*i,-1.45,4.11,.041,.046,"f6cf91")
		b(1.99,1.81,-3.,4.192,4.52,.08,"80c4de")
		for i in 11:
			o(.27+i*.35,.616,-2.49,.881,1.496+.752*sin(i),.75,"5a9841" if i%2 else "78b95f")
		for i in 12:
			b(.253+i*.31,.511,-1.751,.193,1.099,.142,PAPER)
		b(2,.83,-1.69,3.72,.137,.116,PAPER)
		for x in [.098,3.544]:
			b(x,1.679,-1.341,.207,3.453,.244,PAPER)
			b(x,1.688,-1.134,.118,3.37,.15,WOOD)
		b(1.84,2.866,-1.233,3.667,.22,.245,WOOD)
		for j in 3:
			F.make(self,Vector3(-1.32,.009+j*.013,1.393),Vector3(1.737-j*.118,.02,1.737-j*.118),[PINE,GOLD,"2c7363"][j],"tube").scale.z=.536
		table(-1.12,.224,2.331,.62,.922,WOOD)
		table(1.254,.065,1.516,.704,.927,PINE)
		for k in 3:
			var x=2.57+k*.394
			F.make(self,Vector3(x,.278,-.427),Vector3(.417,.566,.288),"bf5630","tube")
			for j in 7:
				o(x+.131*cos(j),.756+.228*sin(j*6.9),-.41+.181*sin(j),.149,.671,.132,PINE).rotation.z=sin(j)*.786
		# Brass doorknob plate reaches the actual door.
		b(-1.368,1.14,-.435,.143,.133,1.238,WOOD)
	elif id==3:
		b(0,1.831,-2.18,8.21,4.33,.172,wall)
		for j in 9:
			b(-3.829+j*.909,1.46,-1.915,.108,3.036,.188,"6980a1")
		table(-1.15,.206,1.694,.803,.914,"efb772")
		b(-1.68,.396,.143,.532,.782,.741,NAVY)
		for j in 3:
			b(-1.69,.16+j*.245,.53,.498,.218,.046,"557297")
			b(-1.69,.17+j*.245,.563,.16,.034,.036,PAPER)
		b(.21,.468,.171,.515,.927,.486,"cadeed")
		table(1.796,.012,1.931,.878,.928,"974a2b")
		b(2.489,1.399,.032,.84,.535,.088,"162135")
		b(2.489,1.404,.092,.774,.46,.04,"60a9c8")
		b(2.489,1.104,.028,.092,.387,.108,NAVY)
		for j in 8:
			b(2.451,.954+j*.029,.376,.59,.023,.353,PAPER).rotation.y=sin(j*4)*.148
		b(1.694,1.754,-1.805,1.9,1.344,.072,"a7734f")
		for j in 7:
			b(1.005+j%4*.438,1.486+floori(j/4.)*.509,-1.736,.316,.419,.021,[PAPER,GOLD,"a5cacc"][j%3]).rotation.z=sin(j*2)*.25
		for j in 6:
			b(-2.852+j*1.169,3.04,-.536,1.139,.09,2.287,"d4dddf")
		for j in 4:
			b(-2.733,.643+j*.243,-.954,.623,.217,.642,"8496af")
			o(-2.733,.67+j*.243,-.616,.126,.035,.043,NAVY)
	else:
		b(0,1.722,-2.22,8,4.1,.163,"507777")
		for k in 30:
			b(-4+.277*k,1.694,-2.124,.049,3.538,.008,"618688")
		b(0,.522,-2.078,8.2,1.082,.157,WOOD)
		b(0,1.076,-1.924,8.3,.128,.244,PAPER)
		for j in 3:
			b(.712,.012+j*.011,1.513,4.571-j*.119,.02,1.621-j*.131,["724263","f8bf81","963d47"][j])
		for side in [-1,1]:
			b(1.546+.771*side,1.146,-1.019,.279,.799,.977,"9e3849")
		b(1.546,1.314,-1.542,1.768,1.431,.351,"bc4355")
		b(1.546,.748,-1.029,1.724,.404,1.069,"b3464c")
		b(-1.627,.45,.143,.997,.921,.583,WOOD)
		table(.744,.181,2.97,.708,.922,"b97646")
		table(-.831,.224,.551,.562,.922,"b97646")
		for x in [-3.091,2.929]:
			b(x,1.186,-1.446,.071,2.399,.072,GOLD)
			F.make(self,Vector3(x,2.292,-1.446),Vector3(.434,.471,.816),"ffc858","tube")
			F.make(self,Vector3(x,.068,-1.446),Vector3(.25,.138,.516),WOOD,"tube")
		b(.027,1.933,-2.011,.981,1.123,.1,GOLD)
		b(.027,1.933,-1.932,.874,1.018,.068,"5d3449")
		o(.027,1.968,-1.851,.57,.57,.046,"e6984a")
		for x in [-.089,.145]: o(x,2.025,-1.807,.117,.093,.032,PAPER)

