## Le banc d'essai graphique (docs/VISION.md § 4.2) : la fiche d'un personnage à dessiner tient dans les limites de
## PixelLab, l'écran existe, et le relief calculé sur un sprite a la bonne forme.
extends "res://tests/test_case.gd"

const App := preload("res://scenes/app/app.gd")
const Banc := preload("res://scenes/screens/banc_screen.gd")

## Les limites de PixelLab pour une animation (documentation de l'API, novembre 2026).
const COTE_MAX := 256
const PIXELS_MAX := 524288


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
	var ids: Array[String] = []
	for a in fiche["animations"]:
		ids.append(str(a["id"]))
		var images := int(a["images"])
		assert_true(images >= 4 and images <= 16 and images % 2 == 0, "%s : de 4 à 16 images, en nombre pair" % a["id"])
		assert_true(largeur * hauteur * images <= PIXELS_MAX, "%s : dans le budget de pixels d'une animation" % a["id"])
		assert_true(str(a["action"]).length() <= 1000, "%s : une action de 1 000 caractères au plus" % a["id"])
	assert_eq(ids, ["garde", "tir", "tir_charge", "roulade", "touche", "mort", "victoire"] as Array[String], "les sept animations du banc d'essai")
	# Les candidats de la fiche sont des images du jeu, à la taille de la fiche.
	for fichier in fiche.get("candidats", []):
		var chemin_image := Banc.CANDIDAT % ["archer", str(fichier)]
		assert_true(ResourceLoader.exists(chemin_image), "%s : le candidat existe" % fichier)
		var texture := load(chemin_image) as Texture2D
		assert_eq(Vector2i(texture.get_size()), Vector2i(largeur, hauteur), "%s : à la taille de la fiche" % fichier)


func test_animations_de_l_archer() -> void:
	var fiche: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Banc.FICHE % "archer"))
	var largeur := int(fiche["taille"][0])
	var hauteur := int(fiche["taille"][1])
	assert_true(ResourceLoader.exists(Banc.BASE % "archer"), "le sprite retenu existe")
	assert_eq(Vector2i((load(Banc.BASE % "archer") as Texture2D).get_size()), Vector2i(largeur, hauteur), "à la taille de la fiche")
	for a in fiche["animations"]:
		var id := str(a["id"])
		assert_true(ResourceLoader.exists(Banc.ANIMATION % ["archer", id]), "%s : la bande d'images existe" % id)
		assert_true(ResourceLoader.exists(Banc.RELIEF % ["archer", id]), "%s : son relief existe" % id)
		var bande := load(Banc.ANIMATION % ["archer", id]) as Texture2D
		var relief := load(Banc.RELIEF % ["archer", id]) as Texture2D
		assert_eq(bande.get_height(), hauteur, "%s : la hauteur de la fiche" % id)
		assert_eq(bande.get_width() % largeur, 0, "%s : un nombre entier d'images" % id)
		# PixelLab rend la pose de départ puis les images demandées.
		assert_eq(bande.get_width() / largeur, int(a["images"]) + 1, "%s : la pose puis ses images" % id)
		assert_eq(relief.get_size(), bande.get_size(), "%s : un relief par image" % id)
		# Une flèche part d'une image qui existe, d'un point du sprite.
		if a.has("fleche"):
			assert_between(float(a["fleche"]["image"]), 1.0, float(a["images"]), "%s : la flèche part pendant l'animation" % id)
			assert_between(float(a["fleche"]["x"]), 0.0, float(largeur), "%s : la flèche part du sprite" % id)
			assert_between(float(a["fleche"]["y"]), 0.0, float(hauteur), "%s : la flèche part du sprite" % id)
	assert_true(fiche["animations"][1].has("fleche") and fiche["animations"][2].has("fleche"), "les deux tirs font partir une flèche")
	# Le pas des images : une boucle saute sa dernière image, une animation simple tient la dernière puis recommence.
	assert_eq(Banc.image_au_temps(0.0, 9, true), 0, "une boucle part de la première image")
	assert_eq(Banc.image_au_temps(0.75, 9, true), 7, "elle avance de dix images par seconde")
	assert_eq(Banc.image_au_temps(0.85, 9, true), 0, "et revient au début sans rejouer la dernière")
	assert_eq(Banc.image_au_temps(0.85, 9, false), 8, "une animation simple va jusqu'à sa dernière image")
	assert_eq(Banc.image_au_temps(1.5, 9, false), 8, "elle la tient un instant")
	assert_eq(Banc.image_au_temps(1.85, 9, false), 0, "puis recommence")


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
