import SwiftUI

/// 底部四个入口 + 中间上传：播放器（首屏）/ 视频库 /（中间 +）/ 列表 / 设置
enum AppTab: Int {
    case player = 0, library = 1, list = 2, settings = 3
}

/// 主容器：自定义深色底栏 + 首屏全屏竖滑播放器，保留局域网视频服务器定位
///
/// 四个 Tab 全部常驻在 ZStack 里，只切透明度与点击响应，不用 if 销毁重建。
/// 这样从视频库点进播放再切回来，视频库的滚动位置和已加载页数都不会丢。
struct ContentView: View {
    @StateObject private var store = LibraryStore()
    @State private var tab: AppTab = .player
    @State private var showUpload = false
    @State private var editingVideo: Video? = nil

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                ZStack {
                    playerLayer
                    layer(tab == .library) { LibraryPage(play: play, onEdit: openEditor) }
                    layer(tab == .list) {
                        ListPage(play: play, onEdit: openEditor, openGroup: openGroup)
                    }
                    layer(tab == .settings) { SettingsPage() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if !store.isFullscreen {
                    BottomBar(tab: tab, onTab: switchTab, onCenter: openUpload)
                }
            }
        }
        .environmentObject(store)
        .overlay(toastLayer)
        .preferredColorScheme(.dark)
        .onAppear { store.load() }
        .sheet(isPresented: $showUpload) {
            UploadFlowView(store: store, onDone: { showUpload = false })
        }
        .sheet(item: $editingVideo) { video in
            VideoInfoEditorView(store: store, video: video)
        }
    }

    /// 播放器层：常驻，切走时由 isActive 通知它暂停并恢复状态栏
    private var playerLayer: some View {
        layer(tab == .player) {
            VideoFeedView(
                store: store,
                videos: store.playbackList,
                startIndex: min(store.playerIndex, max(store.playbackList.count - 1, 0)),
                onIndexChange: { store.setPlayerIndex($0) },
                isActive: tab == .player,
                isFullscreen: store.isFullscreen,
                onToggleFullscreen: { store.isFullscreen.toggle() }
            )
            // 非全屏保持原有内缩（底栏在下方），只有全屏才铺满四边
            .ignoresSafeArea(edges: store.isFullscreen ? Edge.Set.all : Edge.Set())
        }
    }

    /// 只切可见性与点击，不改变视图身份，保住各页自己的状态
    @ViewBuilder
    private func layer<V: View>(_ active: Bool, @ViewBuilder _ content: () -> V) -> some View {
        content()
            .opacity(active ? 1 : 0)
            .allowsHitTesting(active)
            .zIndex(active ? 1 : 0)
    }

    /// 本地管理动作的短提示，明确告诉用户改动只在本机生效
    @ViewBuilder
    private var toastLayer: some View {
        if let text = store.toast {
            VStack {
                Spacer()
                Text(text)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(Color.black.opacity(0.86)))
                    .overlay(Capsule().stroke(Theme.line, lineWidth: 0.5))
                    .padding(.horizontal, 26)
                    .padding(.bottom, store.isFullscreen ? 56 : 92)
            }
            .allowsHitTesting(false)
        }
    }

    private func switchTab(_ t: AppTab) {
        store.isFullscreen = false
        tab = t
    }

    /// 统一播放入口：设定播放器序列与起点，并切到播放器 Tab
    private func play(_ video: Video, _ scope: [Video]) {
        store.startPlayback(video, scope: scope)
        tab = .player
    }

    /// 从「列表 → 文件夹」进入视频库并定位到该顶层目录
    private func openGroup(_ group: String) {
        store.folderPath = [group]
        switchTab(.library)
    }

    private func openEditor(_ video: Video) {
        editingVideo = video
    }

    private func openUpload() {
        showUpload = true
    }
}

// MARK: - 自定义底部 Tab 栏

private struct BottomBar: View {
    let tab: AppTab
    let onTab: (AppTab) -> Void
    let onCenter: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            tabItem(.player, title: "播放器", icon: "play.fill")
            tabItem(.library, title: "视频库", icon: "magnifyingglass")
            centerButton
            tabItem(.list, title: "列表", icon: "list.bullet")
            tabItem(.settings, title: "设置", icon: "gearshape")
        }
        .frame(height: 58)
        .padding(.bottom, 20)
        .background(
            VStack(spacing: 0) {
                Rectangle().fill(Theme.line).frame(height: 0.5)
                Color(red: 0.051, green: 0.051, blue: 0.051)
            }
        )
    }

    private func tabItem(_ t: AppTab, title: String, icon: String) -> some View {
        let active = tab == t
        return Button(action: { onTab(t) }) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: active ? .semibold : .regular))
                Text(title).font(.system(size: 10))
            }
            .foregroundColor(active ? Theme.brand : Color(red: 0.4, green: 0.4, blue: 0.42))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var centerButton: some View {
        Button(action: onCenter) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Theme.brandGradient)
                    .frame(width: 46, height: 34)
                    .shadow(color: Theme.brand.opacity(0.45), radius: 6, x: 0, y: 2)
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
            }
        }
        .buttonStyle(PlainButtonStyle())
        .frame(width: 60)
    }
}
