# -*- coding: utf-8 -*-
"""Les poses des animations de l'Archer, image par image, pour l'animation par squelette de PixelLab.

    python tools/poses_archer.py [apercu <dossier>]

Écrit assets/personnages/archer/poses.json : pour chaque animation, un ou plusieurs appels (une description de
l'apparence, puis un squelette par image). `tools/pixellab.py animer archer` les lit et fait dessiner les images.
Avec « apercu <dossier> », dessine aussi chaque animation en bonshommes fil de fer (il faut Pillow), pour relire les
poses avant de dépenser quoi que ce soit.

Le squelette de départ (assets/personnages/archer/squelette.json : les articulations et la pose de garde) a été lu
sur le sprite par PixelLab (`python tools/pixellab.py squelette archer`). Tout est en pixels du sprite (128 × 128),
l'axe y vers le bas, les angles en degrés (0 : vers la droite, 90 : vers le bas, −90 : vers le haut).

Une pose se décrit par quelques réglages (`G` : la garde), pas par ses vingt-sept points : où est le bassin, comment
penche le buste, où sont les mains et les pieds. Les coudes et les genoux en découlent (les membres gardent leur
longueur), et les poses entre deux poses clés se calculent.
"""
import io
import json
import math
import os
import sys

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOSSIER = os.path.join(RACINE, "assets", "personnages", "archer")
COTE = 128.0

# Les longueurs des membres, mesurées sur la pose de garde.
BUSTE, COU = 28.6, 16.4
BRAS, AVANT_BRAS = 15.3, 16.8
BRAS_AR, AVANT_BRAS_AR = 16.5, 18.8
CUISSE, TIBIA, PIED = 23.6, 23.5, 13.6
CUISSE_AR, TIBIA_AR, PIED_AR = 23.9, 24.3, 8.9
ARC_1, ARC_2 = 20.2, 23.3
CARQUOIS, CAPE_1, CAPE_2 = 13.0, 26.9, 20.9

# La garde : la pose du sprite de base.
G = {
    "root": (61.0, 67.5), "torse": -85.4, "etire": 1.0, "dos": 0.0, "tete": -66.0, "bassin": 0.0,
    "ouv_av": 1.0, "ouv_ar": 1.0,
    "main_arc": (85.1, 70.5), "coude_arc": 1.0, "arc": -32.0, "courbe": 0.0,
    "main_corde": (59.0, 60.0), "coude_corde": 1.0,
    "pied_av": (79.8, 111.9), "pied_ar": (37.8, 112.5), "apied_av": 26.6, "apied_ar": 122.6,
    "carquois": 0.0, "cape0": (0.0, 0.0), "cape1": 111.8, "cape2": 106.7,
    "tourne": 0.0, "pivot": (64.0, 100.0), "sol": 0.0,
    "force": {},
}


def vers(angle):
    a = math.radians(angle)
    return (math.cos(a), math.sin(a))


def plus(p, v, k=1.0):
    return (p[0] + v[0] * k, p[1] + v[1] * k)


def tourner(v, angle):
    c, s = vers(angle)
    return (v[0] * c - v[1] * s, v[0] * s + v[1] * c)


def deux_os(depart, cible, l1, l2, cote):
    """Un membre de deux os (bras, jambe) : rend l'articulation du milieu et le bout réellement atteint."""
    dx, dy = cible[0] - depart[0], cible[1] - depart[1]
    d = math.hypot(dx, dy)
    if d < 0.001:
        dx, dy, d = 0.0, 1.0, 0.001
    ux, uy = dx / d, dy / d
    portee = l1 + l2 - 0.05
    if d > portee:
        d = portee
        cible = (depart[0] + ux * d, depart[1] + uy * d)
    d = max(d, abs(l1 - l2) + 0.05)
    c = max(-1.0, min(1.0, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)))
    le_long, de_cote = l1 * c, l1 * math.sqrt(1 - c * c)
    milieu = (depart[0] + ux * le_long - uy * de_cote * cote, depart[1] + uy * le_long + ux * de_cote * cote)
    return milieu, cible


def resoudre(s):
    """Les vingt-sept points d'une pose, à partir de ses réglages."""
    j = {}
    d_torse = s["torse"] - G["torse"]
    root = s["root"]
    axe = vers(s["torse"])
    neck = plus(root, axe, BUSTE * s["etire"])
    j["root"], j["neck"] = root, neck
    j["chest"] = plus(plus(root, axe, BUSTE * s["etire"] * 0.54), (axe[1], -axe[0]), s["dos"])
    j["head"] = plus(neck, vers(s["tete"]), COU)
    j["nose"] = plus(j["head"], tourner((3.2, 4.7), s["tete"] - G["tete"]))
    j["near_shoulder"] = plus(neck, tourner((12.2 * s["ouv_av"], 1.7), d_torse))
    j["far_shoulder"] = plus(neck, tourner((-12.3 * s["ouv_ar"], -1.6), d_torse))
    j["near_hip"] = plus(root, tourner((6.2, 0.0), s["bassin"]))
    j["far_hip"] = plus(root, tourner((-6.0, 0.0), s["bassin"]))
    # Les bras : le bras d'arc (devant) et le bras de corde (derrière).
    j["near_elbow"], j["near_wrist"] = deux_os(j["near_shoulder"], s["main_arc"], BRAS, AVANT_BRAS, s["coude_arc"])
    j["far_elbow"], j["far_wrist"] = deux_os(j["far_shoulder"], s["main_corde"], BRAS_AR, AVANT_BRAS_AR, s["coude_corde"])
    ax, ay = j["near_wrist"][0] - j["near_elbow"][0], j["near_wrist"][1] - j["near_elbow"][1]
    n = math.hypot(ax, ay) or 1.0
    j["bow_grip"] = plus(j["near_wrist"], (ax / n, ay / n), 1.7)
    j["bow_mid"] = plus(j["bow_grip"], vers(s["arc"] + s["courbe"]), ARC_1)
    j["bow_tip"] = plus(j["bow_mid"], vers(s["arc"] - s["courbe"]), ARC_2)
    # Les jambes : le genou plie vers l'avant.
    j["near_knee"], j["near_ankle"] = deux_os(j["near_hip"], s["pied_av"], CUISSE, TIBIA, -1.0)
    j["far_knee"], j["far_ankle"] = deux_os(j["far_hip"], s["pied_ar"], CUISSE_AR, TIBIA_AR, -1.0)
    j["near_foot_tip"] = plus(j["near_ankle"], vers(s["apied_av"]), PIED)
    j["far_foot_tip"] = plus(j["far_ankle"], vers(s["apied_ar"]), PIED_AR)
    # Le carquois et la cape suivent le buste.
    j["quiver_base"] = plus(neck, tourner((-13.3, -9.0), d_torse))
    j["quiver_tip"] = plus(j["quiver_base"], vers(-112.6 + d_torse + s["carquois"]), CARQUOIS)
    j["cloak_1"] = plus(plus(j["chest"], tourner((-24.0, 8.0), d_torse * 0.6)), s["cape0"])
    j["cloak_2"] = plus(j["cloak_1"], vers(s["cape1"]), CAPE_1)
    j["cloak_3"] = plus(j["cloak_2"], vers(s["cape2"]), CAPE_2)
    for nom, point in s["force"].items():
        j[nom] = (float(point[0]), float(point[1]))
    if s["tourne"]:
        # Tout le corps tourne autour d'un point (la roulade), puis se repose sur le sol.
        for nom in j:
            v = tourner((j[nom][0] - s["pivot"][0], j[nom][1] - s["pivot"][1]), s["tourne"])
            j[nom] = (s["pivot"][0] + v[0], s["pivot"][1] + v[1])
    if s["sol"]:
        bas = max(p[1] for nom, p in j.items() if not nom.startswith(("bow", "cloak", "quiver")))
        for nom in j:
            j[nom] = (j[nom][0], j[nom][1] + s["sol"] - bas)
    return j


def pose(depuis=None, **reglages):
    s = dict(depuis or G)
    s["force"] = dict(s["force"])
    for cle, valeur in reglages.items():
        if cle == "force":
            s["force"].update(valeur)
        elif cle == "sans":
            for nom in valeur:
                s["force"].pop(nom, None)
        else:
            assert cle in G, cle
            s[cle] = valeur
    return s


def entre(a, b, t):
    """La pose entre deux poses (t de 0 à 1) : les réglages se mélangent, les membres gardent leur longueur."""
    s = {}
    for cle in G:
        if cle == "force":
            continue
        x, y = a[cle], b[cle]
        s[cle] = (x[0] + (y[0] - x[0]) * t, x[1] + (y[1] - x[1]) * t) if isinstance(x, tuple) else x + (y - x) * t
    s["force"] = {}
    if a["force"] or b["force"]:
        ja, jb = resoudre(a), resoudre(b)
        for nom in set(a["force"]) | set(b["force"]):
            s["force"][nom] = (ja[nom][0] + (jb[nom][0] - ja[nom][0]) * t, ja[nom][1] + (jb[nom][1] - ja[nom][1]) * t)
    return s


def doux(t):
    return t * t * (3 - 2 * t)


def suite(a, b, n, courbe=doux):
    """n poses de a (exclue) vers b (incluse)."""
    return [entre(a, b, courbe((i + 1) / float(n))) for i in range(n)]


# ---------------------------------------------------------------------------------------------------------------------
# La garde : il respire. Le buste monte et s'ouvre, les épaules suivent, la cape ondule ; les mains suivent le buste
# sans bouger d'elles-mêmes, les pieds restent plantés.
# ---------------------------------------------------------------------------------------------------------------------

def garde():
    images = []
    n = 12
    for i in range(n):
        t = i / float(n)
        inspire = (1 - math.cos(2 * math.pi * t)) / 2.0          # 0 → 1 → 0
        retard = (1 - math.cos(2 * math.pi * (t - 0.12))) / 2.0  # les mains et la tête suivent un peu après
        vague = math.sin(2 * math.pi * (t - 0.2))
        images.append(pose(
            root=(61.0, 67.5 + 0.9 - 1.4 * inspire), etire=1.0 + 0.055 * inspire, torse=-85.4 - 1.5 * inspire,
            tete=-66.0 - 2.5 * retard, ouv_av=1.0 + 0.05 * inspire, ouv_ar=1.0 + 0.05 * inspire,
            main_arc=(85.1 + 0.4 * retard, 70.5 + 0.6 - 2.2 * retard), arc=-32.0 - 2.0 * retard,
            main_corde=(59.0 - 0.3 * retard, 60.0 + 0.6 - 2.4 * retard),
            cape1=111.8 + 2.5 * vague, cape2=106.7 + 6.0 * math.sin(2 * math.pi * (t - 0.35)),
        ))
    return [{"nom": "respire", "plus": "", "action": "idle breathing", "images": images}]


# ---------------------------------------------------------------------------------------------------------------------
# Les tirs. Trois temps : la main va chercher une flèche au carquois ; l'arc monte et se bande (le bras d'arc tendu à
# l'horizontale, la main de corde tirée derrière la mâchoire, le coude haut) ; le lâcher (la main de corde part en
# arrière, l'arc bascule vers l'avant), puis le retour en garde.
# ---------------------------------------------------------------------------------------------------------------------

AVEC_FLECHE = ", an arrow nocked on the bowstring, the bow drawn"
MAIN_AU_CARQUOIS = ", his rear hand reaching over his shoulder to pull an arrow from the quiver"


def temps_du_tir(bas):
    """Les poses clés d'un tir. `bas` : les appuis larges et bas du tir chargé."""
    appuis = dict(root=(60.0, 75.0), pied_av=(84.0, 111.9), pied_ar=(31.0, 112.5)) if bas else dict(root=(61.0, 68.5))
    ry = appuis["root"][1]
    elan = pose(main_arc=(88.0, 64.0), arc=-42.0, main_corde=(57.0, 47.0), root=(61.0, 69.0))
    carquois = pose(main_arc=(90.0, 57.0), arc=-58.0, main_corde=(47.0, 21.0), tete=-62.0,
                    force={"far_elbow": (35.0, 33.0)}, **appuis)
    sortie = pose(carquois, main_arc=(91.0, 53.0), arc=-76.0, courbe=2.0, main_corde=(58.0, 22.0),
                  force={"far_elbow": (40.0, 30.0)})
    encoche = pose(main_arc=(92.0, 49.0), arc=-92.0, courbe=2.0, main_corde=(85.0, 49.0), ouv_ar=0.55,
                   tete=-66.0, torse=-86.0, **appuis)
    bande = pose(root=(59.0, ry + 0.5), torse=-93.0, tete=-67.0, main_arc=(101.0, 40.5), arc=-107.0, courbe=9.5,
                 main_corde=(53.0, 41.0), force={"far_elbow": (33.0, 36.0)}, cape1=115.0, cape2=108.0,
                 pied_av=appuis.get("pied_av", G["pied_av"]), pied_ar=appuis.get("pied_ar", G["pied_ar"]))
    lacher = pose(bande, main_arc=(103.0, 40.5), arc=-82.0, courbe=2.0, main_corde=(40.0, 42.0),
                  force={"far_elbow": (27.0, 38.0)}, torse=-91.0, cape1=126.0, cape2=136.0)
    suivi = pose(lacher, main_arc=(102.0, 43.0), arc=-66.0, courbe=0.0, main_corde=(39.0, 47.0),
                 force={"far_elbow": (28.0, 42.0)}, torse=-88.0, cape1=118.0, cape2=100.0)
    return elan, carquois, sortie, encoche, bande, lacher, suivi


def tir():
    elan, carquois, sortie, encoche, bande, lacher, suivi = temps_du_tir(False)
    fond = pose(bande, root=(58.5, 69.0), torse=-95.0, main_corde=(51.5, 41.0), force={"far_elbow": (31.5, 35.5)})
    tient = pose(fond, main_arc=(101.0, 40.0), main_corde=(51.5, 40.6))
    return [
        {"nom": "carquois", "plus": MAIN_AU_CARQUOIS, "action": "pull an arrow from the quiver",
         "images": [pose(), elan, carquois, sortie]},
        {"nom": "bande", "plus": AVEC_FLECHE, "action": "draw the bow fully",
         "images": [encoche, entre(encoche, bande, 0.35), entre(encoche, bande, 0.75), bande, fond, tient]},
        {"nom": "lacher", "plus": "", "action": "release the bowstring and lower the bow",
         "images": [lacher, suivi] + suite(suivi, pose(), 3)},
    ]


def tir_charge():
    elan, carquois, sortie, encoche, bande, lacher, suivi = temps_du_tir(True)
    # Il prend ses appuis : le pied arrière recule et se plante, le corps descend.
    pas = pose(elan, root=(61.0, 70.0), pied_ar=(34.0, 107.0), apied_ar=135.0, main_corde=(57.0, 50.0))
    plante = pose(carquois, root=(60.0, 77.0), main_corde=(54.0, 36.0), force={"far_elbow": (38.0, 44.0)},
                  cape1=120.0, cape2=124.0)
    images_bande = [encoche] + [entre(encoche, bande, t) for t in (0.2, 0.42, 0.64, 0.84)] + [bande]
    # La charge : il tire encore, se cambre, tremble ; la cape se soulève.
    for k in range(6):
        t = (k + 1) / 6.0
        tremble = 0.7 if k % 2 == 0 else -0.5
        images_bande.append(pose(
            bande, root=(59.0 - 1.2 * t, 75.5 + 0.8 * t), torse=-93.0 - 5.0 * t, tete=-67.0 - 3.0 * t,
            main_arc=(101.0 + 0.4 * tremble, 40.5 - 0.6 * t + tremble), main_corde=(53.0 - 3.5 * t, 41.0 - 0.4 * t + 0.4 * tremble),
            force={"far_elbow": (33.0 - 4.5 * t, 36.0 - 0.8 * t)}, courbe=9.5 + 3.0 * t,
            cape0=(0.0, -3.0 * t), cape1=115.0 + 42.0 * t, cape2=108.0 + 62.0 * t))
    plein = images_bande[-1]
    # Le lâcher : le recul le pousse en arrière, l'arc saute, la cape claque vers l'avant.
    recul = pose(plein, root=(55.5, 75.0), torse=-102.0, tete=-74.0, main_arc=(100.0, 36.0), arc=-74.0, courbe=1.0,
                 main_corde=(34.0, 45.0), force={"far_elbow": (23.0, 40.0)}, cape0=(0.0, 0.0), cape1=84.0, cape2=62.0)
    recul_2 = pose(recul, root=(54.0, 75.5), torse=-106.0, main_arc=(97.0, 33.0), arc=-58.0,
                   main_corde=(33.0, 50.0), force={"far_elbow": (24.0, 44.0)}, cape1=96.0, cape2=80.0)
    rebond = pose(recul, root=(60.0, 76.0), torse=-90.0, tete=-64.0, main_arc=(100.0, 46.0), arc=-52.0,
                  main_corde=(46.0, 55.0), sans=["far_elbow"], cape1=128.0, cape2=132.0)
    pose_basse = pose(root=(60.0, 75.0), pied_av=(84.0, 111.9), pied_ar=(31.0, 112.5), main_arc=(92.0, 60.0), arc=-40.0,
                      main_corde=(56.0, 60.0), cape1=114.0, cape2=104.0)
    return [
        {"nom": "appuis", "plus": MAIN_AU_CARQUOIS, "action": "plant the feet wide and pull an arrow from the quiver",
         "images": [pose(), pas, plante, pose(sortie, root=(60.0, 75.5))]},
        {"nom": "charge", "plus": AVEC_FLECHE,
         "action": "draw the bow fully and hold a charged shot", "images": images_bande},
        {"nom": "lacher", "plus": "", "action": "release the bowstring with a strong recoil and stand back up",
         "images": [recul, recul_2, rebond, pose_basse] + suite(pose_basse, pose(), 4)},
    ]


# ---------------------------------------------------------------------------------------------------------------------
# La roulade : il se ramasse, plonge, roule en boule un tour complet au sol, se relève en garde. Sur place : c'est le
# jeu qui déplace le personnage.
# ---------------------------------------------------------------------------------------------------------------------

def roulade():
    ramasse = pose(root=(63.0, 80.0), torse=-68.0, tete=-40.0, main_arc=(88.0, 84.0), arc=-18.0,
                   main_corde=(68.0, 74.0), cape1=118.0, cape2=112.0)
    plonge = pose(root=(68.0, 90.0), torse=-32.0, etire=0.92, tete=10.0, main_arc=(96.0, 108.0), arc=-150.0,
                  main_corde=(88.0, 112.0), pied_av=(79.8, 110.0), apied_av=50.0, pied_ar=(40.0, 110.0),
                  cape0=(4.0, -6.0), cape1=150.0, cape2=165.0)
    # La boule : accroupi, le dos rond, la tête rentrée, les genoux contre la poitrine, l'arc serré contre lui.
    boule = pose(root=(60.0, 104.0), torse=-58.0, etire=0.78, dos=4.0, tete=2.0, ouv_av=0.5, ouv_ar=0.5,
                 main_arc=(80.0, 104.0), arc=-128.0, courbe=0.0, main_corde=(76.0, 108.0),
                 pied_av=(70.0, 116.0), pied_ar=(62.0, 117.0), apied_av=10.0, apied_ar=170.0,
                 force={"cloak_1": (50.0, 96.0), "cloak_2": (44.0, 108.0), "cloak_3": (52.0, 116.0),
                        "quiver_base": (58.0, 86.0), "quiver_tip": (50.0, 78.0)},
                 pivot=(66.0, 101.0), sol=118.0)
    tours = [pose(boule, tourne=angle) for angle in (20.0, 70.0, 125.0, 180.0, 235.0, 290.0, 340.0)]
    sort = pose(root=(61.0, 93.0), torse=-58.0, tete=-46.0, main_arc=(88.0, 98.0), arc=-25.0, main_corde=(70.0, 92.0),
                cape1=100.0, cape2=95.0)
    releve = pose(root=(61.0, 81.0), torse=-74.0, tete=-58.0, main_arc=(87.0, 84.0), arc=-28.0, main_corde=(64.0, 74.0),
                  cape1=122.0, cape2=120.0)
    # Les sept poses en boule servent de guide ; PixelLab brouille un corps posé la tête en bas. Le montage de la
    # fiche les remplace donc par la sortie de roulade (accroupi, ramassé), tournée par quarts de tour.
    return [{"nom": "roule", "plus": ", curled into a tight ball during the roll", "action": "forward combat roll on the ground",
             "images": [pose(), ramasse, plonge] + tours + [sort, releve, pose()]}]


# ---------------------------------------------------------------------------------------------------------------------
# Touché : le coup vient de la droite. Le buste part en arrière, la tête suit, les bras restent en l'air, un pied
# décolle et recule ; il se plie sur le coup, puis se reprend.
# ---------------------------------------------------------------------------------------------------------------------

CHOC = pose(root=(57.0, 68.0), torse=-104.0, tete=-98.0, main_arc=(94.0, 57.0), arc=-62.0, main_corde=(73.0, 49.0),
            pied_av=(81.0, 105.0), apied_av=8.0, cape1=82.0, cape2=68.0)
CHOC_2 = pose(root=(52.5, 70.0), torse=-112.0, tete=-108.0, main_arc=(88.0, 46.0), arc=-84.0, main_corde=(69.0, 40.0),
              pied_av=(74.0, 107.0), apied_av=18.0, pied_ar=(33.0, 112.5), cape1=70.0, cape2=52.0)


def touche():
    chancelle = pose(root=(52.0, 72.0), torse=-94.0, tete=-74.0, main_arc=(84.0, 63.0), arc=-48.0,
                     main_corde=(60.0, 56.0), pied_av=(72.0, 111.9), pied_ar=(33.0, 112.5), cape1=126.0, cape2=132.0)
    plie = pose(root=(54.0, 74.0), torse=-68.0, tete=-36.0, main_arc=(86.0, 78.0), arc=-18.0, main_corde=(67.0, 67.0),
                pied_av=(72.0, 111.9), pied_ar=(33.0, 112.5), cape1=116.0, cape2=112.0)
    souffle = pose(plie, root=(54.5, 73.0), torse=-71.0, tete=-40.0, main_corde=(66.0, 66.0))
    reprend = pose(root=(57.0, 70.0), torse=-80.0, tete=-58.0, main_arc=(85.0, 73.0), arc=-28.0, main_corde=(61.0, 62.0),
                   pied_av=(74.0, 111.9), pied_ar=(35.0, 112.5))
    avance = pose(root=(60.0, 68.0), pied_av=(79.8, 109.5), apied_av=20.0)
    return [{"nom": "coup", "plus": ", recoiling in pain from a heavy blow", "action": "hit by a heavy blow, knocked back",
             "images": [CHOC, CHOC_2, chancelle, plie, souffle, reprend, avance, pose()]}]


# ---------------------------------------------------------------------------------------------------------------------
# La mort : le coup le cambre, l'arc lui échappe, les genoux lâchent ; il tombe à genoux, bascule face contre terre,
# un bras tendu vers l'arc tombé devant lui. À plat, étalé : il ne dort pas.
# ---------------------------------------------------------------------------------------------------------------------

def mort():
    cambre = pose(root=(55.0, 69.5), torse=-116.0, tete=-126.0, main_arc=(97.0, 40.0), arc=-118.0,
                  main_corde=(36.0, 44.0), force={"far_elbow": (38.0, 30.0)}, pied_av=(78.0, 111.9), cape1=64.0, cape2=46.0)
    lache = pose(root=(55.0, 77.0), torse=-108.0, tete=-112.0, main_arc=(90.0, 62.0), arc=-70.0, main_corde=(38.0, 56.0),
                 pied_av=(78.0, 111.9), cape1=92.0, cape2=84.0)
    genoux = {"near_knee": (77.0, 113.0), "near_ankle": (55.0, 117.0), "near_foot_tip": (43.0, 119.0),
              "far_knee": (63.0, 114.0), "far_ankle": (41.0, 117.0), "far_foot_tip": (31.0, 119.0)}
    # À genoux, la main d'arc tombe au sol : l'arc s'y couche et n'en bouge plus.
    a_genoux = pose(root=(58.0, 91.5), torse=-96.0, tete=-84.0, main_arc=(80.0, 112.0), arc=-30.0, main_corde=(50.0, 98.0),
                    cape1=104.0, cape2=96.0, force=genoux)
    vacille = pose(a_genoux, root=(59.0, 92.0), torse=-80.0, tete=-38.0, main_arc=(82.0, 116.0), arc=-6.0,
                   main_corde=(56.0, 102.0))
    bascule = pose(vacille, root=(58.0, 97.0), torse=-50.0, tete=-14.0, main_arc=(84.0, 117.0), arc=-3.0,
                   main_corde=(66.0, 110.0), cape1=140.0, cape2=150.0)
    tombe = pose(bascule, root=(52.0, 106.0), torse=-22.0, tete=2.0, ouv_av=0.4, ouv_ar=0.4,
                 main_arc=(86.0, 117.5), arc=-2.0, main_corde=(66.0, 116.0), cape1=165.0, cape2=175.0,
                 force={"near_knee": (66.0, 116.0), "near_ankle": (42.0, 117.0), "near_foot_tip": (30.0, 119.0),
                        "far_knee": (52.0, 116.0), "far_ankle": (28.0, 117.0), "far_foot_tip": (18.0, 119.0)})
    a_plat = {"near_knee": (26.0, 115.0), "near_ankle": (8.0, 108.0), "near_foot_tip": (3.0, 115.0),
              "far_knee": (22.0, 118.0), "far_ankle": (5.0, 119.0), "far_foot_tip": (2.0, 121.0),
              "near_hip": (44.0, 112.0), "far_hip": (38.0, 114.0),
              "cloak_1": (40.0, 105.0), "cloak_2": (22.0, 108.0), "cloak_3": (6.0, 110.0),
              "quiver_base": (60.0, 104.0), "quiver_tip": (72.0, 100.0)}
    sol = pose(root=(40.0, 113.0), torse=-3.0, etire=1.0, tete=6.0, ouv_av=0.3, ouv_ar=0.3,
               main_arc=(88.0, 118.0), arc=-1.0, main_corde=(50.0, 118.0),
               force=dict(a_plat, far_elbow=(60.0, 119.0), near_elbow=(80.0, 119.5)))
    rebond = pose(sol, root=(40.0, 110.5), torse=-6.0, tete=-2.0, main_arc=(88.0, 116.0),
                  force={"cloak_2": (22.0, 103.0), "cloak_3": (6.0, 104.0)})
    etale = pose(sol, tete=9.0, main_arc=(90.0, 118.5))
    return [{"nom": "tombe", "plus": ", struck down and dying, the bow slipping from his hand, ending face down on the ground",
             "action": "struck down, falls to his knees and collapses face down, dead",
             "images": [pose(CHOC, torse=-108.0), cambre, lache, a_genoux, vacille, bascule, tombe, sol, rebond, sol, etale, etale]}]


# ---------------------------------------------------------------------------------------------------------------------
# La victoire : il souffle, se ramasse, saute de joie l'arc brandi au-dessus de la tête, retombe, frappe deux fois le
# ciel du poing, puis prend la pose : l'arc dressé devant lui, le poing levé, la tête haute.
# ---------------------------------------------------------------------------------------------------------------------

def victoire():
    souffle = pose(root=(61.0, 69.0), torse=-82.0, tete=-52.0, main_arc=(84.0, 77.0), arc=-18.0, main_corde=(60.0, 66.0))
    regarde = pose(root=(61.0, 67.0), torse=-87.0, tete=-78.0, main_arc=(86.0, 72.0), arc=-30.0, main_corde=(60.0, 60.0))
    ramasse = pose(root=(61.0, 79.0), torse=-74.0, tete=-60.0, main_arc=(82.0, 82.0), arc=-10.0, main_corde=(64.0, 74.0),
                   cape1=118.0, cape2=122.0)
    ramasse_2 = pose(ramasse, root=(61.0, 83.0), torse=-70.0)
    detente = pose(root=(61.0, 62.0), torse=-90.0, tete=-78.0, main_arc=(88.0, 30.0), arc=-20.0, main_corde=(54.0, 32.0),
                   pied_av=(79.0, 109.0), apied_av=60.0, pied_ar=(40.0, 110.0), apied_ar=110.0, cape1=100.0, cape2=96.0)
    monte = pose(root=(61.0, 59.0), torse=-91.0, tete=-80.0, main_arc=(82.0, 16.0), arc=-6.0, main_corde=(51.0, 19.0),
                 pied_av=(80.0, 100.0), apied_av=70.0, pied_ar=(44.0, 102.0), apied_ar=105.0, cape1=96.0, cape2=92.0)
    sommet = pose(monte, root=(61.0, 56.5), main_arc=(81.0, 13.0), main_corde=(50.0, 16.0),
                  pied_av=(76.0, 90.0), pied_ar=(50.0, 94.0), cape1=110.0, cape2=120.0)
    retombe = pose(monte, root=(61.0, 60.0), main_arc=(84.0, 20.0), arc=-10.0, main_corde=(52.0, 22.0),
                   pied_av=(80.0, 103.0), apied_av=40.0, pied_ar=(40.0, 104.0), cape1=150.0, cape2=172.0, cape0=(0.0, -3.0))
    amortit = pose(root=(61.0, 81.0), torse=-76.0, tete=-60.0, main_arc=(90.0, 42.0), arc=-24.0, main_corde=(58.0, 42.0),
                   cape1=140.0, cape2=150.0)
    amortit_2 = pose(amortit, root=(61.0, 84.0), main_arc=(90.0, 54.0), main_corde=(60.0, 54.0), cape1=118.0, cape2=108.0)
    remonte = pose(root=(61.0, 72.0), torse=-84.0, tete=-70.0, main_arc=(90.0, 60.0), arc=-60.0, main_corde=(60.0, 56.0))
    debout = pose(root=(61.0, 66.0), torse=-88.0, tete=-74.0, main_arc=(92.0, 60.0), arc=-80.0, main_corde=(60.0, 52.0),
                  ouv_av=1.05, ouv_ar=1.05)
    # Le poing : deux coups vers le ciel.
    poing_haut = pose(debout, root=(61.0, 64.0), torse=-90.0, tete=-84.0, main_corde=(51.0, 9.0), main_arc=(93.0, 58.0),
                      arc=-84.0, pied_av=(79.8, 110.5), apied_av=38.0, cape1=104.0, cape2=98.0)
    poing_bas = pose(debout, root=(61.0, 70.5), torse=-84.0, tete=-66.0, main_corde=(60.0, 47.0),
                     force={"far_elbow": (41.0, 52.0)}, main_arc=(92.0, 62.0), arc=-78.0, cape1=122.0, cape2=126.0)
    passe = pose(debout, root=(61.0, 67.0), main_arc=(97.0, 50.0), arc=-88.0, main_corde=(58.0, 36.0))
    final = pose(debout, root=(61.0, 64.5), torse=-91.0, tete=-86.0, main_arc=(100.0, 44.0), arc=-95.0, courbe=1.0,
                 main_corde=(50.0, 8.0), ouv_av=1.08, ouv_ar=1.08, cape1=128.0, cape2=140.0)
    pose_finale = pose(final, root=(61.0, 66.0), tete=-82.0, main_corde=(50.5, 9.5), cape1=120.0, cape2=124.0)
    pose_finale_2 = pose(pose_finale, root=(61.0, 65.4), cape1=114.0, cape2=108.0)
    return [
        {"nom": "saut", "plus": ", jumping for joy", "action": "victory jump with the bow raised overhead",
         "images": [pose(), souffle, regarde, ramasse, ramasse_2, detente, monte, sommet, retombe, amortit, amortit_2,
                    remonte, debout]},
        {"nom": "poing", "plus": ", triumphant, punching the sky with his fist", "action": "victory fist pumps then a proud pose",
         "images": [poing_haut, poing_bas, poing_haut, poing_bas, passe, entre(passe, final, 0.6), final, pose_finale,
                    pose_finale_2, pose_finale]},
    ]


ANIMATIONS = [("garde", garde), ("tir", tir), ("tir_charge", tir_charge), ("roulade", roulade), ("touche", touche),
              ("mort", mort), ("victoire", victoire)]


def squelette():
    with io.open(os.path.join(DOSSIER, "squelette.json"), encoding="utf-8") as f:
        return json.load(f)


def points(joints, sq):
    """Une pose au format de PixelLab : chaque articulation, en fractions de l'image."""
    plans = {p["label"]: p.get("z_index", 0) for p in sq["garde"]}
    borne = lambda v: round(min(0.995, max(0.005, v / COTE)), 4)
    return [{"label": r["name"], "x": borne(joints[r["name"]][0]), "y": borne(joints[r["name"]][1]),
             "z_index": plans.get(r["name"], 0)} for r in sq["rig"]]


def tout():
    sq = squelette()
    sortie = {}
    for ident, fabrique in ANIMATIONS:
        sortie[ident] = [{"nom": a["nom"], "plus": a["plus"], "action": a["action"],
                          "images": [points(resoudre(s), sq) for s in a["images"]]} for a in fabrique()]
    return sortie


def apercu(dossier):
    """Chaque animation en bonshommes fil de fer : une planche par animation."""
    from PIL import Image, ImageDraw
    sq = squelette()
    os.makedirs(dossier, exist_ok=True)
    zoom, colonnes = 2, 8
    cote = int(COTE) * zoom
    for ident, appels in tout().items():
        images = [(a["nom"], k) for a in appels for k in a["images"]]
        lignes = (len(images) + colonnes - 1) // colonnes
        planche = Image.new("RGB", (colonnes * cote, lignes * cote), (38, 38, 46))
        d = ImageDraw.Draw(planche)
        for i, (nom, pts) in enumerate(images):
            ox, oy = (i % colonnes) * cote, (i // colonnes) * cote
            d.rectangle([ox, oy, ox + cote - 1, oy + cote - 1], outline=(70, 70, 84))
            d.line([ox, oy + 118 * zoom, ox + cote, oy + 118 * zoom], fill=(80, 80, 60))
            ou = {p["label"]: (ox + p["x"] * cote, oy + p["y"] * cote) for p in pts}
            for r in sq["rig"]:
                if r["parent"]:
                    teinte = (240, 200, 80) if r["name"].startswith("bow") else (90, 200, 110) if r["name"].startswith(("cloak", "quiver")) \
                        else (120, 150, 255) if r["side"] == "far" else (255, 255, 255)
                    d.line([ou[r["parent"]], ou[r["name"]]], fill=teinte, width=2 if r["side"] != "far" else 1)
            d.ellipse([ou["head"][0] - 6, ou["head"][1] - 6, ou["head"][0] + 6, ou["head"][1] + 6], outline=(255, 255, 255))
            d.text((ox + 3, oy + 2), "%d %s" % (i, nom), fill=(255, 255, 120))
        planche.save(os.path.join(dossier, ident + ".png"))
        print("%s : %d images" % (ident, len(images)))


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    donnees = tout()
    chemin = os.path.join(DOSSIER, "poses.json")
    lignes = ["{"]
    for n, (ident, appels) in enumerate(donnees.items()):
        lignes.append("\t%s: [" % json.dumps(ident))
        for k, a in enumerate(appels):
            lignes.append("\t\t{\"nom\": %s, \"plus\": %s, \"action\": %s, \"images\": [" % (
                json.dumps(a["nom"]), json.dumps(a["plus"]), json.dumps(a["action"])))
            for i, pts in enumerate(a["images"]):
                lignes.append("\t\t\t%s%s" % (json.dumps([[p["label"], p["x"], p["y"], p["z_index"]] for p in pts]),
                                              "," if i < len(a["images"]) - 1 else ""))
            lignes.append("\t\t]}%s" % ("," if k < len(appels) - 1 else ""))
        lignes.append("\t]%s" % ("," if n < len(donnees) - 1 else ""))
    lignes.append("}")
    with io.open(chemin, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lignes) + "\n")
    print("%s : %d animations, %d images." % (os.path.relpath(chemin, RACINE).replace(os.sep, "/"), len(donnees),
                                              sum(len(a["images"]) for appels in donnees.values() for a in appels)))
    if len(sys.argv) > 2 and sys.argv[1] == "apercu":
        apercu(sys.argv[2])
    return 0


if __name__ == "__main__":
    sys.exit(main())
