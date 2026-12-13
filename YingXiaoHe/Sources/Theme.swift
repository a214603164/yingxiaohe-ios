import SwiftUI

/// 全局视觉规范：深色 + 快手橙（#ff4906）
enum Theme {
    static let brand = Color(red: 1.0, green: 0.286, blue: 0.024)      // #ff4906
    static let brand2 = Color(red: 1.0, green: 0.42, blue: 0.208)      // #ff6b35
    static let danger = Color(red: 1.0, green: 0.353, blue: 0.302)     // #ff5a4d
    static let success = Color(red: 0.220, green: 0.820, blue: 0.420)  // 连接正常

    static var brandGradient: LinearGradient {
        LinearGradient(
            gradient: Gradient(colors: [brand2, brand]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // 深色背景分层
    static let bg = Color(red: 0.0, green: 0.0, blue: 0.0)             // 播放器 / 主底
    static let bg2 = Color(red: 0.039, green: 0.039, blue: 0.039)      // #0a0a0a 列表 / 设置底
    static let card = Color(red: 0.082, green: 0.082, blue: 0.082)     // #151515 卡片
    static let card2 = Color(red: 0.102, green: 0.102, blue: 0.102)    // #1a1a1a 次级
    static let line = Color(red: 0.141, green: 0.141, blue: 0.141)     // #242424 描边
    static let separator = Color.white.opacity(0.08)
    static let text = Color.white
    static let secondaryText = Color(red: 0.541, green: 0.541, blue: 0.561) // #8a8a8f

    static let cardRadius: CGFloat = 14
    static let gridGap: CGFloat = 10
    static let pagePadding: CGFloat = 14

    /// 8 组封面渐变，按视频 id 稳定取色（深底上偏明亮，保证白字可读）
    private static let palettes: [[Color]] = [
        [Color(red: 0.357, green: 0.141, blue: 0.478), Color(red: 0.114, green: 0.592, blue: 0.424)],
        [Color(red: 0.988, green: 0.361, blue: 0.490), Color(red: 0.416, green: 0.510, blue: 0.984)],
        [Color(red: 0.941, green: 0.576, blue: 0.984), Color(red: 0.961, green: 0.341, blue: 0.424)],
        [Color(red: 0.310, green: 0.675, blue: 0.996), Color(red: 0.000, green: 0.949, blue: 0.996)],
        [Color(red: 0.263, green: 0.914, blue: 0.482), Color(red: 0.220, green: 0.976, blue: 0.843)],
        [Color(red: 0.980, green: 0.439, blue: 0.604), Color(red: 0.996, green: 0.882, blue: 0.251)],
        [Color(red: 0.188, green: 0.812, blue: 0.816), Color(red: 0.200, green: 0.031, blue: 0.404)],
        [Color(red: 1.000, green: 0.318, blue: 0.184), Color(red: 0.867, green: 0.141, blue: 0.463)]
    ]

    static func coverGradient(seed: Int) -> LinearGradient {
        let p = palettes[abs(seed) % palettes.count]
        return LinearGradient(gradient: Gradient(colors: p), startPoint: .top, endPoint: .bottom)
    }
}

/// 卡片通用样式：深色底 + 细描边（取代浅色阴影）
struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .stroke(Theme.line, lineWidth: 0.5)
            )
    }
}

extension View {
    func cardStyle() -> some View { modifier(CardStyle()) }
}
