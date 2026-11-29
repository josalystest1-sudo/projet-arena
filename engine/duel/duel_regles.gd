## Les règles du duel (docs/SPEC-COMBAT-V3.md) : créer un combat, dire qui joue (la frise à la vitesse), ouvrir le
## tour d'un combattant (mort subite, altérations qui rongent, recharges, tour perdu), jouer une action (le hasard :
## esquive, raté, critique ; les effets ; la barre d'ultime), fermer le tour, constater la fin.
## Tout le hasard passe par un seul générateur à graine, tiré dans un ordre fixe : mêmes entrées, même résultat.
## Un combat se déroule ainsi : `debut_tour` jusqu'à ce qu'un combattant joue, puis `agir` pour lui, et on recommence.
class_name DuelRegles
extends RefCounted

const PERTES_DE_TOUR := ["etourdi", "endormi"]
const STATS := ["pv", "puissance", "vitesse", "critique", "esquive"]


# --- Créer -------------------------------------------------------------------------------------------------------------

## La fiche d'un combattant d'une classe des données (copie : le combat ne touche jamais aux données).
static func fiche(classe: String, d: DuelDonnees, nom: String = "") -> Dictionary:
	var x: Dictionary = d.classes[classe]
	var f := {"classe": classe, "nom": nom if nom != "" else str(x["nom"]), "sprite": str(x.get("sprite", classe)),
		"kit": (x["kit"] as Dictionary).duplicate(true), "passifs": (x.get("passifs", []) as Array).duplicate(true)}
	for stat: String in STATS:
		if x.has(stat):
			f[stat] = x[stat]
	if x.has("sequence"):
		f["sequence"] = (x["sequence"] as Array).duplicate()
	return f


static func multiplicateur(niveau: int, d: DuelDonnees) -> float:
	return 1.0 + float(d.regles["niveau_pente"]) * float(maxi(1, niveau) - 1)


## Un combat neuf : les fiches du camp a (le joueur) et du camp b, le niveau commun, la graine du hasard.
static func nouveau(camp_a: Array, camp_b: Array, niveau: int, graine: int, d: DuelDonnees) -> DuelEtat:
	var e := DuelEtat.new()
	e.niveau = niveau
	e.graine = graine
	var rng := _hasard(e)
	var mult := multiplicateur(niveau, d)
	var camps := {"a": camp_a, "b": camp_b}
	for camp: String in ["a", "b"]:
		var vie := 0.0
		var fiches: Array = camps[camp]
		for i in range(fiches.size()):
			var f: Dictionary = fiches[i]
			var id := "%s%d" % [camp, i + 1]
			var bonus := {"pv": 0.0, "puissance": 0.0, "vitesse": 0.0, "critique": 0.0, "esquive": 0.0}
			for passif in f.get("passifs", []):
				if str(passif.get("type", "")) == "stat" and bonus.has(str(passif["stat"])):
					bonus[str(passif["stat"])] += float(passif["valeur"])
			var pv_max := roundf(float(f.get("pv", 800.0)) * mult * (1.0 + float(bonus["pv"])))
			e.combattants[id] = {
				"id": id, "camp": camp, "nom": str(f.get("nom", id)), "classe": str(f.get("classe", "")),
				"sprite": str(f.get("sprite", f.get("classe", ""))),
				"pv": pv_max, "pv_max": pv_max,
				"puissance": float(f.get("puissance", 1.0)) * (1.0 + float(bonus["puissance"])),
				"vitesse": float(f.get("vitesse", 100.0)) * (1.0 + float(bonus["vitesse"])),
				"critique": clampf(float(f.get("critique", d.regles["critique"]["base"])) + float(bonus["critique"]), 0.0, float(d.regles["critique"]["max"])),
				"esquive": clampf(float(f.get("esquive", d.regles["esquive"]["base"])) + float(bonus["esquive"]), 0.0, float(d.regles["esquive"]["max"])),
				"kit": (f.get("kit", {}) as Dictionary).duplicate(true), "passifs": (f.get("passifs", []) as Array).duplicate(true),
				"barriere": {"valeur": 0.0, "tours": 0}, "alterations": {}, "recharges": {},
				"barre": 0.0, "ultime_lance": false, "prochain": 0.0, "rang": 0, "pertes": 0, "immunite": 0, "ko": false,
				"sequence": (f.get("sequence", []) as Array).duplicate(), "pas": 0,
			}
			e.ordre.append(id)
			vie += pv_max
		e.vie_des_camps[camp] = vie
	# Le départage des égalités de vitesse, tiré une fois pour tout le combat.
	var rangs: Array = range(e.ordre.size())
	for i in range(rangs.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var garde = rangs[i]
		rangs[i] = rangs[j]
		rangs[j] = garde
	for i in range(e.ordre.size()):
		var c := e.c(e.ordre[i])
		c["rang"] = int(rangs[i])
		c["prochain"] = 100.0 / vitesse(e, e.ordre[i], d)
	_ranger(e, rng)
	return e


# --- La frise ------------------------------------------------------------------------------------------------------------

## La vitesse d'un combattant, ses altérations comprises (Ralenti, Hâte).
static func vitesse(e: DuelEtat, id: String, d: DuelDonnees) -> float:
	var v := float(e.c(id)["vitesse"])
	for nom: String in ["ralenti", "hate"]:
		if e.a(id, nom):
			v *= float(d.alterations[nom]["valeur"])
	return maxf(1.0, v)


static func _avant(x: Dictionary, y: Dictionary) -> bool:
	if absf(float(x["prochain"]) - float(y["prochain"])) > 0.000001:
		return float(x["prochain"]) < float(y["prochain"])
	return int(x["rang"]) < int(y["rang"])


## Celui dont le tour vient ("" si le combat est fini).
static func suivant(e: DuelEtat) -> String:
	var meilleur := ""
	for id in e.ordre:
		if e.vivant(id) and (meilleur == "" or _avant(e.c(id), e.c(meilleur))):
			meilleur = id
	return "" if e.fini else meilleur


## Les n prochains tours, avec les vitesses du moment : ce que montre la frise.
static func frise(e: DuelEtat, n: int, d: DuelDonnees) -> Array[String]:
	var liste: Array[String] = []
	var quand := {}
	for id in e.ordre:
		if e.vivant(id):
			quand[id] = {"prochain": float(e.c(id)["prochain"]), "rang": int(e.c(id)["rang"])}
	if quand.is_empty() or e.fini:
		return liste
	for _i in range(n):
		var meilleur := ""
		for id in quand:
			if meilleur == "" or _avant(quand[id], quand[meilleur]):
				meilleur = id
		liste.append(meilleur)
		quand[meilleur]["prochain"] += 100.0 / vitesse(e, meilleur, d)
	return liste


# --- Ce qu'un combattant peut faire ----------------------------------------------------------------------------------

static func _frappe(action: Dictionary) -> bool:
	for ef in action.get("effets", []):
		if str(ef.get("cible", "")) in ["un_ennemi", "tous_les_ennemis"] and str(ef.get("type", "")) in ["degats", "dot"]:
			return true
	return false


static func _vise_un_ennemi(action: Dictionary) -> bool:
	for ef in action.get("effets", []):
		if str(ef.get("cible", "")) == "un_ennemi":
			return true
	return false


## Pourquoi une action n'est pas disponible ("" : elle l'est).
static func empeche(e: DuelEtat, id: String, action: String, d: DuelDonnees) -> String:
	var c := e.c(id)
	if not (c["kit"] as Dictionary).has(action):
		return "absente"
	if action == "base":
		return ""
	var categorie := DuelDonnees.categorie(action)
	if categorie == "ultime":
		if bool(c["ultime_lance"]):
			return "deja lance"
		if float(c["barre"]) < float(d.regles["barre"]["max"]):
			return "barre"
	if int(c["recharges"].get(action, 0)) > 0:
		return "recharge"
	if e.a(id, "gele"):
		return "gele"
	if categorie in ["fort", "ultime"] and e.a(id, "silencie"):
		return "silencie"
	if e.a(id, "provoque") and not _frappe(c["kit"][action]):
		return "provoque"
	return ""


static func disponible(e: DuelEtat, id: String, action: String, d: DuelDonnees) -> bool:
	return empeche(e, id, action, d) == ""


static func actions(e: DuelEtat, id: String, d: DuelDonnees) -> Array[String]:
	var liste: Array[String] = []
	for action: String in DuelDonnees.ACTIONS:
		if disponible(e, id, action, d):
			liste.append(action)
	return liste


## Les ennemis qu'une action peut viser (vide : elle ne vise personne en particulier).
static func cibles(e: DuelEtat, id: String, action: String, d: DuelDonnees) -> Array[String]:
	var vide: Array[String] = []
	var c := e.c(id)
	if not (c["kit"] as Dictionary).has(action) or not _vise_un_ennemi(c["kit"][action]):
		return vide
	var ennemis := e.ennemis(id)
	if e.a(id, "provoque"):
		var source := str(c["alterations"]["provoque"].get("source", ""))
		if ennemis.has(source):
			var seul: Array[String] = [source]
			return seul
	return ennemis


## Ce qu'un joueur fait quand son temps s'écoule : son attaque de base, sur le premier ennemi possible.
static func action_par_defaut(e: DuelEtat, id: String, d: DuelDonnees) -> Dictionary:
	var possibles := cibles(e, id, "base", d)
	return {"action": "base", "cible": possibles[0] if not possibles.is_empty() else ""}


# --- Le tour -------------------------------------------------------------------------------------------------------------

## Ouvre le tour du prochain combattant : la mort subite, ses altérations qui rongent, ses recharges, puis le tour
## perdu s'il est étourdi ou endormi. Rend {id, joue} : si `joue` est vrai, on attend son action (`agir`) ; sinon son
## tour est déjà passé (ou il est tombé) et on rappelle `debut_tour`.
static func debut_tour(e: DuelEtat, d: DuelDonnees) -> Dictionary:
	var id := suivant(e)
	if id == "":
		return {"id": "", "joue": false}
	var c := e.c(id)
	e.temps = float(c["prochain"])
	e.tours += 1
	e.en_cours = id
	e.journal.append(_ev(e, "tour", id, id, 0.0, ""))
	var subite: Dictionary = d.regles["mort_subite"]
	if e.manche() >= int(subite["manche"]):
		var part := float(subite["perte"]) + float(subite["pas"]) * float(e.manche() - int(subite["manche"]))
		var perte := minf(ceilf(part * float(c["pv_max"])), float(c["pv"]))
		c["pv"] = float(c["pv"]) - perte
		e.journal.append(_ev(e, "mort_subite", "", id, perte, ""))
		if float(c["pv"]) <= 0.0:
			_tomber(e, id)
	if e.vivant(id):
		for nom in (c["alterations"] as Dictionary).keys():
			var x: Dictionary = c["alterations"][nom]
			match str(d.alterations[nom]["type"]):
				"dot":
					_blesser(e, d, str(x["source"]), id, float(x["valeur"]), false, str(nom) == "saignement", false, str(nom))
				"hot":
					_soigner(e, d, str(x["source"]), id, float(x["valeur"]), str(nom))
			if not e.vivant(id):
				break
	for action in (c["recharges"] as Dictionary).keys():
		c["recharges"][action] = maxi(0, int(c["recharges"][action]) - 1)
	if not e.vivant(id):
		e.en_cours = ""
		_verifier_fin(e, id)
		return {"id": id, "joue": false}
	var perdu := ""
	for nom: String in PERTES_DE_TOUR:
		if e.a(id, nom):
			perdu = nom
			break
	if perdu != "":
		e.journal.append(_ev(e, "perd_tour", id, id, 0.0, perdu))
		c["pertes"] = int(c["pertes"]) + 1
		var regle: Dictionary = d.regles["pertes_de_tour"]
		if int(c["pertes"]) >= int(regle["avant_immunite"]):
			# Deux tours perdus de suite : il ne peut plus en perdre pendant un moment.
			c["pertes"] = 0
			c["immunite"] = int(regle["immunite_tours"])
			for nom: String in PERTES_DE_TOUR:
				(c["alterations"] as Dictionary).erase(nom)
			e.journal.append(_ev(e, "immunise", id, id, float(c["immunite"]), ""))
		_fin_de_tour(e, d, id, false)
		return {"id": id, "joue": false}
	return {"id": id, "joue": true}


## Joue l'action d'un combattant dont le tour est ouvert. Rend faux si ce n'est pas son tour ou si l'action n'est
## pas disponible (rien ne change alors).
static func agir(e: DuelEtat, id: String, action: String, cible: String, d: DuelDonnees) -> bool:
	if e.fini or e.en_cours != id or not disponible(e, id, action, d):
		return false
	var rng := _hasard(e)
	var c := e.c(id)
	if e.a(id, "confus") and _tirer(rng) < float(d.alterations["confus"]["valeur"]):
		# Confus : le jeu lance une autre de ses actions disponibles (jamais l'ultime).
		var autres: Array[String] = []
		for autre in actions(e, id, d):
			if autre != action and autre != "ultime":
				autres.append(autre)
		if not autres.is_empty():
			action = autres[rng.randi_range(0, autres.size() - 1)]
			var au_hasard := cibles(e, id, action, d)
			cible = au_hasard[rng.randi_range(0, au_hasard.size() - 1)] if not au_hasard.is_empty() else ""
			e.journal.append(_ev(e, "confus", id, id, 0.0, action))
	var possibles := cibles(e, id, action, d)
	if not possibles.is_empty() and not possibles.has(cible):
		cible = possibles[0]
	var a: Dictionary = c["kit"][action]
	var categorie := DuelDonnees.categorie(action)
	var annonce := _ev(e, "action", id, cible, 0.0, action)
	annonce["nom"] = str(a.get("nom", action))
	annonce["categorie"] = categorie
	e.journal.append(annonce)
	_resoudre(e, d, rng, id, action, a, cible)
	var recharge := int(a.get("recharge", d.regles["recharges"][categorie]))
	if recharge > 0:
		c["recharges"][action] = recharge
	if categorie == "ultime":
		c["ultime_lance"] = true
		c["barre"] = 0.0
	c["pas"] = int(c["pas"]) + 1
	_ranger(e, rng)
	_fin_de_tour(e, d, id, true)
	return true


## Ferme le tour : la durée de ses altérations et de sa barrière baisse d'un cran (sauf ce qu'il vient de se poser
## lui-même), puis son prochain tour est fixé d'après sa vitesse du moment.
static func _fin_de_tour(e: DuelEtat, d: DuelDonnees, id: String, a_joue: bool) -> void:
	var c := e.c(id)
	e.en_cours = ""
	if not bool(c["ko"]):
		for nom in (c["alterations"] as Dictionary).keys():
			var x: Dictionary = c["alterations"][nom]
			if bool(x.get("neuf", false)):
				x.erase("neuf")
				continue
			x["tours"] = int(x["tours"]) - 1
			if int(x["tours"]) <= 0:
				(c["alterations"] as Dictionary).erase(nom)
		var barriere: Dictionary = c["barriere"]
		if bool(barriere.get("neuf", false)):
			barriere.erase("neuf")
		elif float(barriere["valeur"]) > 0.0:
			barriere["tours"] = int(barriere["tours"]) - 1
			if int(barriere["tours"]) <= 0:
				barriere["valeur"] = 0.0
		if a_joue:
			c["pertes"] = 0
			c["immunite"] = maxi(0, int(c["immunite"]) - 1)
		c["prochain"] = e.temps + 100.0 / vitesse(e, id, d)
	_verifier_fin(e, id)


# --- Résoudre une action ---------------------------------------------------------------------------------------------

static func _resoudre(e: DuelEtat, d: DuelDonnees, rng: RandomNumberGenerator, id: String, action: String, a: Dictionary, cible: String) -> void:
	var touches := {}
	var inflige := 0.0
	for ef in a.get("effets", []):
		if not e.vivant(id):
			break
		var vises: Array[String] = []
		match str(ef.get("cible", "")):
			"un_ennemi":
				if cible != "" and e.vivant(cible):
					vises.append(cible)
			"tous_les_ennemis":
				vises = e.ennemis(id)
			"soi":
				vises.append(id)
		for t in vises:
			if not e.vivant(t):
				continue
			var critique := false
			if e.camp(t) != e.camp(id):
				# Un seul tirage par cible et par action : esquive, raté, critique.
				if not touches.has(t):
					touches[t] = _toucher(e, d, rng, id, t, a, action)
				if not bool(touches[t]["touche"]):
					continue
				critique = bool(touches[t]["critique"])
			inflige += _effet(e, d, id, t, ef, critique, inflige)


static func _toucher(e: DuelEtat, d: DuelDonnees, rng: RandomNumberGenerator, id: String, t: String, a: Dictionary, action: String) -> Dictionary:
	var resultat := {"touche": true, "critique": false}
	if DuelDonnees.categorie(action) == "ultime":
		# L'ultime touche toujours, sans critique.
		return resultat
	if not bool(a.get("inesquivable", false)):
		var esquive := float(e.c(t)["esquive"])
		if e.a(t, "enracine") or e.a(t, "etourdi") or e.a(t, "endormi"):
			esquive = 0.0
		if _tirer(rng) < esquive:
			e.journal.append(_ev(e, "esquive", id, t, 0.0, action))
			resultat["touche"] = false
			return resultat
	if e.a(id, "aveugle") and _tirer(rng) < float(d.alterations["aveugle"]["valeur"]):
		e.journal.append(_ev(e, "rate", id, t, 0.0, action))
		resultat["touche"] = false
		return resultat
	var chance := clampf(float(e.c(id)["critique"]) + float(a.get("critique", 0.0)), 0.0, float(d.regles["critique"]["max"]))
	resultat["critique"] = _tirer(rng) < chance
	return resultat


## Applique un effet à une cible ; rend les PV qu'il lui a enlevés (pour le drain).
static func _effet(e: DuelEtat, d: DuelDonnees, id: String, t: String, ef: Dictionary, critique: bool, inflige: float) -> float:
	var force := maxf(0.1, 1.0 + e.valeur(id, "renfort") - e.valeur(id, "affaiblissement"))
	var mult := multiplicateur(e.niveau, d) * float(e.c(id)["puissance"]) * force
	var tours := int(ef.get("tours", 1))
	match str(ef.get("type", "")):
		"degats":
			var brut := float(ef["valeur"]) * mult
			if e.a(id, "desarme"):
				brut *= float(d.alterations["desarme"]["valeur"])
			if critique:
				brut *= float(d.regles["critique"]["multiplicateur"])
			return _blesser(e, d, id, t, brut, true, false, critique, "")
		"dot":
			_poser(e, d, id, t, str(ef["sous_type"]), tours, roundf(float(ef["par_tour"]) * mult))
		"gardien":
			_poser(e, d, id, t, "gardien", tours, roundf(float(ef["par_tour"]) * mult))
		"etat":
			_poser(e, d, id, t, str(ef["nom"]), tours, 0.0)
		"renfort", "affaiblissement":
			_poser(e, d, id, t, str(ef["type"]), tours, float(ef["pourcent"]) / 100.0)
		"egare":
			var recharges: Dictionary = e.c(t)["recharges"]
			for action in recharges.keys():
				if int(recharges[action]) > 0:
					recharges[action] = int(recharges[action]) + 1
			e.journal.append(_ev(e, "etat", id, t, 0.0, "egare"))
		"soin":
			_soigner(e, d, id, t, float(ef["valeur"]) * mult, "")
		"drain":
			_soigner(e, d, id, id, inflige * float(ef["pourcent"]) / 100.0, "drain")
		"barriere":
			_proteger(e, d, id, t, float(ef["valeur"]) * mult, int(ef.get("tours", d.regles["barriere_tours"])))
		"purge":
			for nom in (e.c(t)["alterations"] as Dictionary).keys():
				if bool(d.alterations[nom]["negatif"]):
					_retirer(e, d, t, str(nom))
			e.journal.append(_ev(e, "purge", id, t, 0.0, ""))
		"dissipe":
			for nom in (e.c(t)["alterations"] as Dictionary).keys():
				if not bool(d.alterations[nom]["negatif"]):
					_retirer(e, d, t, str(nom))
			e.c(t)["barriere"]["valeur"] = 0.0
			e.journal.append(_ev(e, "dissipe", id, t, 0.0, ""))
	return 0.0


## Pose une altération (la même, déjà là, est remplacée). Un combattant immunisé ne perd plus de tour.
static func _poser(e: DuelEtat, d: DuelDonnees, source: String, t: String, nom: String, tours: int, valeur: float) -> void:
	var c := e.c(t)
	if nom in PERTES_DE_TOUR and int(c["immunite"]) > 0:
		e.journal.append(_ev(e, "immunise", source, t, float(c["immunite"]), nom))
		return
	var definition: Dictionary = d.alterations.get(nom, {})
	if definition.has("tours_max"):
		tours = mini(tours, int(definition["tours_max"]))
	var avant := vitesse(e, t, d)
	var x := {"tours": maxi(1, tours), "valeur": valeur, "source": source}
	if t == e.en_cours:
		# Posée sur soi pendant son propre tour : elle ne s'use pas à la fin de ce tour-ci.
		x["neuf"] = true
	c["alterations"][nom] = x
	e.journal.append(_ev(e, "etat", source, t, float(tours), nom))
	_recaler(e, d, t, avant)


static func _retirer(e: DuelEtat, d: DuelDonnees, t: String, nom: String) -> void:
	var avant := vitesse(e, t, d)
	(e.c(t)["alterations"] as Dictionary).erase(nom)
	_recaler(e, d, t, avant)


## Sa vitesse vient de changer alors qu'il attend son tour : l'attente qui lui reste s'allonge ou se raccourcit.
static func _recaler(e: DuelEtat, d: DuelDonnees, t: String, avant: float) -> void:
	var apres := vitesse(e, t, d)
	if t == e.en_cours or is_equal_approx(avant, apres):
		return
	var c := e.c(t)
	c["prochain"] = e.temps + maxf(0.0, float(c["prochain"]) - e.temps) * avant / apres


## Enlève des PV à une cible. `direct` : un coup porté (il réveille un endormi, il peut être riposté) ; `perce` : la
## barrière n'absorbe rien (le saignement). Rend les PV réellement perdus : eux seuls chargent les barres d'ultime.
static func _blesser(e: DuelEtat, d: DuelDonnees, source: String, t: String, brut: float, direct: bool, perce: bool, critique: bool, detail: String) -> float:
	var c := e.c(t)
	var montant := maxf(1.0, brut)
	if e.a(t, "vulnerable"):
		montant *= 1.0 + float(d.alterations["vulnerable"]["valeur"])
	montant = roundf(montant)
	var absorbe := 0.0
	if not perce and float(c["barriere"]["valeur"]) > 0.0:
		absorbe = minf(montant, float(c["barriere"]["valeur"]))
		c["barriere"]["valeur"] = float(c["barriere"]["valeur"]) - absorbe
	var perdu := minf(montant - absorbe, float(c["pv"]))
	c["pv"] = float(c["pv"]) - perdu
	var ev := _ev(e, "degats" if direct else "tick", source, t, montant - absorbe, detail)
	ev["absorbe"] = absorbe
	ev["critique"] = critique
	e.journal.append(ev)
	_charger(e, d, source, t, perdu)
	if direct and e.a(t, "endormi"):
		(c["alterations"] as Dictionary).erase("endormi")
		e.journal.append(_ev(e, "reveil", source, t, 0.0, ""))
	if float(c["pv"]) <= 0.0:
		_tomber(e, t)
	elif direct and perdu > 0.0 and source != "" and e.vivant(source):
		var riposte := passif(c, "riposte")
		if riposte > 0.0:
			_blesser(e, d, t, source, perdu * riposte, false, false, false, "riposte")
	return perdu


## La barre d'ultime : celui qui perd de la vie gagne la part de sa vie perdue ; celui qui l'enlève gagne la part
## de la vie du camp adverse qu'il vient d'enlever.
static func _charger(e: DuelEtat, d: DuelDonnees, source: String, t: String, perdu: float) -> void:
	if perdu <= 0.0:
		return
	var plein := float(d.regles["barre"]["max"])
	var c := e.c(t)
	if (c["kit"] as Dictionary).has("ultime") and not bool(c["ultime_lance"]):
		c["barre"] = minf(plein, float(c["barre"]) + perdu / float(c["pv_max"]) * plein)
	if source != "" and e.combattants.has(source) and e.camp(source) != e.camp(t):
		var s := e.c(source)
		if (s["kit"] as Dictionary).has("ultime") and not bool(s["ultime_lance"]):
			s["barre"] = minf(plein, float(s["barre"]) + perdu / float(e.vie_des_camps[e.camp(t)]) * plein)


static func _soigner(e: DuelEtat, d: DuelDonnees, source: String, t: String, montant: float, detail: String) -> void:
	var c := e.c(t)
	if e.a(t, "poison"):
		montant *= 0.5
	var rendu := minf(roundf(montant), float(c["pv_max"]) - float(c["pv"]))
	c["pv"] = float(c["pv"]) + rendu
	e.journal.append(_ev(e, "soin", source, t, rendu, detail))


static func _proteger(e: DuelEtat, d: DuelDonnees, source: String, t: String, montant: float, tours: int) -> void:
	var c := e.c(t)
	if e.a(t, "brulure"):
		montant *= 0.5
	montant = roundf(montant)
	var posee := 0.0
	if montant > float(c["barriere"]["valeur"]):
		c["barriere"] = {"valeur": montant, "tours": maxi(1, tours)}
		if t == e.en_cours:
			c["barriere"]["neuf"] = true
		posee = montant
	e.journal.append(_ev(e, "barriere", source, t, posee, ""))


static func _tomber(e: DuelEtat, id: String) -> void:
	var c := e.c(id)
	c["pv"] = 0.0
	c["ko"] = true
	c["alterations"] = {}
	c["barriere"] = {"valeur": 0.0, "tours": 0}
	e.journal.append(_ev(e, "ko", "", id, 0.0, ""))


## Le combat finit dès qu'un camp est entièrement à terre ; si les deux tombent sur le même coup, celui qui l'a
## porté gagne.
static func _verifier_fin(e: DuelEtat, acteur: String) -> void:
	if e.fini:
		return
	var a := e.vivants("a").size()
	var b := e.vivants("b").size()
	if a > 0 and b > 0:
		return
	e.fini = true
	e.en_cours = ""
	if a == 0 and b == 0:
		e.vainqueur = e.camp(acteur)
	else:
		e.vainqueur = "a" if a > 0 else "b"
	e.journal.append(_ev(e, "fin", "", "", 0.0, e.vainqueur))


# --- Aides ---------------------------------------------------------------------------------------------------------------

## La valeur d'un passif d'un type donné (0 s'il ne l'a pas).
static func passif(c: Dictionary, type: String) -> float:
	var total := 0.0
	for p in c.get("passifs", []):
		if str(p.get("type", "")) == type:
			total += float(p.get("valeur", 0.0))
	return total


static func _ev(e: DuelEtat, type: String, acteur: String, cible: String, valeur: float, detail: String) -> Dictionary:
	return {"type": type, "acteur": acteur, "cible": cible, "valeur": valeur, "detail": detail, "absorbe": 0.0,
		"critique": false, "temps": e.temps, "tour": e.tours}


static func _hasard(e: DuelEtat) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = e.graine
	if e.hasard != 0:
		rng.state = e.hasard
	return rng


static func _ranger(e: DuelEtat, rng: RandomNumberGenerator) -> void:
	e.hasard = rng.state


static func _tirer(rng: RandomNumberGenerator) -> float:
	return rng.randf_range(0.0, 1.0)
