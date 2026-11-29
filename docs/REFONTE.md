# Projet Arena — Refonte du 29/11/2026 : référence pour Claude Code

Ce document résume une journée de conception entre Gautier et Claude, tenue hors du dépôt, puis recalée sur le code (commit 839d1be, PR #104). **Il annule tout ce que les documents du dépôt disent du combat, du trio et des rôles.** Ne reprends pas le travail sur la base d'avant cette journée.

Ce qui est écrit ici est la direction choisie, même là où des détails manquent. Quand un détail manque, pose la question à Gautier au moment où tu en as besoin. Ne reviens pas à l'ancien système pour combler un vide.

## 0. Mode d'emploi

- Étiquettes : **[Décidé]** = tranché par Gautier ; **[Proposé]** = piste de Claude, pas encore validée ; **[Ouvert]** = sans réponse.
- Ne code rien de **[Proposé]** ou **[Ouvert]** sans lui demander. Une question à la fois, avec une recommandation en premier.
- Les règles de travail de `CLAUDE.md` § 1 restent valables : français sans jargon, aucune commande à taper, une PR par étape, quelque chose à tester sur téléphone en fin de session, le moins de crédits possible sans sacrifier la qualité.
- Reporte chaque décision dans `docs/JOURNAL-COMBAT-V2.md`, `docs/GDD_V2.md` et `CLAUDE.md` § 6, comme le veut la règle du projet.

## 1. La décision centrale

- **[Décidé]** Tous les personnages sont des combattants. Il n'y a plus de tank, de soigneur, de buffer ni de debuffer au sens d'un rôle d'équipe. La classe fixe la façon de tuer : gros dégâts bruts, frapper en se soignant, cumuler des effets qui rongent, affaiblir, empêcher de jouer.
- **[Décidé]** Le joueur ne joue que son personnage, seul. Plus de trio, plus d'alliés pilotés par l'IA.
- **[Décidé]** Le format de base est le duel en 1 contre 1. Le jeu à plusieurs viendra après, en supplément.
- **[Décidé]** Chaque personnage est unique par son kit de compétences. Aucune méta copiable. L'équipement est conservé.
- **[Décidé]** Jouer seul doit être possible à tout moment, pour toutes les classes. Idéalement aucune IA ne joue à la place d'un joueur.

Pourquoi : avec des rôles d'équipe, un joueur dépend d'autres joueurs, qui manquent au lancement puis aux bas niveaux quand tout le monde est au maximum. Gautier s'inspire de Shakes & Fidget, où toute classe se joue seule, et veut y ajouter ce qui lui manque : des synergies à plusieurs.

## 2. Abandonné, à ne pas reproposer

- Le combat V2 « l'Arbre vivant » : roue du Destin, voies, jalons, extinction, résolution simultanée, absence de hasard.
- Le trio Front / Dégâts / Soutien et les Échos comme alliés de combat.
- L'acolyte et le format 2v2.
- Pistes étudiées le 29/11 puis écartées : trois postes avec deux alliés IA uniques ; ultime annoncé un tour avant ; faiblesse cachée par perso ; séries de combats à pouvoirs temporaires ; contrats enchaînés à risque ; fil d'histoire par messages ; commandant d'armée (prototype joué : jugé plat, le joueur y perd son identité).
- Meshy pour les personnages, mécaniques de timing, plateau de cases, enchères d'initiative.

## 3. Le combat

- **[Décidé]** Duel en 1 contre 1 en PvP. En PvE, le personnage affronte seul un ou plusieurs monstres. Mêmes règles dans les deux cas.
- **[Décidé]** Tour par tour, chacun joue selon sa vitesse. Une frise de l'ordre des tours est toujours affichée et se met à jour quand une vitesse change.
- **[Décidé]** Kit : 3 sorts standards de puissance équivalente aux effets différents (zone, mono-cible, effet), 1 sort fort à long temps de recharge, 1 ultime, une attaque de base, des passifs non affichés en combat.
- **[Décidé]** Ultime : une seule fois par combat, disponible après quelques manches, identique pour tous les joueurs d'une même classe (une animation spectaculaire par classe). Son bouton n'apparaît que lorsqu'il est disponible, et rien n'oblige à le lancer tout de suite.
- **[Décidé]** Limite d'usage : temps de recharge. Les stats sont fixées par la classe à chaque niveau ; la vitesse de base dépend de la classe.
- **[Décidé]** Du hasard : critiques, esquives, ratés, en pourcentages que la classe et l'équipement font monter. Il peut retourner un combat. Le moteur reste déterministe à graine donnée.
- **[Décidé]** Un maximum d'altérations d'état : endormi, étourdi, enflammé, gelé et toutes celles du jeu actuel (16 états existants ; l'endormissement est à ajouter).
- **[Décidé]** Pas de parade universelle. Une classe peut avoir pour spécialité d'empêcher l'adversaire de jouer. Seuls certains personnages ont de quoi s'en protéger, selon leur tirage.
- **[Décidé]** Après deux tours perdus de suite sans avoir joué, immunité temporaire aux pertes de tour.
- **[Décidé]** 15 secondes pour choisir en PvP, à ajuster.
- **[Décidé]** Mort subite : perte de vie croissante à chaque tour après un certain nombre de tours.
- **[Décidé]** Animations longues pour les ultimes, intermédiaires pour le sort fort, rapides pour le reste.
- **[Décidé]** Les boss ont des conditions strictes et cachées, à découvrir par essais.
- **[Proposé]** Un sort qui bloque l'adversaire fait peu de dégâts : être bloqué ne doit pas vouloir dire avoir perdu.
- **[Proposé]** Des résistances aux altérations portées par l'équipement (gel, sommeil, étourdissement), à trouver ou à acheter.
- **[Proposé]** Viser 6 à 10 manches par combat. Attaque de base en touchant directement l'adversaire. Décompte discret avant l'arrivée de l'ultime.
- **[Proposé]** Les monstres suivent une suite d'actions fixe et lisible plutôt qu'une IA qui décide.
- **[Décidé le 29/11 au soir]** Temps écoulé en PvP : le joueur fait son attaque de base.
- **[Décidé le 29/11 au soir]** L'ultime se charge par une barre : elle monte quand on inflige des dégâts avec une compétence et quand on en reçoit ; les altérations sans dégâts ne la font pas monter ; chacun voit la barre de tout le monde. Mots de Gautier : « Une barre qui se charche quand on lance une comptetence et quand on se fait attaquer, tout le monde peux voir la barre d'ultime de tout le monde. (seul les degat font augmenter la barre d'ult, pas les alterations sans domages) » Cela remplace « disponible après quelques manches » et le « décompte discret » proposé plus haut. L'ultime reste lançable une seule fois par combat, sauf avis contraire de Gautier à la relecture de la spécification.

## 4. Les classes

- **[Décidé]** Les 10 classes de base sont conservées, toutes combattantes, avec le même budget total réparti autrement. Exemple de Gautier : le prêtre se soigne en frappant ; ce qu'il perd en dégâts, il le regagne en vie.
- **[Décidé]** Un avantage d'un personnage sur un autre est accepté, à condition qu'il ne soit pas fixé par la classe. On peut être fort contre un prêtre et faible contre un autre.
- **[Proposé]** Cible de simulation : aucune classe ne domine une autre en moyenne (autour de 50 %), alors que deux personnages précis peuvent avoir un écart net.
- **[Décidé le 29/11 au soir]** Répartition validée par Gautier :

| Classe | Sa façon de tuer |
| --- | --- |
| Guerrier | Encaisse et riposte |
| Pugiliste | Enchaîne des coups qui montent en puissance |
| Mage | Gros dégâts bruts, gel et brûlure |
| Voleur | Saignements, esquive |
| Archer | Tirs chargés, dégâts à distance |
| Invocateur | Frappe avec un familier à ses côtés |
| Prêtre | Frappe et se soigne en même temps |
| Alchimiste | Poisons et acides qui rongent |
| Barde | Se renforce de manche en manche, endort |
| Diplomate | Affaiblit l'adversaire et retourne ses forces |

## 5. Personnage unique et progression

- **[Décidé]** L'unicité porte sur le kit entier : une compétence peut exister chez deux joueurs, jamais tout l'arsenal. Beaucoup de variantes par sort.
- **[Décidé]** L'équilibre entre kits est non négociable. Les chiffres peuvent bouger légèrement dans le temps.
- **[Décidé]** Le joueur choisit chaque compétence parmi 3 offres tirées pour lui. Les autres joueurs ne voient pas le détail de son kit.
- **[Décidé]** Un tirage ne doit jamais trahir l'esprit de la classe.
- **[Décidé]** V1 : 10 classes de base et 30 classes améliorées, plafond au niveau 70. Le rang suivant et les niveaux 70 à 100 viendront en mise à jour.
- **[Décidé]** À chaque évolution, toutes les compétences sont remplacées par celles de la nouvelle classe, beaucoup plus fortes. Rythme visé : une évolution par mois de jeu.
- **[Décidé]** Passifs tirés au hasard : 1 en classe de base, 2 en classe améliorée. Un seul personnage par compte.
- **[Décidé]** Pas de changement de classe en cas de regret. Un objet rare, vendable, permet de remplacer une compétence.
- **[Décidé]** Grimoires de donjon : classes rares, épiques, légendaires hors des 10 lignées, pas plus fortes mais aux sorts uniques et aux animations très travaillées.
- **[Proposé]** Un gabarit de kit par classe (minimum garanti par type de sort). Un budget de puissance identique pour toutes les variantes, vérifié par simulation.
- **[Décidé le 29/11 au soir]** Niveau d'évolution : 35 (35 niveaux en classe de base, 35 en classe améliorée, plafond 70).

## 6. Contenu solo

- **[Décidé]** Tableau de 5 contrats de combat, renouvelés automatiquement, une relance gratuite puis payante, toujours au moins un contrat facile. Défaite sans coût. La pièce d'équipement est imposée par le contrat.
- **[Décidé]** Jauge de repos à la WoW, plafonnée à 3 jours, extensible par bonus de guilde. Aucun gain sans jouer.
- **[Décidé]** Tour permanente, identique pour tous, étage plus dur tous les 10, essais illimités, classement pour la gloire. Elle se joue désormais avec son seul personnage.
- **[Décidé]** Quêtes quotidiennes et hebdomadaires reportées après la V1.
- **[Proposé]** La jauge est un stock d'XP bonus. Les contrats faciles s'usent s'ils sont enchaînés.
- **[Proposé]** Placer le tirage des premières compétences juste après le choix de classe.

## 7. Jeu à plusieurs (reporté, direction notée)

- **[Décidé]** Plus de trinité obligatoire : n'importe quelle composition doit être viable. Les synergies sont un bonus, jamais une condition pour jouer.
- **[Proposé]** Quatre pistes : le débordement (l'effet personnel d'une classe s'étend aux alliés) ; les enchaînements entre joueurs (les 4 synergies existantes sont réutilisables) ; l'affinité entre deux personnages uniques ; les marques laissées pour le prochain membre de la guilde.
- **[Proposé]** Un débordement de même type ne s'additionne pas pleinement. Léger avantage aux équipes variées.
- Donjons de groupe, arène à plusieurs et guerres de guilde seront revus à ce moment-là. Les décisions déjà prises restent en mémoire :
  - Donjons : vote à chaque salle, vote « éclairé » de celui qui connaît le chemin, carte partagée dans la guilde, boss comme événement de serveur (grimoire à la première victoire, puis taux très réduit et fermeture environ une semaine après).
  - Guildes : un seul monde, 50 membres extensibles à 100, 5 rôles réglables, taxe sur l'or seulement, un seul territoire par guilde, environ 10 territoires, alliances et mercenaires autorisés.
  - Guerre : siège en différé où tous les membres participent et où la vie des défenseurs ne remonte pas entre deux assauts.

## 8. Équipement et économie

- **[Décidé]** L'équipement du dépôt est conservé (8 emplacements, 5 raretés, amélioration, Forge, Marché). Loot à la Diablo, hôtel des ventes, pas d'échange direct.
- À réécrire : les lignes d'effet et les traits légendaires liés à la roue du Destin (Clés, Ouvertures, Ancrage, Fulgurance).
- L'économie n'a pas été rediscutée : `docs/VISION.md` § 8 reste la référence.

## 9. Raccord avec le dépôt

- **Conservé** : Tour, équipement, Forge, ville, Tableau, Comptoir, Marché, guildes, carte, serveur simulé, donjons en solo (portes dans un ordre propre au joueur), boss à secrets, états, synergies, l'Archer dessiné avec PixelLab, le combat de profil et les effets.
- **À remplacer** : `engine/regles.gd`, `destin.gd`, `generateur.gd`, `ia.gd`, `budget.gd`, `texte.gd`, `data/classes/`, `data/evolutions/`, les écrans de combat et du Destin, le simulateur, une grande part des tests.
- **À retirer une fois le nouveau combat validé** : `engine/trio.gd`, l'écran du trio, les Échos comme alliés. Les copies de personnages de joueurs peuvent rester comme adversaires.
- À noter : le nouveau combat ressemble au combat V1 (recharges, vitesse) que Gautier avait jugé fade. La différence voulue tient à l'égalité de puissance des trois sorts standards, aux altérations et aux kits uniques cachés. C'est ce qu'il faut prouver en premier.

Contradictions avec des décisions antérieures, à soumettre à Gautier :

1. Fatigue (PR #93) contre jauge de repos.
2. Revenu passif du jour contre « aucun gain sans jouer ».
3. Objectifs du jour existants contre « quêtes quotidiennes reportées ».
4. Évolution au niveau 30 ou 35.
5. Chrono PvP de 30 secondes ou de 15.
6. Cinq combats classés par jour : gardés ou non.
7. Public visé : « session du soir, systèmes profonds » (VISION § 2) ou « le joueur mobile simple prime ».
8. Règle « tout le game design, puis les graphismes, l'équilibrage à la fin » : proposition de la garder, avec une exception pour vérifier tôt le plaisir du nouveau combat.

## 10. Ordonnancement

Une étape ne commence que lorsque la précédente est fusionnée. Les étapes 1 à 6 ne suppriment rien du jeu actuel.

| N° | Étape | Ce qui est livré | Fini quand |
| --- | --- | --- | --- |
| 1 | Mettre les documents du dépôt à jour | `CLAUDE.md`, `GDD_V2.md`, journal et `PROGRESS.md` disent la refonte | Un Claude qui ouvre le dépôt ne peut plus repartir sur le trio ni sur la roue |
| 2 | Poser les questions bloquantes | Réponses de Gautier aux questions du § 11 | Chaque réponse est au journal |
| 3 | Écrire la spécification du duel | `docs/SPEC-COMBAT-V3.md` : tour, kit, recharges, ultime, hasard, états, budget | Gautier l'a relue en langage courant |
| 4 | Construire le moteur du duel | Moteur pur à côté du V2, avec ses tests | Tests verts, mêmes entrées même résultat |
| 5 | Trois classes de preuve | Guerrier, Archer, Prêtre, kits écrits à la main | Trois façons de tuer nettement différentes |
| 6 | Écran de duel jouable | Un essai publié sur le jeu web, avec frise et boutons | Gautier peut y jouer sur son téléphone |
| 7 | **Point d'arrêt : Gautier joue vingt duels** | Son retour | Il dit « on continue » ou « on corrige » |
| 8 | Générateur de variantes et offres de 3 | Variantes, gabarit de kit, budget, simulateur adapté | Classe contre classe autour de 50 %, aucun blocage en boucle |
| 9 | Migrer les 10 classes puis les 30 évolutions | Données, IA des adversaires, textes | Tout le jeu tourne sur le nouveau combat |
| 10 | Raccorder le reste et retirer l'ancien | Tour, Arène, donjons solo, équipement ; suppression du V2, du trio, des Échos alliés | Plus aucune trace jouable de l'ancien combat |
| 11 | Contrats et jauge de repos | Le tableau de contrats, la jauge | Contradictions 1 à 3 tranchées et appliquées |
| 12 | Reprendre les graphismes | Les autres classes par la méthode de l'Archer | Selon `PROGRESS.md` |
| 13 | Jeu à plusieurs | Synergies, donjons de groupe, guerres | À concevoir avec Gautier le moment venu |
| 14 | Équilibrage global | Les passes de réglage | En dernier, comme prévu |

## 11. Questions à poser

Avant l'étape 3 :

1. Les trois classes de preuve : Guerrier, Archer, Prêtre ?
2. La répartition des dix façons de tuer du § 4 convient-elle ?
3. Évolution au niveau 30 ou 35 ?
4. Chrono PvP : 15 ou 30 secondes ? Temps écoulé : action aléatoire ou attaque de base ?
5. Quand l'ultime devient-il disponible ?
6. Quand aucun joueur n'est en ligne, un duel contre la copie d'un personnage pilotée par le jeu est-il acceptable ?

Au fil du développement :

- Fatigue contre jauge de repos, revenu passif, objectifs du jour, combats classés par jour.
- Résistances sur l'équipement, réécriture des lignes d'effet.
- Liste et noms des 30 classes améliorées, courbe d'XP, écart de puissance entre rangs.
- Format du jeu à plusieurs et des guerres une fois le duel validé.
- Économie et monétisation, non traitées le 29/11.
- StreetKeep : en parallèle ou en pause.

## 12. Réponses de Gautier aux questions d'avant l'étape 3 (29 novembre au soir, session Claude Code)

Posées une à la fois, la recommandation en premier.

1. Les trois classes de preuve : **Guerrier, Archer, Prêtre**.
2. La répartition des dix façons de tuer du § 4 : **validée**.
3. L'évolution : **au niveau 35**.
4. Le chrono du duel contre un joueur : **15 secondes**. Temps écoulé : **l'attaque de base**.
5. L'ultime : **une barre** qui se charge quand on inflige des dégâts avec une compétence et quand on en reçoit, **visible de tous** ; les altérations sans dégâts ne la chargent pas. « Une barre qui se charche quand on lance une comptetence et quand on se fait attaquer, tout le monde peux voir la barre d'ultime de tout le monde. (seul les degat font augmenter la barre d'ult, pas les alterations sans domages) »
6. Un duel contre la copie d'un personnage pilotée par le jeu, quand aucun joueur n'est en ligne : **acceptable**.

À préciser dans la spécification (étape 3), puis à faire relire par Gautier : ce que chaque coup donne à la barre, si les dégâts d'une altération (une brûlure qui ronge) la chargent, et si l'ultime reste limité à une fois par combat une fois la barre pleine.
