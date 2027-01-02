extends "res://tests/test_hero_finish.gd"

func run() -> void:
	var peak := 0
	for cls: String in HeroGlb.FILES:
		var eq := {}
		for key: String in ["armure","bottes","cape","gants","casque","bouclier","bague","collier","boucle_oreille","arme"]:
			eq[key] = {"name":"Marteau" if key=="arme" else key.capitalize(),"material":"fer","rarity":"legendaire","set":"runique"}
		var rig := HeroGearRig.build(cls,eq,false)
		root.add_child(rig)
		var plate := rig.find_child("Armure",true,false) as MeshInstance3D
		check(plate != null,cls+" plastron")
		if plate:
			var mat := plate.material_override as ShaderMaterial
			check(mat.get_shader_parameter("inlay").w > 0.7,cls+" rareté")
			check(mat.get_shader_parameter("heraldry").w > 0.4,cls+" troisième palier")
		for pair: Array in WEAPONS:
			eq.arme.name = pair[0]
			eq.arme.hands = int(pair[1])
			HeroGearRig.apply(rig,eq)
			var n := count_triangles(rig)
			peak = maxi(peak,n)
			check(n <= 45000,cls+" limite "+str(n))
			check(rig.find_children("Palmes","MeshInstance3D",true,false).size()==1,cls+" insigne unique")
		HeroGearRig.apply(rig,{"armure":{"name":"Plastron"}})
		check(rig.find_child("Palmes",true,false)==null,cls+" retour commun")
		rig.free()
	print("Six classes · pic ",peak," triangles · erreurs ",failures)
	quit(int(failures > 0))
