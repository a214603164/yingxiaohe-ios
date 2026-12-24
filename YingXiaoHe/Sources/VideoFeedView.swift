import SwiftUI

/// SwiftUI 与 UIKit 竖滑播放器的桥接：作为「播放器」Tab 常驻嵌入
struct VideoFeedView: UIViewControllerRepresentable {
    let store: LibraryStore
    let videos: [Video]
    let startIndex: Int
    /// 竖滑切换后回写当前下标
    let onIndexChange: (Int) -> Void
    /// 当前 Tab 是否为播放器（切走要暂停并恢复状态栏）
    let isActive: Bool
    /// 全屏（隐藏底栏与状态栏）
    let isFullscreen: Bool
    let onToggleFullscreen: () -> Void

    func makeUIViewController(context: Context) -> VideoFeedViewController {
        VideoFeedViewController(
            store: store,
            videos: videos,
            startIndex: startIndex,
            isFullscreen: isFullscreen,
            onIndexChange: onIndexChange,
            onToggleFullscreen: onToggleFullscreen
        )
    }

    func updateUIViewController(_ controller: VideoFeedViewController, context: Context) {
        controller.setActive(isActive)
        controller.apply(videos: videos, startIndex: startIndex)
        controller.applyFullscreen(isFullscreen)
    }
}
