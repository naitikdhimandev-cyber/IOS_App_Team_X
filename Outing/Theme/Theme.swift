import SwiftUI

// MARK: - Outing Brand Theme (Orange & Dark Palette)
enum OutingTheme {
    // Brand Colors
    static let brandOrange = Color(red: 250 / 255, green: 114 / 255, blue: 76 / 255) // #FA724C
    static let brandOrangeLight = Color(red: 255 / 255, green: 140 / 255, blue: 105 / 255)
    static let brandDark = Color(red: 20 / 255, green: 20 / 255, blue: 22 / 255)
    static let charcoal = Color(red: 30 / 255, green: 30 / 255, blue: 34 / 255)
    
    // Semantic Colors (Adapts between Light and Dark mode)
    static var background: Color {
        Color(uiColor: .systemGroupedBackground)
    }
    
    static var cardBackground: Color {
        Color(uiColor: .secondarySystemGroupedBackground)
    }
    
    static var elevatedCard: Color {
        Color(uiColor: .tertiarySystemGroupedBackground)
    }
    
    static var primaryText: Color {
        Color(uiColor: .label)
    }
    
    static var secondaryText: Color {
        Color(uiColor: .secondaryLabel)
    }
    
    static var tertiaryText: Color {
        Color(uiColor: .tertiaryLabel)
    }
}

// MARK: - Custom Button Styles
struct PrimaryButtonStyle: ButtonStyle {
    var isFullWidth: Bool = true
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded, weight: .bold))
            .foregroundColor(.white)
            .frame(maxWidth: isFullWidth ? .infinity : nil)
            .padding(.vertical, 16)
            .padding(.horizontal, 24)
            .background(
                LinearGradient(
                    colors: [OutingTheme.brandOrange, OutingTheme.brandOrangeLight],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: OutingTheme.brandOrange.opacity(configuration.isPressed ? 0.2 : 0.35), radius: 10, y: 5)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var isFullWidth: Bool = true
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .rounded, weight: .semibold))
            .foregroundColor(OutingTheme.primaryText)
            .frame(maxWidth: isFullWidth ? .infinity : nil)
            .padding(.vertical, 14)
            .padding(.horizontal, 20)
            .background(OutingTheme.elevatedCard)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - Hex Color Extension
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            // An empty or malformed hex (e.g. a user with no avatar_color set yet) used to fall
            // through to solid black, which made every avatar without a photo look like a blank
            // black circle instead of showing its letter-initials fallback. Default to the brand
            // orange instead, so a missing/invalid color never reads as "broken".
            (a, r, g, b) = (255, 250, 114, 76) // #FA724C -- OutingTheme.brandOrange
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Status Badge
struct OutingBadge: View {
    let text: String
    var icon: String? = nil
    var color: Color = OutingTheme.brandOrange
    
    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.caption2.bold())
            }
            Text(text)
                .font(.caption.bold())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.15))
        .foregroundColor(color)
        .clipShape(Capsule())
    }
}
