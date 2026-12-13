import SwiftUI

struct MinePage: View {
    @EnvironmentObject var store: LibraryStore

    var body: some View {
        NavigationView {
            Form {
                // 顶部品牌卡片
                Section {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Theme.brandGradient)
                                .frame(width: 56, height: 56)
                            Image(systemName: "play.rectangle.fill")
                                .font(.system(size: 24))
                                .foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("映小盒").font(.headline)
                            Text("本地视频 · 竖屏畅看").font(.caption).foregroundColor(Theme.secondaryText)
                            Text("TrollStore 安装版 v1.0").font(.caption2).foregroundColor(Theme.secondaryText)
                        }
                    }
                    .padding(.vertical, 4)
                }

                // 服务器设置
                Section(header: Text("服务器")) {
                    HStack {
                        Text("地址")
                        TextField("192.168.1.15", text: Binding(
                            get: { store.host },
                            set: { store.host = $0 }
                        ))
                        .multilineTextAlignment(.trailing)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .keyboardType(.URL)
                    }
                    HStack {
                        Text("端口")
                        TextField("8080", text: Binding(
                            get: { store.port },
                            set: { store.port = $0 }
                        ))
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numberPad)
                    }
                    HStack {
                        Text("当前地址")
                            .foregroundColor(Theme.secondaryText)
                        Spacer()
                        Text(ServerConfig.baseURL + "/api/videos")
                            .font(.caption)
                            .foregroundColor(Theme.secondaryText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    HStack(spacing: 8) {
                        statusIcon
                        Text(statusText)
                            .font(.caption)
                            .foregroundColor(Theme.secondaryText)
                        Spacer()
                    }
                    Button(action: {
                        store.saveConfig()
                        store.load(force: true)
                    }) {
                        Label("保存并重新连接", systemImage: "arrow.triangle.2.circlepath")
                    }
                }

                // 视频库
                Section(header: Text("视频库")) {
                    infoRow("视频总数", "\(store.allVideos.count)")
                    infoRow("文件夹", "\(store.groups.count)")
                    infoRow("已收藏", "\(store.favoriteIds.count)")
                    infoRow("观看记录", "\(store.historyIds.count)")
                    if let d = store.lastUpdated {
                        infoRow("最近同步", timeString(d))
                    }
                    Button(action: { store.load(force: true) }) {
                        Label("刷新视频库", systemImage: "arrow.clockwise")
                    }
                }

                // 偏好
                Section(header: Text("偏好")) {
                    Picker("默认排序", selection: Binding(
                        get: { store.sortMode },
                        set: { store.sortMode = $0 }
                    )) {
                        ForEach(SortMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                }

                // 数据管理
                Section(header: Text("数据管理")) {
                    Button(action: { store.clearHistory() }) {
                        Label("清空观看历史", systemImage: "clock")
                    }
                    Button(action: { store.clearFavorites() }) {
                        Label("清空收藏", systemImage: "heart")
                    }
                    .foregroundColor(Theme.danger)
                }

                // 关于
                Section(header: Text("关于"), footer: Text("手机需与视频服务器处于同一 WiFi。若无法连接，请检查服务端程序是否运行、Windows 防火墙是否放行 8080 端口。")) {
                    infoRow("安装方式", "TrollStore（无签名 IPA）")
                    infoRow("支持系统", "iOS 14.0 – 17.0")
                    infoRow("播放方式", "竖屏上下滑动")
                    infoRow("视频数量上限", "无（分页加载）")
                }
            }
            .navigationTitle("我的")
            .navigationBarTitleDisplayMode(.large)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).font(.subheadline).foregroundColor(Theme.secondaryText)
        }
    }

    private var statusIcon: some View {
        Group {
            if store.isLoading {
                ProgressView().scaleEffect(0.7)
            } else if store.errorMessage != nil {
                Image(systemName: "xmark.circle.fill").foregroundColor(Theme.danger)
            } else if store.lastUpdated != nil {
                Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
            } else {
                Image(systemName: "circle").foregroundColor(Theme.secondaryText)
            }
        }
    }

    private var statusText: String {
        if store.isLoading { return "正在连接…" }
        if store.errorMessage != nil { return "连接失败，请检查地址与网络" }
        if store.lastUpdated != nil { return "已连接 · 共 \(store.allVideos.count) 个视频" }
        return "尚未连接"
    }

    private func timeString(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f.string(from: d)
    }
}
