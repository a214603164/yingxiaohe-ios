import SwiftUI

/// 视频库：深色头部 + 搜索 + 文件夹筛选 + 排序 + 分页网格
struct LibraryPage: View {
    @EnvironmentObject var store: LibraryStore
    let play: PlayHandler

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PullToRefreshView()
                header
                searchBar
                folderChips
                sortChips
                content
            }
            .padding(.bottom, 20)
        }
        .coordinateSpace(name: "pull")
        .background(Theme.bg)
    }

    // MARK: - 头部（自研大标题，替代系统导航栏）

    private var header: some View {
        HStack(alignment: .center) {
            Text("视频库")
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(Theme.text)
            Spacer()
            Button(action: { store.load(force: true) }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.text)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Theme.card2))
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, Theme.pagePadding)
        .padding(.top, 6)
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
            .foregroundColor(Theme.text)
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
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.line, lineWidth: 0.5))
        .padding(.horizontal, Theme.pagePadding)
    }

    // MARK: - 文件夹筛选

    private var folderChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(name: "全部", count: store.allVideos.count, selected: store.selectedGroup == nil) {
                    store.selectedGroup = nil
                }
                ForEach(store.groups) { g in
                    chip(name: g.name, count: g.count, selected: store.selectedGroup == g.name) {
                        store.selectedGroup = g.name
                    }
                }
            }
            .padding(.horizontal, Theme.pagePadding)
        }
    }

    private func chip(name: String, count: Int, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(name).font(.system(size: 13, weight: selected ? .semibold : .regular))
                Text("\(count)").font(.system(size: 10))
                    .foregroundColor(selected ? .white.opacity(0.85) : Theme.secondaryText)
            }
            .foregroundColor(selected ? .white : Theme.text)
            .padding(.horizontal, 13).padding(.vertical, 7)
            .background(CapsuleFill(selected: selected))
            .overlay(Capsule().stroke(selected ? Color.clear : Theme.line, lineWidth: 0.5))
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - 排序

    private var sortChips: some View {
        HStack(spacing: 18) {
            ForEach(SortMode.allCases) { mode in
                Button(action: { store.sortMode = mode }) {
                    VStack(spacing: 4) {
                        Text(mode.title)
                            .font(.system(size: 13, weight: store.sortMode == mode ? .semibold : .regular))
                            .foregroundColor(store.sortMode == mode ? Theme.text : Theme.secondaryText)
                        Rectangle()
                            .fill(store.sortMode == mode ? Theme.brand : Color.clear)
                            .frame(width: 18, height: 2)
                            .cornerRadius(1)
                    }
                }
                .buttonStyle(PlainButtonStyle())
            }
            Spacer()
        }
        .padding(.horizontal, Theme.pagePadding)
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
            listHeader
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
}
