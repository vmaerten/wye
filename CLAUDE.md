## Design

L'app s'appelle **Wye**, partout : bundle id `fr.vmaerten.wye`, exécutable `wye`, chemins `~/.config/wye/` et `~/Library/Logs/wye.log`, cask `wye`.
Avant de toucher à l'interface (popup, fenêtre de l'app, icône, textes), lire `design/README.md`.

- Couleurs, espacements, rayons, typo : uniquement via `Wye.*` (`Sources/WyeApp/Design/WyeDesign.swift`, aligné sur `design/tokens.json`). Pas de couleur ou de taille en dur.
- Textes d'interface en français, selon « Voix et contenu » du README.
- Comparer le rendu aux captures de `design/reference/` (clair et sombre).
- Icône : `design/AppIcon.icns`, copiée dans `Contents/Resources/` par la tâche de build, `CFBundleIconFile = AppIcon`.
