## Le banc d'essai graphique (docs/VISION.md § 4.2) : la fiche d'un personnage à dessiner tient dans les limites de
## PixelLab, l'écran existe, et le relief calculé sur un sprite a la bonne forme.
extends "res://tests/test_case.gd"

const App := preload("res://scenes/app/app.gd")
const Banc := preload("res://scenes/screens/banc_screen.gd")

## Les limites de PixelLab pour une animation (documentation de l'API, novembre 2026).
const COTE_MAX := 256
const PIXELS_MAX := 524288


const POSES := "res://assets/personnages/%s/poses.json"
const SQUELETTE := "res://assets/personnages/%s/squelette.json"
## Les limites de l'animation par squelette (animate-with-skeleton-v3) : de 3 à 15 images par appel.
const IMAGES_MIN := 3
const IMAGES_MAX := 15


func test_fiche_de_l_archer() -> void:
	var chemin := Banc.FICHE % "archer"
	assert_true(FileAccess.file_exists(chemin), "la fiche de l'Archer existe")
	var fiche: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	assert_true(donnees.classes.has(str(fiche["classe"])), "sa classe est une classe du jeu")
	var largeur := int(fiche["taille"][0])
	var hauteur := int(fiche["taille"][1])
	assert_true(largeur <= COTE_MAX and hauteur <= COTE_MAX, "le sprite tient dans 256 pixels (limite des animations)")
	# Entre 86 et 170 pixels, PixelLab rend quatre candidats par demande.
	assert_between(float(maxi(largeur, hauteur)), 86.0, 170.0, "une taille qui donne quatre candidats")
	assert_true((str(fiche["description"]) + " " + str(fiche["style"])).length() <= 2000, "la description tient en 2 000 caractères")
	assert_true(str(fiche.get("apparence", "")).length() > 20, "l'apparence, pour l'animation par squelette")
	var ids: Array[String] = []
	for a in fiche["animations"]:
		ids.append(str(a["id"]))
		assert_eq(str(a.get("methode", "")), "squelette", "%s : posée image par image" % a["id"])
		assert_true(int(a["images"]) >= 4, "%s : au moins quatre images" % a["id"])
		assert_between(float(a.get("ips", 10)), 4.0, 20.0, "%s : une cadence raisonnable" % a["id"])
	assert_eq(ids, ["garde", "tir", "tir_charge", "roulade", "touche", "mort", "victoire"] as Array[String], "les sept animations du banc d'essai")
	# Les candidats de la fiche sont des images du jeu, à la taille de la fiche.
	for fichier in fiche.get("candidats", []):
		var chemin_image := Banc.CANDIDAT % ["archer", str(fichier)]
		assert_true(ResourceLoader.exists(chemin_image), "%s : le candidat existe" % fichier)
		var texture := load(chemin_image) as Texture2D
		assert_eq(Vector2i(texture.get_size()), Vector2i(largeur, hauteur), "%s : à la taille de la fiche" % fichier)


## Le squelette lu sur le sprite et les poses de chaque image : tout ce qu'il faut pour redessiner les animations.
func test_poses_de_l_archer() -> void:
	var fiche: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Banc.FICHE % "archer"))
	var squelette: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SQUELETTE % "archer"))
	var poses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(POSES % "archer"))
	var noms: Array[String] = []
	for os in squelette["rig"]:
		noms.append(str(os["name"]))
		assert_true(os["parent"] == null or noms.has(str(os["parent"])), "%s : son parent vient avant lui" % os["name"])
	assert_true(noms.has("bow_tip") and noms.has("cloak_3"), "l'arc et la cape ont leurs articulations")
	assert_eq(squelette["garde"].size(), noms.size(), "la pose de garde place chaque articulation")
	for a in fiche["animations"]:
		var id := str(a["id"])
		assert_true(poses.has(id), "%s : ses poses existent" % id)
		var dessinees := 0
		for appel in poses[id]:
			var nombre: int = appel["images"].size()
			dessinees += nombre
			assert_true(nombre >= IMAGES_MIN and nombre <= IMAGES_MAX, "%s, %s : de 3 à 15 images par appel" % [id, appel["nom"]])
			assert_true(str(appel["action"]) != "", "%s, %s : une action" % [id, appel["nom"]])
			for image in appel["images"]:
				assert_eq(image.size(), noms.size(), "%s : chaque image place tout le squelette" % id)
				for point in image:
					assert_true(noms.has(str(point[0])), "%s : %s est une articulation" % [id, point[0]])
					assert_true(float(point[1]) >= 0.0 and float(point[1]) <= 1.0 and float(point[2]) >= 0.0 and float(point[2]) <= 1.0, "%s : dans l'image" % id)
		# Sans montage, la bande est faite des images dessinées ; avec, de celles que le montage garde.
		if a.has("montage"):
			assert_eq(int(a["images"]), a["montage"].size(), "%s : autant d'images que le montage" % id)
			for entree in a["montage"]:
				var numero := int(entree["image"]) if entree is Dictionary else int(entree)
				assert_true(numero >= 0 and numero < dessinees, "%s : le montage prend une image dessinée" % id)
				if entree is Dictionary and entree.has("tourne"):
					assert_true([90, 180, 270].has(int(entree["tourne"])), "%s : par quarts de tour" % id)
		else:
			assert_eq(int(a["images"]), dessinees, "%s : autant d'images que de poses" % id)


func test_animations_de_l_archer() -> void:
	var fiche: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Banc.FICHE % "archer"))
	var largeur := int(fiche["taille"][0])
	var hauteur := int(fiche["taille"][1])
	assert_true(ResourceLoader.exists(Banc.BASE % "archer"), "le sprite retenu existe")
	assert_eq(Vector2i((load(Banc.BASE % "archer") as Texture2D).get_size()), Vector2i(largeur, hauteur), "à la taille de la fiche")
	assert_true(ResourceLoader.exists(Banc.FLECHE % "archer"), "la flèche de l'Archer existe")
	var par_id := {}
	for a in fiche["animations"]:
		var id := str(a["id"])
		par_id[id] = a
		assert_true(ResourceLoader.exists(Banc.ANIMATION % ["archer", id]), "%s : la bande d'images existe" % id)
		assert_true(ResourceLoader.exists(Banc.RELIEF % ["archer", id]), "%s : son relief existe" % id)
		var bande := load(Banc.ANIMATION % ["archer", id]) as Texture2D
		var relief := load(Banc.RELIEF % ["archer", id]) as Texture2D
		assert_eq(bande.get_height(), hauteur, "%s : la hauteur de la fiche" % id)
		assert_eq(bande.get_width(), largeur * int(a["images"]), "%s : une image par pose" % id)
		assert_eq(relief.get_size(), bande.get_size(), "%s : un relief par image" % id)
		# Les effets du jeu partent d'une image qui existe, d'un point du sprite.
		for effet: String in ["fleche", "impact"]:
			if a.has(effet):
				assert_between(float(a[effet]["image"]), 0.0, float(a["images"]) - 1.0, "%s : %s pendant l'animation" % [id, effet])
				assert_between(float(a[effet]["x"]), 0.0, float(largeur), "%s : %s part du sprite" % [id, effet])
				assert_between(float(a[effet]["y"]), 0.0, float(hauteur), "%s : %s part du sprite" % [id, effet])
		for effet: String in ["aura", "avance"]:
			if a.has(effet):
				assert_true(float(a[effet]["de"]) < float(a[effet]["a"]) and float(a[effet]["a"]) < float(a["images"]), "%s : %s entre deux images de l'animation" % [id, effet])
	assert_true(par_id["tir"].has("fleche") and par_id["tir_charge"].has("fleche"), "les deux tirs font partir une flèche")
	assert_true(bool(par_id["tir_charge"]["fleche"].get("chargee", false)) and par_id["tir_charge"].has("aura"), "le tir chargé a son aura")
	assert_true(float(par_id["tir_charge"]["aura"]["a"]) < float(par_id["tir_charge"]["fleche"]["image"]), "l'aura grandit avant le lâcher")
	assert_true(par_id["roulade"].has("avance") and par_id["touche"].has("impact"), "la roulade avance, le coup reçu a son éclat")
	# Le pas des images : une boucle par texte saute sa dernière image, une animation simple tient la dernière puis recommence.
	assert_eq(Banc.image_au_temps(0.0, 9, true), 0, "une boucle part de la première image")
	assert_eq(Banc.image_au_temps(0.75, 9, true), 7, "elle avance de dix images par seconde")
	assert_eq(Banc.image_au_temps(0.85, 9, true), 0, "et revient au début sans rejouer la dernière")
	assert_eq(Banc.image_au_temps(0.85, 9, false), 8, "une animation simple va jusqu'à sa dernière image")
	assert_eq(Banc.image_au_temps(1.5, 9, false), 8, "elle la tient un instant")
	assert_eq(Banc.image_au_temps(1.85, 9, false), 0, "puis recommence")
	# Par squelette : la cadence de la fiche, et une boucle qui joue toutes ses images.
	assert_eq(Banc.image_au_temps(1.4, 12, true, 8.0, true), 11, "une boucle entière joue sa dernière image")
	assert_eq(Banc.image_au_temps(1.6, 12, true, 8.0, true), 0, "puis reprend")
	assert_almost(Banc.avancee(0.5, 24, false, 10.0, true), 5.0, "l'avancée compte les images, avec des fractions")
	# La flèche, l'aura et l'éclat se créent.
	var fleche := Banc.Fleche.new()
	fleche.texture = load(Banc.FLECHE % "archer") as Texture2D
	assert_true(fleche.texture.get_width() > 40 and fleche.texture.get_height() <= 9, "une flèche longue et fine")
	assert_true(fleche.vitesse >= 1500.0, "une flèche qui part vite (retour de Gautier)")
	fleche.free()
	var lueur := Banc.Lueur.new()
	lueur.free()
	var eclat := Banc.Eclat.new()
	eclat.free()


func test_ecran_du_banc() -> void:
	assert_true(App.SCREENS.has("banc"), "l'écran du banc d'essai existe")


func test_relief() -> void:
	var image := Banc.provisoire("archer")
	assert_eq(image.get_size(), Vector2i(128, 128), "le dessin provisoire, agrandi huit fois")
	assert_true(image.get_used_rect().size.y > 64, "il n'est pas vide")
	var relief := Banc.relief_de(image)
	assert_eq(relief.get_size(), image.get_size(), "le relief a la taille du sprite")
	var utile := image.get_used_rect()
	var dehors := relief.get_pixel(0, 0)
	assert_almost(dehors.a, 0.0, "hors du sprite, pas de relief")
	# Au cœur du sprite, la surface regarde la caméra ; sur son bord gauche, elle penche vers la gauche.
	var bord_x := -1
	var y := utile.position.y + utile.size.y / 2
	for x in range(image.get_width()):
		if image.get_pixel(x, y).a > 0.5:
			bord_x = x
			break
	assert_true(bord_x >= 0, "le sprite a un bord à mi-hauteur")
	assert_true(relief.get_pixel(bord_x, y).r < 0.45, "le bord gauche penche vers la gauche")
	assert_true(relief.get_pixel(bord_x, y).b > 0.5, "le relief sort de l'image")
