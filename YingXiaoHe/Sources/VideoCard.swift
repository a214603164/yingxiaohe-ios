import SwiftUI

/// 页面统一的播放回调：传入「被点的视频」和「它所在的完整列表」，播放器据此定位起点并支持上下滑
typealias PlayHandler = (Video, [Video]) -> Void

// MARK: - 封面

/// 单个视频封面：渐变占位 → 服务端封面 → 客户端截首帧，逐级降级
struct CoverView: View {
    let video: Video
    @State private var image: UIImage?

    init(video: Video) {
        self.video = video
        _image = State(initialValue: ThumbnailLoader.shared.cached(video.id))
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // 1. 稳定渐变底
                Theme.coverGradient(seed: video.coverSeed)
                    .frame(width: geo.size.width, height: geo.size.height)

                // 2. 装饰几何，避免纯色太素
                Circle()
                    .fill(Color.white.opacity(0.10))
                    .frame(width: geo.size.width * 0.8, height: geo.size.width * 0.8)
                    .offset(x: geo.size.width * 0.46, y: -geo.size.height * 0.38)

                // 3. 真实画面 / 占位
                if let img = image {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .transition(.opacity)
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 26, weight: .semibold))
                        Text(video.extDisplay)
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.2)
                    }
                    .foregroundColor(.white.opacity(0.92))
                }

                // 4. 底部压暗
                VStack {
                    Spacer(minLength: 0)
                    LinearGradient(
                        gradient: Gradient(colors: [Color.clear, Color.black.opacity(0.6)]),
                        startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: geo.size.height * 0.42)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .allowsHitTesting(false)

                // 5. 底部信息
                VStack {
                    Spacer(minLength: 0)
                    HStack(alignment: .center, spacing: 4) {
                        Text(video.sizeDisplay)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Image(systemName: "play.fill")
                            .font(.system(size: 9))
                            .foregroundColor(.white.opacity(0.95))
                    }
                    .padding(8)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .allowsHitTesting(false)
            }
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fill)
        .clipped()
        .id(video.id)
        .onAppear { load() }
        .onDisappear { ThumbnailLoader.shared.cancel(video.id) }
    }

    private func load() {
        guard image == nil else { return }
        ThumbnailLoader.shared.load(video: video) { id, img in
            guard id == video.id, let img = img else { return }
            withAnimation(.easeIn(duration: 0.2)) { image = img }
        }
    }
}

// MARK: - 视频卡片

struct VideoCard: View {
    @EnvironmentObject var store: LibraryStore
    let video: Video
    let onPlay: (Video) -> Void
    var onEdit: ((Video) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack(alignment: .topTrailing) {
                CoverView(video: video)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                // 已看标记
                if store.historyIds.contains(video.id) {
                    HStack(spacing: 3) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 9))
                        Text("看过").font(.system(size: 9, weight: .medium))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(Capsule().fill(Color.black.opacity(0.5)))
                    .padding(7)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }

                // 收藏按钮
                Button(action: { store.toggleFavorite(video.id) }) {
                    Image(systemName: store.isFavorite(video.id) ? "heart.fill" : "heart")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(store.isFavorite(video.id) ? Theme.brand : .white)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Color.black.opacity(0.45)))
                }
                .buttonStyle(PlainButtonStyle())
                .padding(7)
            }

            Text(store.displayTitle(video))
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Theme.text)
                .lineLimit(2)
                .frame(height: 34, alignment: .top)

            // 本地备注（有才显示）
            if !store.note(of: video).isEmpty {
                Text(store.note(of: video))
                    .font(.system(size: 10))
                    .foregroundColor(Theme.brand.opacity(0.9))
                    .lineLimit(1)
            }

            HStack(spacing: 4) {
                Image(systemName: "folder.fill").font(.system(size: 9))
                Text(video.pathText).font(.system(size: 10)).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                if let d = video.dateDisplay {
                    Text(d).font(.system(size: 9))
                }
            }
            .foregroundColor(Theme.secondaryText)
        }
        .padding(9)
        .cardStyle()
        .contentShape(Rectangle())
        .onTapGesture { onPlay(video) }
        .contextMenu { manageMenu }
    }

    /// 长按卡片：收藏 / 修改信息 / 隐藏 / 移除。隐藏与移除都只在本 App 生效。
    @ViewBuilder
    private var manageMenu: some View {
        Button(action: { store.toggleFavorite(video.id) }) {
            if store.isFavorite(video.id) {
                Label("取消收藏", systemImage: "heart.slash")
            } else {
                Label("收藏", systemImage: "heart")
            }
        }
        if let edit = onEdit {
            Button(action: { edit(video) }) {
                Label("修改信息", systemImage: "pencil")
            }
        }
        Button(action: { store.hideVideo(video) }) {
            Label("隐藏此视频", systemImage: "eye.slash")
        }
        Button(action: { store.removeVideo(video) }) {
            Label("从视频库移除", systemImage: "trash")
        }
    }
}

// MARK: - 网格（上拉加载更多）

struct VideoGrid: View {
    let videos: [Video]
    let onPlay: (Video) -> Void
    var onEdit: ((Video) -> Void)? = nil
    var onLoadMore: (() -> Void)? = nil

    private var columns: [GridItem] {
        [
            GridItem(.flexible(), spacing: Theme.gridGap),
            GridItem(.flexible(), spacing: Theme.gridGap)
        ]
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: Theme.gridGap) {
            ForEach(videos, id: \.id) { v in
                VideoCard(video: v, onPlay: onPlay, onEdit: onEdit)
                    .onAppear {
                        if v.id == videos.last?.id { onLoadMore?() }
                    }
            }
        }
        .padding(.horizontal, Theme.pagePadding)
    }
}

// MARK: - 通用空状态 / 区块标题

struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle().fill(Theme.brand.opacity(0.14)).frame(width: 76, height: 76)
                Image(systemName: systemImage)
                    .font(.system(size: 32))
                    .foregroundColor(Theme.brand)
            }
            Text(title).font(.headline).foregroundColor(Theme.text)
            Text(message)
                .font(.subheadline)
                .foregroundColor(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            if let t = actionTitle, let a = action {
                Button(action: a) {
                    Text(t)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 22).padding(.vertical, 9)
                        .background(Capsule().fill(Theme.brandGradient))
                }
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 56)
    }
}

/// 小程序式下拉刷新：iOS 14 没有 .refreshable，用 ScrollView 坐标空间自行判定
/// 用法：ScrollView { VStack { PullToRefreshView(); ... } }.coordinateSpace(name: "pull")
struct PullToRefreshView: View {
    @EnvironmentObject var store: LibraryStore
    @State private var armed = false

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 6) {
                if store.isLoading {
                    ProgressView().scaleEffect(0.8)
                    Text("正在刷新…")
                } else {
                    Image(systemName: armed ? "arrow.up" : "arrow.down")
                        .font(.system(size: 11))
                    Text(armed ? "松开立即刷新" : "下拉刷新视频库")
                }
            }
            .font(.caption)
            .foregroundColor(Theme.secondaryText)
            .frame(maxWidth: .infinity, minHeight: 34)
            .onChange(of: geo.frame(in: .named("pull")).minY) { newY in
                if newY > 60 && !armed { armed = true }
                if newY <= 2 && armed {
                    armed = false
                    store.load(force: true)
                }
            }
        }
        .frame(height: 34)
    }
}

/// 胶囊按钮底色：选中用品牌渐变，未选中用卡片色（兼容 iOS 14，不用 AnyShapeStyle）
struct CapsuleFill: View {
    let selected: Bool
    var body: some View {
        Group {
            if selected {
                Capsule().fill(Theme.brandGradient)
            } else {
                Capsule().fill(Theme.card2)
            }
        }
    }
}

struct SectionHeaderView: View {
    let title: String
    var subtitle: String? = nil
    var trailing: AnyView? = nil

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundColor(Theme.text)
                if let s = subtitle {
                    Text(s).font(.caption).foregroundColor(Theme.secondaryText)
                }
            }
            Spacer()
            if let t = trailing { t }
        }
        .padding(.horizontal, Theme.pagePadding)
        .padding(.top, 6)
    }
}
