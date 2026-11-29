## Le moteur du duel (docs/SPEC-COMBAT-V3.md) : la frise à la vitesse, les recharges, le hasard à graine, les
## altérations, la barre d'ultime, la mort subite, les monstres et la copie d'un joueur, le budget des actions.
extends "res://tests/test_case.gd"

var d := DuelDonnees.defaut()


func _kit(extra: Dictionary = {}) -> Dictionary:
	var kit := {
		"base": {"nom": "Coup", "effets": [{"type": "degats", "valeur": 50, "cible": "un_ennemi"}]},
		"s1": {"nom": "Frappe", "effets": [{"type": "degats", "valeur": 100, "cible": "un_ennemi"}]},
		"s2": {"nom": "Balayage", "effets": [{"type": "degats", "valeur": 77, "cible": "tous_les_ennemis"}]},
		"s3": {"nom": "Soin", "effets": [{"type": "soin", "valeur": 110, "cible": "soi"}]},
		"fort": {"nom": "Coup lourd", "effets": [{"type": "degats", "valeur": 170, "cible": "un_ennemi"}]},
		"ultime": {"nom": "Final", "effets": [{"type": "degats", "valeur": 260, "cible": "un_ennemi"}]},
	}
	for cle in extra:
		kit[cle] = extra[cle]
	return kit


## Un combattant d'essai : 1 000 PV, vitesse 100, ni critique ni esquive (rien ne dépend du hasard, sauf demande).
func _perso(nom: String, reglages: Dictionary = {}, kit: Dictionary = {}) -> Dictionary:
	var f := {"nom": nom, "pv": 1000.0, "puissance": 1.0, "vitesse": 100.0, "critique": 0.0, "esquive": 0.0, "kit": _kit(kit), "passifs": []}
	for cle in reglages:
		f[cle] = reglages[cle]
	return f


func _duel(a: Dictionary = {}, b: Dictionary = {}, graine: int = 1, kit_a: Dictionary = {}, kit_b: Dictionary = {}) -> DuelEtat:
	return DuelRegles.nouveau([_perso("A", a, kit_a)], [_perso("B", b, kit_b)], 1, graine, d)


## Un sort d'essai qui pose une altération sur l'ennemi, sans recharge.
func _sort(nom: String, tours: int = 1) -> Dictionary:
	return {"nom": nom, "recharge": 0, "effets": [{"type": "etat", "nom": nom, "tours": tours, "cible": "un_ennemi"}]}


## Ouvre les tours jusqu'à ce que `id` doive agir ; les autres font leur attaque de base. Rend faux si le combat finit.
func _jusqu_a(e: DuelEtat, id: String) -> bool:
	for _i in range(200):
		var t := DuelRegles.debut_tour(e, d)
		if str(t["id"]) == "":
			return false
		if not bool(t["joue"]):
			continue
		if str(t["id"]) == id:
			return true
		var x := DuelRegles.action_par_defaut(e, str(t["id"]), d)
		DuelRegles.agir(e, str(t["id"]), str(x["action"]), str(x["cible"]), d)
	return false


func _jouer(e: DuelEtat, id: String, action: String) -> bool:
	if not _jusqu_a(e, id):
		return false
	var possibles := DuelRegles.cibles(e, id, action, d)
	return DuelRegles.agir(e, id, action, possibles[0] if not possibles.is_empty() else "", d)


func _evenements(e: DuelEtat, type: String) -> Array:
	return e.journal.filter(func(ev): return str(ev["type"]) == type)


func test_donnees_du_duel() -> void:
	assert_eq(d.erreurs.size(), 0, "les données du duel se lisent sans erreur : %s" % str(d.erreurs))
	assert_eq(d.alterations.size(), 21, "vingt et une altérations")
	for nom: String in ["endormi", "ralenti", "hate", "vulnerable", "confus"]:
		assert_true(d.alterations.has(nom), "%s existe" % nom)
	assert_eq(int(d.regles["recharges"]["standard"]), 3, "un sort standard se recharge en trois tours")
	assert_eq(int(d.regles["recharges"]["fort"]), 6, "le sort fort en six")
	assert_eq(int(d.regles["chrono"]), 15, "quinze secondes pour choisir")


func test_frise_a_la_vitesse() -> void:
	# 20 % plus rapide : six tours quand l'autre en joue cinq.
	var e := _duel({"vitesse": 120.0}, {"vitesse": 100.0})
	var frise := DuelRegles.frise(e, 11, d)
	assert_eq(frise[0], "a1", "le plus rapide ouvre le combat")
	assert_eq(frise.count("a1"), 6, "six tours pour le plus rapide")
	assert_eq(frise.count("b1"), 5, "cinq pour l'autre")
	# La frise dit vrai : les tours joués suivent le même ordre.
	var joues: Array[String] = []
	for _i in range(11):
		var t := DuelRegles.debut_tour(e, d)
		joues.append(str(t["id"]))
		if DuelRegles.disponible(e, str(t["id"]), "s3", d):
			DuelRegles.agir(e, str(t["id"]), "s3", "", d)
		else:
			DuelRegles.agir(e, str(t["id"]), "base", "b1" if str(t["id"]) == "a1" else "a1", d)
	assert_eq(joues, frise, "les tours joués suivent la frise")
	# À vitesse égale, on alterne, et le premier est tiré une fois pour toutes avec la graine.
	var egal := DuelRegles.frise(_duel({}, {}, 5), 6, d)
	assert_true(egal[0] != egal[1] and egal[0] == egal[2] and egal[1] == egal[3], "à vitesse égale, chacun son tour")
	assert_eq(DuelRegles.frise(_duel({}, {}, 5), 6, d), egal, "la même graine donne le même premier")
	var premiers := {}
	for graine in range(1, 30):
		premiers[DuelRegles.frise(_duel({}, {}, graine), 1, d)[0]] = true
	assert_eq(premiers.size(), 2, "selon la graine, l'un ou l'autre commence")


func test_recharges() -> void:
	var e := _duel({"vitesse": 101.0})
	assert_true(_jouer(e, "a1", "s1"), "il lance son sort")
	assert_almost(float(e.c("b1")["pv"]), 900.0, "100 dégâts au niveau 1")
	for tour in range(2):
		assert_true(_jusqu_a(e, "a1"), "son tour revient")
		assert_false(DuelRegles.disponible(e, "a1", "s1", d), "le sort se recharge encore (tour %d)" % (tour + 1))
		assert_eq(DuelRegles.empeche(e, "a1", "s1", d), "recharge", "et le moteur dit pourquoi")
		assert_true(DuelRegles.disponible(e, "a1", "base", d), "l'attaque de base est toujours là")
		DuelRegles.agir(e, "a1", "base", "b1", d)
	assert_true(_jusqu_a(e, "a1"), "troisième tour")
	assert_true(DuelRegles.disponible(e, "a1", "s1", d), "le sort est rechargé au bout de trois tours")
	assert_false(DuelRegles.agir(e, "b1", "base", "a1", d), "on ne joue pas hors de son tour")
	# Le niveau grandit les PV et les valeurs du même pas : le combat dure autant.
	var haut := DuelRegles.nouveau([_perso("A", {"vitesse": 101.0})], [_perso("B")], 11, 1, d)
	assert_almost(float(haut.c("b1")["pv_max"]), 1500.0, "PV × 1,5 au niveau 11")
	_jouer(haut, "a1", "s1")
	assert_almost(float(haut.c("b1")["pv"]), 1350.0, "dégâts × 1,5 au niveau 11")


func test_hasard_a_graine() -> void:
	# Critique à 50 % (le plafond), esquive à 40 % (le plafond) : sur beaucoup de graines, on retrouve ces parts.
	var critiques := 0
	var esquives := 0
	for graine in range(1, 301):
		var e := _duel({"vitesse": 101.0, "critique": 0.9}, {"esquive": 0.9}, graine)
		assert_almost(float(e.c("a1")["critique"]), 0.5, "le critique est plafonné")
		assert_almost(float(e.c("b1")["esquive"]), 0.4, "l'esquive est plafonnée")
		_jouer(e, "a1", "s1")
		if not _evenements(e, "esquive").is_empty():
			esquives += 1
			assert_almost(float(e.c("b1")["pv"]), 1000.0, "un coup esquivé ne fait rien")
		elif bool(_evenements(e, "degats")[0]["critique"]):
			critiques += 1
			assert_almost(float(e.c("b1")["pv"]), 850.0, "un critique fait une fois et demie les dégâts")
	assert_between(float(esquives) / 300.0, 0.3, 0.5, "environ 40 % d'esquives")
	assert_between(float(critiques) / float(300 - esquives), 0.38, 0.62, "environ 50 % de critiques sur les coups qui touchent")
	# L'ultime touche toujours, sans critique ; un sort inesquivable aussi.
	var sur := _duel({"vitesse": 101.0, "critique": 0.5}, {"esquive": 0.4}, 3, {"s1": {"nom": "Tir sûr", "inesquivable": true, "effets": [{"type": "degats", "valeur": 100, "cible": "un_ennemi"}]}})
	sur.c("a1")["barre"] = 100.0
	_jouer(sur, "a1", "ultime")
	assert_almost(float(sur.c("b1")["pv"]), 740.0, "l'ultime : 260, ni esquive ni critique")
	# Mêmes entrées, même résultat ; une autre graine, un autre combat.
	var journaux: Array[String] = []
	for graine: int in [7, 7, 8]:
		var e := _duel({"critique": 0.3, "esquive": 0.2}, {"critique": 0.3, "esquive": 0.2}, graine)
		while not e.fini:
			var t := DuelRegles.debut_tour(e, d)
			if bool(t["joue"]):
				var x := DuelIA.choisir(e, str(t["id"]), d)
				DuelRegles.agir(e, str(t["id"]), str(x["action"]), str(x["cible"]), d)
		journaux.append(JSON.stringify(e.journal))
	assert_eq(journaux[0], journaux[1], "la même graine rejoue exactement le même combat")
	assert_ne(journaux[0], journaux[2], "une autre graine donne un autre combat")


func test_pertes_de_tour() -> void:
	# Étourdi : il perd son prochain tour, puis rejoue. Un coup ne le réveille pas.
	var e := _duel({"vitesse": 101.0}, {}, 1, {"s1": _sort("etourdi", 1)})
	_jouer(e, "a1", "s1")
	var t := DuelRegles.debut_tour(e, d)
	assert_true(str(t["id"]) == "b1" and not bool(t["joue"]), "étourdi : son tour passe")
	assert_eq(str(_evenements(e, "perd_tour")[0]["detail"]), "etourdi", "le journal dit pourquoi")
	_jouer(e, "a1", "base")
	t = DuelRegles.debut_tour(e, d)
	assert_true(str(t["id"]) == "b1" and bool(t["joue"]), "au tour suivant il rejoue")
	# Endormi : il perd ses tours, mais un coup le réveille.
	var dort := _duel({"vitesse": 101.0}, {}, 1, {"s1": _sort("endormi", 5)})
	_jouer(dort, "a1", "s1")
	assert_eq(int(dort.c("b1")["alterations"]["endormi"]["tours"]), 2, "le sommeil dure deux tours au plus")
	t = DuelRegles.debut_tour(dort, d)
	assert_false(bool(t["joue"]), "endormi : son tour passe")
	_jouer(dort, "a1", "base")
	assert_false(dort.a("b1", "endormi"), "un coup le réveille")
	assert_eq(_evenements(dort, "reveil").size(), 1, "et le journal le dit")
	# Deux tours perdus de suite : immunisé pendant ses deux tours suivants.
	var acharne := _duel({"vitesse": 101.0}, {}, 1, {"s1": _sort("etourdi", 1)})
	_jouer(acharne, "a1", "s1")
	_jouer(acharne, "a1", "s1")
	assert_eq(_evenements(acharne, "perd_tour").size(), 1, "un premier tour perdu")
	_jouer(acharne, "a1", "s1")
	assert_eq(_evenements(acharne, "perd_tour").size(), 2, "un second, de suite")
	assert_eq(int(acharne.c("b1")["immunite"]), 2, "il est immunisé")
	assert_false(acharne.a("b1", "etourdi"), "le nouvel étourdissement ne prend pas")
	t = DuelRegles.debut_tour(acharne, d)
	assert_true(str(t["id"]) == "b1" and bool(t["joue"]), "il joue enfin")
	DuelRegles.agir(acharne, "b1", "base", "a1", d)
	assert_eq(int(acharne.c("b1")["immunite"]), 1, "l'immunité s'use quand il joue")


func test_alterations_qui_genent() -> void:
	# Gelé : seulement l'attaque de base. Silencié : ni sort fort ni ultime. Provoqué : ni soin ni protection.
	for cas: Array in [["gele", ["s1", "s3", "fort"], ["base"]], ["silencie", ["fort", "ultime"], ["base", "s1"]], ["provoque", ["s3"], ["base", "s1", "fort"]]]:
		var e := _duel({"vitesse": 101.0}, {}, 1, {"s1": _sort(str(cas[0]), 1)})
		e.c("b1")["barre"] = 100.0
		_jouer(e, "a1", "s1")
		assert_true(_jusqu_a(e, "b1"), "%s : il joue quand même" % cas[0])
		for action: String in cas[1]:
			assert_false(DuelRegles.disponible(e, "b1", action, d), "%s : pas de %s" % [cas[0], action])
		for action: String in cas[2]:
			assert_true(DuelRegles.disponible(e, "b1", action, d), "%s : %s reste possible" % [cas[0], action])
		DuelRegles.agir(e, "b1", "base", "a1", d)
		assert_false(e.a("b1", str(cas[0])), "%s : fini après un tour" % cas[0])
	# Désarmé : ses dégâts directs sont divisés par deux. Vulnérable : il subit un quart de dégâts en plus.
	var desarme := _duel({"vitesse": 101.0}, {}, 1, {"s1": _sort("desarme", 2)})
	_jouer(desarme, "a1", "s1")
	_jouer(desarme, "b1", "s1")
	assert_almost(float(desarme.c("a1")["pv"]), 950.0, "désarmé : 50 au lieu de 100")
	var vulnerable := _duel({"vitesse": 101.0}, {}, 1, {"s1": _sort("vulnerable", 3)})
	_jouer(vulnerable, "a1", "s1")
	_jouer(vulnerable, "a1", "fort")
	assert_almost(float(vulnerable.c("b1")["pv"]), 787.0, "vulnérable : 170 × 1,25 = 213")
	# Égaré : ses recharges en cours s'allongent d'un tour.
	var egare := _duel({"vitesse": 99.0}, {}, 1, {}, {"s1": {"nom": "Égarement", "recharge": 0, "effets": [{"type": "egare", "cible": "un_ennemi"}]}})
	_jouer(egare, "a1", "s1")
	assert_eq(int(egare.c("a1")["recharges"]["s1"]), 3, "trois tours de recharge")
	_jouer(egare, "b1", "s1")
	assert_eq(int(egare.c("a1")["recharges"]["s1"]), 4, "égaré : un de plus")
	# Enraciné : plus d'esquive. Aveuglé : une chance sur deux de rater.
	var esquives := 0
	var rates := 0
	for graine in range(1, 201):
		var racine := _duel({"vitesse": 101.0}, {"esquive": 0.4}, graine, {"s1": _sort("enracine", 3)})
		racine.c("b1")["alterations"]["enracine"] = {"tours": 3, "valeur": 0.0, "source": "a1"}
		_jouer(racine, "a1", "fort")
		esquives += _evenements(racine, "esquive").size()
		var aveugle := _duel({"vitesse": 101.0}, {}, graine)
		aveugle.c("a1")["alterations"]["aveugle"] = {"tours": 3, "valeur": 0.0, "source": "b1"}
		_jouer(aveugle, "a1", "s1")
		rates += _evenements(aveugle, "rate").size()
	assert_eq(esquives, 0, "enraciné : il n'esquive plus")
	assert_between(float(rates) / 200.0, 0.38, 0.62, "aveuglé : la moitié des coups ratent")


func test_vitesse_qui_change() -> void:
	# Ralenti : ses tours reviennent moins souvent, et la frise le montre tout de suite.
	var e := _duel({"vitesse": 101.0}, {}, 1, {"s1": _sort("ralenti", 4)})
	var avant := DuelRegles.frise(e, 20, d).count("b1")
	var attente := float(e.c("b1")["prochain"])
	_jouer(e, "a1", "s1")
	assert_almost(DuelRegles.vitesse(e, "b1", d), 70.0, "ralenti : 30 % de vitesse en moins")
	assert_true(float(e.c("b1")["prochain"]) > attente, "son tour recule")
	assert_true(DuelRegles.frise(e, 20, d).count("b1") < avant, "il apparaît moins souvent dans la frise")
	# Hâte sur soi : elle dure bien le nombre de tours annoncé (elle ne s'use pas le tour où on la lance).
	var presse := _duel({"vitesse": 101.0}, {}, 1, {"s1": {"nom": "Hâte", "recharge": 0, "effets": [{"type": "etat", "nom": "hate", "tours": 2, "cible": "soi"}]}})
	_jouer(presse, "a1", "s1")
	assert_eq(int(presse.c("a1")["alterations"]["hate"]["tours"]), 2, "deux tours pleins devant lui")
	assert_almost(DuelRegles.vitesse(presse, "a1", d), 131.3, "hâte : 30 % de vitesse en plus")
	_jouer(presse, "a1", "base")
	_jouer(presse, "a1", "base")
	assert_false(presse.a("a1", "hate"), "finie après ses deux tours")


func test_confus() -> void:
	var autres := 0
	for graine in range(1, 301):
		var e := _duel({"vitesse": 101.0}, {}, graine)
		e.c("a1")["alterations"]["confus"] = {"tours": 3, "valeur": 0.0, "source": "b1"}
		e.c("a1")["barre"] = 100.0
		_jouer(e, "a1", "s1")
		var jouee := str(_evenements(e, "action")[0]["detail"])
		assert_ne(jouee, "ultime", "confus : jamais l'ultime à sa place")
		if jouee != "s1":
			autres += 1
			assert_eq(_evenements(e, "confus").size(), 1, "le journal dit qu'il s'est trompé")
	assert_between(float(autres) / 300.0, 0.23, 0.44, "confus : une fois sur trois, une autre action")


func test_alterations_qui_rongent() -> void:
	var feu := {"nom": "Brûlure", "effets": [{"type": "degats", "valeur": 40, "cible": "un_ennemi"}, {"type": "dot", "sous_type": "brulure", "par_tour": 20, "tours": 3, "cible": "un_ennemi"}]}
	var e := _duel({"vitesse": 101.0}, {}, 1, {"s1": feu})
	_jouer(e, "a1", "s1")
	assert_almost(float(e.c("b1")["pv"]), 960.0, "le coup d'abord")
	for tour in range(3):
		assert_true(_jusqu_a(e, "b1"), "son tour")
		assert_almost(float(e.c("b1")["pv"]), 960.0 - 20.0 * (tour + 1) - 50.0 * tour, "la brûlure ronge au début de son tour (%d)" % (tour + 1))
		DuelRegles.agir(e, "b1", "base", "a1", d)
		_jouer(e, "a1", "base")
	assert_false(e.a("b1", "brulure"), "finie après trois tours")
	assert_eq(_evenements(e, "tick").size(), 3, "trois fois")
	# Brûlure : ses barrières sont divisées par deux. Poison : ses soins aussi. Saignement : il passe la barrière.
	var b := _duel({"vitesse": 99.0}, {}, 1, {"s1": {"nom": "Mur", "effets": [{"type": "barriere", "valeur": 100, "cible": "soi"}]}})
	b.c("a1")["alterations"]["brulure"] = {"tours": 9, "valeur": 0.0, "source": "b1"}
	_jouer(b, "a1", "s1")
	assert_almost(float(b.c("a1")["barriere"]["valeur"]), 50.0, "barrière divisée par deux sous la brûlure")
	var p := _duel({"vitesse": 101.0})
	p.c("a1")["pv"] = 500.0
	p.c("a1")["alterations"]["poison"] = {"tours": 9, "valeur": 0.0, "source": "b1"}
	_jouer(p, "a1", "s3")
	assert_almost(float(p.c("a1")["pv"]), 554.0, "soin divisé par deux sous le poison (500, moins 1 de poison, plus 55)")
	var s := _duel({"vitesse": 101.0}, {}, 1, {"s1": {"nom": "Entaille", "effets": [{"type": "dot", "sous_type": "saignement", "par_tour": 30, "tours": 2, "cible": "un_ennemi"}]}})
	s.c("b1")["barriere"] = {"valeur": 500.0, "tours": 9}
	_jouer(s, "a1", "s1")
	_jusqu_a(s, "b1")
	assert_almost(float(s.c("b1")["pv"]), 970.0, "le saignement passe la barrière")
	assert_almost(float(s.c("b1")["barriere"]["valeur"]), 500.0, "qui reste entière")
	# La barrière absorbe un coup ; Renfort et Affaiblissement changent les dégâts.
	DuelRegles.agir(s, "b1", "base", "a1", d)
	_jouer(s, "a1", "fort")
	assert_almost(float(s.c("b1")["barriere"]["valeur"]), 330.0, "la barrière absorbe 170")
	var r := _duel({"vitesse": 101.0}, {}, 1, {"s1": {"nom": "Élan", "recharge": 0, "effets": [{"type": "renfort", "pourcent": 30, "tours": 2, "cible": "soi"}, {"type": "degats", "valeur": 100, "cible": "un_ennemi"}]}})
	_jouer(r, "a1", "s1")
	assert_almost(float(r.c("b1")["pv"]), 870.0, "le renfort posé juste avant le coup compte déjà : 100 × 1,3")
	_jouer(r, "a1", "fort")
	assert_almost(float(r.c("b1")["pv"]), 870.0 - 221.0, "encore renforcé au tour suivant : 170 × 1,3 = 221")


func test_barre_d_ultime() -> void:
	var e := _duel({"vitesse": 101.0})
	assert_eq(DuelRegles.empeche(e, "a1", "ultime", d), "barre", "pas d'ultime tant que la barre n'est pas pleine")
	_jouer(e, "a1", "s1")
	assert_almost(float(e.c("b1")["barre"]), 10.0, "perdre 10 % de sa vie donne 10 points")
	assert_almost(float(e.c("a1")["barre"]), 10.0, "enlever 10 % de la vie adverse aussi")
	# Une altération sans dégâts ne donne rien ; les dégâts absorbés par une barrière non plus.
	var sec := _duel({"vitesse": 101.0}, {}, 1, {"s1": _sort("etourdi", 1)})
	sec.c("b1")["barriere"] = {"valeur": 500.0, "tours": 9}
	_jouer(sec, "a1", "s1")
	_jouer(sec, "a1", "fort")
	assert_almost(float(sec.c("a1")["barre"]) + float(sec.c("b1")["barre"]), 0.0, "étourdir et taper dans une barrière ne chargent rien")
	# Une altération qui ronge charge les deux barres.
	var feu := _duel({"vitesse": 101.0}, {}, 1, {"s1": {"nom": "Brûlure", "effets": [{"type": "dot", "sous_type": "brulure", "par_tour": 50, "tours": 2, "cible": "un_ennemi"}]}})
	_jouer(feu, "a1", "s1")
	_jusqu_a(feu, "b1")
	assert_almost(float(feu.c("a1")["barre"]), 5.0, "la brûlure charge celui qui l'a posée")
	assert_almost(float(feu.c("b1")["barre"]), 5.0, "et celui qui la subit")
	# Pleine : l'ultime est disponible, une seule fois.
	e.c("a1")["barre"] = 100.0
	assert_true(_jusqu_a(e, "a1"), "son tour")
	assert_true(DuelRegles.disponible(e, "a1", "ultime", d), "barre pleine : l'ultime est là")
	assert_true(DuelRegles.actions(e, "a1", d).has("base"), "rien n'oblige à le lancer")
	DuelRegles.agir(e, "a1", "ultime", "b1", d)
	assert_true(bool(e.c("a1")["ultime_lance"]) and is_zero_approx(float(e.c("a1")["barre"])), "lancé : la barre disparaît")
	_jouer(e, "a1", "base")
	assert_almost(float(e.c("a1")["barre"]), 0.0, "elle ne se recharge plus")
	assert_eq(DuelRegles.empeche(e, "a1", "ultime", d), "deja lance", "une seule fois par combat")
	# À force égale, les barres sont pleines vers le milieu du combat.
	var long := _duel({"vitesse": 101.0})
	while float(long.c("a1")["barre"]) < 100.0 and not long.fini:
		_jouer(long, "a1", "base")
	assert_between(float(long.c("a1")["pv"]) / 1000.0, 0.4, 0.6, "pleine quand il reste environ la moitié de la vie")


func test_mort_subite_et_temps_ecoule() -> void:
	var doux := {"base": {"nom": "Pichenette", "effets": [{"type": "degats", "valeur": 1, "cible": "un_ennemi"}]}}
	var e := _duel({"vitesse": 101.0}, {}, 1, doux, doux)
	# Le temps écoulé : l'attaque de base sur l'adversaire.
	_jusqu_a(e, "a1")
	var defaut := DuelRegles.action_par_defaut(e, "a1", d)
	assert_true(str(defaut["action"]) == "base" and str(defaut["cible"]) == "b1", "temps écoulé : l'attaque de base")
	DuelRegles.agir(e, "a1", "base", "b1", d)
	while e.manche() < 12 and not e.fini:
		_jouer(e, "a1", "base")
	while not e.fini:
		_jouer(e, "a1", "base")
	var pertes := _evenements(e, "mort_subite")
	assert_true(pertes.size() >= 4, "passé la manche 12, chacun perd de la vie à chaque tour")
	assert_true(float(pertes[0]["temps"]) >= 11.0, "pas de mort subite avant la manche 12")
	assert_almost(float(pertes[0]["valeur"]), 50.0, "5 % des PV max d'abord")
	assert_true(float(pertes[pertes.size() - 1]["valeur"]) > float(pertes[0]["valeur"]), "puis de plus en plus")
	assert_true(e.manche() <= 20, "le combat ne s'éternise pas")
	assert_true(e.vainqueur in ["a", "b"], "et il a un vainqueur")


func test_monstres_et_copie() -> void:
	# Un monstre suit sa suite d'actions ; quand l'action prévue se recharge, il fait son attaque de base.
	var monstre := _perso("Loup", {"sequence": ["s1", "s1", "base"]})
	(monstre["kit"] as Dictionary).erase("ultime")
	var e := DuelRegles.nouveau([_perso("A", {"vitesse": 99.0})], [monstre], 1, 1, d)
	var jouees: Array[String] = []
	for _i in range(3):
		_jusqu_a(e, "b1")
		var x := DuelIA.choisir(e, "b1", d)
		jouees.append(str(x["action"]))
		DuelRegles.agir(e, "b1", str(x["action"]), str(x["cible"]), d)
	assert_eq(jouees, ["s1", "base", "base"] as Array[String], "sa suite : le sort, puis la base tant qu'il se recharge, puis la base prévue")
	assert_almost(float(e.c("b1")["barre"]), 0.0, "un monstre sans ultime n'a pas de barre")
	# La copie d'un joueur : l'ultime dès qu'il est prêt, sinon le sort fort, sinon un sort utile.
	var duel := _duel({"vitesse": 101.0})
	_jusqu_a(duel, "a1")
	assert_eq(str(DuelIA.choisir(duel, "a1", d)["action"]), "fort", "le sort fort d'abord")
	duel.c("a1")["barre"] = 100.0
	assert_eq(str(DuelIA.choisir(duel, "a1", d)["action"]), "ultime", "l'ultime dès qu'il est prêt")
	assert_almost(DuelIA.utilite(duel, "a1", "s3", d), 0.0, "pas de soin à pleine vie")
	# Seul contre trois : un sort de zone touche tout le monde, la barre compte la vie de tout le camp d'en face.
	var meute := DuelRegles.nouveau([_perso("A", {"vitesse": 130.0})], [_perso("L1", {"pv": 200.0}), _perso("L2", {"pv": 200.0}), _perso("L3", {"pv": 200.0})], 1, 1, d)
	_jouer(meute, "a1", "s2")
	for id: String in ["b1", "b2", "b3"]:
		assert_almost(float(meute.c(id)["pv"]), 123.0, "%s : touché par la zone" % id)
	assert_almost(float(meute.c("a1")["barre"]), 38.5, "231 PV enlevés sur 600 : 38,5 points")
	assert_eq(DuelRegles.cibles(meute, "a1", "s1", d).size(), 3, "trois cibles possibles")
	while not meute.fini:
		var t := DuelRegles.debut_tour(meute, d)
		if bool(t["joue"]):
			var x := DuelIA.choisir(meute, str(t["id"]), d)
			DuelRegles.agir(meute, str(t["id"]), str(x["action"]), str(x["cible"]), d)
	assert_true(meute.vainqueur in ["a", "b"], "le combat finit quand un camp est à terre")
	assert_eq(DuelRegles.suivant(meute), "", "plus personne ne joue ensuite")


func test_riposte_et_etat_sauvegarde() -> void:
	# Un passif de riposte renvoie une part des dégâts directs ; elle ne se renvoie pas à son tour.
	var e := DuelRegles.nouveau([_perso("A", {"vitesse": 101.0, "passifs": [{"type": "riposte", "valeur": 0.2}]})], [_perso("B", {"passifs": [{"type": "riposte", "valeur": 0.2}]})], 1, 1, d)
	_jouer(e, "a1", "s1")
	assert_almost(float(e.c("a1")["pv"]), 980.0, "20 % des 100 dégâts reviennent")
	assert_almost(float(e.c("b1")["pv"]), 900.0, "sans renvoi du renvoi")
	# Un passif de statistique : plus de vie.
	var costaud := DuelRegles.nouveau([_perso("A", {"passifs": [{"type": "stat", "stat": "pv", "valeur": 0.1}]})], [_perso("B")], 1, 1, d)
	assert_almost(float(costaud.c("a1")["pv_max"]), 1100.0, "+10 % de PV")
	# L'état passe par le texte (une sauvegarde, un serveur) et le combat continue à l'identique.
	var suite := DuelEtat.depuis_dict(JSON.parse_string(JSON.stringify(e.vers_dict())))
	var deja := e.journal.size()
	for etat: DuelEtat in [e, suite]:
		for _i in range(6):
			var t := DuelRegles.debut_tour(etat, d)
			if bool(t["joue"]):
				var x := DuelIA.choisir(etat, str(t["id"]), d)
				DuelRegles.agir(etat, str(t["id"]), str(x["action"]), str(x["cible"]), d)
	assert_eq(JSON.stringify(suite.journal.slice(deja)), JSON.stringify(e.journal.slice(deja)), "le combat repris depuis une sauvegarde est le même")
	assert_true(e.journal.size() > deja, "et il a bien continué")
	assert_eq(e.copie().c("a1")["pv"], e.c("a1")["pv"], "une copie garde tout")


func test_budget_des_actions() -> void:
	var enflammee := {"nom": "Flèche enflammée", "effets": [{"type": "degats", "valeur": 58, "cible": "un_ennemi"}, {"type": "dot", "sous_type": "brulure", "par_tour": 20, "tours": 3, "cible": "un_ennemi"}]}
	assert_almost(DuelBudget.cout(enflammee, d), 100.0, "58 de dégâts et 20 × 3 × 0,7 de brûlure")
	assert_eq(DuelBudget.faute("s3", enflammee, d), "", "un sort standard à 100")
	assert_almost(DuelBudget.cout({"effets": [{"type": "degats", "valeur": 77, "cible": "tous_les_ennemis"}]}, d), 100.1, "une zone coûte 1,3 fois plus")
	assert_almost(DuelBudget.cout({"effets": [{"type": "degats", "valeur": 50, "cible": "un_ennemi"}, {"type": "drain", "pourcent": 50, "cible": "soi"}]}, d), 72.5, "le drain : la moitié des dégâts, au prix d'un soin")
	assert_almost(DuelBudget.cout(_sort("etourdi", 1), d), 120.0, "un étourdissement mange le budget d'un sort")
	assert_ne(DuelBudget.faute("s1", {"nom": "Trop fort", "effets": [{"type": "degats", "valeur": 140, "cible": "un_ennemi"}]}, d), "", "140 pour un budget de 100 : refusé")
	assert_eq(DuelBudget.fautes(_kit({"s3": {"nom": "Soin", "effets": [{"type": "soin", "valeur": 111, "cible": "soi"}]}}), d).size(), 1, "dans le kit d'essai, seule l'attaque de base à 50 sort du budget")
