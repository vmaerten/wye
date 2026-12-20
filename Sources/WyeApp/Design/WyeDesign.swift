// WyeDesign.swift — généré depuis design/tokens.json (design system Wye).
// tokens.json fait foi : toute valeur changée ici doit l'être aussi là-bas (et dans le design system).
// NSColor est Sendable ; NSFont ne l'est pas, d'où nonisolated(unsafe) sur les polices (valeurs immuables).
import AppKit
import SwiftUI

public enum Wye {
    // MARK: Couleurs (clair / sombre, suivent l'apparence du système)
    public enum Palette {
        /// Fond de la fenêtre de l'app (état, règles, profils, journal). Équivalent de windowBackgroundColor.
        public static let window = Wye.dynamic(light: 0xececec, dark: 0x282828)
        /// Listes et groupes posés sur `window` : liste des règles, des profils, du journal ; champ du testeur d'URL.
        public static let surface = Wye.dynamic(light: 0xffffff, dark: 0x1e1e1e)
        /// Fond des blocs monospace (extrait de rules.conf, ligne de journal survolée).
        public static let surfaceSunken = Wye.dynamic(light: 0xf5f5f7, dark: 0x191919)
        /// Fond du popup. Dans l'app, c'est un NSVisualEffectView (.popover / .hudWindow) : cette valeur est la teinte opaque de repli et celle sur laquelle les contrastes sont vérifiés.
        public static let panel = Wye.dynamic(light: 0xf6f6f6, dark: 0x2a2a2a)
        /// Filets de séparation entre lignes et sections. Décoratif : ne porte jamais seul une information.
        public static let line = Wye.dynamic(light: 0xd9d9d9, dark: 0x3a3a3a)
        /// Bord des contrôles (champ du testeur, touche KeyCap, bouton par défaut) : au moins 3:1 sur `surface`, `window` et `panel` dans les deux thèmes.
        public static let lineStrong = Wye.dynamic(light: 0x7e7e83, dark: 0x7a7a80)
        /// Texte principal sur `window`, `surface`, `surface-sunken` et `panel` : noms de cibles, titres, URL.
        public static let ink = Wye.dynamic(light: 0x1d1d1f, dark: 0xf2f2f2)
        /// Texte secondaire sur `window`, `surface`, `surface-sunken` et `panel` : adresse e-mail d'un profil, horodatage du journal, aide en pied de popup.
        public static let inkMuted = Wye.dynamic(light: 0x5e5e63, dark: 0xa8a8ad)
        /// Texte désactivé et placeholder du testeur d'URL uniquement (exempté de contraste). Jamais pour une info utile.
        public static let inkFaint = Wye.dynamic(light: 0x8e8e93, dark: 0x6e6e73)
        /// Ligne sélectionnée du popup et de l'app. Dans l'app, lire NSColor.controlAccentColor / selectedContentBackgroundColor : cette valeur est le bleu système par défaut.
        public static let accent = Wye.dynamic(light: 0x0064e1, dark: 0x0a5fd6)
        /// Texte et KeyCap sur une ligne `accent` (nom, adresse, chiffre).
        public static let onAccent = Wye.dynamic(light: 0xffffff, dark: 0xffffff)
        /// Anneau de focus clavier, 2px plein à 2px du contrôle. Au moins 3:1 sur `window`, `surface` et `panel`.
        public static let focusRing = Wye.dynamic(light: 0x0064e1, dark: 0x4c9bff)
        /// La couleur de Wye : la route choisie. Texte et icônes d'état « ok » sur `window`, `surface`, `panel` et `signal-soft` ; bouton principal. Une seule touche par vue.
        public static let signal = Wye.dynamic(light: 0x08745c, dark: 0x3ccfa8)
        /// Texte sur un fond `signal` (bouton principal).
        public static let onSignal = Wye.dynamic(light: 0xffffff, dark: 0x06261f)
        /// Fond d'une pastille ou d'un bandeau « ok » ; texte en `signal`.
        public static let signalSoft = Wye.dynamic(light: 0xddf2eb, dark: 0x123a31)
        /// La route de l'icône et de la marque, sur `graphite` uniquement. Jamais en texte sur fond clair (contraste insuffisant).
        public static let signalLamp = Wye.dynamic(light: 0x3ccfa8, dark: 0x3ccfa8)
        /// Texte et icône d'avertissement (cible introuvable, accès aux profils refusé) sur `warn-soft`, `panel`, `surface` et `window`.
        public static let warn = Wye.dynamic(light: 0x8a5200, dark: 0xffc560)
        /// Fond du bandeau d'avertissement du popup et des états « à vérifier » de l'app.
        public static let warnSoft = Wye.dynamic(light: 0xfff0d4, dark: 0x3a2c0f)
        /// Texte et icône d'erreur (règle cassée, échec de lancement) sur `danger-soft`, `surface` et `window`. Toujours accompagné d'un mot ou d'un symbole, jamais la couleur seule.
        public static let danger = Wye.dynamic(light: 0xb8261b, dark: 0xff8a80)
        /// Fond d'une ligne ou d'un bandeau d'erreur.
        public static let dangerSoft = Wye.dynamic(light: 0xfde4e1, dark: 0x3f1a17)
        /// Fond de l'icône d'app et des surfaces de marque (cover, en-tête de README). Identique dans les deux thèmes.
        public static let graphite = Wye.dynamic(light: 0x1d2024, dark: 0x1d2024)
        /// Marque inversée et texte de marque sur `graphite`.
        public static let rail = Wye.dynamic(light: 0xf4f1ea, dark: 0xf4f1ea)
        /// La branche non choisie de l'icône, sur `graphite`. Décoratif.
        public static let railDim = Wye.dynamic(light: 0x454b53, dark: 0x454b53)
    }

    // MARK: Espacement (grille de 4)
    public enum Space {
        /// Écart entre nom et adresse d'une cible ; entre KeyCaps d'une combinaison.
        public static let s1: CGFloat = 4
        /// Écart avatar → texte ; marge interne verticale d'une ligne de cible.
        public static let s2: CGFloat = 8
        /// Marge interne horizontale d'une ligne et d'un bandeau.
        public static let s3: CGFloat = 12
        /// Marge interne du popup et des groupes de l'app.
        public static let s4: CGFloat = 16
        /// Marges de la fenêtre de l'app, écart entre sections.
        public static let s6: CGFloat = 24
    }

    // MARK: Rayons
    public enum Radius {
        /// KeyCap, pastille d'état.
        public static let sm: CGFloat = 4
        /// Ligne de cible sélectionnée, bouton, champ, bandeau.
        public static let md: CGFloat = 6
        /// Le popup, les groupes de l'app.
        public static let lg: CGFloat = 12
    }

    // MARK: Typographie (SF Pro / SF Mono, polices système)
    public enum TypeStyle {
        /// Titre de la fenêtre de l'app, une fois par fenêtre. (22/28px)
        nonisolated(unsafe) public static let title = NSFont.systemFont(ofSize: 22, weight: .semibold)
        /// Nom d'une cible dans le popup, titre de section dans l'app. (13/16px)
        nonisolated(unsafe) public static let headline = NSFont.systemFont(ofSize: 13, weight: .semibold)
        /// Texte courant de l'app, libellés d'état, bandeaux. (13/16px)
        nonisolated(unsafe) public static let body = NSFont.systemFont(ofSize: 13, weight: .regular)
        /// Adresse d'un profil, horodatage, aide en pied de popup. En `ink-muted`. (11/14px)
        nonisolated(unsafe) public static let secondary = NSFont.systemFont(ofSize: 11, weight: .regular)
        /// Aide en pied de popup dont le modificateur est tenu, en `ink`. (11/14px)
        nonisolated(unsafe) public static let secondaryStrong = NSFont.systemFont(ofSize: 11, weight: .semibold)
        /// Intitulé de groupe dans l'app (au-dessus d'une liste), en `ink-muted`. (11/14px)
        nonisolated(unsafe) public static let section = NSFont.systemFont(ofSize: 11, weight: .semibold)
        /// URL en tête du popup, globs et cibles des règles, lignes du journal. (12/16px)
        nonisolated(unsafe) public static let url = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        /// Hôte de l'URL en tête du popup, en `ink`. (12/16px)
        nonisolated(unsafe) public static let urlStrong = NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold)
        /// Numéro de ligne d'une règle, heure du journal. En `ink-muted`. (11/14px)
        nonisolated(unsafe) public static let meta = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        /// Chiffre ou symbole dans une KeyCap. (11/14px)
        nonisolated(unsafe) public static let key = NSFont.monospacedSystemFont(ofSize: 11, weight: .medium)
    }

    // MARK: Tailles (propres à l'app, hors tokens.json)

    /// Une ligne de liste, dans le popup comme dans la fenêtre.
    public enum Row {
        public static let verticalPadding: CGFloat = 6
    }

    public enum KeyCap {
        /// Hauteur, et largeur minimale.
        public static let size: CGFloat = 18
    }

    public enum Picker {
        public static let width: CGFloat = 340
        public static let avatarSize: CGFloat = 28
    }

    public enum Window {
        public static let size = NSSize(width: 680, height: 780)
        /// Icône de l'app à côté du titre.
        public static let iconSize: CGFloat = 40
        /// Avatar d'une cible dans « Profils détectés ».
        public static let avatarSize: CGFloat = 20
        /// Symbole d'une ligne d'état.
        public static let symbolWidth: CGFloat = 16
        /// Colonne des intitulés du testeur d'URL.
        public static let labelWidth: CGFloat = 84
        /// Colonne des numéros de ligne des règles.
        public static let lineNumberWidth: CGFloat = 28
        /// Colonne de l'heure du journal.
        public static let timeWidth: CGFloat = 64
    }

    // MARK: Aides

    /// Encre de l'initiale posée sur une couleur de profil : blanc ou `ink` clair, celle qui contraste le mieux.
    public static func initialInk(on color: NSColor) -> NSColor {
        guard let c = color.usingColorSpace(.sRGB) else { return .white }
        func lin(_ x: CGFloat) -> CGFloat { x <= 0.03928 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        let l = 0.2126 * lin(c.redComponent) + 0.7152 * lin(c.greenComponent) + 0.0722 * lin(c.blueComponent)
        let inkL: CGFloat = 0.0122 // #1d1d1f
        return (1.05 / (l + 0.05)) >= ((l + 0.05) / (inkL + 0.05)) ? .white : rgb(0x1d1d1f)
    }

    static func rgb(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }

    static func dynamic(light: UInt32, dark: UInt32) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? rgb(dark) : rgb(light)
        }
    }
}

public extension Color {
    /// Couleur du design system Wye, ex. `Color(wye: Wye.Palette.signal)`.
    init(wye: NSColor) { self.init(nsColor: wye) }
}
