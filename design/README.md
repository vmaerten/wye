# Wye — design system

Source : le design system Wye (claude.ai). Ce dossier en est l'export pour le code : à lire avant toute modification d'interface.

## Contenu du dossier

| Fichier | Rôle |
| --- | --- |
| `README.md` | Ce document : brand book + spécification de chaque élément d'interface |
| `tokens.json` | Source de vérité des couleurs, typo, espacements, rayons |
| `../Sources/WyeApp/Design/WyeDesign.swift` | Les tokens en Swift (`Wye.Palette`, `Wye.Space`, `Wye.Radius`, `Wye.TypeStyle`), les tailles propres à l'app (`Wye.Row`, `Wye.KeyCap`, `Wye.Picker`, `Wye.Window`) + aide couleur de profil |
| `AppIcon.icns` | Icône d'app, à copier dans `Contents/Resources/` et référencer par `CFBundleIconFile` |
| `assets/` | Marque et icône en SVG, icône 1024 px |
| `reference/*.png` | Rendus de référence (clair/sombre) du popup et des éléments de la fenêtre |

## Implémentation macOS

- Couleurs : `Wye.Palette.*` (NSColor dynamiques clair/sombre). Pour la sélection, utiliser `NSColor.selectedContentBackgroundColor` / `controlAccentColor` plutôt que `Wye.Palette.accent`.
- Popup : `NSPanel` `[.nonactivatingPanel, .borderless]`, `canBecomeKey = true`, contenu dans un `NSVisualEffectView` (`.popover`, `.behindWindow`), coins `Wye.Radius.lg`, largeur `Wye.Picker.width`.
- Fenêtre de l'app : SwiftUI `Form` `.formStyle(.grouped)` ; chaque `Group` du design system = une `Section`.
- Symboles : SF Symbols (voir Iconographie), jamais les SVG du composant `Icon` (web uniquement).
- Profils : `Wye.initialInk(on:)` pour l'initiale posée sur `profile_highlight_color`.
- Nom : `CFBundleName` = `CFBundleDisplayName` = `Wye` ; bundle id, dossier de config, log et cask inchangés.

Wye est l'app macOS déclarée navigateur par défaut qui ouvre chaque lien dans le bon navigateur et le bon profil. Une règle de `rules.conf` décide ; sans règle, un popup demande. Elle doit se faire oublier : on la voit une seconde, au clavier, puis le lien est ouvert.

## Le nom

Un *wye* est un aiguillage en Y : une voie arrive, deux repartent. C'est exactement ce que fait l'app avec un lien. Le mot se prononce comme *why* — la question que pose le popup : « dans quel navigateur ? ».

- Écrire **Wye**, capitale initiale, jamais WYE ni wye en prose. En ligne de commande et dans les chemins : `wye`.
- Le nom technique est le même : bundle id `fr.vmaerten.wye`, exécutable `wye`, dossier `~/.config/wye/`, journal `wye.log`, cask `wye`. `CFBundleName` et `CFBundleDisplayName` valent `Wye`.
- Pas de slogan dans l'interface. Pour un README ou une page de release : « Chaque lien sur la bonne voie. »

## Voix et contenu

L'interface est en français, au présent, sans « vous » quand on peut l'éviter. Phrases courtes, sans point final dans les libellés, sans point d'exclamation, sans emoji.

- **Nommer le fautif.** « Règle `github.com/x/*` → profil `Foo` introuvable », pas « Erreur de configuration ». Globs, profils, chemins et touches s'écrivent en `code`.
- **Dire ce qui va se passer.** « Le popup s'ouvrira », « Chrome (repli) ». Jamais « Une erreur est survenue ».
- **Chiffrer.** « 1 règle cassée sur 4 », « 3 liens ».
- **Verbes à l'infinitif** pour les boutons : « Ouvrir rules.conf », « Ouvrir les Réglages ».
- **Raccourcis exacts** : on affiche `1` si `1` marche, jamais `⌘1`. Les symboles `⇧ ⌥ ⌘` plutôt que Maj, Option, Cmd.
- Vocabulaire fixe : *cible* (navigateur + profil éventuel), *règle*, *réglage* (une ligne `@…`), *popup*, *navigation privée*, *arrière-plan*.

## Fondations visuelles

L'app est native et sobre : elle emprunte tout à macOS et ne garde pour elle qu'une couleur, `signal`.

### Couleur

- Deux thèmes, **Clair** et **Sombre**, qui suivent le système. Dans l'app Swift, préférer les couleurs système (`windowBackgroundColor`, `labelColor`, `controlAccentColor`…) ; les tokens en donnent les valeurs par défaut et servent au web, aux captures et aux previews.
- Fonds : `window` pour la fenêtre, `surface` pour les listes posées dessus, `panel` pour le popup (en réalité un matériau flouté), `surface-sunken` pour les blocs monospace.
- Texte : `ink` partout, `ink-muted` pour le secondaire (adresse, heure, aide). `ink-faint` seulement pour le placeholder et le désactivé.
- Sélection : `accent` + `on-accent`. C'est le bleu système, pas la couleur de Wye ; l'app lit la couleur d'accent de l'utilisateur.
- **`signal`** (vert d'aiguillage) est la marque : la route choisie dans l'icône, l'état « ok », le bouton principal. Une seule touche de `signal` par vue. `signal-lamp` est sa version vive, réservée à l'icône et à la marque sur `graphite`.
- États : `ok` en `signal`, avertissement en `warn` sur `warn-soft`, erreur en `danger` sur `danger-soft`. Toujours avec un symbole ou un mot : la couleur ne porte jamais l'information seule.
- Couleurs de profil : celles de Chrome (`profile_highlight_color`, ARGB signé → `#rrggbb`). Ce sont des données, pas des tokens. L'initiale posée dessus est blanche ou `ink`, selon ce qui contraste le mieux.
- Tous les couples texte/fond nommés dans les notes des tokens tiennent 4,5:1 dans les deux thèmes ; `line-strong` et `focus-ring` tiennent 3:1.

### Typographie

- La police système, SF Pro, sans fichier embarqué (licence Apple) : `--font-sans`, `--font-display` pour le titre, `--font-mono` (SF Mono) pour tout ce qui vient du fichier ou du web.
- Site web seulement : les titres `h1` et `h2` en Newsreader 500, embarquée par Fontsource. Le texte, le code et le logotype restent en police système ; l'app n'utilise jamais cette police.
- Échelle macOS : `title` (22/28, une fois par fenêtre), `headline` (13/16 gras : nom d'une cible), `body` (13/16), `secondary` (11/14 en `ink-muted`), `section` (11/14 gras, intitulé de groupe).
- `url` (mono 12/16) pour les URLs, globs, cibles de règle et lignes de journal ; `key` (mono 11/14) dans les KeyCaps ; `meta` (mono 11/14) pour les numéros de ligne et les heures du journal.
- Variantes grasses : `url-strong` pour l'hôte en tête du popup, `secondary-strong` pour l'aide du pied dont le modificateur est tenu.
- Dans l'en-tête du popup, l'hôte en gras `ink`, le chemin en `ink-muted` : l'œil lit d'abord où l'on va.

### Espacement, formes, matériaux

- Grille de 4 : `space-1` 4, `space-2` 8, `space-3` 12, `space-4` 16, `space-6` 24. Lignes de cible : 6 px vertical, `space-2` horizontal ; marges de fenêtre `space-6`.
- Rayons : `radius-sm` (KeyCap), `radius-md` (ligne sélectionnée, bouton, champ, bandeau), `radius-lg` (popup, groupes).
- Le popup est le seul objet qui flotte : matériau flouté, `radius-lg`, `shadow-panel`. Rien d'autre n'a d'ombre ; la fenêtre de l'app sépare par des filets `line`.
- Les profils sont des disques, les navigateurs des squircles : la forme suffit à distinguer les deux.

### États et mouvement

- Survol = sélection, comme dans un menu macOS. Pas d'état de survol distinct.
- Focus clavier : `focus-ring` plein, 2 px, décalé de 2 px.
- Le popup apparaît sans animation (ou le fondu système de 0,1 s) et disparaît instantanément au choix : la latence perçue compte plus que la grâce.

## Logo et icône

La marque est l'aiguillage lui-même : une tige qui monte et se sépare en deux branches. La branche choisie et la tige forment une seule route continue ; l'autre branche reste en retrait.

- **Icône d'app** (`wye-app-icon.svg`, `wye-app-icon-1024.png`) : squircle `graphite`, route en `signal-lamp`, branche non choisie en `rail-dim`. Grille Apple : 824 sur 1024, marge de 100.
- **Marque seule** : `wye-mark.svg` (couleurs de l'icône) sur `graphite` ou fond sombre uniquement ; `wye-mark-ink.svg` (`graphite`, branche à 28 %) sur fond clair ; `wye-mark-reversed.svg` (`rail`, branche à 30 %) sur fond sombre quand la couleur est de trop.
- **Logotype** : la marque, puis « Wye » en SF Pro Display Semibold, interlettrage −2 %, hauteur de capitale = 60 % de la marque, espace = largeur d'une branche. Pas de fichier de logotype : la police système n'est pas embarquable.
- Ne pas tourner la marque, ni colorer la branche non choisie, ni ajouter de flèche, ni la poser sur un dégradé.

## Iconographie

L'app utilise les **SF Symbols**, en rendu hiérarchique, à la taille du texte qu'ils accompagnent : `checkmark.circle.fill` (ok), `exclamationmark.triangle.fill` (avertissement), `xmark.circle.fill` (erreur), `minus.circle` (inactif), `lock.fill` (accès refusé), `arrow.triangle.branch` (une règle a décidé). Le composant `Icon` en est un remplacement web dessiné pour les previews ; il n'est pas à livrer dans l'app. Pas d'emoji.

Les avatars de navigateurs sont les icônes des apps (`NSWorkspace.icon(forFile:)`), jamais redessinées.

## Les deux surfaces

**Le popup** (`Picker`) : en-tête URL ou « N liens », `Banner` éventuel, une `TargetRow` par cible numérotée 1–9, pied avec `⇧` privé, `⌥` arrière-plan, `⌘C` copier, `esc` annuler. Ordre stable : profils Chrome (`profiles_order`), autres profils Chromium, puis navigateurs sans profil. Le profil le plus récent est présélectionné.

**La fenêtre de l'app**, en lecture seule, de haut en bas : `title` « Wye », puis des `Group` — État (`StatusItem`), Tester une URL (`UrlTester`), Règles (`RuleRow`, bouton « Ouvrir rules.conf »), Profils détectés (`TargetRow` sans chiffre), Raccourcis (`KeyCap`), Journal (`LogLine`). Une seule action principale, et seulement quand quelque chose est cassé.

## Éléments d'interface

Chaque élément ci-dessous est un composant React dans le design system (prévisualisations web) ; dans l'app, le reproduire en AppKit/SwiftUI avec les mêmes tokens.

### Picker

Référence : `reference/picker-light.png`, `reference/picker-dark.png`

Le popup qui demande où ouvrir un lien quand aucune règle ne décide ; c'est la seule interface que l'on voit au quotidien.

**Fournir** : `urls` (les URLs de l'événement Apple Event), `targets` dans l'ordre stable (ordre `profiles_order` de Chrome, puis les autres profils Chromium, puis les navigateurs sans profil), `selected` = l'index du profil au `active_time` le plus récent, et `banner` quand il y a une raison à expliquer.

- **En-tête** : une URL → hôte en `ink` gras, chemin en `ink-muted`, style `url`, tronqué en fin. Plusieurs URLs → « 3 liens » en `headline` ; le choix vaut pour toutes.
- **Liste** : une `TargetRow` par cible, chiffre 1–9 à droite. Un filet sépare profils et navigateurs sans profil. Pas de défilement : au-delà de 9 lignes, les suivantes n'ont pas de chiffre.
- **Bandeau** (`Banner`) entre l'en-tête et la liste, jamais en bas : règle à cible inconnue (`warn`), accès aux profils refusé (`warn`, icône `lock`, action « Ouvrir Confidentialité et sécurité »).
- **Pied** : les modificateurs qui marchent vraiment, dans cet ordre : `⇧` privé, `⌥` arrière-plan, `⌘C` copier, `esc` annuler. On affiche `1`, jamais `⌘1`.
- **Fenêtre** : NSPanel `.nonactivatingPanel`, sans bordure, `radius-lg`, matériau flouté (`panel` en repli), `shadow-panel`. 340 pt de large. Placé au-dessus du curseur, en dessous si le haut de l'écran est trop proche.

À éviter : un bouton « Toujours ouvrir ici » (l'app ne modifie pas rules.conf), une case « se souvenir », un titre de fenêtre.

### TargetRow

Une cible du popup : avatar, nom, ligne de détail et le chiffre qui la choisit.

**Fournir** : `name`, `detail` (`user_name · Navigateur` pour un profil, « Navigateur » sinon), `color` (le `profile_highlight_color` ARGB signé converti en `#rrggbb`), `src` (photo du profil ou icône de l'app), `kind`, `index` 1–9, `selected`.

- Sélectionnée : fond `accent`, texte et KeyCap en `on-accent`. Dans l'app, prendre la couleur d'accent système.
- Survol à la souris = sélection (comme un menu macOS), pas d'état de survol séparé.
- Le nom se tronque en fin, jamais sur deux lignes.

### Avatar

L'identité d'une cible : la photo du profil, sinon son initiale sur sa couleur.

**Fournir** : `name`, et `src` (`<dossier>/Google Profile Picture.png`) ou `color` (le `profile_highlight_color`). `kind: 'browser'` pour un navigateur sans profil, avec l'icône de l'app en `src`.

- Profil : disque. Navigateur : squircle. La forme dit à elle seule « profil » ou « navigateur ».
- L'initiale est blanche ou `ink` selon la couleur, celle qui contraste le mieux ; ne jamais forcer le blanc sur un jaune Chrome.
- 28 pt dans le popup, 20 pt dans les listes de l'app.

### KeyCap

Une touche du clavier, telle qu'il faut la taper.

**Fournir** : le caractère (`1`, `⇧`, `⌥`, `⌘`, `esc`, `↑`). Une combinaison = plusieurs KeyCaps côte à côte (`space-1`), jamais `⌘+C` dans une seule.

- Seulement des raccourcis qui fonctionnent : si la touche `1` choisit, on affiche `1`.
- `onAccent` sur une ligne sélectionnée.

### Banner

Référence : `reference/banner-light.png`, `reference/banner-dark.png`

Une ligne qui explique pourquoi le popup s'ouvre alors qu'on ne l'attendait pas.

**Fournir** : `tone`, le texte (une phrase, sans point final si elle est courte), et `action` si l'utilisateur peut régler le problème lui-même.

- `warn` pour tout ce qui est récupérable : cible inconnue, accès aux profils refusé (EPERM → icône `lock`, action vers Confidentialité et sécurité → Accès complet au disque).
- `danger` seulement dans l'app, pour une erreur déjà arrivée (échec de lancement).
- Globs, profils et chemins en `code`. Nommer le fautif : « profil `Foo` introuvable », pas « Erreur de configuration ».

### Button

Le bouton poussoir macOS de la fenêtre de l'app.

**Fournir** : un libellé qui commence par un verbe, à l'infinitif : « Ouvrir rules.conf », « Ouvrir les Réglages ».

- `primary` (fond `signal`) au plus une fois par fenêtre, pour l'action qui débloque un état en erreur (« Ouvrir les Réglages » quand Wye n'est pas le navigateur par défaut).
- Dans le popup, pas de bouton : tout se fait au clavier ou d'un clic sur une ligne.
- Dans l'app Swift : NSButton `.push` ; `primary` = `keyEquivalent "\r"` + `bezelColor` signal.

### Group

Une liste en encart sur `window`, avec son intitulé de section : la brique de la fenêtre de l'app.

**Fournir** : `title` (court, nom commun : « État », « Règles », « Profils détectés », « Raccourcis », « Journal ») et des lignes en enfants (`StatusItem`, `RuleRow`, `LogLine`, `TargetRow`).

- Fond `surface`, contour et séparateurs `line`, `radius-lg`. Équivalent SwiftUI : `Form` `.grouped`.
- `space-6` entre deux groupes.

### StatusItem

Référence : `reference/statusitem-light.png`, `reference/statusitem-dark.png`

Une ligne d'état de la fenêtre de l'app : un symbole, un libellé, un détail, éventuellement une action.

**Fournir** : `state`, `label` (ce qui est vérifié), `detail` (le constat, chiffré si possible : « 1 règle cassée sur 4 »), `action` si l'utilisateur peut corriger.

- `ok` en `signal`, `warn` en `warn`, `error` en `danger`, `off` en `ink-muted`. Le symbole change de forme à chaque état : la couleur n'est jamais seule.
- Ordre fixe : navigateur par défaut, accès aux profils, règles, transformations actives.
- L'app ne modifie rien : une action ouvre un réglage ou un fichier, elle ne répare pas.

### RuleRow

Référence : `reference/rulerow-light.png`, `reference/rulerow-dark.png`

Une ligne de rules.conf telle que Wye la comprend : numéro, glob, cible.

**Fournir** : `line` (numéro réel dans le fichier, pour s'y retrouver dans l'éditeur), `glob` et `target` tels qu'écrits, ou `setting` pour une ligne `@…`. `state: 'match'` pour la règle que touche l'URL du testeur, `'broken'` + `note` pour une cible inconnue.

- Tout en `url` (monospace) : on lit du fichier, pas de l'interface.
- Une seule ligne `match` à la fois : la première qui correspond, puisque c'est elle qui gagne.
- Les commentaires et lignes vides ne sont pas affichés ; la numérotation garde les trous.

### UrlTester

Référence : `reference/urltester-light.png`, `reference/urltester-dark.png`

Le champ où l'on colle une URL pour voir ce que Wye en ferait, sans rien ouvrir.

**Fournir** : `value`, `onChange`, et `result` calculé par le même code que le vrai routage : `rewritten` si une transformation a changé l'URL, `line` + `rule` de la première règle qui correspond, `target` résolue (« Chrome · Pro ») ou rien (→ « le popup »).

- Trois étapes, toujours dans l'ordre du traitement : Réécrite, Règle, Ouvre.
- Placé au-dessus de la liste des règles ; la règle trouvée y passe en `match`.

### LogLine

Référence : `reference/logline-light.png`, `reference/logline-dark.png`

Une entrée de `~/Library/Logs/wye.log` : heure, URL, ce qui s'est passé.

**Fournir** : `time` (HH:MM:SS), `url` sans schéma, `target`, `outcome` : `rule` (une règle a décidé), `popup` (choisi à la main), `cancel` (Échap ou clic dehors), `fallback` (repli sur Chrome sans profil ou Safari, en `warn`).

- La plus récente en haut. L'URL se tronque en fin, la cible jamais.

### Icon

Les symboles d'état, en remplacement web des SF Symbols que l'app utilise.

**Fournir** : `name` et `size`. La couleur vient du parent (`currentColor`).

| `name` | SF Symbol dans l'app |
| --- | --- |
| `ok` | `checkmark.circle.fill` |
| `warn` | `exclamationmark.triangle.fill` |
| `error` | `xmark.circle.fill` |
| `off` | `minus.circle` |
| `lock` | `lock.fill` |
| `route` | `arrow.triangle.branch` |
