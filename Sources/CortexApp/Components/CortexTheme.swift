import SwiftUI

// MARK: - Cortex OS Strict Two-Color Wireframe System (Matching WF 01 · Now)

public enum CortexTheme {
    // Canvas & backgrounds (sampled from WF 01 · Now.png)
    public static let canvasBackground = Color(red: 0.953, green: 0.957, blue: 0.965) // #F3F4F6
    public static let sidebarBackground = Color.white // #FFFFFF
    public static let cardBackground = Color.white // #FFFFFF
    public static let cardBorder = Color(red: 0.898, green: 0.906, blue: 0.922) // #E5E7EB
    public static let cardBorderSubtle = Color(red: 0.933, green: 0.941, blue: 0.953) // #EEF0F3
    
    // Exact Grayscale & Slate Palette: #374151, #9CA3AF and shades
    public static let deepInk       = Color(red: 55/255, green: 65/255, blue: 81/255) // #374151 (Dark slate primary & active elements)
    public static let slateHeading  = Color(red: 55/255, green: 65/255, blue: 81/255) // #374151 (Wireframe headings)
    public static let textPrimary   = Color(red: 55/255, green: 65/255, blue: 81/255) // #374151 (Primary text & titles)
    public static let textSecondary = Color(red: 75/255, green: 85/255, blue: 99/255) // #4B5563 (Mid slate labels & text)
    public static let textMuted     = Color(red: 156/255, green: 163/255, blue: 175/255) // #9CA3AF (Muted captions & icons)
    
    // Pills & Badges (#EEF0F3 light gray background with #374151 text)
    public static let pillBackground = Color(red: 238/255, green: 240/255, blue: 243/255) // #EEF0F3
    public static let pillBorder     = Color(red: 209/255, green: 213/255, blue: 219/255) // #D1D5DB
    public static let pillText       = Color(red: 55/255, green: 65/255, blue: 81/255) // #374151
    
    // Grayscale timeline & chart segments
    public static let grayFlow     = Color(red: 55/255, green: 65/255, blue: 81/255) // #374151
    public static let grayFocus    = Color(red: 75/255, green: 85/255, blue: 99/255) // #4B5563
    public static let grayMeeting  = Color(red: 107/255, green: 114/255, blue: 128/255) // #6B7280
    public static let grayFriction = Color(red: 156/255, green: 163/255, blue: 175/255) // #9CA3AF
    public static let grayOverload = Color(red: 209/255, green: 213/255, blue: 219/255) // #D1D5DB
    
    // Monochromatic Brand Gradient
    public static let brandGradient = LinearGradient(
        colors: [deepInk, deepInk],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    
    // Legacy color references mapped to neutral dark/slate for backward compatibility
    public static let synapseViolet = textPrimary
    public static let signalBlue    = textSecondary
    public static let myelinMint    = deepInk
    public static let emeraldGreen  = deepInk
    public static let amberWarning  = textSecondary
    public static let coralRed      = textPrimary
}


// MARK: - View Modifiers

public struct CortexCardModifier: ViewModifier {
    public var cornerRadius: CGFloat
    public var paddingAmount: CGFloat
    
    public init(cornerRadius: CGFloat = 12, paddingAmount: CGFloat = 18) {
        self.cornerRadius = cornerRadius
        self.paddingAmount = paddingAmount
    }
    
    public func body(content: Content) -> some View {
        content
            .padding(paddingAmount)
            .background(CortexTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(CortexTheme.cardBorder, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.015), radius: 4, x: 0, y: 1)
    }
}

public extension View {
    func cortexCard(cornerRadius: CGFloat = 12, padding: CGFloat = 18) -> some View {
        modifier(CortexCardModifier(cornerRadius: cornerRadius, paddingAmount: padding))
    }
}

// MARK: - Standard Two-Color Reusable UI Components

public struct CortexPrimaryButton: View {
    public let title: String
    public var icon: String? = nil
    public var rightArrow: Bool = false
    public let action: () -> Void
    
    @State private var isHovered = false
    
    public init(title: String, icon: String? = nil, rightArrow: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.rightArrow = rightArrow
        self.action = action
    }
    
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                if rightArrow {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 10, weight: .semibold))
                }
            }
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isHovered ? CortexTheme.deepInk.opacity(0.85) : CortexTheme.deepInk)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

public struct CortexSecondaryButton: View {
    public let title: String
    public var icon: String? = nil
    public let action: () -> Void
    
    @State private var isHovered = false
    
    public init(title: String, icon: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }
    
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .medium))
                }
                Text(title)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
            }
            .foregroundColor(CortexTheme.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isHovered ? Color(red: 0.92, green: 0.93, blue: 0.95) : CortexTheme.pillBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(CortexTheme.cardBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

public struct CortexPill: View {
    public let text: String
    public var icon: String? = nil
    public var textColor: Color = CortexTheme.pillText
    public var bgColor: Color = CortexTheme.pillBackground
    public var borderColor: Color = CortexTheme.pillBorder
    
    public init(
        text: String,
        icon: String? = nil,
        tint: Color? = nil,
        bgOpacity: Double? = nil,
        textColor: Color = CortexTheme.pillText,
        bgColor: Color = CortexTheme.pillBackground,
        borderColor: Color = CortexTheme.pillBorder
    ) {
        self.text = text
        self.icon = icon
        self.textColor = textColor
        self.bgColor = bgColor
        self.borderColor = borderColor
    }
    
    public var body: some View {
        HStack(spacing: 4) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .semibold))
            }
            Text(text)
                .font(.system(size: 10, weight: .medium, design: .rounded))
        }
        .foregroundColor(textColor)
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(bgColor)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(borderColor, lineWidth: 0.8)
        )
    }
}
