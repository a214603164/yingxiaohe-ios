import SwiftUI

/// 设置：二级菜单。一级列出各项，进入后显示该分组的具体设置。
struct SettingsPage: View {
    @EnvironmentObject var store: LibraryStore

    private enum Section: Int { case server, library, preference, data, about }

    @State private var section: Section? = nil
    @State private var showManage = false

    var body: some View {
        if showManage {
            VideoManageView(store: store, onBack: { showManage = false })
        } else if let s = section {
            detail(s)
        } else {
            menu
        }
    }

    // MARK: - 一级菜单

    private var menu: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("设置")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(Theme.text)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)

                brandCard

                VStack(spacing: 0) {
                    menuRow(icon: "server.rack", color: Theme.brand, title: "服务器",
                           trailing: AnyView(Text(shortStatus).font(.system(size: 13)).foregroundColor(Theme.secondaryText)),
                           action: { section = .server })
                    separator(inset: 52)
                    menuRow(icon: "play.rectangle", color: Theme.brand, title: "视频库",
                           trailing: AnyView(Text("\(store.allVideos.count) 个").font(.system(size: 13)).foregroundColor(Theme.secondaryText)),
                           action: { section = .library })
                    separator(inset: 52)
                    menuRow(icon: "slider.horizontal.3", color: Theme.brand, title: "偏好",
                           trailing: AnyView(Text(store.sortMode.title).font(.system(size: 13)).foregroundColor(Theme.secondaryText)),
                           action: { section = .preference })
                    separator(inset: 52)
                    menuRow(icon: "trash", color: Theme.text, title: "数据管理",
                           trailing: AnyView(EmptyView()),
                           action: { section = .data })
                    separator(inset: 52)
                    menuRow(icon: "eye.slash", color: Theme.text, title: "已隐藏 / 已移除",
                           trailing: AnyView(Text("\(store.hiddenIds.count + store.removedIds.count) 个").font(.system(size: 13)).foregroundColor(Theme.secondaryText)),
                           action: { showManage = true })
                    separator(inset: 52)
                    menuRow(icon: "info.circle", color: Theme.text, title: "关于",
                           trailing: AnyView(Text("v1.0").font(.system(size: 13)).foregroundColor(Theme.secondaryText)),
                           action: { section = .about })
                }
                .cardStyle()
                .padding(.horizontal, 14)
            }
            .padding(.bottom, 24)
        }
        .background(Theme.bg2)
    }

    private func menuRow(icon: String, color: Color, title: String, trailing: AnyView, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Theme.brand.opacity(0.16))
                        .frame(width: 30, height: 30)
                    Image(systemName: icon).font(.system(size: 14, weight: .semibold)).foregroundColor(color)
                }
                Text(title).font(.system(size: 15)).foregroundColor(Theme.text)
                Spacer()
                trailing
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.secondaryText)
            }
            .padding(.horizontal, 16).frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - 二级详情

    private func detail(_ s: Section) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: { section = nil }) {
                    HStack(spacing: 3) {
                        Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold))
                        Text("设置").font(.system(size: 15))
                    }
                    .foregroundColor(Theme.brand)
                }
                .buttonStyle(PlainButtonStyle())
                .padding(.horizontal, 16)
                .padding(.top, 12)

                Text(title(of: s))
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(Theme.text)
                    .padding(.horizontal, 20)

                sectionContent(s)
            }
            .padding(.bottom, 24)
        }
        .background(Theme.bg2)
    }

    private func title(of s: Section) -> String {
        switch s {
        case .server: return "服务器"
        case .library: return "视频库"
        case .preference: return "偏好"
        case .data: return "数据管理"
        case .about: return "关于"
        }
    }

    @ViewBuilder
    private func sectionContent(_ s: Section) -> some View {
        switch s {
        case .server: serverRows
        case .library: libraryRows
        case .preference: preferenceRows
        case .data: dataRows
        case .about: aboutRows
        }
    }

    // MARK: - 通用件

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

    private func wrap(_ rows: AnyView) -> some View {
        rows
            .cardStyle()
            .padding(.horizontal, 14)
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

    // MARK: - 服务器（二级）

    private var serverRows: some View {
        wrap(AnyView(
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
        ))
    }

    // MARK: - 视频库（二级）

    private var libraryRows: some View {
        wrap(AnyView(
            VStack(spacing: 0) {
                infoRow("视频总数", "\(store.allVideos.count)")
                separator(); infoRow("可显示", "\(store.visibleVideos.count)")
                separator(); infoRow("文件夹", "\(store.groups.count)")
                separator(); infoRow("已收藏", "\(store.favoriteIds.count)")
                separator(); infoRow("本地隐藏", "\(store.hiddenIds.count)")
                separator(); infoRow("本地移除", "\(store.removedIds.count)")
                separator(); infoRow("观看记录", "\(store.historyIds.count)")
                if let d = store.lastUpdated {
                    separator(); infoRow("最近同步", timeString(d))
                }
                separator()
                actionRow(title: "刷新视频库", icon: "arrow.clockwise", color: Theme.brand) {
                    store.load(force: true)
                }
            }
        ))
    }

    // MARK: - 偏好（二级）

    private var preferenceRows: some View {
        wrap(AnyView(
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
                    Text("竖屏上下滑动 · 长按 2×").font(.system(size: 13)).foregroundColor(Theme.secondaryText)
                }
                .padding(.horizontal, 16).frame(minHeight: 48)
            }
        ))
    }

    // MARK: - 数据管理（二级）

    private var dataRows: some View {
        wrap(AnyView(
            VStack(spacing: 0) {
                actionRow(title: "管理已隐藏 / 已移除（\(store.hiddenIds.count + store.removedIds.count)）",
                          icon: "eye.slash", color: Theme.brand) {
                    showManage = true
                }
                separator()
                actionRow(title: "清空观看历史", icon: "clock", color: Theme.text) {
                    store.clearHistory()
                }
                separator()
                actionRow(title: "清空收藏", icon: "heart", color: Theme.danger) {
                    store.clearFavorites()
                }
            }
        ))
    }

    // MARK: - 关于（二级）

    private var aboutRows: some View {
        VStack(alignment: .leading, spacing: 8) {
            wrap(AnyView(
                VStack(spacing: 0) {
                    infoRow("安装方式", "TrollStore（无签名 IPA）")
                    separator(); infoRow("支持系统", "iOS 14.0 – 17.0")
                    separator(); infoRow("连接方式", "局域网服务器直连")
                    separator(); infoRow("视频数量上限", "无（分页加载）")
                }
            ))
            Text("手机需与视频服务器处于同一 WiFi。若无法连接，请检查服务端程序是否运行、Windows 防火墙是否放行 8080 端口。")
                .font(.system(size: 11))
                .foregroundColor(Theme.secondaryText)
                .lineSpacing(3)
                .padding(.horizontal, 22)
        }
    }

    // MARK: - 状态

    private var shortStatus: String {
        if store.isLoading { return "连接中" }
        if store.errorMessage != nil { return "未连接" }
        if store.lastUpdated != nil { return "已连接" }
        return "未连接"
    }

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
