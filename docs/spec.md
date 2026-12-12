# Spécification

App macOS, déclarée navigateur par défaut, qui ouvre chaque lien dans le bon navigateur et le bon profil. Une règle par URL décide de la cible ; sans règle, un popup la demande.

Elle remplace `~/dotfiles/scripts/chrome-profile-open.sh` et `chrome-profile-picker.swift`.

## Cibles

Une cible est un navigateur, avec un profil optionnel.

| Famille | Profils | Lancement |
|---|---|---|
| Chromium (Chrome, Brave, Edge, Vivaldi, Chromium, Helium) | `<Application Support>/<dossier>/Local State`, `.profile.info_cache` | `--profile-directory=<dossier>` |
| Sans profil (Safari, Firefox, Arc, tout autre navigateur) | aucun | le navigateur seul |

Ajouter un navigateur Chromium = une ligne dans la table (bundle id, dossier de données, argument de navigation privée). Les profils Firefox sont hors V1.

Les profils sont relus à chaque lien. Pour chacun : dossier, `name`, `user_name`, `profile_highlight_color` (ARGB signé), `active_time`, photo `<dossier>/Google Profile Picture.png`.

## Règles

Fichier `~/.config/wye/rules.conf` ; à défaut, `~/.config/chrome-profiles.conf`. Seule source de vérité, relue à chaque lien.

```
# Réglages globaux
@strip-trackers
@force-https

# <glob> <cible>
github.com/acme/*       Pro
github.com/go-task/*    Perso
*.apple.com*            Safari
example.com*            Brave:Perso
```

- Une règle par ligne : `<glob> <cible>`. La cible est le reste de la ligne, espaces permis.
- Cible :
  - `Navigateur:Profil` désigne un profil précis ;
  - un nom seul désigne d'abord un profil Chrome portant ce nom affiché, puis un navigateur portant ce nom. Le fichier actuel reste donc valide.
- Le glob est comparé à l'URL sans son schéma. `*` traverse les `/` (`fnmatch` sans `FNM_PATHNAME`). Le nom d'hôte est mis en minuscules avant la comparaison ; le reste de l'URL garde sa casse.
- La première règle qui correspond l'emporte. Si sa cible est inconnue, le popup s'ouvre et dit pourquoi ; on ne passe pas à la règle suivante.
- `#` commente une ligne ; les lignes vides sont ignorées. Une ligne `@…` est un réglage global.
- Fichier absent ou illisible : aucune règle, donc popup.
- Piège connu : `acme.co*` correspond aussi à `acme.com.evil.org`. Préférer `acme.co/*` quand c'est possible.

## Transformations d'URL (avant les règles)

Activées par réglage global dans le fichier de règles.

- `@strip-trackers` : retire `utm_*`, `fbclid`, `gclid`, `mc_eid`, `igshid` et les paramètres de suivi courants.
- `@unwrap-redirects` : déballe les liens enveloppés dont la destination est dans l'URL (Outlook Safe Links `?url=`, Google `/url?q=`). Aucun appel réseau.
- `@force-https` : réécrit `http://` en `https://`, sauf `localhost` et les adresses IP privées.

### Masquer des cibles

`@hide <cible>` retire une cible du popup, avec la même syntaxe qu'une règle : `@hide Safari`, `@hide Chrome:Engineering`, ou `@hide Brave` pour tous les profils de Brave. Une règle peut toujours y envoyer un lien. Les chiffres suivent les cibles restantes, et la fenêtre marque les cibles masquées.

### Vérifier le fichier

`wye check` lit le fichier de règles et liste chaque ligne qui ne peut pas marcher : réglage ou `@key` mal écrit, conflit de touches, cible introuvable. Il sort en erreur s'il y en a une, sans lancer l'app. `wye check <fichier>` vérifie un autre fichier, par exemple avant de le copier. Le cask met `wye` dans le `PATH`.

## Popup

Repris de `chrome-profile-picker.swift` :

- panneau sans bordure, au-dessus du curseur (en dessous si le haut de l'écran est trop proche), fond flouté ;
- photo du profil, ou initiale sur sa couleur ;
- nom et adresse de chaque cible, URL en en-tête ;
- touches 1–9, ↑↓, Tab, Entrée ; Échap ou un clic en dehors annule et n'ouvre rien.

Changements :

- **Ordre stable** : l'ordre de Chrome (`profile.profiles_order`) puis les navigateurs sans profil, pour que les chiffres soient mémorisables. Le profil le plus récent (`active_time`) est présélectionné.
- Les raccourcis affichés sont ceux qui marchent : `1`, pas `⌘1`.
- **Plusieurs URLs sans règle** dans un même événement : un seul popup, en-tête « 3 liens », le choix vaut pour tous.
- **Règle à cible inconnue** : bandeau « règle `github.com/x/*` → profil `Foo` introuvable ».
- `⌘C` copie l'URL et ferme.
- `⇧` + choix : fenêtre de navigation privée (`--incognito`, `--inprivate`, `--private-window` selon le navigateur).
- `⌥` + choix : ouverture en arrière-plan, le focus reste sur l'app d'origine.
- `fn`, `⇧` ou `⌘⌥` maintenu au moment du clic sur le lien force le popup, même si une règle correspond. `fn` est loin de `⌘` sur un clavier complet ; dans un terminal le clic se fait avec `⌘`, et Rex garde `⌘⇧`+clic pour son aperçu, d'où `⌘⌥`. `⌥` seul est exclu : dans Slack, `⌥`+clic marque un message comme non lu.

### Personnaliser les touches

Des lignes `@key` dans le fichier de règles changent les touches ; une ligne fautive est signalée dans la fenêtre et la touche par défaut s'applique.

```
@key private      option          # au lieu de ⇧
@key background   shift           # au lieu de ⌥
@key copy         cmd+shift+c     # au lieu de ⌘C
@key force-popup  fn cmd+option   # remplace fn, ⇧ et ⌘⌥
@key Pro          o               # une lettre par cible, en plus de son chiffre
```

- Modificateurs : `shift`, `ctrl`, `option` (ou `alt`), `cmd`, `fn`, combinés par `+`.
- La lettre d'une cible se reconnaît au caractère tapé, selon la disposition du clavier : `@key Pro a` répond à la touche A d'un AZERTY. Les chiffres restent des touches physiques, parce qu'ils demandent ⇧ en AZERTY.
- Signalés : deux cibles sur la même lettre (la première garde la lettre), une même touche pour la navigation privée et l'arrière-plan (les deux défauts reviennent), une cible inconnue.

Le panneau prend le focus clavier sans activer l'app (`.nonactivatingPanel` + `canBecomeKey`). Il doit marcher quand le lien vient de Slack, Mail ou Notion, pas seulement du terminal.

## Fenêtre de l'app

Lancée directement (Spotlight, Finder, `open -a`), l'app ouvre une fenêtre en lecture seule : état (navigateur par défaut, accès aux profils, règles cassées, transformations actives), règles avec un testeur d'URL, profils détectés, raccourcis, journal. Elle ne modifie rien ; « Ouvrir rules.conf » ouvre le fichier dans l'éditeur.

## Bundle

- `CFBundleURLTypes` `http`, `https` ; `CFBundleDocumentTypes` `public.html` (requis selon les apps étudiées pour apparaître dans la liste des navigateurs, à confirmer) ; `LSUIElement`.
- URLs reçues par l'Apple Event `kAEGetURL`, plusieurs URLs possibles par événement.
- L'app reste résidente. Si elle meurt, LaunchServices la relance au clic suivant.
- Bundle id `fr.vmaerten.wye`, définitif : macOS y associe le navigateur par défaut.
- Build en une commande (Taskfile) : `swift build`, assemblage du `.app`, `codesign` avec l'identité auto-signée `wye local signing` (créée une fois par `task identity`, ad hoc à défaut : macOS oublierait sinon les permissions accordées), installation dans `~/Applications`, `lsregister -f`.
- Distribution : cask `wye` dans `vmaerten/homebrew-tap`, mis à jour par la release d'un tag `vX.Y.Z`, sur le modèle de diffdesk (quarantaine retirée par le cask, pas de notarisation). La CI signe avec la même identité auto-signée que les builds locaux, gardée en secret : macOS garde les permissions d'une version à l'autre.

## Résilience

- Ne jamais rouvrir une URL via `open` ni `NSWorkspace.open(url)` : l'app étant le navigateur par défaut, elle se rappellerait elle-même.
- Toute erreur (profils illisibles, cible introuvable, échec de lancement) retombe sur Chrome sans profil, puis sur Safari. Le lien n'est jamais perdu.
- Chaque URL reçue est écrite dans `~/Library/Logs/wye.log` avant traitement : même un crash laisse une trace.
- Lecture des données d'un navigateur refusée (`EPERM`, macOS 27) : le popup s'ouvre avec un bandeau qui mène à Confidentialité et sécurité → Accès complet au disque. L'autorisation « Données d'autres apps » que macOS propose n'a pas tenu sur macOS 27 : elle semble liée au processus plutôt qu'à la signature, donc un Developer ID n'y changerait sans doute rien. Jamais de repli silencieux sur un autre profil.
- Une URL non http(s) ne devrait pas arriver ; si elle arrive, elle part vers l'app qui gère son schéma.

## Tests

Unitaires, sans interface :

- règles : glob avec et sans `/`, première règle gagnante, cible inconnue → popup, commentaires et lignes vides, nom avec espaces, `Navigateur:Profil`, nom d'hôte en majuscules, réglages `@` ;
- lecture de `Local State` sur un fichier d'exemple : tri, champs manquants ;
- transformations d'URL.

## Vérification manuelle

Après installation et choix comme navigateur par défaut, via `open "<url>"` :

- `https://github.com/acme/x` → profil Pro, sans popup ;
- `https://github.com/go-task/task` → profil Perso, sans popup ;
- `https://www.google.com` → popup, profil le plus récent présélectionné ;
- Échap → rien ne s'ouvre ;
- lien cliqué dans Slack → le popup a le focus clavier ;
- Chrome fermé puis lien → Chrome démarre dans le bon profil ;
- app tuée (`pkill`) puis lien → elle est relancée.

## Hors périmètre

Réglages modifiables depuis l'interface, éditeur de règles, mises à jour automatiques, routage selon l'app d'origine, profils Firefox, hooks, choix du navigateur par défaut (fait à la main), modifications de ~/dotfiles.
