import SwiftUI

/// 底部五个入口：播放器（首屏）/ 视频库 /（中间刷新）/ 列表 / 设置
enum AppTab: Int {
    case player = 0, library = 1, list = 2, settings = 3
}

/// 主容器：自定义深色底栏 + 首屏全屏竖滑播放器，保留局域网视频服务器定位
struct ContentView: View {
    @StateObject private var store = LibraryStore()
    @State private var tab: AppTab = .player
    @State private var showUpload = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                BottomBar(tab: tab, onTab: switchTab, onCenter: openUpload)
            }
        }
        .environmentObject(store)
        .preferredColorScheme(.dark)
        .onAppear { store.load() }
        .sheet(isPresented: $showUpload) {
            UploadFlowView(store: store, onDone: { showUpload = false })
        }
    }

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .player:
            VideoFeedView(
                store: store,
                videos: store.playerVideos.isEmpty ? store.filtered : store.playerVideos,
                startIndex: min(store.playerIndex, max((store.playerVideos.isEmpty ? store.filtered.count : store.playerVideos.count) - 1, 0)),
                onIndexChange: { store.setPlayerIndex($0) }
            )
        case .library:
            LibraryPage(play: play)
        case .list:
            ListPage(play: play, openGroup: { group in
                store.selectedGroup = group
                switchTab(.library)
            })
        case .settings:
            SettingsPage()
        }
    }

    private func switchTab(_ t: AppTab) { tab = t }

    /// 统一播放入口：设定播放器序列与起点，并切到播放器 Tab
    private func play(_ video: Video, _ scope: [Video]) {
        store.startPlayback(video, scope: scope)
        tab = .player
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
