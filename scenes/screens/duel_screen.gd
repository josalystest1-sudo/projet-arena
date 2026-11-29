## L'essai du duel, le nouveau combat (docs/SPEC-COMBAT-V3.md ; étape 6 de docs/REFONTE.md) : on choisit sa classe
## et celle de l'adversaire parmi les trois classes de preuve, puis on se bat seul contre une copie pilotée par le
## jeu. En haut, la frise des prochains tours ; au milieu, l'arène de profil (les mêmes vues, le même décor et les
## mêmes effets que le combat actuel) ; en bas, les boutons du kit : l'attaque de base, les trois sorts standards,
## le sort fort, et l'ultime quand la barre est pleine. Un bouton se touche une fois pour lire ce qu'il fait, une
## seconde fois pour le lancer ; toucher l'adversaire lance l'attaque de base. Quinze secondes pour choisir.
## Toute la règle vient du moteur (engine/duel/) : cet écran montre et transmet. Options : {moi, lui, graine}.
extends Control

const Resolution := preload("res://scenes/combat/resolution_view.gd")
const NUIT := Color("0f0e17")
const OR := Color("e3b85f")
const TEAL := Color("5cc8b8")
const TEAL_CLAIR := Color("9bd3ca")
const ROUGE := Color("d35b5b")
const VIOLET := Color("c9a0ff")
const GRIS := Color("aaa49b")
const HAUT := 104.0
const HUD_H := 390.0
const VOL := 0.12
const BOUTONS := ["s1", "s2", "s3", "base", "fort", "ultime"]

var app: ArenaApp
var d: DuelDonnees
var e: DuelEtat
var moi := "archer"
var lui := "guerrier"
var graine := 0
## « classes » (on choisit), « attente » (le jeu joue ou montre), « choix » (au joueur), « fin ».
var phase := "classes"
var choisie := ""
var chrono := 0.0
var vues := {}
var decor: DecorCombat
var arene: Control
var frise: Frise
var lbl_manche: Label
var lbl_chrono: Label
var lbl_action: Label
var lbl_aide: Label
var btn_quitter: Button
var boutons := {}
var hud: Control
var panneau: Control
## Ce qu'il reste à montrer du journal : [{t, ev, …}], l'horloge de la mise en scène, et jusqu'où on a lu.
var _file: Array = []
var _horloge := 0.0
var _lu := 0


func setup(p_app: ArenaApp, options: Dictionary) -> void:
	app = p_app
	d = DuelDonnees.defaut()
	moi = str(options.get("moi", moi))
	lui = str(options.get("lui", lui))
	graine = int(options.get("graine", 0))
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(_disposer)
	if options.has("moi") and options.has("lui"):
		_commencer()
	else:
		_choisir_les_classes()


# --- Le choix des classes ----------------------------------------------------------------------------------------

func _vider() -> void:
	for enfant in get_children():
		enfant.queue_free()
	vues = {}
	boutons = {}
	_file = []
	decor = null
	panneau = null


func _choisir_les_classes() -> void:
	_vider()
	phase = "classes"
	var marge := MarginContainer.new()
	marge.set_anchors_preset(Control.PRESET_FULL_RECT)
	for cote in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 16)
	add_child(marge)
	var defile := ScrollContainer.new()
	marge.add_child(defile)
	var colonne := VBoxContainer.new()
	colonne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonne.add_theme_constant_override("separation", 8)
	defile.add_child(colonne)
	colonne.add_child(UiKit.label("Le duel : essai du nouveau combat", 24, UiKit.GOLD))
	colonne.add_child(UiKit.label("Tu joues seul, contre un personnage piloté par le jeu. Chacun joue quand son tour vient : la frise du haut montre les prochains tours. Trois classes pour commencer.", 15, UiKit.SOFT, false))
	for camp: String in ["moi", "lui"]:
		colonne.add_child(UiKit.spacer(6))
		colonne.add_child(UiKit.label("Ton personnage" if camp == "moi" else "Ton adversaire", 19, Color.WHITE, false))
		for id in d.ordre_classes:
			var classe: Dictionary = d.classes[id]
			var choisi := (moi if camp == "moi" else lui) == id
			# La classe choisie : entre guillemets et dorée (un signe spécial ne s'affiche pas partout sur le web).
			var b := UiKit.button("%s\n%s" % [("« %s »" % str(classe["nom"])) if choisi else str(classe["nom"]), str(classe["facon"])], _prendre.bind(camp, id), 66, 17)
			if choisi:
				b.self_modulate = OR
			colonne.add_child(b)
	colonne.add_child(UiKit.spacer(8))
	colonne.add_child(UiKit.button("Combattre", _commencer, 62, 22))
	colonne.add_child(UiKit.button("Retour", func(): app.show_screen("settings"), 50, 18))


func _prendre(camp: String, id: String) -> void:
	app.sfx.play("clic")
	if camp == "moi":
		moi = id
	else:
		lui = id
	_choisir_les_classes()


# --- Le combat -----------------------------------------------------------------------------------------------------

func _commencer() -> void:
	_vider()
	if graine == 0:
		graine = randi_range(1, 2000000000)
	var adversaire := DuelRegles.fiche(lui, d)
	e = DuelRegles.nouveau([DuelRegles.fiche(moi, d, "Toi")], [adversaire], 1, graine, d)
	_lu = e.journal.size()
	decor = DecorCombat.creer("tour")
	if decor != null:
		add_child(decor)
	arene = Control.new()
	arene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(arene)
	for id in e.ordre:
		var c := e.c(id)
		var v := UnitView.make(id, str(c["sprite"]), str(c["nom"]), 7.5, e.camp(id) == "a")
		v.touche.connect(_sur_perso)
		v.pastille.connect(_sur_pastille)
		arene.add_child(v)
		vues[id] = v
	frise = Frise.new()
	add_child(frise)
	lbl_manche = UiKit.label("", 17, GRIS, false)
	add_child(lbl_manche)
	lbl_chrono = UiKit.label("", 30, OR)
	add_child(lbl_chrono)
	btn_quitter = UiKit.button("Quitter", _choisir_les_classes, 36, 16)
	add_child(btn_quitter)
	hud = Control.new()
	add_child(hud)
	lbl_action = UiKit.label("", 21, OR)
	hud.add_child(lbl_action)
	lbl_aide = UiKit.label("", 15, UiKit.SOFT)
	lbl_aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.add_child(lbl_aide)
	for action: String in BOUTONS:
		var b := UiKit.button("", _sur_bouton.bind(action), 88, 15)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.clip_text = true
		hud.add_child(b)
		boutons[action] = b
	phase = "attente"
	_disposer()
	_maj()
	_avancer.call_deferred()


func _disposer() -> void:
	if arene == null or not is_instance_valid(arene):
		return
	var l := size.x
	var bas := size.y - HUD_H
	arene.position = Vector2(0, HAUT)
	arene.size = Vector2(l, bas - HAUT)
	if decor != null:
		decor.poser(HAUT + arene.size.y * 0.2, bas, l)
	var places := {"a": 0.25, "b": 0.75}
	for id in vues:
		var v: UnitView = vues[id]
		var rang := int(str(id).substr(1)) - 1
		var centre := Vector2(l * float(places[e.camp(id)]) + (rang % 2) * 40.0 * (1.0 if e.camp(id) == "b" else -1.0), arene.size.y * (0.58 + 0.0 * rang))
		v.position = centre - Vector2(v.size.x / 2.0, v.rect_sprite().size.y / 2.0)
	frise.position = Vector2(0, 50)
	frise.size = Vector2(l, 50)
	lbl_manche.position = Vector2(14, 12)
	lbl_manche.size = Vector2(200, 28)
	lbl_chrono.position = Vector2(0, 4)
	lbl_chrono.size = Vector2(l, 40)
	btn_quitter.position = Vector2(l - 108, 8)
	btn_quitter.size = Vector2(98, 36)
	hud.position = Vector2(0, bas)
	hud.size = Vector2(l, HUD_H)
	lbl_action.position = Vector2(8, 8)
	lbl_action.size = Vector2(l - 16, 30)
	lbl_aide.position = Vector2(12, 42)
	lbl_aide.size = Vector2(l - 24, 64)
	var largeur := (l - 12.0 * 2.0 - 8.0 * 2.0) / 3.0
	for i in range(BOUTONS.size()):
		var b: Button = boutons[BOUTONS[i]]
		b.position = Vector2(12.0 + (i % 3) * (largeur + 8.0), 116.0 + (i / 3) * 100.0)
		b.size = Vector2(largeur, 92.0)
	queue_redraw()


func _draw() -> void:
	if phase == "classes":
		draw_rect(Rect2(Vector2.ZERO, size), UiKit.BG)
		return
	if decor == null:
		draw_rect(Rect2(Vector2.ZERO, size), Color("2a2538"))
	draw_rect(Rect2(0, size.y - HUD_H, size.x, HUD_H), Color(NUIT, 0.97))
	draw_line(Vector2(0, size.y - HUD_H), Vector2(size.x, size.y - HUD_H), Color("3a3650"), 1.0)
	draw_rect(Rect2(0, 0, size.x, 102), Color(NUIT, 0.82))


## Fait tourner le combat jusqu'au tour du joueur (ou jusqu'à la fin) : chaque tour ouvert se montre, puis le jeu
## joue pour l'adversaire.
func _avancer() -> void:
	while e != null and not e.fini:
		phase = "attente"
		var t := DuelRegles.debut_tour(e, d)
		var duree := _programmer()
		_maj()
		if duree > 0.0:
			await get_tree().create_timer(duree).timeout
			if not is_inside_tree() or phase == "classes":
				return
		if not bool(t["joue"]):
			continue
		if e.camp(str(t["id"])) == "a":
			phase = "choix"
			choisie = ""
			chrono = float(d.regles["chrono"])
			_maj()
			return
		var x := DuelIA.choisir(e, str(t["id"]), d)
		DuelRegles.agir(e, str(t["id"]), str(x["action"]), str(x["cible"]), d)
		duree = _programmer()
		await get_tree().create_timer(duree + 0.25).timeout
		if not is_inside_tree() or phase == "classes":
			return
		_maj()
	if e != null and e.fini:
		_fin()


func _lancer(action: String) -> void:
	if phase != "choix" or not DuelRegles.disponible(e, "a1", action, d):
		return
	phase = "attente"
	lbl_chrono.text = ""
	var cibles := DuelRegles.cibles(e, "a1", action, d)
	DuelRegles.agir(e, "a1", action, cibles[0] if not cibles.is_empty() else "", d)
	var duree := _programmer()
	_maj()
	await get_tree().create_timer(duree + 0.25).timeout
	if not is_inside_tree() or phase == "classes":
		return
	_avancer()


func _sur_bouton(action: String) -> void:
	if phase != "choix":
		return
	if not DuelRegles.disponible(e, "a1", action, d):
		app.sfx.play("clic")
		choisie = ""
		lbl_aide.text = "%s : %s" % [str(e.c("a1")["kit"][action]["nom"]), _raison(action)]
		return
	if choisie == action:
		_lancer(action)
		return
	app.sfx.play("clic")
	choisie = action
	_maj()


func _sur_perso(id: String) -> void:
	# Toucher l'adversaire : l'attaque de base, tout de suite.
	if phase == "choix" and e.camp(id) == "b":
		_lancer("base")


func _sur_pastille(id: String, index: int, _ancre: Vector2, _tenu: bool) -> void:
	var v: UnitView = vues[id]
	if index >= 0 and index < v.etats.size():
		var nom := str(v.etats[index]["nom"])
		lbl_aide.text = "%s : %s (encore %d tour(s))." % [str(d.alterations[nom]["nom"]), str(d.alterations[nom]["texte"]), int(v.etats[index]["tours"])]


func _process(delta: float) -> void:
	if phase == "choix":
		chrono -= delta
		lbl_chrono.text = str(maxi(0, ceili(chrono)))
		if chrono <= 0.0:
			# Le temps est écoulé : l'attaque de base.
			_lancer(str(DuelRegles.action_par_defaut(e, "a1", d)["action"]))
	if _file.is_empty():
		return
	_horloge += delta
	var reste: Array = []
	for item in _file:
		if float(item["t"]) <= _horloge:
			_montrer(item)
		else:
			reste.append(item)
	_file = reste


# --- Montrer le journal --------------------------------------------------------------------------------------------

## Range dans la file ce que le journal a de neuf, avec l'instant où le montrer ; rend la durée de l'ensemble.
func _programmer() -> float:
	_horloge = 0.0
	_file = []
	var instant := 0.0
	var fin := 0.0
	var element := ""
	var dernier: Dictionary = {}
	while _lu < e.journal.size():
		var ev: Dictionary = e.journal[_lu]
		_lu += 1
		var item := {"t": instant, "ev": ev, "element": ""}
		match str(ev["type"]):
			"tour", "fin":
				continue
			"action":
				var acteur := str(ev["acteur"])
				var a: Dictionary = e.c(acteur)["kit"][str(ev["detail"])]
				var v: UnitView = vues[acteur]
				var cle := str(ev["categorie"]) in ["fort", "ultime"]
				var attaque := DuelRegles._frappe(a)
				var anime := v.anime != null and attaque
				var nom_anim := ("tir_charge" if cle else "tir") if anime else ""
				if anime and not v.anime.animations.has(nom_anim):
					nom_anim = "tir" if v.anime.animations.has("tir") else ""
				var depart := 0.16
				var duree := 0.34
				var fleche := false
				if nom_anim != "":
					duree = v.anime.duree(nom_anim)
					fleche = v.anime.instant_fleche(nom_anim) >= 0.0
					depart = maxf(0.0, v.anime.instant_fleche(nom_anim)) + (VOL if fleche else 0.0)
				element = Resolution.element_du_noeud(a)
				item = {"t": fin, "ev": ev, "element": element, "cle": cle, "attaque": attaque, "animation": nom_anim, "fleche": fleche, "cibles": []}
				dernier = item
				instant = fin + depart
				fin = maxf(fin + duree, instant)
			"degats", "esquive", "rate":
				item["element"] = element
				if not dernier.is_empty() and str(ev["acteur"]) == str(dernier["ev"]["acteur"]) and not (dernier["cibles"] as Array).has(str(ev["cible"])):
					(dernier["cibles"] as Array).append(str(ev["cible"]))
		_file.append(item)
		fin = maxf(fin, float(item["t"]) + 0.55)
	return fin


func _montrer(item: Dictionary) -> void:
	var ev: Dictionary = item["ev"]
	var cible := str(ev["cible"])
	var v: UnitView = vues.get(cible, null)
	var valeur := int(round(float(ev["valeur"])))
	match str(ev["type"]):
		"action":
			var acteur: UnitView = vues[str(ev["acteur"])]
			lbl_action.text = "%s · %s" % [acteur.nom, str(ev["nom"])]
			acteur.agir(bool(item["cle"]), bool(item["attaque"]))
			if bool(item["fleche"]):
				var couleurs: Array = UnitView.effets()[item["element"]].get("trainee", []) if str(item["element"]) != "" else []
				for c in item["cibles"]:
					Projectile.lancer(arene, acteur.anime.fleche, acteur.point_fleche(str(item["animation"])), (vues[c] as UnitView).centre(), VOL, bool(item["cle"]), Callable(), couleurs)
			app.sfx.play("gros_coup" if bool(item["cle"]) else "coup", 1.0, -6.0)
		"degats":
			var texte := "-%d%s" % [valeur, " !" if bool(ev["critique"]) else ""]
			if float(ev["absorbe"]) > 0.0:
				texte += " (%d bloqués)" % int(ev["absorbe"])
			v.flottant(texte, OR)
			v.pv = clampi(v.pv - valeur, 0, v.pv_max)
			v.barriere = maxi(0, v.barriere - int(ev["absorbe"]))
			v.subir()
			if str(item["element"]) != "":
				v.frapper_effet(str(item["element"]))
		"tick":
			var nom := str(d.alterations[str(ev["detail"])]["nom"]).to_lower() if d.alterations.has(str(ev["detail"])) else str(ev["detail"])
			v.flottant("-%d %s" % [valeur, nom], ROUGE)
			v.pv = clampi(v.pv - valeur, 0, v.pv_max)
			v.poser_effet(str(ev["detail"]))
		"mort_subite":
			v.flottant("-%d mort subite" % valeur, ROUGE)
			v.pv = clampi(v.pv - valeur, 0, v.pv_max)
		"soin":
			if valeur > 0:
				v.flottant("+%d" % valeur, TEAL)
				v.pv = clampi(v.pv + valeur, 0, v.pv_max)
				app.sfx.play("soin", 1.0, -8.0)
		"barriere":
			if valeur > 0:
				v.flottant("bouclier %d" % valeur, TEAL_CLAIR)
				v.barriere = valeur
		"etat":
			v.flottant(str(d.alterations[str(ev["detail"])]["nom"]), VIOLET)
			v.poser_effet(str(ev["detail"]))
		"esquive":
			v.flottant("esquivé", GRIS)
		"rate":
			v.flottant("raté", GRIS)
		"perd_tour":
			lbl_action.text = "%s perd son tour (%s)" % [v.nom, str(d.alterations[str(ev["detail"])]["nom"]).to_lower()]
			v.flottant("perd son tour", VIOLET)
		"immunise":
			v.flottant("immunisé", TEAL)
		"reveil":
			v.flottant("réveillé", GRIS)
		"confus":
			v.flottant("confus !", VIOLET)
		"ko":
			v.tomber()
			app.sfx.play("ko")


# --- Mettre l'écran à jour -------------------------------------------------------------------------------------------

func _maj() -> void:
	if e == null or arene == null:
		return
	lbl_manche.text = "Manche %d" % e.manche()
	if phase != "choix":
		lbl_chrono.text = ""
	for id in e.ordre:
		var v: UnitView = vues[id]
		var c := e.c(id)
		v.pv_max = int(c["pv_max"])
		if _file.is_empty():
			# Les PV bougent au rythme des coups ; ils ne se recalent sur le moteur qu'une fois tout montré.
			v.pv = int(c["pv"])
			v.barriere = int(c["barriere"]["valeur"])
			v.ko = bool(c["ko"])
		v.cible_ennemie = phase == "choix" and e.camp(id) == "b"
		v.barre_ultime = float(c["barre"]) if (c["kit"] as Dictionary).has("ultime") and not bool(c["ultime_lance"]) else -1.0
		var etats: Array = []
		for nom in c["alterations"]:
			var definition: Dictionary = d.alterations[nom]
			etats.append({"nom": nom, "pictogramme": definition["pictogramme"], "couleur": definition["couleur"], "tours": int(c["alterations"][nom]["tours"])})
		v.etats = etats
	var tours: Array = []
	for id in DuelRegles.frise(e, int(d.regles["frise"]), d):
		tours.append({"nom": str(e.c(id)["nom"]), "allie": e.camp(id) == "a"})
	frise.tours = tours
	frise.queue_redraw()
	for action: String in BOUTONS:
		var b: Button = boutons[action]
		var kit: Dictionary = e.c("a1")["kit"]
		b.visible = kit.has(action) and (action != "ultime" or DuelRegles.empeche(e, "a1", "ultime", d) in ["", "silencie", "gele"])
		if not b.visible:
			continue
		var empeche := DuelRegles.empeche(e, "a1", action, d)
		var titre := str(kit[action]["nom"])
		if action == "ultime":
			titre = "ULTIME\n" + titre
		b.text = "%s\n%s" % [titre, _raison(action) if empeche != "" else resume(kit[action], float(e.c("a1")["puissance"]), d)]
		b.modulate = Color(1, 1, 1, 1.0 if empeche == "" and phase == "choix" else 0.45)
		b.self_modulate = OR if choisie == action else (Color("ffd98a") if action == "ultime" else Color.WHITE)
	if phase == "choix":
		if choisie != "":
			var a: Dictionary = e.c("a1")["kit"][choisie]
			lbl_aide.text = "%s : %s\nTouche encore pour lancer." % [str(a["nom"]), str(a["texte"])]
		else:
			lbl_aide.text = "À toi de jouer. Touche un bouton pour lire ce qu'il fait, encore pour le lancer ; toucher l'adversaire lance ton attaque de base."
	elif phase == "attente":
		lbl_aide.text = ""
	queue_redraw()


func _raison(action: String) -> String:
	match DuelRegles.empeche(e, "a1", action, d):
		"recharge":
			var n := int(e.c("a1")["recharges"].get(action, 0))
			return "prêt dans %d tour%s" % [n, "s" if n > 1 else ""]
		"barre":
			return "la barre n'est pas pleine"
		"deja lance":
			return "déjà lancé"
		"gele":
			return "gelé : attaque de base seulement"
		"silencie":
			return "silencié"
		"provoque":
			return "provoqué : il faut frapper"
	return ""


## Ce que fait une action, en une ligne et avec ses vrais chiffres : « 90 dégâts · brûlure 19 × 3 tours ».
static func resume(action: Dictionary, puissance: float, donnees: DuelDonnees) -> String:
	var morceaux: Array[String] = []
	for ef in action.get("effets", []):
		var tous := " à tous" if str(ef.get("cible", "")) == "tous_les_ennemis" else ""
		var tours := int(ef.get("tours", 1))
		var pluriel := "s" if tours > 1 else ""
		match str(ef.get("type", "")):
			"degats":
				morceaux.append("%d dégâts%s" % [int(round(float(ef["valeur"]) * puissance)), tous])
			"dot", "gardien":
				var nom := str(donnees.alterations[DuelDonnees.alteration_de(ef)]["nom"]).to_lower()
				morceaux.append("%s %d × %d tour%s%s" % [nom, int(round(float(ef["par_tour"]) * puissance)), tours, pluriel, tous])
			"etat":
				morceaux.append("%s %d tour%s%s" % [str(donnees.alterations[str(ef["nom"])]["nom"]).to_lower(), tours, pluriel, tous])
			"soin":
				morceaux.append("soin %d" % int(round(float(ef["valeur"]) * puissance)))
			"drain":
				morceaux.append("lui rend %d %% des dégâts" % int(ef["pourcent"]))
			"barriere":
				morceaux.append("bouclier %d" % int(round(float(ef["valeur"]) * puissance)))
			"affaiblissement":
				morceaux.append("affaiblit de %d %% (%d tour%s)" % [int(ef["pourcent"]), tours, pluriel])
			"renfort":
				morceaux.append("renforce de %d %% (%d tour%s)" % [int(ef["pourcent"]), tours, pluriel])
	if bool(action.get("inesquivable", false)):
		morceaux.append("ne s'esquive pas")
	return " · ".join(morceaux)


# --- La fin --------------------------------------------------------------------------------------------------------------

func _fin() -> void:
	phase = "fin"
	_maj()
	var gagne := e.vainqueur == "a"
	for id in e.vivants(e.vainqueur):
		(vues[id] as UnitView).feter()
	lbl_action.text = "Victoire !" if gagne else "Défaite"
	lbl_aide.text = "Le duel a duré %d manches." % e.manche()
	for action in boutons:
		(boutons[action] as Button).visible = false
	var suite := [["Rejouer ce duel", _rejouer], ["Changer de classes", _choisir_les_classes], ["Retour", func(): app.show_screen("settings")]]
	for i in range(suite.size()):
		var b := UiKit.button(str(suite[i][0]), suite[i][1], 54, 19)
		b.position = Vector2(24, 124 + i * 64)
		b.size = Vector2(size.x - 48, 54)
		hud.add_child(b)
	app.sfx.play("synergie" if gagne else "ko")


func _rejouer() -> void:
	graine = 0
	_commencer()


## La frise : les prochains tours, de gauche à droite ; le premier est celui qui joue.
class Frise:
	extends Control

	var tours: Array = []

	func _draw() -> void:
		var police := ThemeDB.fallback_font
		draw_string(police, Vector2(14, 14), "Prochains tours", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("aaa49b"))
		var x := 14.0
		for i in range(tours.size()):
			var t: Dictionary = tours[i]
			var cote := 34.0 if i == 0 else 28.0
			var r := Rect2(x, 18.0 + (34.0 - cote) / 2.0, cote, cote)
			var couleur := Color("5cc8b8") if bool(t["allie"]) else Color("d35b5b")
			draw_rect(r, Color(couleur, 0.9 if i == 0 else 0.55))
			if i == 0:
				draw_rect(r.grow(2.0), Color("e3b85f"), false, 2.0)
			draw_string(police, Vector2(r.position.x, r.position.y + cote * 0.7), str(t["nom"]).left(1), HORIZONTAL_ALIGNMENT_CENTER, cote, 18 if i == 0 else 15, Color("0f0e17"))
			x += cote + 8.0
