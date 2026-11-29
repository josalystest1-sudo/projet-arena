## Le combat de profil (docs/VISION.md § 4.2) : un personnage dessiné joue ses animations dans l'arène, les autres
## gardent leur dessin provisoire ; les deux camps se font face, à gauche et à droite.
extends "res://tests/test_case.gd"

const Combat := preload("res://scenes/combat/combat_screen.gd")


func test_animations_de_combat() -> void:
	var archer := PersoAnime.pour("archer")
	assert_true(archer != null, "l'Archer a ses animations dessinées")
	assert_true(PersoAnime.pour("guerrier") == null, "le Guerrier garde son dessin provisoire")
	assert_true(PersoAnime.pour("") == null, "pas de sprite, pas d'animation")
	for nom: String in ["garde", "tir", "tir_charge", "touche", "mort", "victoire"]:
		assert_true(archer.animations.has(nom), "%s : l'animation existe" % nom)
	# En combat, un tour reste court : un tir en moins d'une seconde, une Clé en moins de deux.
	assert_true(archer.duree("tir") <= 1.0, "le tir basique tient en une seconde")
	assert_true(archer.duree("tir_charge") <= 2.0, "le tir chargé en deux")
	assert_true(archer.instant_fleche("tir") > 0.0 and archer.instant_fleche("tir") < archer.duree("tir"), "la flèche part pendant le tir")
	assert_true(archer.instant_fleche("garde") < 0.0, "pas de flèche au repos")
	# Les images : la garde tourne en boucle, un tir s'arrête sur sa dernière image.
	var garde: Dictionary = archer.animations["garde"]
	assert_eq(archer.image("garde", float(garde["images"]) / float(garde["ips"]) + 0.01), 0, "la garde reprend au début")
	assert_eq(archer.image("tir", 99.0), int(archer.animations["tir"]["images"]) - 1, "le tir tient sa dernière image")
	assert_eq(archer.image("tir", 0.0), int(archer.animations["tir"]["de"]), "en combat, le tir commence l'arc déjà levé")
	assert_true(archer.finie("tir", 99.0) and not archer.finie("garde", 99.0), "une boucle ne finit pas")


func test_vue_d_un_personnage_dessine() -> void:
	var v := UnitView.make("a1", "archer", "Toi", 7.5, true)
	assert_true(v.anime != null, "la vue de l'Archer est animée")
	assert_almost(v.cote_sprite(), 128.0, "ses images sont à l'échelle 1")
	assert_eq(v.animation, "garde", "au repos, la garde")
	var geste := v.agir(false, true)
	assert_eq(v.animation, "tir", "il tire")
	assert_true(bool(geste["fleche"]) and float(geste["depart"]) < float(geste["duree"]), "la flèche part pendant le geste")
	v._process(2.0)
	assert_eq(v.animation, "garde", "puis revient en garde")
	assert_eq(str(v.agir(true, true)["animation"]), "tir_charge", "une Clé : le tir chargé")
	v._process(3.0)
	v.subir()
	assert_eq(v.animation, "touche", "un coup reçu se voit")
	v.tomber()
	assert_true(v.ko and v.animation == "mort", "il tombe")
	v._process(5.0)
	assert_eq(v.animation, "mort", "et reste à terre")
	assert_almost(v.feter(), 0.0, "un personnage à terre ne fête rien")
	# La flèche part devant un allié (à droite), devant un ennemi (à gauche, son image est retournée).
	var ennemi := UnitView.make("b1", "archer", "Lui", 6.5, false)
	assert_true(v.point_fleche("tir").x - v.position.x > v.size.x / 2.0, "la flèche d'un allié part vers la droite")
	assert_true(ennemi.point_fleche("tir").x - ennemi.position.x < ennemi.size.x / 2.0, "celle d'un ennemi vers la gauche")
	assert_true(ennemi.feter() > 0.0 and ennemi.animation == "victoire", "un vainqueur fête la victoire")
	# Un dessin provisoire : pas d'animation, un pas en avant.
	var guerrier := UnitView.make("a2", "guerrier", "Iris", 6.0, true)
	assert_true(guerrier.anime == null, "le Guerrier reste provisoire")
	assert_true(not bool(guerrier.agir(false, true)["fleche"]), "il ne tire pas de flèche")
	assert_almost(guerrier.jouer_anim("tir"), 0.0, "et n'a pas d'animation à jouer")
	for vue: UnitView in [v, ennemi, guerrier]:
		vue.free()


func test_arene_de_profil() -> void:
	# Ton trio à gauche, l'adversaire à droite ; chacun dans l'arène.
	for id: String in ["a1", "a2", "a3"]:
		assert_true(float(Combat.PLACES[id][0]) < 0.5, "%s est à gauche" % id)
	for id: String in ["b1", "b2", "b3"]:
		assert_true(float(Combat.PLACES[id][0]) > 0.5, "%s est à droite" % id)
	assert_true(float(Combat.PLACES["a1"][0]) > float(Combat.PLACES["a2"][0]), "le joueur est devant ses Échos")
	for nombre in Combat.PLACES_MONSTRES:
		var places: Array = Combat.PLACES_MONSTRES[nombre]
		assert_eq(places.size(), int(nombre), "%d monstres : %d places" % [nombre, nombre])
		for place in places:
			assert_true(float(place[0]) > 0.55 and float(place[0]) < 0.95, "un monstre est à droite, dans l'arène")
			assert_between(float(place[1]), 0.15, 0.85, "et à une hauteur visible")
