import SwiftUI

/// SwiftUI 与 UIKit 竖滑播放器的桥接：作为「播放器」Tab 常驻嵌入
struct VideoFeedView: UIViewControllerRepresentable {
    let store: LibraryStore
    let videos: [Video]
    let startIndex: Int
    /// 返回视频库（切 Tab）
    let onOpenLibrary: () -> Void
    /// 竖滑切换后回写当前下标
    let onIndexChange: (Int) -> Void

    func makeUIViewController(context: Context) -> VideoFeedViewController {
        VideoFeedViewController(
            store: store,
            videos: videos,
            startIndex: startIndex,
            onOpenLibrary: onOpenLibrary,
            onIndexChange: onIndexChange
        )
    }

    func updateUIViewController(_ controller: VideoFeedViewController, context: Context) {
        controller.apply(videos: videos, startIndex: startIndex)
    }
}
