import SwiftUI

/// 视频库：深色头部 + 搜索 + 目录面包屑 + 子文件夹下钻 + 排序 + 分页网格
struct LibraryPage: View {
    @EnvironmentObject var store: LibraryStore
    let play: PlayHandler
    /// 长按卡片「修改信息」等管理动作
    let onEdit: (Video) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PullToRefreshView()
                header
                searchBar
                breadcrumb
                subfolderChips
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
            TextField("搜索视频名称或别名", text: Binding(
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

    // MARK: - 目录面包屑（每一层都能点回去）

    @ViewBuilder
    private var breadcrumb: some View {
        if !store.folderPath.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    crumbButton(text: "全部视频", current: false) { store.jumpToFolderDepth(0) }
                    ForEach(Array(store.folderPath.enumerated()), id: \.offset) { idx, name in
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(Theme.secondaryText)
                        crumbButton(text: name, current: idx == store.folderPath.count - 1) {
                            store.jumpToFolderDepth(idx + 1)
                        }
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
            }
        }
    }

    private func crumbButton(text: String, current: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 12, weight: current ? .semibold : .regular))
                .foregroundColor(current ? Theme.text : Theme.brand)
                .lineLimit(1)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.card))
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - 当前层级的子文件夹（点进去就是下一层）

    @ViewBuilder
    private var subfolderChips: some View {
        if !store.folderPath.isEmpty || !store.subfolders.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if !store.folderPath.isEmpty {
                        Button(action: { store.jumpToFolderDepth(store.folderPath.count - 1) }) {
                            HStack(spacing: 5) {
                                Image(systemName: "chevron.left").font(.system(size: 11, weight: .semibold))
                                Text("上一级").font(.system(size: 13))
                            }
                            .foregroundColor(Theme.brand)
                            .padding(.horizontal, 13).padding(.vertical, 7)
                            .background(Capsule().fill(Theme.brand.opacity(0.14)))
                            .overlay(Capsule().stroke(Theme.brand.opacity(0.4), lineWidth: 0.5))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    ForEach(store.subfolders) { f in
                        folderChip(f)
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
            }
        }
    }

    private func folderChip(_ f: VideoGroup) -> some View {
        Button(action: { store.enterFolder(f.name) }) {
            HStack(spacing: 5) {
                Image(systemName: "folder.fill").font(.system(size: 11))
                Text(f.name).font(.system(size: 13, weight: .regular))
                    .lineLimit(1)
                Text("\(f.count)").font(.system(size: 10))
                    .foregroundColor(Theme.secondaryText)
            }
            .foregroundColor(Theme.text)
            .padding(.horizontal, 13).padding(.vertical, 7)
            .background(CapsuleFill(selected: false))
            .overlay(Capsule().stroke(Theme.line, lineWidth: 0.5))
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
            if store.folderPath.isEmpty && store.keyword.isEmpty {
                EmptyStateView(systemImage: "magnifyingglass", title: emptyTitle, message: emptyMessage)
            } else {
                EmptyStateView(
                    systemImage: "magnifyingglass",
                    title: emptyTitle,
                    message: emptyMessage,
                    actionTitle: "清除筛选",
                    action: { store.clearFilter() }
                )
            }
        } else {
            listHeader
            VideoGrid(
                videos: store.pageItems,
                onPlay: { play($0, store.filtered) },
                onEdit: onEdit,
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

    private var emptyTitle: String {
        if !store.folderPath.isEmpty { return "这个文件夹里没有视频" }
        if store.hiddenIds.isEmpty && store.removedIds.isEmpty { return "没有匹配的视频" }
        return "没有可显示的视频"
    }

    private var emptyMessage: String {
        if !store.folderPath.isEmpty { return "该层级及其子文件夹内没有视频，或都已被隐藏 / 移除" }
        if !store.keyword.isEmpty { return "试试换个关键词，或清除目录 / 排序条件" }
        if !store.hiddenIds.isEmpty || !store.removedIds.isEmpty {
            return "有 \(store.hiddenIds.count + store.removedIds.count) 个视频被本地隐藏或移除，可在「设置 → 数据管理」恢复"
        }
        return "服务器里没有视频，请先在服务端添加扫描文件夹"
    }

    private var listHeader: some View {
        SectionHeaderView(
            title: store.currentFolderName ?? (store.keyword.isEmpty ? "全部视频" : "搜索结果"),
            subtitle: "共 \(store.filtered.count) 个 · 已显示 \(store.pageItems.count) 个",
            trailing: AnyView(
                Group {
                    if !store.folderPath.isEmpty || !store.keyword.isEmpty {
                        Button(action: { store.clearFilter() }) {
                            Text("回到全部").font(.caption).foregroundColor(Theme.brand)
                        }
                    }
                }
            )
        )
    }
}
