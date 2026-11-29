## La résolution d'un tour (docs/SPEC-COMBAT-V2.md, section 12.5), **jouée dans l'arène** (29 novembre 2026) : un cut
## par action, dans l'ordre joueur A, acolyte A, joueur B, acolyte B (ou les ennemis), puis les ticks regroupés, puis
## les KO. À chaque cut, l'acteur joue son geste dans l'arène (un personnage dessiné tire, sa flèche vole jusqu'à la
## cible ; un dessin provisoire fait un pas en avant), les nombres montent sur les cibles, leurs PV bougent, ceux qui
## prennent un coup le montrent, les KO tombent. En bas, à la place des cases : le nom du nœud, ses pictogrammes,
## les nombres (or : dégâts ; teal : soin ; teal clair :
## barrière ; violet : état posé ; rouge : tick). Une Synergie : un bandeau à son nom (doré pour ton duo, rouge pour
## l'adversaire), avec qui l'a faite, sur qui, la règle et son effet ; ce cut-in dure plus longtemps. 4 secondes au plus
## (plus le temps de lire les Synergies) ; un toucher accélère, un second saute à la fin. Tout vient du journal
## d'événements du moteur : rien n'est recalculé.
## Affichage seulement.
extends Control

signal termine

const OR := Color("e3b85f")
const TEAL := Color("5cc8b8")
const TEAL_CLAIR := Color("9bd3ca")
const ROUGE := Color("d35b5b")
const VIOLET := Color("c9a0ff")
const TEXTE := Color("efe9d9")
const ATTENUE := Color("aaa49b")
const NUIT := Color("0f0e17")
const DUREE_MAX := 4.0
## Le bas de l'écran, où tient le texte (la hauteur des cases du joueur), et le temps de vol d'une flèche.
const PANNEAU := 416.0
const VOL := 0.1
## Une flèche d'un élément (le feu) vole un peu moins vite : on doit la voir brûler.
const VOL_ELEMENT := 0.17

var app: ArenaApp
var e: EtatCombat
var noms := {}
## Les cut-ins : {acteur, titre, sous_titre, pictos, nombres: [[cible, texte, couleur]], synergie, synergie_qui (qui,
## sur qui), synergie_ligne (la règle et l'effet), synergie_adverse, tick, ko}.
var sequence: Array = []
var courant := -1
var _temps := 0.0
var _duree := 0.9
var _vitesse := 1.0
var _touches := 0
var _fini := false
## Les vues des personnages dans l'arène, ce qu'il reste à y jouer pour le cut en cours ({t, quoi, …}) et sa durée.
var vues := {}
var _scene: Array = []
var _duree_scene := 0.0


func jouer(p_app: ArenaApp, _avant: EtatCombat, apres: EtatCombat, p_noms: Dictionary, p_vues: Dictionary) -> void:
	app = p_app
	vues = p_vues
	UnitView.rythme = 1.0
	e = apres
	noms = p_noms
	mouse_filter = Control.MOUSE_FILTER_STOP
	_construire_sequence()
	if sequence.is_empty():
		_finir.call_deferred()
		return
	_duree = minf(0.95, DUREE_MAX / float(sequence.size()))
	_suivant()


## Un cut-in de Synergie dure le temps de lire son explication.
func _duree_cut() -> float:
	if courant >= 0 and courant < sequence.size() and str(sequence[courant]["synergie"]) != "":
		return maxf(maxf(_duree, 2.2), _duree_scene + 0.25)
	return maxf(_duree, _duree_scene + 0.25)


func _nom(id: String) -> String:
	if id == "":
		return ""
	return str(noms.get(id, e.fiche(id)["nom"]))


## L'élément d'une compétence : le premier état qu'elle pose (une brûlure, un poison…) qui a un effet dessiné,
## ou "". C'est lui qui habille ce qui part (la flèche enflammée), ce qui arrive (l'explosion) et ce qui reste.
static func element_du_noeud(noeud: Dictionary) -> String:
	for ef in noeud.get("effets", []):
		var id := str(ef.get("sous_type", "")) if str(ef.get("type", "")) == "dot" else (str(ef.get("nom", "")) if str(ef.get("type", "")) == "etat" else "")
		if id != "" and UnitView.effets().has(id):
			return id
	return ""


func _construire_sequence() -> void:
	var journal: Array = e.journal
	var synergies := {}
	for ev in journal:
		if ev["type"] == "synergie":
			synergies[ev["acteur"]] = ev
	var ordre_actions: Array = []
	for id in e.ordre:
		if e.actions_jouees.has(id):
			ordre_actions.append(id)
	for id in ordre_actions:
		var a: Dictionary = e.actions_jouees[id]
		var n := Regles.noeud_de(e, a)
		var cut := {"acteur": id, "titre": Texte.nom(n), "pictos": Texte.pictos(n), "nombres": [], "synergie": "", "synergie_ligne": "",
			"synergie_adverse": false, "tick": false, "element": element_du_noeud(n)}
		var rang := int(a["rang"]) if a["source"] == "voie" else 0
		var cible := ""
		for ef in n["effets"]:
			if ef["cible"] == "un_ennemi":
				cible = str(a["cible_ennemie"])
			elif ef["cible"] == "un_allie" and cible == "":
				cible = str(a["cible_alliee"])
		cut["sous_titre"] = ("Clé" if rang == 4 else ("Moyeu" if rang == 0 else "Rang %d" % rang)) + (" · sur %s" % _nom(cible) if cible != "" else "")
		for ev in journal:
			if ev["acteur"] != id or ev["phase"] in ["2f", "2g", "2h", "2i"] or ev["type"] == "synergie":
				continue
			var nombre := _nombre(ev)
			if not nombre.is_empty():
				cut["nombres"].append(nombre)
		# La Synergie s'annonce au cut-in du second de ses deux acteurs.
		for acteur in synergies:
			if acteur != id and e.camp(acteur) == e.camp(id) and ordre_actions.find(id) > ordre_actions.find(acteur):
				var ev: Dictionary = synergies[acteur]
				var s := Texte.synergie(str(ev["detail"]))
				cut["synergie"] = str(ev["detail"])
				cut["synergie_adverse"] = e.camp(id) == "b"
				var qui := "%s et %s" % [_nom(acteur), _nom(id)]
				var sur := " sur %s" % _nom(str(ev["cible"])) if str(ev["cible"]) != "" else ""
				cut["synergie_qui"] = "%s%s" % [qui, sur]
				cut["synergie_ligne"] = "%s : %s" % [s["regle"].substr(0, 1).to_upper() + s["regle"].substr(1), s["effet"]]
		sequence.append(cut)
	var ticks := {"acteur": "", "titre": "Les effets qui durent", "sous_titre": "", "pictos": [], "nombres": [], "synergie": "", "tick": true}
	var kos := {"acteur": "", "titre": "", "sous_titre": "", "pictos": [], "nombres": [], "synergie": "", "tick": true}
	var tombes: Array[String] = []
	var tombes_ids: Array[String] = []
	for ev in journal:
		if ev["phase"] == "2f":
			var nombre := _nombre(ev)
			if not nombre.is_empty():
				ticks["nombres"].append(nombre)
		if ev["type"] == "ko":
			tombes.append(_nom(str(ev["cible"])))
			tombes_ids.append(str(ev["cible"]))
	if not ticks["nombres"].is_empty():
		sequence.append(ticks)
	if not tombes.is_empty():
		kos["titre"] = "KO !"
		kos["sous_titre"] = ", ".join(tombes)
		kos["ko_ids"] = tombes_ids
		sequence.append(kos)


## Un nombre à afficher pour un événement : [cible, texte, couleur, PV gagnés ou perdus, c'est un coup reçu,
## l'état en cause s'il y en a un], ou vide.
func _nombre(ev: Dictionary) -> Array:
	var cible := str(ev["cible"])
	match str(ev["type"]):
		"degats":
			if str(ev["detail"]) == "aveugle":
				return [cible, "raté", ATTENUE, 0, false]
			var abs_ := int(ev["absorbe"])
			return [cible, "-%d" % int(ev["valeur"]) + (" (%d bloqués)" % abs_ if abs_ > 0 else ""), OR, -int(ev["valeur"]), true]
		"soin":
			return [cible, "+%d" % int(ev["valeur"]), TEAL, int(ev["valeur"]), false]
		"barriere":
			return [cible, ("barrière %d" % int(ev["valeur"])) if int(ev["valeur"]) > 0 else "barrière déjà plus grosse", TEAL_CLAIR, 0, false]
		"etat":
			var detail := str(ev["detail"]).split(":")[0]
			if e.defs_etats.has(detail):
				return [cible, str(e.defs_etats[detail]["nom"]), VIOLET, 0, false, detail]
		"egare":
			return [cible, "Égaré", VIOLET, 0, false]
		"purge":
			return [cible, "purifié", TEAL, 0, false]
		"dissipe":
			return [cible, "dépouillé", VIOLET, 0, false]
		"tick":
			if str(ev["detail"]) == "gardien":
				return [cible, "+%d" % int(ev["valeur"]), TEAL, int(ev["valeur"]), false]
			return [cible, "-%d %s" % [int(ev["valeur"]), e.defs_etats[str(ev["detail"])]["nom"].to_lower()], ROUGE, -int(ev["valeur"]), true, str(ev["detail"])]
	return []


func _suivant() -> void:
	courant += 1
	_temps = 0.0
	if courant >= sequence.size():
		_finir()
		return
	var cut: Dictionary = sequence[courant]
	if cut["synergie"] != "":
		app.sfx.play("synergie")
	elif not cut["nombres"].is_empty():
		var gros := false
		for n in cut["nombres"]:
			gros = gros or n[2] == OR
		app.sfx.play("gros_coup" if gros and str(cut["sous_titre"]).begins_with("Clé") else ("coup" if gros else "soin"), 1.0, -4.0)
	if cut["titre"] == "KO !":
		app.sfx.play("ko")
	_mettre_en_scene(cut)


func _finir() -> void:
	if _fini:
		return
	_fini = true
	UnitView.rythme = 1.0
	termine.emit()


func _process(delta: float) -> void:
	if _fini or courant < 0:
		return
	_temps += delta * _vitesse
	UnitView.rythme = _vitesse
	_jouer_scene()
	if _temps >= _duree_cut():
		_suivant()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_touches += 1
		if _touches == 1:
			_vitesse = 3.0
		else:
			_finir()
		accept_event()


## Met en scène un cut dans l'arène : l'acteur joue son geste (un tir pour un personnage dessiné, un pas en avant
## pour un dessin provisoire), sa flèche vole jusqu'à chaque ennemi visé, puis les nombres montent sur les cibles,
## leurs PV bougent et ceux qui prennent un coup le montrent. Les KO tombent à leur cut.
func _mettre_en_scene(cut: Dictionary) -> void:
	_scene.clear()
	_duree_scene = 0.0
	for k in cut.get("ko_ids", []):
		if vues.has(k):
			(vues[k] as UnitView).tomber()
			_duree_scene = 0.7
	var par_cible := {}
	for n in cut["nombres"]:
		if vues.has(n[0]):
			if not par_cible.has(n[0]):
				par_cible[n[0]] = []
			par_cible[n[0]].append(n)
	var id := str(cut["acteur"])
	var depart := 0.1
	var vol := 0.0
	var ennemis: Array = []
	if id != "" and vues.has(id):
		for c in par_cible:
			if e.camp(str(c)) != e.camp(id):
				ennemis.append(c)
		var v: UnitView = vues[id]
		var cle := str(cut["sous_titre"]).begins_with("Clé")
		var geste := v.agir(cle, not ennemis.is_empty())
		depart = float(geste["depart"])
		_duree_scene = float(geste["duree"])
		if bool(geste["fleche"]):
			vol = VOL_ELEMENT if str(cut.get("element", "")) != "" else VOL
			for c in ennemis:
				_scene.append({"t": depart, "quoi": "fleche", "de": id, "vers": c, "animation": str(geste["animation"]), "cle": cle, "element": str(cut.get("element", ""))})
	for c in par_cible:
		var quand := depart + (vol if c in ennemis else 0.0)
		_scene.append({"t": quand, "quoi": "nombres", "cible": c, "nombres": par_cible[c], "element": str(cut.get("element", "")) if c in ennemis else ""})
		_duree_scene = maxf(_duree_scene, quand + 0.5)


## Joue ce qui est dû à cet instant du cut.
func _jouer_scene() -> void:
	var reste: Array = []
	for s in _scene:
		if float(s["t"]) > _temps:
			reste.append(s)
			continue
		if s["quoi"] == "fleche":
			var tireur: UnitView = vues[s["de"]]
			var vise: UnitView = vues[s["vers"]]
			Projectile.lancer(tireur.get_parent(), tireur.anime.fleche if tireur.anime != null else null,
				tireur.point_fleche(str(s["animation"])), vise.centre(), VOL_ELEMENT if str(s["element"]) != "" else VOL, bool(s["cle"]), Callable(),
				UnitView.effets()[s["element"]].get("trainee", []) if str(s["element"]) != "" else [])
		else:
			var v: UnitView = vues[s["cible"]]
			var coup := false
			if str(s["element"]) != "":
				# Ce qui arrive : l'explosion de l'élément sur la cible.
				v.frapper_effet(str(s["element"]))
			for n in s["nombres"]:
				v.flottant(str(n[1]), n[2])
				v.pv = clampi(v.pv + int(n[3]), 0, v.pv_max)
				coup = coup or bool(n[4])
				if n.size() > 5:
					# Un état posé, ou un état qui fait mal : son effet sur la cible.
					v.poser_effet(str(n[5]))
			if coup:
				v.subir()
	_scene = reste


func _draw() -> void:
	# L'arène reste visible : les actions s'y jouent. Le texte tient en bas, à la place des cases du joueur.
	var haut := size.y - PANNEAU
	draw_rect(Rect2(0, haut, size.x, PANNEAU), Color(NUIT, 0.97))
	draw_line(Vector2(0, haut), Vector2(size.x, haut), Color("3a3650"), 1.0)
	if courant < 0 or courant >= sequence.size():
		return
	var police := ThemeDB.fallback_font
	var cut: Dictionary = sequence[courant]
	var arrivee := clampf(_temps / 0.18, 0.0, 1.0)
	# Le nom du nœud et la ligne du dessous.
	draw_string(police, Vector2(0, haut + 44), str(cut["titre"]), HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, OR)
	var sous := str(cut["sous_titre"])
	if cut["acteur"] != "":
		sous = "%s · %s" % [_nom(cut["acteur"]), sous]
	draw_string(police, Vector2(0, haut + 70), sous, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, ATTENUE)
	var x := size.x / 2.0 - float(cut["pictos"].size()) * 20.0
	for p in cut["pictos"]:
		Picto.dessiner(self, str(p["pictogramme"]), Vector2(x + 20.0, haut + 98), 24.0, Color(str(p["couleur"])))
		x += 40.0
	var y := haut + 142.0
	var lignes_max := 4
	if cut["synergie"] != "":
		var r := Rect2(0, haut + 116, size.x, 92)
		var adverse: bool = cut.get("synergie_adverse", false)
		draw_rect(r, Color(ROUGE if adverse else OR, 0.9))
		var titre := ("SYNERGIE ADVERSE : %s" if adverse else "SYNERGIE : %s") % str(cut["synergie"]).to_upper()
		draw_string(police, Vector2(0, r.position.y + 32), titre, HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, NUIT)
		var ys := r.position.y + 56.0
		for ligne in [str(cut.get("synergie_qui", "")), str(cut.get("synergie_ligne", ""))]:
			var taille := 16
			while taille > 11 and police.get_string_size(ligne, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > size.x - 24:
				taille -= 1
			draw_string(police, Vector2(12, ys), ligne, HORIZONTAL_ALIGNMENT_CENTER, size.x - 24, taille, NUIT)
			ys += 22.0
		y = haut + 234.0
		lignes_max = 2
	# Les nombres : ils montent aussi sur les cibles, dans l'arène.
	var montres := 0
	for n in cut["nombres"]:
		if montres == lignes_max - 1 and cut["nombres"].size() > lignes_max:
			draw_string(police, Vector2(0, y), "… et %d autres" % (cut["nombres"].size() - montres), HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, ATTENUE)
			break
		var ligne := "%s  %s" % [_nom(str(n[0])), n[1]]
		draw_string(police, Vector2(0, y + (1.0 - arrivee) * -16.0), ligne, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, n[2])
		y += 28.0
		montres += 1
	# L'ordre du tour.
	var yl := haut + 284.0
	var i := 0
	for c in sequence:
		if c["acteur"] == "":
			continue
		var etat := "fait" if i < courant else ("en cours" if i == courant else "à venir")
		var couleur_l := TEAL if etat == "fait" else (OR if etat == "en cours" else Color(ATTENUE, 0.6))
		draw_string(police, Vector2(24, yl), "%d. %s · %s" % [i + 1, _nom(c["acteur"]), c["titre"]], HORIZONTAL_ALIGNMENT_LEFT, size.x - 140, 14, TEXTE if i <= courant else Color(ATTENUE, 0.6))
		draw_string(police, Vector2(size.x - 120, yl), etat, HORIZONTAL_ALIGNMENT_RIGHT, 96, 13, couleur_l)
		yl += 20.0
		i += 1
	draw_string(police, Vector2(0, size.y - 8), "touche pour accélérer, encore pour passer", HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, ATTENUE)
