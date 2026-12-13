import SwiftUI

struct CategoryPage: View {
    @EnvironmentObject var store: LibraryStore
    let play: PlayHandler

    private var columns: [GridItem] {
        [
            GridItem(.flexible(), spacing: Theme.gridGap),
            GridItem(.flexible(), spacing: Theme.gridGap)
        ]
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    PullToRefreshView()
                    summary
                    Text("视频文件夹")
                        .font(.headline)
                        .padding(.horizontal, Theme.pagePadding)

                    LazyVGrid(columns: columns, spacing: Theme.gridGap) {
                        // 全部
                        NavigationLink(destination: GroupDetailView(name: "全部视频", play: play)) {
                            GroupCard(name: "全部视频", count: store.allVideos.count, seed: 0, isAll: true)
                        }
                        .buttonStyle(PlainButtonStyle())

                        ForEach(store.groups) { g in
                            NavigationLink(destination: GroupDetailView(name: g.name, play: play)) {
                                GroupCard(name: g.name,
                                          count: g.count,
                                          seed: seed(of: g.name),
                                          isAll: false)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(.horizontal, Theme.pagePadding)
                }
                .padding(.bottom, 30)
            }
            .coordinateSpace(name: "pull")
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("分类")
            .navigationBarTitleDisplayMode(.large)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    /// 由分类名派生稳定配色种子
    private func seed(of name: String) -> Int {
        var h = 0
        for u in name.utf8 { h = (h &* 31 &+ Int(u)) & 0x7fffffff }
        return h
    }

    private var summary: some View {
        HStack(spacing: 0) {
            stat(value: "\(store.allVideos.count)", label: "视频总数")
            Divider().frame(height: 34)
            stat(value: "\(store.groups.count)", label: "文件夹")
            Divider().frame(height: 34)
            stat(value: "\(store.favoriteIds.count)", label: "已收藏")
        }
        .padding(.vertical, 14)
        .cardStyle()
        .padding(.horizontal, Theme.pagePadding)
        .padding(.top, 4)
    }

    private func stat(value: String, label: String) -> some View {
        VStack(spacing: 3) {
            Text(value).font(.system(size: 18, weight: .bold)).foregroundColor(Theme.brand)
            Text(label).font(.caption).foregroundColor(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 分组卡片

private struct GroupCard: View {
    let name: String
    let count: Int
    let seed: Int
    let isAll: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Theme.coverGradient(seed: seed)
                Circle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 90, height: 90)
                    .offset(x: 62, y: -32)
                VStack(alignment: .leading, spacing: 4) {
                    Image(systemName: isAll ? "square.grid.2x2.fill" : "folder.fill")
                        .font(.system(size: 26))
                        .foregroundColor(.white.opacity(0.95))
                    Text("\(count) 个视频")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.92))
                }
                .padding(12)
            }
            .frame(height: 96)
            .clipped()

            Text(name)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.primary)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
        }
        .cardStyle()
    }
}

// MARK: - 分类详情

struct GroupDetailView: View {
    @EnvironmentObject var store: LibraryStore
    let name: String
    let play: PlayHandler

    @State private var list: [Video] = []
    @State private var limit = 60

    private var shown: [Video] { Array(list.prefix(limit)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeaderView(title: name, subtitle: "共 \(list.count) 个视频 · 已显示 \(shown.count) 个")
                if list.isEmpty {
                    EmptyStateView(
                        systemImage: "folder",
                        title: "暂无视频",
                        message: "请先在首页下拉刷新连接服务器",
                        actionTitle: "重新加载",
                        action: { store.load(force: true); buildList() }
                    )
                } else {
                    VideoGrid(
                        videos: shown,
                        onPlay: { play($0, list) },
                        onLoadMore: { limit = min(limit + 60, list.count) }
                    )
                    Text(limit < list.count ? "上拉加载更多…" : "— 已全部显示 —")
                        .font(.caption)
                        .foregroundColor(Theme.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                }
            }
            .padding(.bottom, 30)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { buildList() }
    }

    private func buildList() {
        if name == "全部视频" {
            list = store.allVideos
        } else {
            list = store.allVideos.filter { $0.groupName == name }
        }
        limit = min(60, max(list.count, 60))
    }
}
