import SwiftUI

/// SwiftUI 与 UIKit 播放页的桥接
struct VideoFeedView: UIViewControllerRepresentable {
    let videos: [Video]

    func makeUIViewController(context: Context) -> VideoFeedViewController {
        VideoFeedViewController(videos: videos)
    }

    func updateUIViewController(_ uiViewController: VideoFeedViewController, context: Context) {}
}
