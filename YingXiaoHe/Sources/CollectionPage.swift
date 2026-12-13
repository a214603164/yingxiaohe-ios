import SwiftUI

struct CollectionPage: View {
    @EnvironmentObject var store: LibraryStore
    let play: PlayHandler

    @State private var segment = 0

    private var current: [Video] {
        segment == 0 ? store.favoriteVideos : store.historyVideos
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Picker("", selection: $segment) {
                        Text("我的收藏").tag(0)
                        Text("观看历史").tag(1)
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.top, 4)

                    SectionHeaderView(
                        title: segment == 0 ? "我的收藏" : "观看历史",
                        subtitle: "共 \(current.count) 个视频",
                        trailing: AnyView(
                            Group {
                                if !current.isEmpty {
                                    Button(action: clear) {
                                        Text("清空").font(.caption).foregroundColor(Theme.danger)
                                    }
                                }
                            }
                        )
                    )

                    if current.isEmpty {
                        EmptyStateView(
                            systemImage: segment == 0 ? "heart" : "clock",
                            title: segment == 0 ? "还没有收藏" : "还没有观看记录",
                            message: segment == 0
                                ? "在视频卡片右上角点心形即可收藏，播放页也可以随时收藏"
                                : "打开任意视频播放后会自动记录到这里，最多保留最近 200 个"
                        )
                    } else {
                        VideoGrid(videos: current, onPlay: { play($0, current) })
                    }
                }
                .padding(.bottom, 30)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("收藏")
            .navigationBarTitleDisplayMode(.large)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func clear() {
        if segment == 0 {
            store.clearFavorites()
        } else {
            store.clearHistory()
        }
    }
}
