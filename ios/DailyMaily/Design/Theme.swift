import SwiftUI
import UIKit

// Design-Tokens aus claude/tagesfrage-design-ux.md (1:1). Dunkles Theme = Option laut UX (Anthrazit wie bisher im Web).
// Regel: Text auf Orange (accent) ist IMMER `onAccent` (#1F1A17), nie Weiß.

extension Color {
    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        self.init(.sRGB,
                  red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255,
                  opacity: 1)
    }

    /// Farbe mit eigenem Wert für hell/dunkel.
    static func dynamic(light: String, dark: String) -> Color {
        Color(UIColor { trait in
            UIColor(Color(hex: trait.userInterfaceStyle == .dark ? dark : light))
        })
    }
}

enum Theme {
    // Farben           hell (UX)            dunkel (Option)
    static let bg       = Color.dynamic(light: "#FFF7EE", dark: "#0F1115")
    static let surface  = Color.dynamic(light: "#FFFFFF", dark: "#181B22")
    static let ink      = Color.dynamic(light: "#1F1A17", dark: "#F4EEE8")
    static let muted    = Color.dynamic(light: "#6B5E55", dark: "#A89C92")
    static let line     = Color.dynamic(light: "#EFE3D6", dark: "#2A2E37")
    static let accent   = Color(hex: "#FF6A3D")
    static let accentText = Color.dynamic(light: "#B83A14", dark: "#FF8A63")
    static let gold     = Color(hex: "#FFB03D")
    static let goldSoft = Color.dynamic(light: "#FFF0D6", dark: "#3A2C14")
    static let freeze   = Color.dynamic(light: "#E4F0FB", dark: "#1C2A38")
    /// Text auf Orange/Gold – in beiden Themes dunkel.
    static let onAccent = Color(hex: "#1F1A17")
    /// Zahlen in Gold: auf hellem Grund zu schwach → dunkleres Gold für Text.
    static let goldText = Color.dynamic(light: "#A15C00", dark: "#FFB03D")
    /// Navigation unten: dunkle Leiste.
    static let navBar   = Color(hex: "#1F1A17")
    static let danger   = Color.dynamic(light: "#C0262D", dark: "#FF6B72")

    // Radien
    static let radiusInput: CGFloat = 14
    static let radiusCard: CGFloat = 22
    static let radiusQuestion: CGFloat = 28

    // Touch-Ziele
    static let minTouch: CGFloat = 44
    static let mainButton: CGFloat = 56

    static let spacing: CGFloat = 14
}

// MARK: Schrift (selbst gehostet, Dynamic Type über relativeTo)

enum AppFont {
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom("BricolageGrotesque-ExtraBold", size: size, relativeTo: style)
    }
    static func body(_ size: CGFloat = 16, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("NunitoSans-Regular", size: size, relativeTo: style)
    }
    static func bold(_ size: CGFloat = 16, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("NunitoSans-Bold", size: size, relativeTo: style)
    }
    static func heavy(_ size: CGFloat = 16, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("NunitoSans-ExtraBold", size: size, relativeTo: style)
    }
}

// MARK: Bausteine

struct CardModifier: ViewModifier {
    var background: Color = Theme.surface
    func body(content: Content) -> some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }
}

extension View {
    func card(_ background: Color = Theme.surface) -> some View { modifier(CardModifier(background: background)) }

    /// Kleine Überschrift über Karten („DEINE ANTWORT“).
    func sectionLabel() -> some View {
        self.font(AppFont.heavy(12, relativeTo: .caption)).textCase(.uppercase).tracking(1).foregroundStyle(Theme.muted)
    }
}

/// Haupt-Button: 56 pt hoch, dunkel (ink) mit hellem Text.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.heavy(17, relativeTo: .headline))
            .frame(maxWidth: .infinity, minHeight: Theme.mainButton)
            .foregroundStyle(Theme.bg)
            .background(Theme.ink.opacity(isEnabled ? 1 : 0.35), in: RoundedRectangle(cornerRadius: Theme.radiusInput, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

/// Zweit-Button: Rahmen, 44 pt.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.bold(15, relativeTo: .subheadline))
            .padding(.horizontal, 14)
            .frame(minHeight: Theme.minTouch)
            .foregroundStyle(Theme.ink)
            .background(Theme.surface.opacity(configuration.isPressed ? 0.6 : 1), in: RoundedRectangle(cornerRadius: Theme.radiusInput, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusInput, style: .continuous).stroke(Theme.line, lineWidth: 1.5))
    }
}

/// Eingabefeld im DailyMaily-Look.
struct AppTextField: View {
    let placeholder: String
    @Binding var text: String
    var isSecure = false
    var identifier: String

    var body: some View {
        Group {
            if isSecure { SecureField(placeholder, text: $text) } else { TextField(placeholder, text: $text) }
        }
        .font(AppFont.body(16))
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 14)
        .frame(minHeight: Theme.minTouch + 4)
        .background(Theme.bg, in: RoundedRectangle(cornerRadius: Theme.radiusInput, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusInput, style: .continuous).stroke(Theme.line, lineWidth: 1.5))
        .accessibilityIdentifier(identifier)
    }
}

/// Runde Kapsel (Streak/Punkte oben rechts).
struct Pill: View {
    let text: String
    var body: some View {
        Text(text)
            .font(AppFont.heavy(14, relativeTo: .subheadline))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Theme.goldSoft, in: Capsule())
    }
}
