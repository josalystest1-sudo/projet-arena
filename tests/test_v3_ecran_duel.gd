## L'écran d'essai du duel (docs/REFONTE.md § 10, étape 6) : il existe, il sait dire ce que fait une action avec ses
## vrais chiffres, et la vue d'un personnage sait montrer une barre d'ultime.
extends "res://tests/test_case.gd"

const App := preload("res://scenes/app/app.gd")
const Duel := preload("res://scenes/screens/duel_screen.gd")

var d := DuelDonnees.defaut()


func test_ecran_du_duel() -> void:
	assert_true(App.SCREENS.has("duel"), "l'écran du duel existe")
	assert_true(App.SANS_NAV.has("duel"), "il prend tout l'écran, sans la barre du bas")
	assert_eq(Duel.BOUTONS.size(), 6, "six boutons : trois sorts, la base, le sort fort, l'ultime")
	for action: String in Duel.BOUTONS:
		assert_true(DuelDonnees.ACTIONS.has(action), "%s est une action du kit" % action)
	var frise := Duel.Frise.new()
	frise.tours = [{"nom": "Toi", "allie": true}, {"nom": "Guerrier", "allie": false}]
	assert_eq(frise.tours.size(), 2, "la frise prend les prochains tours")
	frise.free()


func test_resume_d_une_action() -> void:
	var archer: Dictionary = d.classes["archer"]
	var puissance := float(archer["puissance"])
	assert_eq(Duel.resume(archer["kit"]["base"], puissance, d), "52 dégâts", "l'attaque de base avec ses vrais chiffres")
	assert_eq(Duel.resume(archer["kit"]["s3"], puissance, d), "55 dégâts · brûlure 19 × 3 tours", "la flèche enflammée")
	assert_eq(Duel.resume(archer["kit"]["s2"], puissance, d), "73 dégâts à tous", "un sort de zone le dit")
	assert_true(Duel.resume(archer["kit"]["fort"], puissance, d).ends_with("ne s'esquive pas"), "le tir chargé ne s'esquive pas")
	var pretre: Dictionary = d.classes["pretre"]
	assert_eq(Duel.resume(pretre["kit"]["s1"], float(pretre["puissance"]), d), "90 dégâts · lui rend 50 % des dégâts", "le Prêtre se soigne en frappant")
	var guerrier: Dictionary = d.classes["guerrier"]
	assert_eq(Duel.resume(guerrier["kit"]["fort"], float(guerrier["puissance"]), d), "46 dégâts · étourdi 1 tour", "le coup de bouclier assomme")
	for id in d.ordre_classes:
		for action: String in DuelDonnees.ACTIONS:
			assert_true(Duel.resume(d.classes[id]["kit"][action], 1.0, d) != "", "%s, %s : une ligne" % [id, action])


func test_barre_d_ultime_sur_la_vue() -> void:
	var v := UnitView.make("a1", "archer", "Toi", 7.5, true)
	assert_true(v.barre_ultime < 0.0, "pas de barre par défaut : l'ancien combat n'en a pas")
	var sans := v._rect_pastille(0).position.y
	v.barre_ultime = 40.0
	assert_true(v._rect_pastille(0).position.y > sans, "avec la barre, les pastilles descendent d'un cran")
	v.free()
