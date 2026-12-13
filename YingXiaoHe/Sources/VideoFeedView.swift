import SwiftUI

/// SwiftUI 与 UIKit 播放页的桥接：把数据中心、播放列表、起始下标传进播放控制器
struct VideoFeedView: UIViewControllerRepresentable {
    let store: LibraryStore
    let videos: [Video]
    let startIndex: Int
    /// 由 SwiftUI 传入：关闭时把 fullScreenCover 的 item 置空，避免状态残留
    let onClose: () -> Void

    func makeUIViewController(context: Context) -> VideoFeedViewController {
        VideoFeedViewController(store: store, videos: videos, startIndex: startIndex, onClose: onClose)
    }

    func updateUIViewController(_ uiViewController: VideoFeedViewController, context: Context) {}
}
