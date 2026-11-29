# Projet Arena — Spécification du combat V3 : le duel

Écrite le 29 novembre 2026, étape 3 de la refonte (`docs/REFONTE.md` § 10). **En attente de la relecture de Gautier** : tant qu'il ne l'a pas validée, rien de ce document n'est construit.

Ce document dit comment se joue un combat. Il remplace `docs/SPEC-COMBAT-V2.md`, qui décrit l'ancien combat encore présent dans le code.

Étiquettes : **[Décidé]** = tranché par Gautier (dans `docs/REFONTE.md` ou dans ses réponses du 29 novembre au soir) ; **[Proposé]** = choix de Claude, à valider ; **[Ouvert]** = sans réponse. Les chiffres marqués [Proposé] sont des points de départ : ils se règlent par simulation à l'étape 8, puis à l'équilibrage final.

---

## 1. Le format

- **[Décidé]** Un combat oppose un personnage à un autre (le duel, contre un joueur) ou un personnage seul à un ou plusieurs monstres. Les règles sont les mêmes dans les deux cas.
- **[Décidé]** Le joueur ne joue que son personnage. Personne ne joue à sa place, sauf quand il affronte la copie du personnage d'un autre joueur : c'est alors le jeu qui pilote la copie, et l'écran le dit.
- **[Proposé]** Contre des monstres : de un à quatre monstres en face. Au-delà, un personnage seul n'a plus assez de tours pour répondre.
- **[Proposé]** On vise un combat de 6 à 10 manches (voir § 2 pour ce qu'est une manche).

## 2. Le tour : qui joue, et quand

- **[Décidé]** Tour par tour : un seul combattant joue à la fois, et son action se résout tout de suite. Chacun joue selon sa vitesse. Une frise montre en permanence l'ordre des prochains tours.
- **[Proposé] La frise à la vitesse.** Chaque combattant a une vitesse. Plus elle est haute, plus son tour revient souvent : un combattant 20 % plus rapide joue six fois quand l'autre joue cinq fois. La frise montre les huit prochains tours ; quand une vitesse change (un ralentissement, une hâte), la frise se réordonne sous les yeux du joueur.
  - Le calcul : après avoir joué, un combattant rejoue au bout d'un temps égal à 100 ÷ sa vitesse. Le premier tour de chacun arrive au bout de ce même temps : le plus rapide ouvre le combat. À égalité, un tirage fait au début du combat départage, une fois pour toutes.
  - **Une manche** est l'unité de temps du combat : le temps entre deux tours d'un combattant de vitesse 100. Elle sert à mesurer la durée d'un combat et le début de la mort subite.
  - L'autre possibilité, plus simple, serait « chacun joue une fois par manche, le plus rapide d'abord ». La vitesse n'y sert qu'à jouer en premier, et la frise n'a presque rien à montrer dans un duel. **C'est le premier point à faire trancher par Gautier.**
- **[Proposé]** Les vitesses de base des classes restent proches : de 90 à 115. La vitesse ne doit pas devenir la seule statistique qui compte.
- **Le tour d'un combattant**, dans l'ordre :
  1. Ses altérations qui rongent lui font leurs dégâts (brûlure, poison, saignement). S'il tombe à zéro, il est KO tout de suite.
  2. Ses recharges et la durée de ses altérations baissent d'un cran.
  3. S'il doit perdre son tour (étourdi, endormi), le tour passe.
  4. Sinon il choisit une action : son attaque de base, un sort disponible, ou son ultime si sa barre est pleine.
  5. L'action se résout : le jeu tire si le coup touche, s'il est critique, puis applique les dégâts et les effets. Un combattant à zéro PV est KO aussitôt.
- **[Décidé]** Contre un joueur, on a **15 secondes** pour choisir. Si le temps s'écoule, le personnage fait **son attaque de base**. Contre des monstres, pas de limite de temps.
- **[Décidé]** La mort subite : passé un certain nombre de manches, chaque combattant perd de la vie à chaque tour, de plus en plus. **[Proposé]** Elle commence à la manche 12 : 5 % des PV max à chaque tour, puis 5 points de plus par manche.
- **[Proposé]** Le combat s'arrête dès qu'un camp est entièrement KO. Si les deux derniers combattants tombent sur le même coup (un renvoi de dégâts), celui qui a porté le coup gagne.

## 3. Le personnage en combat

- **[Décidé]** Les statistiques viennent de la classe et du niveau ; l'équipement les augmente. La vitesse de base dépend de la classe.
- **[Proposé]** Cinq statistiques, pas plus :

| Statistique | Ce qu'elle fait | Départ proposé |
| --- | --- | --- |
| PV | La vie. À zéro, KO. | Selon la classe (le Guerrier en a le plus) |
| Puissance | Multiplie les dégâts, les soins et les barrières de ses sorts. | Selon la classe et le niveau |
| Vitesse | La fréquence de ses tours (§ 2). | 90 à 115 selon la classe |
| Critique | La chance qu'un coup fasse une fois et demie ses dégâts. | 5 %, 50 % au plus |
| Esquive | La chance d'éviter entièrement un coup : ni dégâts, ni effets. | 5 %, 40 % au plus |

- **[Proposé]** Pas de statistique de défense : une classe qui encaisse a plus de PV, des barrières ou des soins. Un chiffre de moins à lire, et un budget plus simple à équilibrer.
- **[Décidé]** Un coup peut aussi **rater** de lui-même. **[Proposé]** Par défaut ce n'est jamais le cas ; c'est l'altération « Aveuglé » qui fait rater.
- **[Proposé]** Ne passent jamais par le hasard : les soins, les barrières, les dégâts des altérations qui rongent, et l'ultime (il touche toujours, sans critique).
- **[Décidé]** Le hasard peut retourner un combat, mais le moteur reste rejouable : avec la même graine et les mêmes choix, le combat se déroule exactement de la même façon.

## 4. Le kit

- **[Décidé]** Un personnage a : une attaque de base, trois sorts standards, un sort fort, un ultime, et des passifs (un en classe de base, deux en classe améliorée) qui ne s'affichent pas en combat.
- **[Décidé]** Les trois sorts standards ont la même puissance et des effets différents : un de zone, un sur une seule cible, un à effet (une altération, un soin, une protection).
- **[Décidé]** La limite d'usage est le temps de recharge. Pas de mana, pas d'autre ressource.
- **[Proposé]** Les recharges et les puissances de départ. La puissance se mesure avec le budget déjà utilisé dans le jeu (un point de dégâts coûte 1, un soin 0,9, une barrière 0,7, une altération son prix) :

| Action | Recharge | Budget | Remarque |
| --- | --- | --- | --- |
| Attaque de base | Aucune | 55 | Toujours disponible. On la lance en touchant l'adversaire. |
| Sort standard (×3) | 3 de ses tours | 100 chacun | Avec trois sorts, il y a régulièrement un tour où il faut choisir entre l'attaque de base et attendre. |
| Sort fort | 6 de ses tours | 170 | Disponible dès le début. |
| Ultime | La barre (§ 5) | 260 | Une fois par combat. |

- **[Proposé]** Un sort de zone touche tous les ennemis, mais chaque cible reçoit moins qu'avec un sort sur une seule cible (le budget compte 1,3 fois ce qui touche tout le monde). En duel, il est donc un peu moins bon ; contre trois monstres, il est le meilleur. C'est voulu : les trois sorts sont égaux en moyenne, pas dans chaque situation.
- **[Proposé]** Un sort qui empêche l'adversaire de jouer fait peu de dégâts : le prix de l'altération mange presque tout son budget. Être bloqué ne doit pas vouloir dire avoir perdu.
- **[Décidé]** L'adversaire ne voit pas le détail du kit. **[Proposé]** Il voit le nom, la classe, les PV, les altérations et la barre d'ultime. Il découvre les sorts en les voyant lancés ; la fiche de l'adversaire liste ce qu'on l'a vu faire.
- **[Décidé]** Les animations : longue pour l'ultime, intermédiaire pour le sort fort, rapide pour le reste.

## 5. L'ultime et sa barre

- **[Décidé]** Chaque combattant a une barre d'ultime, visible de tous. Elle monte quand il inflige des dégâts avec une compétence et quand il en reçoit. Les altérations qui ne font pas de dégâts ne la font pas monter.
- **[Décidé]** L'ultime est le même pour tous les joueurs d'une classe, avec une animation spectaculaire. Son bouton n'apparaît que lorsque la barre est pleine, et rien n'oblige à le lancer tout de suite.
- **[Proposé] Ce que donne un coup.** La barre va de 0 à 100. Elle gagne la part de vie que le coup enlève : enlever 20 % des PV de l'adversaire donne 20 points ; perdre 15 % de ses propres PV donne 15 points. À force égale, les deux barres sont pleines vers le milieu du combat, quand chacun a perdu la moitié de sa vie. Celui qui est mené charge presque aussi vite que celui qui mène : il garde une chance de revenir.
- **[Proposé]** Les dégâts d'une altération qui ronge (brûlure, poison, saignement) comptent comme les autres, pour celui qui l'a posée et pour celui qui la subit. Un étourdissement ou un sommeil ne donnent rien. Les dégâts absorbés par une barrière ne comptent pas : seule la vie réellement perdue charge la barre. Les soins ne donnent rien. L'attaque de base charge aussi.
- **[Proposé]** L'ultime reste limité à **une fois par combat** : une fois lancé, la barre disparaît. C'est ce que disait `docs/REFONTE.md` avant l'idée de la barre ; **à confirmer par Gautier**, car une barre pourrait aussi se remplir plusieurs fois.
- **[Proposé]** Contre plusieurs monstres, on compte la part de vie enlevée sur l'ensemble des monstres, pour que la barre ne se remplisse pas trois fois plus vite.

## 6. Les altérations

- **[Décidé]** Le plus d'altérations possible : les seize du jeu actuel, plus l'endormissement.
- **[Décidé]** Pas de parade universelle. Seuls certains personnages ont de quoi s'en protéger, selon leur tirage. **[Proposé]** L'équipement pourra porter des résistances (au gel, au sommeil, à l'étourdissement).
- **[Décidé]** Après deux tours perdus de suite sans avoir joué, un combattant est immunisé un moment contre les pertes de tour. **[Proposé]** L'immunité dure ses deux tours suivants.
- **[Proposé]** La durée d'une altération se compte en tours de celui qui la porte. Poser une altération déjà présente la renouvelle, sans l'additionner.
- **[Proposé]** Dix-neuf altérations. Celles du jeu actuel gardent leur nom ; six changent de sens parce qu'elles parlaient de l'ancien système (la roue, les voies) :

| Altération | Ce qu'elle fait dans le duel | Par rapport à aujourd'hui |
| --- | --- | --- |
| Étourdi | Perd son prochain tour. | Inchangé |
| **Endormi** | Perd ses tours, deux au plus ; se réveille dès qu'il prend un coup. | **Nouveau** |
| Gelé | Ne peut faire que son attaque de base. | Adapté (c'était « que le moyeu ») |
| Silencié | Ne peut lancer ni son sort fort ni son ultime. | Adapté (c'était « aucune Clé ») |
| Enraciné | Ne peut plus esquiver. | **Changé** (c'était « ne peut pas changer de voie ») |
| Aveuglé | Ses coups ont une chance sur deux de rater. | **Changé** (c'était « ses coups sur un seul ennemi ne font rien ») |
| Désarmé | Ses dégâts directs sont divisés par deux. | Inchangé |
| Provoqué | Ne peut que frapper : ni soin, ni protection. Contre plusieurs ennemis, il doit viser celui qui l'a provoqué. | **Changé** pour avoir un sens en duel |
| Égaré | Ses recharges en cours s'allongent d'un tour. | **Changé** (c'était « recule d'un rang ») |
| **Ralenti** | Sa vitesse baisse de 30 % : ses tours reviennent moins souvent. | **Nouveau** |
| **Hâte** | Sa vitesse monte de 30 %. | **Nouveau** |
| Saignement | Perd des PV à chacun de ses tours, barrière ou non. | Inchangé |
| Brûlure | Perd des PV à chacun de ses tours ; ses barrières reçues sont divisées par deux. | Inchangé |
| Poison | Perd des PV à chacun de ses tours ; ses soins reçus sont divisés par deux. | Inchangé |
| Familier | Une créature le blesse à chacun de ses tours. | Inchangé |
| Gardien | Une créature le soigne à chacun de ses tours. | Inchangé |
| Barrière | Absorbe les dégâts, sauf le saignement. | Inchangé |
| Renfort | Ses dégâts, soins et barrières sont augmentés. | Inchangé |
| Affaiblissement | Ses dégâts, soins et barrières sont réduits. | Inchangé |

- Ralenti et Hâte n'existent que si la frise à la vitesse est retenue (§ 2).

## 7. Les monstres et les boss

- **[Proposé]** Un monstre suit une suite d'actions fixe et lisible, qu'on apprend en le combattant (« il charge, puis il frappe fort, puis il se repose »), plutôt qu'une intelligence qui décide. Il a une attaque de base et un ou deux sorts, pas d'ultime ; un Gardien de la Tour en a un.
- **[Décidé]** Les boss ont des conditions strictes et cachées, à découvrir par essais. **[Proposé]** Le système de paliers déjà dans le jeu (un boss se verrouille tant qu'on n'a pas fait le bon geste) est repris avec les nouvelles actions.
- **[Proposé]** La copie d'un personnage de joueur est pilotée par des règles simples et lisibles, les mêmes pour tous : elle lance son ultime dès qu'il est prêt, son sort fort dès qu'il est rechargé, sinon le sort standard disponible le plus utile, sinon l'attaque de base.

## 8. Un exemple : le kit de l'Archer

Pour rendre le reste concret. **[Proposé]**, écrit pour de bon à l'étape 5 avec le Guerrier et le Prêtre.

| Action | Ce qu'elle fait |
| --- | --- |
| Attaque de base : Flèche | Des dégâts modestes sur une cible. |
| Sort standard, une cible : Tir précis | De gros dégâts sur une cible, avec plus de chances de critique. |
| Sort standard, zone : Volée | Des dégâts sur tous les ennemis. |
| Sort standard, effet : Flèche enflammée | Peu de dégâts, puis une brûlure qui ronge pendant trois tours. |
| Sort fort : Tir chargé | Des dégâts très lourds sur une cible, qui ne peuvent pas être esquivés. |
| Ultime : Pluie de feu | Des dégâts massifs et une brûlure sur tous les ennemis. |
| Passif (tiré) | Par exemple : « ses critiques rechargent d'un tour son Tir précis ». |

Sa façon de tuer : des tirs chargés à distance. Le Guerrier encaisse et riposte ; le Prêtre frappe et se soigne en même temps.

## 9. Pour le moteur (étape 4)

- Un module pur, à côté de l'ancien, sans rien lui retirer : `engine/duel/`. Aucun nœud de scène ; le hasard passe par un seul générateur à graine, tiré dans un ordre fixe. Mêmes entrées, même résultat.
- Les données en JSON dans `data/duel/` : les règles (recharges, budgets, bornes du hasard, mort subite), les altérations, une classe par fichier avec son kit.
- Le combat produit un journal d'événements (qui joue, quelle action, touché ou esquivé, critique, dégâts, altération posée, KO) : l'écran de duel le met en scène. Le combat de profil, les animations de l'Archer et les effets déjà faits se branchent sur ce journal.
- Le budget d'un sort se calcule avec la grille de coûts actuelle (`data/rules.json`), complétée pour l'endormissement, le ralentissement et la hâte.
- Les tests : la frise (l'ordre des tours, une vitesse qui change), chaque altération, la barre d'ultime, les recharges, la mort subite, le temps écoulé, le même combat rejoué deux fois avec la même graine.

## 10. Ce qui n'est pas dans ce document

- Les variantes de sorts, les offres de trois et le gabarit de kit : étape 8.
- Les neuf autres classes et les trente classes améliorées : étape 9.
- Le jeu à plusieurs : étape 13.
- L'écriture des passifs, les lignes d'équipement à réécrire, la courbe d'XP : au fil du développement (`docs/REFONTE.md` § 11).

## 11. Ce que Gautier doit trancher à la relecture

Une question à la fois, la recommandation en premier.

1. **La frise** : « à la vitesse » (le plus rapide joue plus souvent, recommandé) ou « chacun une fois par manche ».
2. **L'ultime** : une seule fois par combat (recommandé), ou autant de fois que la barre se remplit.
3. **La barre** : les dégâts d'une brûlure ou d'un poison la chargent-ils (recommandé : oui) ?
4. **Les six altérations qui changent de sens**, et les trois nouvelles : d'accord, ou certaines sont à revoir ?
5. **Pas de statistique de défense** : d'accord ?
6. **Les recharges de départ** (3 tours pour un sort standard, 6 pour le sort fort) : un bon point de départ ?
