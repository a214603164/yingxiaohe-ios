import SwiftUI

/// 列表：收藏 / 观看历史 / 文件夹 三段切换
struct ListPage: View {
    @EnvironmentObject var store: LibraryStore
    let play: PlayHandler
    let onEdit: (Video) -> Void
    /// 点文件夹：下钻到该顶层目录并切到视频库
    let openGroup: (String) -> Void

    @State private var segment = 0
    private let titles = ["收藏", "观看历史", "文件夹"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                segmented
                content
            }
            .padding(.bottom, 20)
        }
        .background(Theme.bg2)
    }

    // MARK: - 头部

    private var header: some View {
        HStack(alignment: .center) {
            Text("列表")
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(Theme.text)
            Spacer()
        }
        .padding(.horizontal, Theme.pagePadding)
        .padding(.top, 6)
    }

    // MARK: - 自研分段控件

    private var segmented: some View {
        HStack(spacing: 0) {
            ForEach(0..<titles.count, id: \.self) { idx in
                Button(action: { segment = idx }) {
                    Text(titles[idx])
                        .font(.system(size: 13, weight: segment == idx ? .semibold : .regular))
                        .foregroundColor(segment == idx ? Theme.brand : Theme.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(segment == idx ? Theme.brand.opacity(0.14) : Color.clear)
                        )
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.card))
        .padding(.horizontal, Theme.pagePadding)
    }

    // MARK: - 内容

    @ViewBuilder
    private var content: some View {
        switch segment {
        case 0: sectionFavorites
        case 1: sectionHistory
        default: sectionFolders
        }
    }

    private var sectionFavorites: some View {
        let vids = store.favoriteVideos
        return Group {
            if vids.isEmpty {
                EmptyStateView(
                    systemImage: "heart",
                    title: "还没有收藏",
                    message: "在视频卡片右上角或播放页点心形即可收藏"
                )
            } else {
                SectionHeaderView(
                    title: "我的收藏",
                    subtitle: "共 \(vids.count) 个视频",
                    trailing: AnyView(
                        Button(action: { store.clearFavorites() }) {
                            Text("清空").font(.caption).foregroundColor(Theme.danger)
                        }
                    )
                )
                VideoGrid(videos: vids, onPlay: { play($0, vids) }, onEdit: onEdit)
            }
        }
    }

    private var sectionHistory: some View {
        let vids = store.historyVideos
        return Group {
            if vids.isEmpty {
                EmptyStateView(
                    systemImage: "clock",
                    title: "还没有观看记录",
                    message: "播放任意视频后会自动记录，最多保留最近 200 个"
                )
            } else {
                SectionHeaderView(
                    title: "观看历史",
                    subtitle: "共 \(vids.count) 个视频",
                    trailing: AnyView(
                        Button(action: { store.clearHistory() }) {
                            Text("清空").font(.caption).foregroundColor(Theme.danger)
                        }
                    )
                )
                VStack(spacing: 0) {
                    ForEach(vids, id: \.id) { v in
                        HStack(spacing: 12) {
                            CoverView(video: v)
                                .frame(width: 84)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            VStack(alignment: .leading, spacing: 5) {
                                Text(store.displayTitle(v))
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(Theme.text)
                                    .lineLimit(1)
                                HStack(spacing: 4) {
                                    Image(systemName: "folder.fill").font(.system(size: 9))
                                    Text(v.groupName).font(.system(size: 11))
                                    Spacer(minLength: 0)
                                    Text(v.sizeDisplay).font(.system(size: 11))
                                }
                                .foregroundColor(Theme.secondaryText)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                        .onTapGesture { play(v, vids) }
                        .padding(.horizontal, Theme.pagePadding)

                    if v.id != vids.last?.id {
                        Rectangle().fill(Theme.line).frame(height: 0.5).padding(.leading, Theme.pagePadding)
                    }
                    }
                }
                .cardStyle()
                .padding(.horizontal, Theme.pagePadding)
            }
        }
    }

    private var sectionFolders: some View {
        let names: [String] = ["全部视频"] + store.groups.map { $0.name }
        let counts: [Int] = [store.allVideos.count] + store.groups.map { $0.count }
        return Group {
            SectionHeaderView(title: "视频文件夹", subtitle: "点分组在视频库中筛选")
            VStack(spacing: 0) {
                ForEach(0..<names.count, id: \.self) { idx in
                    let name = names[idx]
                    let count = counts[idx]
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Theme.coverGradient(seed: seed(of: name)))
                                .frame(width: 40, height: 40)
                            Image(systemName: name == "全部视频" ? "square.grid.2x2.fill" : "folder.fill")
                                .font(.system(size: 17))
                                .foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(name)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(Theme.text)
                            Text("服务器文件夹")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.secondaryText)
                        }
                        Spacer()
                        Text("\(count)").font(.system(size: 13)).foregroundColor(Theme.secondaryText)
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.secondaryText)
                    }
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if name == "全部视频" {
                            store.clearFilter()
                        } else {
                            openGroup(name)
                        }
                    }
                    .padding(.horizontal, Theme.pagePadding)

                    if idx != names.count - 1 {
                        Rectangle().fill(Theme.line).frame(height: 0.5).padding(.leading, Theme.pagePadding + 52)
                    }
                }
            }
            .cardStyle()
            .padding(.horizontal, Theme.pagePadding)
        }
    }

    private func seed(of name: String) -> Int {
        var h = 0
        for u in name.utf8 { h = (h &* 31 &+ Int(u)) & 0x7fffffff }
        return h
    }
}
