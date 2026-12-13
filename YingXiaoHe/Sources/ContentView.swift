import SwiftUI

/// 一次播放请求：视频列表 + 起始下标
struct PlayRequest: Identifiable {
    let id = UUID()
    let videos: [Video]
    let index: Int
}

/// 主容器：底部 TabBar（首页 / 分类 / 收藏 / 我的）+ 全局全屏播放页
struct ContentView: View {
    @StateObject private var store = LibraryStore()
    @State private var tab: TabItem = .home
    @State private var playRequest: PlayRequest?

    enum TabItem: Int {
        case home = 0, category = 1, collection = 2, mine = 3
    }

    var body: some View {
        TabView(selection: $tab) {
            HomePage(play: play)
                .tabItem { Label("首页", systemImage: "house.fill") }
                .tag(TabItem.home)

            CategoryPage(play: play)
                .tabItem { Label("分类", systemImage: "square.grid.2x2.fill") }
                .tag(TabItem.category)

            CollectionPage(play: play)
                .tabItem { Label("收藏", systemImage: "heart.fill") }
                .tag(TabItem.collection)

            MinePage()
                .tabItem { Label("我的", systemImage: "person.crop.circle.fill") }
                .tag(TabItem.mine)
        }
        .accentColor(Theme.brand)
        .environmentObject(store)
        .onAppear { store.load() }
        .fullScreenCover(item: $playRequest) { req in
            VideoFeedView(
                store: store,
                videos: req.videos,
                startIndex: req.index,
                onClose: { playRequest = nil }
            )
            .ignoresSafeArea()
        }
    }

    /// 统一播放入口：在给定列表里定位起点，然后全屏进入竖屏滑动播放
    private func play(_ video: Video, in list: [Video]) {
        let idx = list.firstIndex(where: { $0.id == video.id }) ?? 0
        playRequest = PlayRequest(videos: list, index: idx)
    }
}
