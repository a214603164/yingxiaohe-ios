import SwiftUI

/// 设置：深色分组卡片（服务器 / 视频库 / 偏好 / 数据管理 / 关于）
struct SettingsPage: View {
    @EnvironmentObject var store: LibraryStore
    let openLibrary: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("设置")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(Theme.text)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)

                brandCard
                serverCard
                libraryCard
                preferenceCard
                dataCard
                aboutCard
            }
            .padding(.bottom, 24)
        }
        .background(Theme.bg2)
    }

    // MARK: - 通用件

    private func groupHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(Theme.secondaryText)
            .padding(.leading, 22)
    }

    private func separator(inset: CGFloat = 16) -> some View {
        Rectangle().fill(Theme.line).frame(height: 0.5).padding(.leading, inset)
    }

    private func infoRow(_ title: String, _ value: String, color: Color = Theme.secondaryText) -> some View {
        HStack {
            Text(title).font(.system(size: 14)).foregroundColor(Theme.text)
            Spacer()
            Text(value).font(.system(size: 13)).foregroundColor(color)
                .lineLimit(1).truncationMode(.middle)
        }
        .padding(.horizontal, 16).frame(minHeight: 48)
    }

    private func actionRow(title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 14)).foregroundColor(color)
                Text(title).font(.system(size: 14)).foregroundColor(color)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.secondaryText)
            }
            .padding(.horizontal, 16).frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - 品牌

    private var brandCard: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.brandGradient)
                    .frame(width: 54, height: 54)
                Image(systemName: "play.fill")
                    .font(.system(size: 22))
                    .foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("映小盒").font(.system(size: 17, weight: .semibold)).foregroundColor(Theme.text)
                Text("服务器视频库 · 竖屏畅看").font(.system(size: 12)).foregroundColor(Theme.secondaryText)
                Text("TrollStore 安装版 v1.0").font(.system(size: 11)).foregroundColor(Theme.secondaryText)
            }
            Spacer()
        }
        .padding(16)
        .cardStyle()
        .padding(.horizontal, 14)
    }

    // MARK: - 服务器

    private var serverCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            groupHeader("服务器")
            VStack(spacing: 0) {
                HStack {
                    Text("地址").font(.system(size: 14)).foregroundColor(Theme.text)
                    Spacer()
                    TextField("192.168.1.15", text: Binding(
                        get: { store.host }, set: { store.host = $0 }
                    ))
                    .multilineTextAlignment(.trailing)
                    .foregroundColor(Theme.secondaryText)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .keyboardType(.URL)
                }
                .padding(.horizontal, 16).frame(minHeight: 48)
                separator()

                HStack {
                    Text("端口").font(.system(size: 14)).foregroundColor(Theme.text)
                    Spacer()
                    TextField("8080", text: Binding(
                        get: { store.port }, set: { store.port = $0 }
                    ))
                    .multilineTextAlignment(.trailing)
                    .foregroundColor(Theme.secondaryText)
                    .keyboardType(.numberPad)
                }
                .padding(.horizontal, 16).frame(minHeight: 48)
                separator()

                infoRow("当前地址", ServerConfig.baseURL + "/api/videos")
                separator()

                HStack(spacing: 8) {
                    statusIcon
                    Text(statusText).font(.system(size: 12.5)).foregroundColor(Theme.secondaryText)
                    Spacer()
                }
                .padding(.horizontal, 16).frame(minHeight: 46)
                separator()

                actionRow(title: "保存并重新连接", icon: "arrow.triangle.2.circlepath", color: Theme.brand) {
                    store.saveConfig()
                    store.load(force: true)
                }
            }
            .cardStyle()
            .padding(.horizontal, 14)
        }
    }

    // MARK: - 视频库

    private var libraryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            groupHeader("视频库")
            VStack(spacing: 0) {
                infoRow("视频总数", "\(store.allVideos.count)")
                separator(); infoRow("文件夹", "\(store.groups.count)")
                separator(); infoRow("已收藏", "\(store.favoriteIds.count)")
                separator(); infoRow("观看记录", "\(store.historyIds.count)")
                if let d = store.lastUpdated {
                    separator(); infoRow("最近同步", timeString(d))
                }
                separator()
                actionRow(title: "刷新视频库", icon: "arrow.clockwise", color: Theme.brand) {
                    store.load(force: true)
                    openLibrary()
                }
            }
            .cardStyle()
            .padding(.horizontal, 14)
        }
    }

    // MARK: - 偏好

    private var preferenceCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            groupHeader("偏好")
            VStack(spacing: 0) {
                HStack {
                    Text("默认排序").font(.system(size: 14)).foregroundColor(Theme.text)
                    Spacer()
                    Menu {
                        ForEach(SortMode.allCases) { mode in
                            Button(action: { store.sortMode = mode }) {
                                Text(mode.title)
                                if store.sortMode == mode {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(store.sortMode.title).foregroundColor(Theme.brand)
                            Image(systemName: "chevron.right").font(.system(size: 11)).foregroundColor(Theme.secondaryText)
                        }
                    }
                }
                .padding(.horizontal, 16).frame(minHeight: 48)
                separator()
                HStack {
                    Text("播放方式").font(.system(size: 14)).foregroundColor(Theme.text)
                    Spacer()
                    Text("竖屏上下滑动").font(.system(size: 13)).foregroundColor(Theme.secondaryText)
                }
                .padding(.horizontal, 16).frame(minHeight: 48)
            }
            .cardStyle()
            .padding(.horizontal, 14)
        }
    }

    // MARK: - 数据管理

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            groupHeader("数据管理")
            VStack(spacing: 0) {
                actionRow(title: "清空观看历史", icon: "clock", color: Theme.text) {
                    store.clearHistory()
                }
                separator()
                actionRow(title: "清空收藏", icon: "heart", color: Theme.danger) {
                    store.clearFavorites()
                }
            }
            .cardStyle()
            .padding(.horizontal, 14)
        }
    }

    // MARK: - 关于

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            groupHeader("关于")
            VStack(spacing: 0) {
                infoRow("安装方式", "TrollStore（无签名 IPA）")
                separator(); infoRow("支持系统", "iOS 14.0 – 17.0")
                separator(); infoRow("连接方式", "局域网服务器直连")
                separator(); infoRow("视频数量上限", "无（分页加载）")
            }
            .cardStyle()
            .padding(.horizontal, 14)

            Text("手机需与视频服务器处于同一 WiFi。若无法连接，请检查服务端程序是否运行、Windows 防火墙是否放行 8080 端口。")
                .font(.system(size: 11))
                .foregroundColor(Theme.secondaryText)
                .lineSpacing(3)
                .padding(.horizontal, 22)
        }
    }

    // MARK: - 状态

    @ViewBuilder
    private var statusIcon: some View {
        if store.isLoading {
            ProgressView().scaleEffect(0.7)
        } else if store.errorMessage != nil {
            Image(systemName: "xmark.circle.fill").foregroundColor(Theme.danger)
        } else if store.lastUpdated != nil {
            Image(systemName: "checkmark.circle.fill").foregroundColor(Theme.success)
        } else {
            Image(systemName: "circle").foregroundColor(Theme.secondaryText)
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
