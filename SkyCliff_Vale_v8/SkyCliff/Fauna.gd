extends RefCounted
var f
var cache={}
var rng=RandomNumberGenerator.new()
func part(parent,key,offset=Vector3.ZERO):
	var m=MeshInstance3D.new()
	if not cache.has(key):
		f.st.index()
		f.st.set_material(f.solid)
		cache[key]=f.st.commit()
	m.mesh=cache[key]
	parent.add_child(m)
	m.position=offset
	m.visibility_range_end=105.
	return m

# Variable elliptical cross sections. Rings run from tail to muzzle or root to tip.
func skin(rows,color,vertical=false,flutes=0,rough=.014):
	var prev=[]
	var n=48 if flutes else 24
	for j in range((rows.size()-1)*3+1):
		var i=mini(j/3,rows.size()-2)
		var t=(j-i*3)/3.
		var r=rows[i].lerp(rows[i+1],t)
		var row=[]
		for k in n:
			var a=TAU*k/n
			var wave=1.+rough*(sin(a*5.+r.x*2.)+.5*cos(a*9.))+(.032*cos(a*flutes) if flutes else 0.)
			var p=Vector3(cos(a)*r.z*wave,r.y+sin(a)*r.w*wave,r.x)
			var normal=Vector3(cos(a),sin(a),0)
			var tint=color*(.78+.22*sin(a)+.11*sin(13.*a+2.*r.x))
			if vertical:
				p=Vector3(p.x,p.z+.033*sin(5.*a)*r.z,p.y)
				normal=Vector3(normal.x,.5 if j>rows.size() else -.32,normal.y).normalized()
				tint=color*(.85+.17*cos(a*flutes)+.09*sin(8.*r.z+3.*a))
			row.append([p,tint,normal])
		if j:
			for k in n:
				for v in ([prev[k-1],prev[k],row[k],prev[k-1],row[k],row[k-1]] if vertical else [prev[k-1],row[k],prev[k],prev[k-1],row[k-1],row[k]]):f.pt(v[0],v[1],v[2])
		prev=row

func mushroom(parent,variant,scale_v):
	var root=Node3D.new()
	parent.add_child(root)
	var key="cap"+str(variant)
	if not cache.has(key):
		f.start()
		var tint=Color(["e16652","8671d3","3cafa8","ed9848"][variant])
		skin([Vector4(.78,0,.03,.03),Vector4(.74,0,.38,.38),Vector4(.63,0,.76,.76),Vector4(.72,0,.8,.8),Vector4(.99,0,.56,.52),Vector4(1.13,0,.28,.26),Vector4(1.16,0,0,0)],tint,true,16,.049)
		for j in 35:
			var d=Vector3.RIGHT.rotated(Vector3.UP,TAU*j/35.)
			f.limb([Vector3.UP*.76+d*.12,Vector3.UP*.68+d*.5,Vector3.UP*.65+d*.75],[.013,.028,.009],Color("ffdaa6"))
		for j in 38:
			var r=.69*sqrt((j+.5)/38.)
			var d=Vector3.RIGHT.rotated(Vector3.UP,j*2.4)
			f.clump(d*r+Vector3.UP*(1.164-.79*r*r),Vector3(.054,.027,.059),Color("ffdb9c"),7,4,.09)
	var cap=part(root,key)
	if not cache.has("stipe"):
		f.start()
		skin([Vector4(-.18,0,.29,.26),Vector4(.14,0,.2,.17),Vector4(.46,-.035,.13,.14),Vector4(.75,0,.2,.2)],Color("e9cfaa"),true,11)
		for j in 11:
			var d=Vector3.RIGHT.rotated(Vector3.UP,j*TAU/11.)
			f.limb([Vector3.UP*.58+d*.11,Vector3.UP*.43+d*.21,Vector3.UP*.4+d*.25],[.047,.062,.015],Color("f9d99d"))
	part(root,"stipe")
	root.scale=Vector3.ONE*scale_v
	return root
func reveal(root):
	if not cache.has("jaws"):
		f.start()
		f.clump(Vector3(0,.66,0),Vector3(.46,.29,.44),Color("451535"),16,9,.06)
		for i in 27:
			var d=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/27.)
			for s in [-1,1]:
				f.limb([d*.36+Vector3.UP*(.68+s*.18),d*.43+Vector3.UP*(.68+s*.11),d*.39+Vector3.UP*(.68+s*(.05+.048*sin(i)))],[.046,.029,.001],Color("fff1ba"))
		for j in 8:
			var d=Vector3.RIGHT.rotated(Vector3.UP,j*PI/4.)
			f.limb([Vector3.UP*.52,d*.41+Vector3.UP*.27,d*.7+Vector3.UP*.44,d*.93],[.125,.09,.062,.003],Color("ac4d53"))
	part(root,"jaws")
	root.get_child(0).position.y=.35

func beast(parent,id):
	if id=="boar":return boar_model(parent)
	var root=Node3D.new()
	parent.add_child(root)
	var deer=id=="deer"
	var wolf=id=="wolf"
	var sheep=id=="sheep"
	var bear=id=="bear"
	var bird=id=="bird"
	var boar=id=="boar"
	var fur=Color({"deer":"bc8051","wolf":"666879","sheep":"e4dac0","bear":"624431","boar":"62423a","bird":"bc603b"}[id])
	var dark=Color("302329")
	var h=1.03 if deer else (.78 if wolf else .65)
	var reach=.85 if wolf else .69
	var head_y=h+(.57 if deer else (.18 if not boar else -.06))
	if not cache.has(id):
		f.start()
		skin([Vector4(-.77,h,.001,.001),Vector4(-.55,h,.28,.29),Vector4(-.2,h-.05,.32,.32),Vector4(.28,h,.34,.39),Vector4(.5,h+.04,.25,.28),Vector4(.64,h+.1,.01,.01)],fur)
		f.limb([Vector3(0,h,.28),Vector3(0,(h+head_y)*.5,.51),Vector3(0,head_y,reach)],[.25,.148 if deer else .26,.175],fur,14)
		if sheep or bear or wolf or boar:
			for j in (230 if sheep else 400):
				var z=rng.randf_range(-.59,.48)
				var a=rng.randf_range(-.48,3.62)
				var p=Vector3(.29*cos(a),h+.32*sin(a),z)
				if sheep:f.clump(p,Vector3(.113,.124,.116),fur*rng.randf_range(.8,1.08),7,4,.16)
				else:f.limb([p-Vector3(.07*cos(a),.07*sin(a),-.04),p+Vector3(.017*cos(a),.016*sin(a),-.032),p+Vector3(.034*cos(a),.03*sin(a),-.088)],[.022,.013,.001],fur*rng.randf_range(.64,1.22),5)
		if deer:
			for j in 28:
				f.clump(Vector3(.267*(1 if j%2 else -1),h+.12*sin(j*3.47),-.52+.024*j),Vector3(.024,.033,.036),Color("ffdfaa"))
		f.limb([Vector3(0,h+.1,-.53),Vector3(.05,h-.04,-.78),Vector3(.09,h-.42 if wolf else h-.13,-1.13 if wolf else -.86)],[.08,.14 if wolf else .067,.013],fur)
		if bird:
			for s in [-1,1]:
				for j in 10:
					f.limb([Vector3(.19*s,h+.16,.32),Vector3(.33*s,h+.09-.023*j,-.12),Vector3(.21*s,h+.23-.031*j,-.78)],[.077,.066,.005],fur.lightened(.025*j))
	part(root,id)
	var face=id+"Head"
	if not cache.has(face):
		f.start()
		var c=dark if sheep else fur
		skin([Vector4(-.23,0,.01,.01),Vector4(-.07,0,.205,.211),Vector4(.12,-.02,.18,.18),Vector4(.29,-.082,.122,.11),Vector4(.38,-.095,.083,.073),Vector4(.395,-.095,.001,.001)],c)
		if bird:
			f.limb([Vector3(0,0,.21),Vector3(0,-.04,.42),Vector3(0,-.13,.53)],[.14,.083,.001],Color("ffaf32"))
			for j in 5:f.clump(Vector3(0,.19,j*.05-.12),Vector3(.04,.115,.06),Color("cc3332"))
		else:f.clump(Vector3(0,-.068,.378),Vector3(.108,.076,.044),Color("995a55") if boar else dark,12,6,.02)
		for s in [-1,1]:
			var e=Vector3(s*.153,.037,.139)
			if bear or wolf:
				for k in 14:
					var v=Vector3(.145*s,.09-k*.014,.067)
					f.limb([v,v+Vector3(.066*s,-.035,-.03),v+Vector3(.101*s,-.11,-.14)],[.045,.032,.001],fur.lightened(.025*k))
			if not bird:
				var tip=Vector3(s*(.39 if deer or sheep else .21),.12 if sheep else .35,-.061)
				if bear:f.clump(Vector3(.158*s,.189,0),Vector3(.092,.096,.04),fur)
				else:
					f.limb([Vector3(s*.12,.09,0),tip*.77,tip],[.08,.071,.003],c)
					f.limb([Vector3(s*.13,.13,.061),tip*.76+Vector3.BACK*.057,tip],[.035,.046,.001],Color("c58578"))
			if deer:
				var bone=Color("d9b786")
				f.limb([Vector3(.085*s,.15,0),Vector3(.16*s,.48,-.14),Vector3(.42*s,.77,-.27),Vector3(.46*s,.99,-.21)],[.047,.039,.023,.001],bone)
				for k in 3:
					var v=Vector3(s*(.16+.085*k),.48+.096*k,-.14-.044*k)
					f.limb([v,v+Vector3(.035*s,.12,.1),v+Vector3(.027*s,.26,.15)],[.025,.018,.001],bone)
			if boar:f.limb([Vector3(.09*s,-.145,.27),Vector3(.169*s,-.12,.34),Vector3(.21*s,-.019,.31)],[.047,.033,.001],Color("ffeccd"))
	var head_part=part(root,face,Vector3(0,head_y,reach))
	if bear:head_part.scale=Vector3(1.43,1.34,1.13)
	if wolf:head_part.scale=Vector3(1.18,1.12,1.12)
	if bird:head_part.scale=Vector3.ONE*1.22
	for s in [-1,1]:
		for z in [-1,1]:
			if bird and z<0:continue
			var key=id+str(z)
			if not cache.has(key):
				f.start()
				var knee=Vector3(0,-h*.49,-.103*z)
				var foot=Vector3(0,-h+.065,.02)
				var r=.068 if deer else (.042 if bird else (.156 if bear else .098))
				f.limb([Vector3.ZERO,knee,foot],[r*1.52,r,r*.65],Color("eeb343") if bird else fur,12)
				if wolf or bear:
					f.clump(foot,Vector3(r,.085,.134),fur,10,5,.05)
					for k in range(-1,2):
						var toe=foot+Vector3(k*r*.6,0,.105)
						f.clump(toe,Vector3(r*.41,.063,.078),fur.lightened(.09),8,5,.03)
						f.limb([toe,toe+Vector3(0,-.038,.116)],[.023,.001],dark)
				elif bird:
					for k in range(-1,2):f.limb([foot,foot+Vector3(.084*k,-.045,.193)],[.028,.002],Color("fbb43e"))
				else:
					for k in [-1,1]:f.clump(foot+Vector3(.48*k*r,0,.04),Vector3(r*.55,.072,.109),dark,10,5,.06)
			part(root,key,Vector3(.19*s,h,0 if bird else .414*z))
	root.scale=Vector3.ONE*(.36 if bird else (1.51 if bear else 1.))
	return root
func boar_model(parent):
	var root=Node3D.new()
	parent.add_child(root)
	var chest=Color("694335")
	var muzzle=Color("875645")
	var black=Color("2b1c20")
	var ivory=Color("ffe7b0")
	if not cache.has("ridge"):
		f.start()
		skin([Vector4(-.91,.73,.01,.01),Vector4(-.82,.74,.19,.21),Vector4(-.65,.73,.31,.324),Vector4(-.46,.699,.343,.383),Vector4(-.26,.692,.357,.413),Vector4(.06,.746,.414,.466),Vector4(.31,.803,.437,.502),Vector4(.47,.81,.392,.468),Vector4(.62,.786,.317,.377),Vector4(.75,.757,.27,.273),Vector4(.817,.73,.12,.17),Vector4(.84,.72,.01,.01)],chest)
		for j in 480:
			var z=rng.randf_range(-.74,.65)
			var spread=.9+.65*rng.randf()
			var a=PI*.5+rng.randf_range(-1.,1.)*spread
			var h=.714+.09*sin(z*3.)
			var size_v=.406+.09*sin(z*3.)-.54*maxf(0.,z-.42)
			var p=Vector3(cos(a)*size_v*.86,h+size_v*sin(a),z)
			var tuft=Vector3(.06*cos(a),.021+.083*pow(maxf(0.,sin(a)),10),-.17)
			f.limb([p-Vector3.UP*.053,p+tuft*.57,p+tuft],[.014,.009,.0005],chest.darkened(rng.randf_range(.03,.57)),5)
		f.limb([Vector3(0,.85,-.78),Vector3(.04,.77,-.978),Vector3(.09,.47,-1.03),Vector3(.12,.39,-1.08)],[.035,.029,.018,.041],black)
	part(root,"ridge")
	if not cache.has("tusked"):
		f.start()
		skin([Vector4(-.24,.11,.015,.013),Vector4(-.095,.06,.27,.282),Vector4(.055,0,.323,.34),Vector4(.195,-.04,.291,.293),Vector4(.32,-.13,.221,.214),Vector4(.51,-.196,.164,.132),Vector4(.71,-.214,.157,.102),Vector4(.74,-.214,0,0)],muzzle)
		skin([Vector4(.056,-.181,.203,.119),Vector4(.27,-.28,.19,.093),Vector4(.52,-.333,.14,.052),Vector4(.61,-.322,0,0)],chest)
		f.clump(Vector3(0,-.214,.708),Vector3(.167,.119,.052),Color("ad7365"),24,12,.025)
		for s in [-1,1]:
			f.clump(Vector3(.066*s,-.202,.756),Vector3(.029,.046,.01),black,12,8,.01)
			var e=Vector3(.237*s,.026,.26)
			f.limb([Vector3(.28*s,.08,.134),e+Vector3.UP*.05,Vector3(.176*s,.031,.346)],[.062,.037,.006],chest)
			for k in 12:
				var p=Vector3(s*(.29-.007*k),.024-.019*k,.164)
				f.limb([p,p+Vector3(.059*s,-.047,-.09),p+Vector3(.073*s,-.126,-.22)],[.039,.028,.001],chest.darkened(.21))
			var tip=Vector3(s*.43,.445,-.134)
			f.limb([Vector3(.174*s,.159,0),Vector3(.294*s,.298,-.037),tip],[.109,.112,.002],chest)
			f.limb([Vector3(.196*s,.195,.081),Vector3(.311*s,.304,.062),tip],[.049,.068,.001],Color("c08274"))
			f.limb([Vector3(.118*s,-.31,.399),Vector3(.214*s,-.28,.454),Vector3(.276*s,-.18,.473),Vector3(.297*s,-.09,.438),Vector3(.28*s,-.032,.388)],[.061,.05,.034,.018,.0007],ivory,12)
			f.limb([Vector3(.157*s,-.21,.34),Vector3(.208*s,-.236,.374),Vector3(.23*s,-.205,.39)],[.034,.025,.002],ivory)
	part(root,"tusked",Vector3(0,.737,.694))
	for s in [-1,1]:
		for z in [-1,1]:
			var key="trotter"+str(z)
			if not cache.has(key):
				f.start()
				skin([Vector4(-.69,.019,.051,.056),Vector4(-.59,0,.072,.077),Vector4(-.48,-.054*z,.082,.09),Vector4(-.32,-.065*z,.133,.154),Vector4(-.14,.005,.189,.201),Vector4(.052,0,.17,.19),Vector4(.18,0,.026,.033)],chest,true)
				for k in [-1,1]:
					f.clump(Vector3(k*.048,-.697,.057),Vector3(.05,.074,.112),black,12,6,.037)
					f.limb([Vector3(k*.048,-.591,-.048),Vector3(k*.05,-.65,-.119)],[.028,.002],black)
			part(root,key,Vector3(.228*s,.768,.394 if z>0 else -.54))
	return root
func kite(parent):
	var n=Node3D.new()
	parent.add_child(n)
	var color=Color("34426d")
	if not cache.has("kite"):
		f.start()
		skin([Vector4(-1.6,.38,.01,.01),Vector4(-.79,.49,.25,.17),Vector4(.17,.48,.56,.4),Vector4(.76,.53,.31,.3),Vector4(1.05,.51,.02,.02)],color)
		for s in [-1,1]:
			f.limb([Vector3(0,.45,-.76),Vector3(.34*s,.31,-1.7),Vector3(.61*s,.53,-2.62),Vector3(.58*s,.71,-3.15)],[.132,.068,.102,.001],Color("649eab"))
			f.limb([Vector3(.22*s,.41,0),Vector3(.29*s,.18,-.21),Vector3(.29*s,.071,.04)],[.136,.069,.061],color)
			for k in 3:f.limb([Vector3(.29*s,.07,0),Vector3(.29*s+.07*(k-1),.064,.19),Vector3(.29*s+.09*(k-1),0,.29)],[.046,.028,.001],Color("e4c28b"))
	part(n,"kite")
	if not cache.has("crest"):
		f.start()
		skin([Vector4(-.28,0,.03,.03),Vector4(.04,0,.32,.29),Vector4(.27,-.015,.237,.18),Vector4(.53,-.075,.115,.103),Vector4(.64,-.21,.002,.001)],Color("597499"))
		for j in 9:
			var x=(j-4)*.058
			f.limb([Vector3(x,.13,.01),Vector3(x*1.35,.35,-.2),Vector3(x*2.,.57-absf(x),-.81)],[.076,.061,.001],Color("5bbcc3"))
	part(n,"crest",Vector3(0,.72,.83))
	for s in [-1,1]:
		var key="fin"+str(s)
		if not cache.has(key):
			f.start()
			for k in 19:
				var u=k/18.
				var x=s*(.11+u*2.71)
				var a=Vector3(x,.42*sin(u*PI),.45-.43*u)
				var b=a+Vector3(s*(.29+u*.88),-.11,-1.54+u*.51)
				var c=Color("245476").lerp(Color("72e2cd"),u)
				f.limb([a,a.lerp(b,.55)+Vector3.UP*.13,b],[.149,.124,.002],c,9)
			f.limb([Vector3.ZERO,Vector3(s*1.44,.42,.21),Vector3(s*2.88,0,.02)],[.211,.148,.018],color)
		part(n,key,Vector3(.24*s,.56,0))
	return n
func branchling(parent,night):
	var root=Node3D.new()
	parent.add_child(root)
	var key="dusk" if night else "leaf"
	var coat=Color("314165") if night else Color("849444")
	var crest=Color("83c2eb") if night else Color("d8ab50")
	if not cache.has(key):
		f.start()
		skin([Vector4(-.72,.42,.004,.004),Vector4(-.5,.4,.235,.213),Vector4(-.26,.396,.21,.205),Vector4(.02,.412,.18,.154),Vector4(.31,.43,.236,.214),Vector4(.51,.43,.193,.165),Vector4(.664,.45,.115,.11),Vector4(.71,.46,.001,.001)],coat)
		for j in 17:
			var z=.5-.062*j
			var h=.61+.032*cos(j*.44)
			for s in [-1,1]:
				var p=Vector3(s*.088,h,z)
				if night:
					f.limb([p-Vector3.UP*.1,p,p+Vector3(s*.076,.19+.084*cos(j*.45),-.166)],[.034,.022,.001],coat.lightened(.23))
				else:
					var v=Vector3(s*.16,.11+.09*sin(j*.36),-.28)
					var tint=coat.lerp(crest,.51+.46*cos(j*2.7))
					for side in [-1,1]:
						var mid=p+v*.49+Vector3.UP*.076
						var bend=mid+Vector3(.082*side,-.04,.037*s*side)
						f.tri(p,mid,bend,tint)
						f.tri(bend,mid,p+v,tint.lightened(.17))
					f.limb([p-Vector3.UP*.07,p+v*.49+Vector3.UP*.076,p+v],[.014,.011,.002],crest)
				for k in 3:
					var spot=Vector3(s*(.19+.037*cos(j*.44)),.4+k*.044,z)
					f.clump(spot,Vector3.ONE*(.011 if night else .025),crest,6,3,.08)
	part(root,key)
	if not cache.has(key+"mask"):
		f.start()
		skin([Vector4(-.211,.02,.004,.005),Vector4(-.089,.02,.216,.213),Vector4(.058,0,.224,.19),Vector4(.17,-.036,.163,.132),Vector4(.279,-.08,.081,.055),Vector4(.297,-.085,.002,.001)],coat)
		f.clump(Vector3(0,-.067,.272),Vector3(.056,.035,.04),Color("201d2d"))
		for s in [-1,1]:
			var tip=Vector3(.248*s,.316,-.142)
			f.limb([Vector3(.132*s,.08,0),Vector3(.183*s,.183,-.059),tip],[.096,.083,.002],coat)
			f.limb([Vector3(.137*s,.112,.062),Vector3(.188*s,.178,.018),tip],[.05,.044,.001],crest.darkened(.41))
			for j in 4:
				var p=Vector3(.13*s,.069-.039*j,.122)
				f.limb([p,p+Vector3(.061*s,.034,-.088),p+Vector3(.15*s,.093-.036*j,-.199)],[.042,.035,.001],coat.lerp(crest,j*.18))
			f.limb([Vector3(.066*s,.072,.191),Vector3(.15*s,.095,.134),Vector3(.22*s,.14,.074)],[.021,.034,.002],crest)
	part(root,key+"mask",Vector3(0,.485,.627))
	for s in [-1,1]:
		for z in [-1,1]:
			var limbkey=key+str(Vector2i(s,z))
			if not cache.has(limbkey):
				f.start()
				var palm=Vector3(.092*s,-.388,.163)
				f.limb([Vector3.ZERO,Vector3(.141*s,-.156,-.149*z),Vector3(.11*s,-.296,-.049),palm],[.113,.079,.049,.043],coat,12)
				for j in range(-1,3):
					var toe=palm+Vector3((j-.5)*.042,-.028,.116-.013*abs(j))
					f.limb([palm,toe,toe+Vector3(0,-.042,.033)],[.024,.016,.001],crest)
			part(root,limbkey,Vector3(.137*s,.437,.35*z))
	if not cache.has(key+"tail"):
		f.start()
		f.limb([Vector3.ZERO,Vector3(.11,-.13,-.429),Vector3(.36,-.238,-.993),Vector3(.66,.043,-1.23),Vector3(.68,.27,-1.13),Vector3(.55,.28,-1.04)],[.121,.079,.046,.032,.024,.002],coat,12)
		for j in 8:
			var t=j/8.
			var p=Vector3(.23*t,-.16*t,-.71*t)
			f.limb([p,p+Vector3(.082,.081,-.13),p+Vector3(.146,.07,-.24)],[.021,.037 if not night else .012,.001],crest)
	part(root,key+"tail",Vector3(0,.414,-.51))
	return root
func nest(parent):
	if not cache.has("nest"):
		f.start()
		for j in 47:
			var pts=[]
			var radii=[]
			for k in 7:
				var a=j*2.4+k*.177
				var r=.86+.15*cos(j)+.046*sin(k*2.4+j)
				pts.append(Vector3(r*cos(a),.18+.134*sin(j*1.93)+.04*cos(k*2.7),r*sin(a)))
				radii.append(.019+.022*sin(PI*k/6.))
			f.limb(pts,radii,Color("94673b").darkened(.22*cos(j)),5)
		for j in 4:f.clump(Vector3(.29*sin(j*1.7),.176,.3*cos(j*1.7)),Vector3(.121,.174,.123),Color("a7ded9"),12,8,.026)
	return part(parent,"nest")
