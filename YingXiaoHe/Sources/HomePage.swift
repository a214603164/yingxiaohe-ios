import SwiftUI

struct HomePage: View {
    @EnvironmentObject var store: LibraryStore
    let play: PlayHandler

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    PullToRefreshView()
                    searchBar
                    sortBar
                    groupBar
                    if !store.historyVideos.isEmpty {
                        continueWatching
                    }
                    listHeader
                    content
                }
                .padding(.bottom, 30)
            }
            .coordinateSpace(name: "pull")
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("映小盒")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { store.load(force: true) }) {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    // MARK: - 搜索

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(Theme.secondaryText)
            TextField("搜索视频名称", text: Binding(
                get: { store.keyword },
                set: { store.keyword = $0 }
            ))
            .textFieldStyle(PlainTextFieldStyle())
            .autocapitalization(.none)
            .disableAutocorrection(true)
            if !store.keyword.isEmpty {
                Button(action: { store.keyword = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(Theme.secondaryText)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, Theme.pagePadding)
        .padding(.top, 4)
    }

    // MARK: - 排序

    private var sortBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SortMode.allCases) { mode in
                    Button(action: { store.sortMode = mode }) {
                        HStack(spacing: 4) {
                            Image(systemName: sortIcon(mode)).font(.system(size: 11))
                            Text(mode.title).font(.system(size: 12, weight: .medium))
                        }
                        .foregroundColor(store.sortMode == mode ? .white : .primary)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(CapsuleFill(selected: store.sortMode == mode))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.horizontal, Theme.pagePadding)
        }
    }

    private func sortIcon(_ m: SortMode) -> String {
        switch m {
        case .default: return "arrow.up.arrow.down"
        case .name: return "textformat.abc"
        case .size: return "externaldrive"
        case .newest: return "clock"
        }
    }

    // MARK: - 分类横滑

    private var groupBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                groupChip(name: "全部", count: store.allVideos.count, selected: store.selectedGroup == nil) {
                    store.selectedGroup = nil
                }
                ForEach(store.groups) { g in
                    groupChip(name: g.name, count: g.count, selected: store.selectedGroup == g.name) {
                        store.selectedGroup = g.name
                    }
                }
            }
            .padding(.horizontal, Theme.pagePadding)
        }
    }

    private func groupChip(name: String, count: Int, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(name).font(.system(size: 12, weight: selected ? .semibold : .regular))
                Text("\(count)").font(.system(size: 10))
                    .foregroundColor(selected ? .white.opacity(0.85) : Theme.secondaryText)
            }
            .foregroundColor(selected ? .white : .primary)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(CapsuleFill(selected: selected))
            .overlay(Capsule().stroke(Theme.separator.opacity(0.5), lineWidth: selected ? 0 : 0.5))
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - 继续观看

    private var continueWatching: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeaderView(
                title: "继续观看",
                subtitle: "最近看过的 \(store.historyVideos.count) 个视频",
                trailing: AnyView(
                    Button(action: { store.clearHistory() }) {
                        Text("清空").font(.caption).foregroundColor(Theme.secondaryText)
                    }
                )
            )
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(store.historyVideos.prefix(12), id: \.id) { v in
                        Button(action: { play(v, store.historyVideos) }) {
                            VStack(alignment: .leading, spacing: 5) {
                                CoverView(video: v)
                                    .frame(width: 118)
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                Text(v.title)
                                    .font(.system(size: 11))
                                    .foregroundColor(.primary)
                                    .lineLimit(1)
                                    .frame(width: 118, alignment: .leading)
                            }
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
            }
        }
    }

    // MARK: - 列表标题

    private var listHeader: some View {
        SectionHeaderView(
            title: store.selectedGroup ?? (store.keyword.isEmpty ? "全部视频" : "搜索结果"),
            subtitle: "共 \(store.filtered.count) 个 · 已显示 \(store.pageItems.count) 个",
            trailing: AnyView(
                Group {
                    if store.selectedGroup != nil || !store.keyword.isEmpty {
                        Button(action: { store.clearFilter() }) {
                            Text("清除筛选").font(.caption).foregroundColor(Theme.brand)
                        }
                    }
                }
            )
        )
    }

    // MARK: - 内容状态

    @ViewBuilder
    private var content: some View {
        if store.isLoading && store.allVideos.isEmpty {
            HStack {
                Spacer()
                ProgressView()
                Text("正在连接服务器…").font(.subheadline).foregroundColor(Theme.secondaryText)
                Spacer()
            }
            .padding(.vertical, 60)
        } else if let msg = store.errorMessage, store.allVideos.isEmpty {
            EmptyStateView(
                systemImage: "wifi.exclamationmark",
                title: "连接失败",
                message: msg,
                actionTitle: "重试连接",
                action: { store.load(force: true) }
            )
        } else if store.pageItems.isEmpty {
            EmptyStateView(
                systemImage: "magnifyingglass",
                title: "没有匹配的视频",
                message: "试试换个关键词，或清除分类 / 排序条件",
                actionTitle: "清除筛选",
                action: { store.clearFilter() }
            )
        } else {
            VideoGrid(
                videos: store.pageItems,
                onPlay: { play($0, store.filtered) },
                onLoadMore: { store.loadMore() }
            )
            if store.hasMore {
                HStack {
                    Spacer()
                    ProgressView()
                    Text("加载更多…").font(.caption).foregroundColor(Theme.secondaryText)
                    Spacer()
                }
                .padding(.vertical, 18)
            } else {
                Text("— 已显示全部 \(store.filtered.count) 个视频 —")
                    .font(.caption)
                    .foregroundColor(Theme.secondaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
            }
        }
    }
}
