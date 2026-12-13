extends Node3D

const F = preload("res://robot/forms.gd")
const WOOD = "874731"
const CREAM = "ffdfab"
const STEEL = "273543"
const RED = "df4825"
const TEAL = "277974"
var mug
var pot
var handle
var neighbor
var drink
var coffee
var tray = Vector3(1.54,.972,.31)
var pad = Vector3(-.43,.96,.31)

func box(x,y,z,w,h,d,c):
	return F.make(self,Vector3(x,y,z),Vector3(w,h,d),c)

func cup(x,z,w,c):
	var root = Node3D.new()
	add_child(root)
	root.position = Vector3(x,.96,z)
	F.make(root,Vector3(0,.1,0),Vector3(w,.2,w*.89),c,"tube")
	var rim = F.make(root,Vector3(0,.2,0),Vector3(w*.53,w*.45,0),c,"ring")
	rim.rotation.x = 0
	F.make(root,Vector3(w*.54,.11,0),Vector3(.081,.055,0),c,"ring")
	return root

func _ready():
	# Checkerboard floor, tile backsplash and rail.
	for i in 12:
		for j in 10:
			box(-2.75+i*.5,-.04,-2.25+j*.5,.5,.08,.5,"ddbd93" if (i+j)%2 else "b58259")
	box(0,1.5,-2.1,6,3,.12,"eab663")
	for i in 25:
		for j in 5:
			box(-3+.25*i,.68+.25*j,-2.01,.243,.243,.04,"7bb3a0" if (i+j)%5 else "98c6aa")
	box(0,1.96,-1.99,6,.062,.12,WOOD)
	for i in 5:
		var x = -2.63+i*.684
		box(x,2.34,-1.88,.66,.65,.32,TEAL)
		box(x,2.34,-1.7,.57,.55,.045,"40998b")
		box(x+.19,2.17,-1.66,.045,.09,.07,CREAM)
	# Pass-through window and crossword reader.
	box(1.58,1.69,-1.86,1.45,1.33,.14,WOOD)
	box(1.58,1.69,-1.77,1.33,1.21,.06,"4a3840")
	box(1.58,1.06,-1.64,1.62,.09,.41,CREAM)
	neighbor = Node3D.new()
	add_child(neighbor)
	neighbor.position = Vector3(1.58,1.52,-1.42)
	F.make(self,Vector3(1.58,1.25,-1.5),Vector3(.47,.35,.65),"ad4660","tube")
	F.make(neighbor,Vector3.ZERO,Vector3(.4,.39,.34),"efae79","tube")
	F.make(neighbor,Vector3.UP*.21,Vector3(.35,.145,.5),"e8ded2","tube")
	F.make(neighbor,Vector3.UP*.32,Vector3(.14,.12,.2),"fff4df","tube")
	for side in [-1,1]:
		F.make(neighbor,Vector3(.095*side,0,.19),Vector3(.093,.074,0),STEEL,"ring")
		F.make(neighbor,Vector3(.095*side,0,.193),Vector3(.03,.046,.02),STEEL)
	F.make(neighbor,Vector3(0,-.099,.19),Vector3(.072,.014,.018),WOOD)
	box(1.58,1.219,-1.15,.62,.31,.025,CREAM)
	for i in 8:
		for j in 4:
			if (i*7+j*3)%5<2:
				box(1.38+i*.057,1.14+j*.056,-1.13,.052,.053,.01,STEEL)
	# L-shaped counter.
	box(0,.435,.46,5.3,.87,.76,TEAL)
	box(0,.9,.46,5.4,.1,.84,CREAM)
	box(-2.32,.43,-.82,.67,.86,1.8,TEAL)
	box(-2.32,.9,-.82,.72,.1,1.8,CREAM)
	for i in 8:
		var x = -2.28+i*.65
		box(x,.46,.858,.616,.714,.04,"368f85")
		box(x,.68,.897,.23,.041,.064,"eab663")
	box(-1.38,.97,.38,.81,.036,.54,WOOD)
	for i in 6:
		box(-1.94+i*.13,1,.19,.025,.1,.04,CREAM)
	mug = cup(-1.26,.31,.23,"fc6b34")
	drink = F.make(mug,Vector3(0,.205,0),Vector3(.21,.01,.21),"4a2119","tube")
	drink.visible = false
	F.make(self,pad,Vector3(.43,.02,.43),TEAL,"tube")
	box(tray.x,.971,.33,.75,.04,.53,WOOD)
	box(tray.x,.996,.33,.68,.018,.46,"e8a44b")
	# Coffee maker and lever.
	box(.23,1.24,.083,.5,.56,.17,RED)
	box(.23,1.54,.274,.54,.16,.46,RED)
	box(.23,1.54,.515,.45,.099,.03,STEEL)
	box(.23,.984,.36,.57,.069,.46,STEEL)
	box(.23,1.43,.29,.16,.085,.16,STEEL)
	handle = box(.555,1.5,.47,.22,.078,.119,"f7b63b")
	pot = cup(.23,.395,.289,STEEL)
	pot.position.y = 1.023
	coffee = F.make(pot,Vector3(0,.11,0),Vector3(.30,.12,.30),"884126","tube")
	coffee.visible = false
	box(.94,1.085,.42,.39,.27,.32,"eb9d4d")
	for x in [.86,1.02]:
		box(x,1.224,.42,.075,.01,.228,STEEL)
	var floor_body = StaticBody3D.new()
	add_child(floor_body)
	F.collider(floor_body,Vector3(0,-.06,0),Vector3(6,.12,5))
	dress()

func dress():
	# Warm wood surround, leaf print wallpaper and the curved checker runner.
	box(0,-.06,1,14,.08,10,"b3754a")
	box(0,1.7,-2.22,13,4,.18,"e3a555")
	for s in [-1,1]:
		box(s*3.03,1.52,0,.14,3.8,5.2,"e2a557")
		for j in 17:
			box(s*2.95,1.6,-2+j*.26,.025,3.3,.072,"f0ba6c")
		box(s*2.925,.48,0,.06,1,5.2,TEAL)
		box(s*2.9,1,0,.11,.11,5.2,CREAM)
		box(s*2.9,.08,0,.11,.16,5.2,WOOD)
	for n in 3:
		var rug = F.make(self,Vector3(0,.012+n*.007,1.74),Vector3(3.97-n*.19,.01,3.97-n*.19),["832e2d","f4a65a","c24a35"][n],"tube")
		rug.scale.z = .31
	for i in 17:
		box(-1.44+i*.18,.037,1.74,.061,.009,.061,"f8ba67").rotation.y=PI/4
	for i in 8:
		var x = -2.28+i*.65
		box(x,.46,.888,.526,.58,.015,"297d75")
		box(x,.44,.898,.477,.501,.015,"3b9484")
		box(x,.68,.925,.217,.035,.05,"d88739")
	box(0,.842,.906,5.41,.054,.07,WOOD)
	box(0,.901,.905,5.41,.059,.071,"fed794")
	# A striped ceramic cookie jar and an unruly countertop plant.
	for i in 3:
		var h = .28+i*.085
		var p = Vector3(-1.84+i*.344,.951,-1.09)
		F.turned(self,p,[[0,0],[.13,0],[.151,.029],[.151,h-.045],[.117,h],[0,h]],["dc5935","ffd790","37917e"][i])
		F.oval(self,p+Vector3.UP*h,Vector3(.273,.068,.273),WOOD)
		F.oval(self,p+Vector3.UP*(h+.048),Vector3.ONE*.072,CREAM)
	box(-1.45,.903,-1.12,1.64,.091,.47,WOOD)
	for i in 3:
		var x = -2.32+.14*i
		F.make(self,Vector3(x,1.08,-.34),Vector3(.31,.26,.21),"cc5636","tube")
		for k in 5:
			F.oval(self,Vector3(x+(k-2)*.068,1.29+.07*sin(k),-.32+.05*cos(k)),Vector3(.114,.38,.116),"47864c" if k%2 else "72ae53").rotation.z=(2-k)*.53
	# Rounded carafe, volume markings, enamel accents and status lamps.
	F.oval(pot,Vector3(0,.096,0),Vector3(.326,.224,.326),"587480")
	for n in 3:
		F.make(pot,Vector3(0,.078+.034*n,.165),Vector3(.056,.01,.013),CREAM)
	F.make(pot,Vector3.UP*.212,Vector3(.309,.039,.309),STEEL,"tube")
	for i in 3:
		F.oval(self,Vector3(.12+i*.105,1.541,.538),Vector3(.043,.043,.026),["ffa039","b4ed71","ffe6a1"][i])
	for i in 4:
		F.oval(mug,Vector3(.078*cos(i*2),.095,.098),Vector3(.04,.04,.03),CREAM)
	# Hair, cheeks and round nose for Mrs Crump.
	for i in 9:
		var a = TAU*i/9
		F.oval(neighbor,Vector3(.206*cos(a),.157+.043*sin(i*5),.18*sin(a)),Vector3(.166,.186,.159),"ded4e5")
	F.oval(neighbor,Vector3(0,-.043,.229),Vector3(.089,.086,.1),"d98465")
	for side in [-1,1]:
		F.oval(neighbor,Vector3(.142*side,-.081,.159),Vector3(.08,.05,.055),"f18770")
