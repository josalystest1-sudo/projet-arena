## Le banc d'essai graphique (docs/VISION.md § 4.2 : un personnage complet comme preuve avant la série). Un personnage
## dessiné par PixelLab (assets/personnages/<perso>/base.png une fois choisi, puis les candidats de la fiche, qu'un
## bouton fait défiler ; sans rien de tout cela, le dessin provisoire du jeu) est posé dans une salle
## (avec base.png viennent ses animations : les bandes d'images de anim/, jouées l'une après l'autre ; une animation
## qui a une « fleche » dans la fiche fait partir une flèche à l'image indiquée ; « aura », « avance » et « impact »
## ajoutent l'aura du tir chargé, le déplacement de la roulade et l'éclat d'un coup reçu)
## de pierre éclairée « façon Octopath » : une lumière chaude qu'on déplace au doigt, un clair de lune froid, l'ombre
## portée du personnage sur le sol, un relief calculé sur le sprite (la lumière accroche ses bords), de la poussière
## dans l'air, et un flou de profondeur en haut et en bas de l'image. Options : {perso: "archer"}.
extends Control

const FICHE := "res://assets/personnages/%s/fiche.json"
const BASE := "res://assets/personnages/%s/base.png"
const CANDIDAT := "res://assets/personnages/%s/candidats/%s"
## Une animation : une bande d'images côte à côte, et la même bande en relief (tools/pixellab.py animer).
const ANIMATION := "res://assets/personnages/%s/anim/%s.png"
const RELIEF := "res://assets/personnages/%s/anim/%s_relief.png"
const FLECHE := "res://assets/personnages/%s/fleche.png"
const IMAGES_PAR_SECONDE := 10.0
## Une animation qui ne boucle pas reste un instant sur sa dernière image, puis recommence.
const PAUSE_DE_FIN := 0.9
## La scène, en pixels du monde (un pixel du monde = un pixel du sprite).
const LARGEUR := 540.0
const HAUTEUR := 600.0
## Où le mur rencontre le sol, et où le personnage pose ses pieds.
const HORIZON := 418.0
const PIEDS := Vector2(262.0, 470.0)
const LUMIERE_DEPART := Vector2(352.0, 250.0)
const AMBIANCE := Color(0.22, 0.22, 0.36)
const CHAUD := Color(1.0, 0.74, 0.46)
const FROID := Color(0.52, 0.68, 1.0)
const ENERGIE := 1.2

const FLOU := "
shader_type canvas_item;
// Le flou de profondeur (net sur une bande, flou au-dessus et au-dessous), un halo sur les zones claires, un vignettage.
uniform float nette = 0.70;
uniform float bande = 0.20;
uniform float flou = 3.2;
uniform float halo = 0.45;
uniform float vignette = 0.62;
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	float k = smoothstep(bande, bande + 0.16, abs(UV.y - nette)) * flou;
	vec3 somme = texture(TEXTURE, UV).rgb;
	vec3 clair = vec3(0.0);
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 2.39996;
		float r = sqrt((float(i) + 0.5) / 12.0);
		vec2 o = vec2(cos(a), sin(a)) * r;
		somme += texture(TEXTURE, UV + o * px * k).rgb;
		clair += max(texture(TEXTURE, UV + o * px * 9.0).rgb - vec3(0.78), vec3(0.0));
	}
	vec3 c = somme / 13.0 + clair / 12.0 * halo;
	vec2 centre = (UV - vec2(0.5, 0.58)) * vec2(1.0, 0.85);
	c *= 1.0 - vignette * smoothstep(0.28, 0.82, length(centre));
	COLOR = vec4(c, 1.0);
}
"

var app: ArenaApp
var perso := "archer"
var fiche: Dictionary = {}
var vrai_sprite := false
## Ce qu'on peut montrer : {nom, image}. Le sprite retenu d'abord, puis les candidats de la fiche.
var images: Array[Dictionary] = []
var montre := 0
var etat: Label
var bouton_candidat: Button
## Les animations du sprite retenu : {id, nom, images, boucle, texture}. `joue` : celle qu'on voit, -1 pour la pose.
var animations: Array[Dictionary] = []
var joue := -1
var image_jouee := 0
var temps_image := 0.0
var bouton_animation: Button
var premier_plan: Node2D
## Les effets du jeu autour des images : la flèche qui vole, l'aura du tir chargé, le pas de côté (la roulade avance,
## un coup reçu fait reculer), l'éclair et la secousse d'un coup.
var texture_fleche: Texture2D
var lueur: Lueur
var pas_de_cote := Vector2.ZERO
var fige := -1.0
var eclair := 0.0
var secousse := 0.0
var recul := 0.0
var recul_pixels := 0.0
var cadre: SubViewportContainer
var monde: SubViewport
var camera: Camera2D
var lumiere: PointLight2D
var flamme: Flamme
var sprite: Sprite2D
var ombres: Array[Sprite2D] = []
var contact: Polygon2D
var pieds_image := Vector2.ZERO
var hauteur_sprite := 128.0
var gros_plan := true
var bouton_vue: Button
var temps := 0.0


func setup(p_app: ArenaApp, options: Dictionary) -> void:
	app = p_app
	perso = str(options.get("perso", "archer"))
	fiche = _lire_fiche()
	var colonne := VBoxContainer.new()
	colonne.set_anchors_preset(Control.PRESET_FULL_RECT)
	colonne.add_theme_constant_override("separation", 8)
	add_child(colonne)
	colonne.add_child(UiKit.spacer(6))
	colonne.add_child(UiKit.label("Banc d'essai : %s" % _nom(), 26, UiKit.GOLD))
	_monter_scene(colonne)
	var bas := MarginContainer.new()
	for cote in ["left", "right"]:
		bas.add_theme_constant_override("margin_" + cote, 16)
	colonne.add_child(bas)
	var textes := VBoxContainer.new()
	textes.add_theme_constant_override("separation", 6)
	bas.add_child(textes)
	etat = UiKit.label("", 15, Color.WHITE if vrai_sprite else UiKit.ORANGE, false)
	textes.add_child(etat)
	textes.add_child(UiKit.label("Glisse le doigt sur la scène pour déplacer la lumière : l'ombre et le relief suivent.", 15, UiKit.SOFT, false))
	var boutons := HBoxContainer.new()
	boutons.add_theme_constant_override("separation", 8)
	textes.add_child(boutons)
	bouton_vue = UiKit.button("", _changer_vue, 50, 18)
	bouton_vue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boutons.add_child(bouton_vue)
	if images.size() > 1:
		bouton_candidat = UiKit.button("Suivant (%d/%d)" % [montre + 1, images.size()], _suivant, 50, 18)
		bouton_candidat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boutons.add_child(bouton_candidat)
	if not animations.is_empty():
		bouton_animation = UiKit.button("", _animation_suivante, 50, 18)
		bouton_animation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boutons.add_child(bouton_animation)
	var retour := UiKit.button("Retour", func(): app.show_screen("settings"), 50, 18)
	retour.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boutons.add_child(retour)
	_cadrer()
	etat.text = _texte_etat()
	if not animations.is_empty():
		# « animation » : celle qu'on veut voir d'abord ; « fige » : arrêtée à cet instant (en secondes), pour une capture.
		var voulue := 0
		for i in range(animations.size()):
			if str(animations[i]["id"]) == str(options.get("animation", "")):
				voulue = i
		jouer(voulue)
		fige = float(options.get("fige", -1.0))


func _nom() -> String:
	if fiche.has("nom"):
		return "l'" + str(fiche["nom"]) if str(fiche["nom"]).left(1) in ["A", "E", "I", "O", "U"] else str(fiche["nom"])
	return perso


func _lire_fiche() -> Dictionary:
	var chemin := FICHE % perso
	if not FileAccess.file_exists(chemin):
		return {}
	var lu = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	return lu if lu is Dictionary else {}


func _texte_etat() -> String:
	var animations: Array[String] = []
	for a in fiche.get("animations", []):
		animations.append(str(a["nom"]).to_lower())
	var suite := "" if animations.is_empty() else " Animations à venir, après ton accord sur le sprite : %s." % ", ".join(animations)
	if not animations.is_empty():
		return "%s, dessiné par PixelLab, avec ses %d animations : le bouton « Animation » passe de l'une à l'autre." % [str(images[montre]["nom"]), animations.size()]
	if vrai_sprite:
		return "%s, dessiné par PixelLab." % str(images[montre]["nom"]) + suite
	return "Dessin provisoire : le sprite de PixelLab n'est pas encore produit." + suite


# ---------------------------------------------------------------------------
# La scène
# ---------------------------------------------------------------------------

func _monter_scene(parent: Control) -> void:
	cadre = SubViewportContainer.new()
	cadre.stretch = true
	cadre.custom_minimum_size = Vector2(0, HAUTEUR)
	cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cadre.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var passe := ShaderMaterial.new()
	var code := Shader.new()
	code.code = FLOU
	passe.shader = code
	cadre.material = passe
	cadre.gui_input.connect(_toucher)
	parent.add_child(cadre)
	monde = SubViewport.new()
	monde.size = Vector2i(int(LARGEUR), int(HAUTEUR))
	monde.transparent_bg = false
	monde.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	monde.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	cadre.add_child(monde)

	var teinte := CanvasModulate.new()
	teinte.color = AMBIANCE
	monde.add_child(teinte)
	camera = Camera2D.new()
	monde.add_child(camera)
	monde.add_child(Decor.new())

	# Le clair de lune : un rayon pâle depuis la fenêtre, et une lumière froide qui remplit les ombres.
	var rayon := Polygon2D.new()
	rayon.polygon = PackedVector2Array([Vector2(86, 150), Vector2(150, 150), Vector2(330, HAUTEUR), Vector2(150, HAUTEUR)])
	rayon.color = Color(FROID, 0.07)
	rayon.material = _ajoute()
	monde.add_child(rayon)
	var lune := _lampe(FROID, 0.50, 620.0)
	lune.position = Vector2(118, 200)
	lune.height = 90.0
	monde.add_child(lune)

	_poser_personnage()

	lumiere = _lampe(CHAUD, ENERGIE, 520.0)
	lumiere.height = 70.0
	lumiere.position = LUMIERE_DEPART
	monde.add_child(lumiere)
	flamme = Flamme.new()
	flamme.material = _ajoute()
	monde.add_child(flamme)

	var poussiere := CPUParticles2D.new()
	poussiere.position = Vector2(LARGEUR / 2.0, 330)
	poussiere.amount = 46
	poussiere.lifetime = 7.0
	poussiere.preprocess = 7.0
	poussiere.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	poussiere.emission_rect_extents = Vector2(LARGEUR / 2.0 + 60, 250)
	poussiere.direction = Vector2(0.35, -1)
	poussiere.spread = 40.0
	poussiere.gravity = Vector2.ZERO
	poussiere.initial_velocity_min = 3.0
	poussiere.initial_velocity_max = 9.0
	poussiere.scale_amount_min = 1.0
	poussiere.scale_amount_max = 2.0
	poussiere.color = Color(1.0, 0.9, 0.7, 0.55)
	var fondu := Gradient.new()
	fondu.set_color(0, Color(1, 1, 1, 0))
	fondu.set_color(1, Color(1, 1, 1, 0))
	fondu.add_point(0.3, Color(1, 1, 1, 1))
	fondu.add_point(0.7, Color(1, 1, 1, 1))
	poussiere.color_ramp = fondu
	poussiere.material = _ajoute()
	monde.add_child(poussiere)

	premier_plan = PremierPlan.new()
	monde.add_child(premier_plan)
	_suivre_lumiere()


func _lampe(couleur: Color, energie: float, portee: float) -> PointLight2D:
	var halo := GradientTexture2D.new()
	halo.width = 256
	halo.height = 256
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(1.0, 0.5)
	var degrade := Gradient.new()
	degrade.set_color(0, Color.WHITE)
	degrade.set_color(1, Color(1, 1, 1, 0))
	degrade.add_point(0.35, Color(1, 1, 1, 0.55))
	halo.gradient = degrade
	var lampe := PointLight2D.new()
	lampe.texture = halo
	lampe.texture_scale = portee / 128.0
	lampe.color = couleur
	lampe.energy = energie
	return lampe


## Un matériau qui s'ajoute à l'image sans être éclairé (flamme, rayon, poussière).
func _ajoute() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return m


func _poser_personnage() -> void:
	_charger_images()
	contact = Polygon2D.new()
	contact.color = Color(0, 0, 0, 0.5)
	contact.position = PIEDS
	monde.add_child(contact)
	# L'ombre portée : la silhouette couchée sur le sol, à l'opposé de la lumière ; trois couches pour un bord doux.
	for i in range(3):
		var o := Sprite2D.new()
		o.centered = false
		o.modulate = Color(0.02, 0.02, 0.06, 0.20)
		var plat := CanvasItemMaterial.new()
		plat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		o.material = plat
		monde.add_child(o)
		ombres.append(o)
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.position = PIEDS
	monde.add_child(sprite)
	montrer(0)


## Le sprite retenu s'il existe, puis les candidats de la fiche ; sinon le dessin provisoire du jeu, agrandi huit fois.
func _charger_images() -> void:
	images.clear()
	var retenu := _lire_image(BASE % perso)
	if retenu != null:
		images.append({"nom": "Sprite retenu", "image": retenu})
	# Une fois le sprite retenu, on ne montre plus les candidats : on joue ses animations.
	var fichiers: Array = [] if retenu != null else fiche.get("candidats", [])
	if retenu != null:
		_charger_animations()
	for i in range(fichiers.size()):
		var lue := _lire_image(CANDIDAT % [perso, str(fichiers[i])])
		if lue != null:
			images.append({"nom": "Candidat %d sur %d" % [i + 1, fichiers.size()], "image": lue})
	vrai_sprite = not images.is_empty()
	if images.is_empty():
		images.append({"nom": "Dessin provisoire", "image": provisoire(str(fiche.get("classe", perso)))})


func _lire_image(chemin: String) -> Image:
	if not ResourceLoader.exists(chemin):
		return null
	var texture := load(chemin) as Texture2D
	if texture == null:
		return null
	var lue := texture.get_image()
	lue.convert(Image.FORMAT_RGBA8)
	return lue


## Montre l'image numéro i : le sprite, son relief, son ombre et son ombre de contact.
func montrer(i: int) -> void:
	montre = posmod(i, images.size())
	var image: Image = images[montre]["image"]
	var utile := image.get_used_rect()
	pieds_image = Vector2(utile.position.x + utile.size.x / 2.0, utile.end.y)
	hauteur_sprite = float(utile.size.y)
	var couleur := ImageTexture.create_from_image(image)
	var tour := PackedVector2Array()
	for k in range(20):
		var a := TAU * k / 20.0
		tour.append(Vector2(cos(a) * utile.size.x * 0.42, sin(a) * 7.0))
	contact.polygon = tour
	for o in ombres:
		o.texture = couleur
		o.offset = -pieds_image
	var relief := CanvasTexture.new()
	relief.diffuse_texture = couleur
	relief.normal_texture = ImageTexture.create_from_image(relief_de(image))
	sprite.texture = relief
	sprite.offset = -pieds_image
	sprite.hframes = 1
	sprite.frame = 0
	for o in ombres:
		o.hframes = 1
		o.frame = 0
	if lumiere != null:
		_suivre_lumiere()
	if bouton_vue != null:
		_cadrer()
	if etat != null:
		etat.text = _texte_etat()
	if bouton_candidat != null:
		bouton_candidat.text = "Suivant (%d/%d)" % [montre + 1, images.size()]


func _suivant() -> void:
	app.sfx.play("clic")
	montrer(montre + 1)


## Les animations de la fiche dont la bande existe.
func _charger_animations() -> void:
	animations.clear()
	texture_fleche = load(FLECHE % perso) as Texture2D if ResourceLoader.exists(FLECHE % perso) else null
	var largeur := int(fiche.get("taille", [128, 128])[0])
	for a in fiche.get("animations", []):
		var chemin := ANIMATION % [perso, str(a["id"])]
		var chemin_relief := RELIEF % [perso, str(a["id"])]
		if not ResourceLoader.exists(chemin) or not ResourceLoader.exists(chemin_relief):
			continue
		var couleur := load(chemin) as Texture2D
		var texture := CanvasTexture.new()
		texture.diffuse_texture = couleur
		texture.normal_texture = load(chemin_relief) as Texture2D
		animations.append({"id": str(a["id"]), "nom": str(a["nom"]), "images": maxi(1, couleur.get_width() / largeur), "boucle": bool(a.get("boucle", false)), "fleche": a.get("fleche", {}), "couleur": couleur, "texture": texture,
			"ips": float(a.get("ips", IMAGES_PAR_SECONDE)), "entiere": str(a.get("methode", "")) == "squelette",
			"aura": a.get("aura", {}), "avance": a.get("avance", {}), "impact": a.get("impact", {})})


## Joue l'animation numéro i (la pose seule pour -1). Les images partent de la pose : même point d'appui des pieds.
func jouer(i: int) -> void:
	joue = i if i >= 0 and i < animations.size() else -1
	image_jouee = -1
	temps_image = 0.0
	eclair = 0.0
	secousse = 0.0
	recul = 0.0
	_decaler(Vector2.ZERO)
	if lueur != null:
		lueur.force = 0.0
	if joue < 0:
		montrer(montre)
	else:
		var a: Dictionary = animations[joue]
		sprite.texture = a["texture"]
		sprite.hframes = int(a["images"])
		sprite.frame = 0
		for o in ombres:
			o.texture = a["couleur"]
			o.hframes = int(a["images"])
			o.frame = 0
	if bouton_animation != null:
		bouton_animation.text = "Animation : %s" % (str(animations[joue]["nom"]).to_lower() if joue >= 0 else "pose")


## Fait partir une flèche du point du sprite que la fiche indique ({image, x, y, chargee}). Dans le vrai combat,
## elle ira jusqu'à sa cible ; ici elle traverse la scène.
func tirer(fleche: Dictionary) -> Fleche:
	var f := Fleche.new()
	f.chargee = bool(fleche.get("chargee", false))
	f.texture = texture_fleche
	f.vitesse = float(fleche.get("vitesse", Fleche.VITESSE))
	# « x », « y » : l'encoche de la flèche sur la corde (le haut du fût), en pixels du sprite.
	f.position = _coin() + Vector2(float(fleche.get("x", 0)), float(fleche.get("y", 0)) - 3.0)
	monde.add_child(f)
	monde.move_child(f, premier_plan.get_index())
	return f


## Un coup reçu ({image, x, y, recul}) : un éclat à l'endroit touché, un éclair blanc sur le personnage, une secousse
## de la vue, et le personnage recule de quelques pixels avant de revenir.
func frapper(impact: Dictionary) -> Eclat:
	eclair = 0.1
	secousse = 0.25
	recul = 1.0
	recul_pixels = float(impact.get("recul", 6))
	var e := Eclat.new()
	e.position = _coin() + Vector2(float(impact.get("x", 64)), float(impact.get("y", 64)))
	monde.add_child(e)
	monde.move_child(e, premier_plan.get_index())
	return e


## Le coin haut gauche de l'image du personnage, dans la scène.
func _coin() -> Vector2:
	return PIEDS + pas_de_cote - pieds_image


func _decaler(ou: Vector2) -> void:
	if ou.is_equal_approx(pas_de_cote) or sprite == null:
		return
	pas_de_cote = ou
	sprite.position = PIEDS + pas_de_cote
	if lumiere != null:
		_suivre_lumiere()


## Où en est l'animation, en images (avec des fractions) : pour les effets qui grandissent entre deux images.
static func avancee(ecoule: float, nombre: int, boucle: bool, ips: float, entiere: bool) -> float:
	if boucle:
		return fmod(ecoule * ips, float(maxi(1, nombre if entiere else nombre - 1)))
	return fmod(ecoule * ips, float(nombre) + ceilf(PAUSE_DE_FIN * ips))


func _animation_suivante() -> void:
	app.sfx.play("clic")
	jouer(joue + 1 if joue + 1 < animations.size() else -1)


## L'image à montrer après `ecoule` secondes, à `ips` images par seconde : une boucle par texte saute sa dernière
## image (la même que la première), une boucle `entiere` (par squelette) les joue toutes ; une animation simple tient
## sa dernière image le temps de la pause, puis recommence.
static func image_au_temps(ecoule: float, nombre: int, boucle: bool, ips: float = IMAGES_PAR_SECONDE, entiere: bool = false) -> int:
	var pas := int(floor(ecoule * ips))
	if boucle:
		return pas % maxi(1, nombre if entiere else nombre - 1)
	var cycle := nombre + int(ceil(PAUSE_DE_FIN * ips))
	return mini(pas % cycle, nombre - 1)


static func provisoire(classe: String) -> Image:
	var lignes: Array = PixelSprites.SPRITES.get(classe, PixelSprites.SPRITES["guerrier"])
	var tenue := Color("3f7d4e")
	var petite := Image.create(PixelSprites.GRID, PixelSprites.GRID, false, Image.FORMAT_RGBA8)
	for y in range(lignes.size()):
		var ligne: String = lignes[y]
		for x in range(ligne.length()):
			var c := ligne[x]
			if c == ".":
				continue
			var couleur: Color = tenue if c == "T" else (tenue.darkened(0.35) if c == "D" else PixelSprites.PALETTE.get(c, Color.MAGENTA))
			petite.set_pixel(x, y, couleur)
	petite.resize(PixelSprites.GRID * 8, PixelSprites.GRID * 8, Image.INTERPOLATE_NEAREST)
	return petite


## Une carte de relief calculée depuis le sprite : la silhouette est bombée (plus haute loin du bord) et les zones
## claires ressortent un peu. La lumière de la scène accroche alors les bords tournés vers elle.
static func relief_de(image: Image) -> Image:
	var l := image.get_width()
	var h := image.get_height()
	var rayon := 6
	var dedans := PackedInt32Array()
	dedans.resize(l * h)
	for y in range(h):
		for x in range(l):
			dedans[y * l + x] = rayon if image.get_pixel(x, y).a > 0.5 else 0
	# La distance au bord, par passes : un pixel ne peut dépasser son voisin le plus bas de plus de un.
	for passe in range(rayon):
		for y in range(h):
			for x in range(l):
				var i := y * l + x
				if dedans[i] == 0:
					continue
				var bas := rayon
				bas = mini(bas, dedans[i - 1] if x > 0 else 0)
				bas = mini(bas, dedans[i + 1] if x < l - 1 else 0)
				bas = mini(bas, dedans[i - l] if y > 0 else 0)
				bas = mini(bas, dedans[i + l] if y < h - 1 else 0)
				dedans[i] = mini(dedans[i], bas + 1)
	var haut := PackedFloat32Array()
	haut.resize(l * h)
	for y in range(h):
		for x in range(l):
			var i := y * l + x
			if dedans[i] > 0:
				haut[i] = sqrt(float(dedans[i]) / rayon) * 0.75 + image.get_pixel(x, y).get_luminance() * 0.25
	var carte := Image.create(l, h, false, Image.FORMAT_RGBA8)
	var force := 2.2
	for y in range(h):
		for x in range(l):
			var i := y * l + x
			if dedans[i] == 0:
				carte.set_pixel(x, y, Color(0.5, 0.5, 1.0, 0.0))
				continue
			var gauche := haut[i - 1] if x > 0 else 0.0
			var droite := haut[i + 1] if x < l - 1 else 0.0
			var dessus := haut[i - l] if y > 0 else 0.0
			var dessous := haut[i + l] if y < h - 1 else 0.0
			var n := Vector3((gauche - droite) * force, (dessous - dessus) * force, 1.0).normalized()
			carte.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
	return carte


# ---------------------------------------------------------------------------
# La lumière, l'ombre, la vue
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	temps += delta
	if lumiere == null:
		return
	# La flamme vacille.
	var vacille := 1.0 + 0.07 * sin(temps * 9.0) + 0.05 * sin(temps * 23.0 + 1.3)
	lumiere.energy = ENERGIE * vacille
	flamme.vacille = vacille
	flamme.queue_redraw()
	if joue >= 0:
		temps_image = fige if fige >= 0.0 else temps_image + delta
		var a: Dictionary = animations[joue]
		var nombre := int(a["images"])
		var ips := float(a["ips"])
		var image := image_au_temps(temps_image, nombre, bool(a["boucle"]), ips, bool(a["entiere"]))
		var ou := avancee(temps_image, nombre, bool(a["boucle"]), ips, bool(a["entiere"]))
		if image != image_jouee:
			var fleche: Dictionary = a["fleche"]
			if not fleche.is_empty() and image == int(fleche["image"]):
				tirer(fleche)
			var impact: Dictionary = a["impact"]
			if not impact.is_empty() and image == int(impact["image"]):
				frapper(impact)
		image_jouee = image
		sprite.frame = image_jouee
		for o in ombres:
			o.frame = image_jouee
		# L'aura du tir chargé : elle grandit tant qu'il bande l'arc, et part avec la flèche.
		var aura: Dictionary = a["aura"]
		if not aura.is_empty() and lueur == null:
			lueur = Lueur.new()
			monde.add_child(lueur)
			monde.move_child(lueur, premier_plan.get_index())
		if lueur != null:
			lueur.force = 0.0
			if not aura.is_empty() and ou >= float(aura["de"]) and ou < float(aura["a"]) + 1.0:
				lueur.force = clampf((ou - float(aura["de"])) / maxf(1.0, float(aura["a"]) - float(aura["de"])), 0.1, 1.0)
				lueur.longueur = float(aura.get("longueur", 70))
				lueur.position = _coin() + Vector2(float(aura["x"]), float(aura["y"]))
		# Le pas de côté : la roulade avance pendant qu'il roule ; un coup reçu le fait reculer un instant.
		var voulu := Vector2.ZERO
		var avance: Dictionary = a["avance"]
		if not avance.is_empty():
			var t := clampf((ou - float(avance["de"])) / maxf(1.0, float(avance["a"]) - float(avance["de"])), 0.0, 1.0)
			voulu.x = float(avance["pixels"]) * t * t * (3.0 - 2.0 * t)
		if recul > 0.0:
			recul = maxf(0.0, recul - delta / 0.35)
			voulu.x -= recul_pixels * recul * recul
		_decaler(voulu.round())
	# L'éclair et la secousse d'un coup reçu.
	if eclair > 0.0 or sprite.self_modulate != Color.WHITE:
		eclair = maxf(0.0, eclair - delta)
		sprite.self_modulate = Color.WHITE.lerp(Color(4.0, 4.0, 4.0), clampf(eclair / 0.1, 0.0, 1.0))
	if secousse > 0.0 or camera.offset != Vector2.ZERO:
		secousse = maxf(0.0, secousse - delta)
		camera.offset = Vector2(sin(temps * 97.0), cos(temps * 71.0)) * 5.0 * (secousse / 0.25)


func _toucher(event: InputEvent) -> void:
	var ou := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		ou = event.position
	elif event is InputEventScreenDrag:
		ou = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		ou = event.position
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		ou = event.position
	if ou == Vector2.INF:
		return
	deplacer_lumiere(camera.position + (ou - cadre.size / 2.0) / camera.zoom.x)


func deplacer_lumiere(ou: Vector2) -> void:
	lumiere.position = Vector2(clampf(ou.x, 20.0, LARGEUR - 20.0), clampf(ou.y, 60.0, HORIZON - 24.0))
	_suivre_lumiere()


## L'ombre portée s'allonge à l'opposé de la lumière ; plus la lumière est basse, plus l'ombre est longue.
func _suivre_lumiere() -> void:
	flamme.position = lumiere.position
	var pieds := PIEDS + pas_de_cote
	var ecart := pieds - lumiere.position
	var haut := maxf(ecart.y, 60.0)
	var penche := clampf(ecart.x / haut, -1.6, 1.6) * 0.75
	var longueur := clampf(0.26 + 70.0 / haut * 0.22, 0.26, 0.62)
	for i in range(ombres.size()):
		var bord := 1.0 + i * 0.045
		ombres[i].transform = Transform2D(Vector2(bord, 0), Vector2(-penche * bord, -longueur * bord), pieds + Vector2(0, 1))
	contact.position = pieds


func _changer_vue() -> void:
	app.sfx.play("clic")
	gros_plan = not gros_plan
	_cadrer()


func _cadrer() -> void:
	if gros_plan:
		camera.zoom = Vector2(2, 2)
		camera.position = PIEDS + Vector2(8, -hauteur_sprite * 0.5 - 18)
		bouton_vue.text = "Voir à la taille du combat"
	else:
		camera.zoom = Vector2(1, 1)
		camera.position = Vector2(LARGEUR / 2.0, HAUTEUR / 2.0)
		bouton_vue.text = "Voir en gros plan"
	var passe := cadre.material as ShaderMaterial
	# La bande nette suit le personnage dans l'image.
	passe.set_shader_parameter("nette", 0.50 if gros_plan else 0.70)
	passe.set_shader_parameter("bande", 0.26 if gros_plan else 0.13)


# ---------------------------------------------------------------------------
# Le décor (provisoire, dessiné par le code : il sera remplacé par un décor de PixelLab)
# ---------------------------------------------------------------------------

class Decor:
	extends Node2D

	const PIERRE := Color("7d788c")
	const JOINT := Color("3c3a4a")

	## Un tirage fixe entre 0 et 1 pour une case : le décor est toujours le même.
	static func hasard(x: int, y: int) -> float:
		return float(absi((x * 73856093) ^ (y * 19349663)) % 1000) / 1000.0

	func _draw() -> void:
		var gauche := -420.0
		var droite := LARGEUR + 420.0
		# Le mur du fond : des rangs de pierres décalés, chacune d'une teinte un peu différente.
		draw_rect(Rect2(gauche, -200, droite - gauche, HORIZON + 200), JOINT)
		var rang := 0
		var y := -196.0
		while y < HORIZON:
			var haute := 24.0
			var x := gauche + (22.0 if rang % 2 == 1 else 0.0) - 44.0
			var colonne := 0
			while x < droite:
				var large := 44.0 + floorf(hasard(colonne, rang) * 3.0) * 6.0
				var ton := 0.80 + hasard(colonne * 7 + 3, rang * 5 + 1) * 0.30
				draw_rect(Rect2(x + 1, y + 1, large - 2, haute - 2), Color(PIERRE.r * ton, PIERRE.g * ton, PIERRE.b * ton))
				draw_rect(Rect2(x + 1, y + 1, large - 2, 2), Color(1, 1, 1, 0.07))
				draw_rect(Rect2(x + 1, y + haute - 4, large - 2, 3), Color(0, 0, 0, 0.16))
				if hasard(colonne * 3 + 11, rang * 13 + 7) > 0.86:
					draw_rect(Rect2(x + 8, y + 9, large * 0.4, 2), Color(0, 0, 0, 0.22))
				x += large
				colonne += 1
			y += haute
			rang += 1
		# La fenêtre en arc et son ciel de nuit.
		var arc := PackedVector2Array([Vector2(86, 300), Vector2(86, 176)])
		for i in range(13):
			var a := PI + PI * i / 12.0
			arc.append(Vector2(118 + cos(a) * 32, 176 + sin(a) * 34))
		arc.append(Vector2(150, 300))
		draw_colored_polygon(arc, Color("131a3a"))
		draw_circle(Vector2(124, 190), 13, Color("dfe8ff"))
		draw_circle(Vector2(129, 187), 11, Color("131a3a"))
		for i in range(7):
			draw_rect(Rect2(92 + hasard(i, 91) * 52, 204 + hasard(i, 17) * 80, 1, 1), Color("c9d4ff"))
		draw_rect(Rect2(116, 150, 4, 150), Color("23212e"))
		draw_rect(Rect2(86, 236, 64, 4), Color("23212e"))
		draw_polyline(arc, Color("5d596c"), 4.0)
		draw_rect(Rect2(80, 300, 76, 8), Color("9a95a8"))
		# Deux piliers, une bannière.
		for px: float in [-8.0, 448.0]:
			draw_rect(Rect2(px, -200, 52, HORIZON + 200), Color("7c7789"))
			draw_rect(Rect2(px, -200, 7, HORIZON + 200), Color(1, 1, 1, 0.10))
			draw_rect(Rect2(px + 40, -200, 12, HORIZON + 200), Color(0, 0, 0, 0.26))
			draw_rect(Rect2(px - 6, HORIZON - 22, 64, 22), Color("8f8a9c"))
			draw_rect(Rect2(px - 6, HORIZON - 22, 64, 3), Color(1, 1, 1, 0.12))
			draw_rect(Rect2(px - 6, 96, 64, 14), Color("8f8a9c"))
		var toile := PackedVector2Array([Vector2(372, 96), Vector2(428, 96), Vector2(428, 290), Vector2(400, 268), Vector2(372, 290)])
		draw_colored_polygon(toile, Color("8e2b33"))
		draw_rect(Rect2(372, 96, 6, 186), Color(0, 0, 0, 0.18))
		draw_rect(Rect2(366, 90, 68, 7), Color("c8a04a"))
		draw_colored_polygon(PackedVector2Array([Vector2(400, 150), Vector2(414, 176), Vector2(400, 202), Vector2(386, 176)]), Color("d9b45a"))
		draw_rect(Rect2(372, 240, 56, 3), Color("c8a04a"))
		# Le sol : des dalles en perspective, qui fuient vers le fond.
		draw_rect(Rect2(gauche, HORIZON, droite - gauche, HAUTEUR - HORIZON + 240), Color("5d596b"))
		var fuite := Vector2(LARGEUR / 2.0, HORIZON - 150.0)
		var ligne := HORIZON
		var pas := 9.0
		var bande := 0
		while ligne < HAUTEUR + 240:
			var suivante := ligne + pas
			var cotes := -14
			while cotes < 14:
				var bas_g := fuite.x + (cotes * 96.0 + (48.0 if bande % 2 == 1 else 0.0) - fuite.x + LARGEUR / 2.0) * (suivante - fuite.y) / 260.0
				var bas_d := fuite.x + ((cotes + 1) * 96.0 + (48.0 if bande % 2 == 1 else 0.0) - fuite.x + LARGEUR / 2.0) * (suivante - fuite.y) / 260.0
				var haut_g := fuite.x + (bas_g - fuite.x) * (ligne - fuite.y) / (suivante - fuite.y)
				var haut_d := fuite.x + (bas_d - fuite.x) * (ligne - fuite.y) / (suivante - fuite.y)
				var ton := 0.82 + hasard(cotes + 40, bande + 9) * 0.30
				var dalle := PackedVector2Array([Vector2(haut_g + 1, ligne + 1), Vector2(haut_d - 1, ligne + 1), Vector2(bas_d - 1, suivante - 1), Vector2(bas_g + 1, suivante - 1)])
				draw_colored_polygon(dalle, Color(0.50 * ton, 0.48 * ton, 0.58 * ton))
				cotes += 1
			ligne = suivante
			pas *= 1.42
			bande += 1
		draw_rect(Rect2(gauche, HORIZON - 3, droite - gauche, 5), Color(0, 0, 0, 0.35))


## Une flèche qui file vers la droite : le sprite de la flèche (assets/personnages/<perso>/fleche.png, la même que
## celle qu'on voit sur la corde), deux images fantômes derrière elle pour la vitesse. Chargée, elle porte une aura
## dorée et laisse une traînée d'étincelles. Sans sprite : un trait dessiné par le code.
class Fleche:
	extends Node2D

	## En pixels par seconde : la flèche traverse la scène en un clin d'œil (« vitesse » dans la fiche).
	const VITESSE := 1900.0
	var vitesse := VITESSE
	var chargee := false
	var texture: Texture2D
	var lueur: Lueur

	func _init() -> void:
		var plat := CanvasItemMaterial.new()
		plat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = plat
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _ready() -> void:
		if chargee:
			lueur = Lueur.new()
			lueur.longueur = float(texture.get_width()) if texture != null else 29.0
			lueur.en_vol = true
			lueur.force = 1.0
			lueur.position = Vector2(0, 3)
			add_child(lueur)

	func _process(delta: float) -> void:
		position.x += vitesse * (1.25 if chargee else 1.0) * delta
		if position.x > LARGEUR + 460.0:
			queue_free()

	func _draw() -> void:
		if texture != null:
			# Les images fantômes s'écartent avec la vitesse : une traînée, pas trois flèches.
			var pas := clampf(vitesse / 60.0, 14.0, 40.0)
			draw_texture(texture, Vector2(-pas * 2.0, 0), Color(1, 1, 1, 0.12))
			draw_texture(texture, Vector2(-pas, 0), Color(1, 1, 1, 0.3))
			draw_texture(texture, Vector2.ZERO)
			return
		draw_rect(Rect2(0, 3, 24, 1), Color("6b4a32"))
		draw_rect(Rect2(0, 2, 5, 1), Color("b03a3a"))
		draw_rect(Rect2(0, 4, 5, 1), Color("b03a3a"))
		draw_colored_polygon(PackedVector2Array([Vector2(24, 1), Vector2(29, 3.5), Vector2(24, 6)]), Color("d9b45a"))


## L'aura dorée du tir chargé, dessinée en gros pixels et ajoutée à l'image : une lueur le long de la flèche, un halo
## qui bat sur la pointe, des étincelles qui convergent vers elle (pendant la charge) ou qui restent en traînée
## (en vol). `force` va de 0 à 1 : l'aura grandit tant qu'il bande l'arc. L'origine est l'encoche de la flèche.
class Lueur:
	extends Node2D

	var longueur := 70.0
	var force := 0.0
	var en_vol := false
	var temps := 0.0

	func _init() -> void:
		var ajoute := CanvasItemMaterial.new()
		ajoute.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		ajoute.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = ajoute

	func _process(delta: float) -> void:
		temps += delta
		queue_redraw()

	func _draw() -> void:
		if force <= 0.0:
			return
		var bat := 0.75 + 0.25 * sin(temps * 17.0)
		# La lueur le long du fût : trois épaisseurs, de plus en plus pâles.
		for k in range(3):
			draw_rect(Rect2(6, -1 - k * 2, longueur - 6, 4 + k * 4), Color(1.0, 0.78, 0.3, 0.11 * force * bat))
		draw_rect(Rect2(10, 0, longueur - 12, 2), Color(1.0, 0.93, 0.6, 0.5 * force))
		# Le halo de la pointe : des losanges emboîtés.
		var pointe := Vector2(longueur - 3, 1)
		var rayon := (4.0 + 9.0 * force) * (0.85 + 0.15 * bat)
		for k in range(3):
			var r := floorf(rayon * (1.0 - k * 0.3))
			draw_colored_polygon(PackedVector2Array([pointe + Vector2(-r, 0), pointe + Vector2(0, -r), pointe + Vector2(r, 0), pointe + Vector2(0, r)]),
				Color(1.0, 0.82 + k * 0.06, 0.35 + k * 0.2, 0.16 * force))
		# Les étincelles : de gros pixels, posés sur la grille.
		for i in range(14):
			var phase := fmod(temps * (1.5 + (i % 3) * 0.35) + i * 0.37, 1.0)
			var angle := i * 2.399 + (0.0 if en_vol else temps * 0.8)
			var ou: Vector2
			var alpha := force
			if en_vol:
				ou = Vector2(-phase * 150.0 - 4.0, sin(i * 1.7 + temps * 9.0) * (2.0 + phase * 7.0) + 1.0)
				alpha *= 1.0 - phase
			else:
				ou = pointe + Vector2(cos(angle), sin(angle) * 0.8) * (4.0 + 30.0 * force * (1.0 - phase))
				alpha *= 0.35 + 0.65 * phase
			var taille := 2.0 if i % 4 == 0 else 1.0
			draw_rect(Rect2(floorf(ou.x), floorf(ou.y), taille, taille), Color(1.0, 0.9, 0.55, 0.85 * alpha))


## L'éclat d'un coup reçu : une étoile blanche qui s'ouvre et s'éteint en un quart de seconde.
class Eclat:
	extends Node2D

	const DUREE := 0.22
	var age := 0.0

	func _init() -> void:
		var ajoute := CanvasItemMaterial.new()
		ajoute.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		ajoute.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = ajoute

	func _process(delta: float) -> void:
		age += delta
		if age >= DUREE:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var t := clampf(age / DUREE, 0.0, 1.0)
		var long := 6.0 + 26.0 * t
		var alpha := 1.0 - t
		for i in range(8):
			var sens := Vector2.from_angle(i * TAU / 8.0 + 0.2)
			var portee := long * (1.0 if i % 2 == 0 else 0.6)
			draw_line(sens * (3.0 + 8.0 * t), sens * portee, Color(1.0, 0.95, 0.8, alpha), 2.0)
		draw_circle(Vector2.ZERO, 7.0 * (1.0 - t), Color(1.0, 1.0, 0.9, 0.8 * alpha))


## La flamme qu'on déplace : un cœur clair et un halo, ajoutés à l'image.
class Flamme:
	extends Node2D

	var vacille := 1.0

	func _draw() -> void:
		for i in range(6):
			draw_circle(Vector2.ZERO, (30.0 - i * 4.5) * vacille, Color(1.0, 0.55, 0.2, 0.05 + i * 0.012))
		draw_colored_polygon(PackedVector2Array([Vector2(-5, 4), Vector2(0, -11 * vacille), Vector2(5, 4), Vector2(0, 8)]), Color(1.0, 0.62, 0.22, 0.9))
		draw_colored_polygon(PackedVector2Array([Vector2(-2.5, 3), Vector2(0, -5 * vacille), Vector2(2.5, 3), Vector2(0, 6)]), Color(1.0, 0.95, 0.7, 0.95))


## Le premier plan : des masses sombres, hors de la bande nette (donc floues), qui donnent la profondeur.
class PremierPlan:
	extends Node2D

	static func hasard(x: int, y: int) -> float:
		return float(absi((x * 73856093) ^ (y * 19349663)) % 1000) / 1000.0

	func _init() -> void:
		var plat := CanvasItemMaterial.new()
		plat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = plat

	func _draw() -> void:
		var nuit := Color(0.045, 0.04, 0.085)
		draw_rect(Rect2(-420, -200, 452, HAUTEUR + 440), nuit)
		draw_rect(Rect2(32, -200, 10, HAUTEUR + 440), Color(nuit, 0.55))
		draw_rect(Rect2(-420, HAUTEUR - 34, LARGEUR + 840, 300), nuit)
		for i in range(9):
			var x := -60.0 + i * 78.0 + hasard(i, 5) * 30.0
			var large := 40.0 + hasard(i, 23) * 50.0
			var haute := 12.0 + hasard(i, 41) * 26.0
			draw_colored_polygon(PackedVector2Array([Vector2(x, HAUTEUR - 32), Vector2(x + large * 0.2, HAUTEUR - 32 - haute), Vector2(x + large * 0.75, HAUTEUR - 32 - haute * 0.8), Vector2(x + large, HAUTEUR - 32)]), nuit)
		draw_colored_polygon(PackedVector2Array([Vector2(LARGEUR - 70, HAUTEUR - 30), Vector2(LARGEUR - 30, HAUTEUR - 74), Vector2(LARGEUR + 40, HAUTEUR - 92), Vector2(LARGEUR + 420, HAUTEUR - 60), Vector2(LARGEUR + 420, HAUTEUR - 30)]), nuit)
