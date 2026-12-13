import SwiftUI

/// 全局视觉规范：仿小程序的浅色卡片风格 + 品牌紫粉渐变
enum Theme {
    static let brand = Color(red: 0.42, green: 0.32, blue: 0.92)
    static let brandPink = Color(red: 0.96, green: 0.36, blue: 0.62)
    static let danger = Color(red: 0.92, green: 0.30, blue: 0.32)

    static var brandGradient: LinearGradient {
        LinearGradient(
            gradient: Gradient(colors: [brand, brandPink]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static let bg = Color(.systemGroupedBackground)
    static let card = Color(.secondarySystemGroupedBackground)
    static let separator = Color(.separator)
    static let secondaryText = Color(.secondaryLabel)

    static let cardRadius: CGFloat = 14
    static let gridGap: CGFloat = 12
    static let pagePadding: CGFloat = 14

    /// 8 组封面渐变，按视频 id 稳定取色
    private static let palettes: [[Color]] = [
        [Color(red: 0.42, green: 0.32, blue: 0.92), Color(red: 0.68, green: 0.42, blue: 0.95)],
        [Color(red: 0.96, green: 0.36, blue: 0.62), Color(red: 0.99, green: 0.62, blue: 0.48)],
        [Color(red: 0.16, green: 0.68, blue: 0.86), Color(red: 0.32, green: 0.86, blue: 0.78)],
        [Color(red: 0.98, green: 0.68, blue: 0.24), Color(red: 0.96, green: 0.42, blue: 0.36)],
        [Color(red: 0.24, green: 0.52, blue: 0.86), Color(red: 0.42, green: 0.36, blue: 0.88)],
        [Color(red: 0.28, green: 0.72, blue: 0.52), Color(red: 0.62, green: 0.82, blue: 0.38)],
        [Color(red: 0.86, green: 0.38, blue: 0.42), Color(red: 0.62, green: 0.32, blue: 0.72)],
        [Color(red: 0.36, green: 0.42, blue: 0.58), Color(red: 0.58, green: 0.62, blue: 0.78)]
    ]

    static func coverGradient(seed: Int) -> LinearGradient {
        let p = palettes[abs(seed) % palettes.count]
        return LinearGradient(gradient: Gradient(colors: p), startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// 卡片通用阴影
struct CardShadow: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 3)
    }
}

extension View {
    func cardStyle() -> some View { modifier(CardShadow()) }
}
