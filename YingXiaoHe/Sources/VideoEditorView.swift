import SwiftUI

/// 视频管理页统一使用的环境快捷入口，避免在 sheet 里重复传 store
private func manageToast(_ store: LibraryStore, _ text: String) {
    store.showToast(text)
}

// MARK: - 修改视频信息（别名 / 备注 / 隐藏 / 移除）

/// 全部改动只写进本机 UserDefaults，不会向服务器发任何请求，服务器文件不受影响
struct VideoInfoEditorView: View {
    @ObservedObject var store: LibraryStore
    let video: Video
    @Environment(\.presentationMode) private var presentationMode

    @State private var alias: String = ""
    @State private var note: String = ""
    @State private var showRemoveConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    previewCard
                    infoRows
                    editFields
                    actionRows
                    footerNote
                }
                .padding(.bottom, 28)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg2)
        .preferredColorScheme(.dark)
        .onAppear {
            alias = store.alias(of: video)
            note = store.note(of: video)
        }
        .alert(isPresented: $showRemoveConfirm) {
            Alert(
                title: Text("从视频库移除？"),
                message: Text("只会在本机隐藏这个视频，服务器上的文件不会被删除，之后可在「设置 → 已隐藏 / 已移除」里恢复。"),
                primaryButton: .destructive(Text("移除")) {
                    store.removeVideo(video)
                    manageToast(store, VideoManageResult.removed.toast)
                    presentationMode.wrappedValue.dismiss()
                },
                secondaryButton: .cancel(Text("取消"))
            )
        }
    }

    // MARK: 顶部栏

    private var topBar: some View {
        HStack {
            Button(action: { presentationMode.wrappedValue.dismiss() }) {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.text)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Theme.card2))
            }
            .buttonStyle(PlainButtonStyle())
            Spacer()
            Text("修改信息").font(.system(size: 16, weight: .semibold)).foregroundColor(Theme.text)
            Spacer()
            Button(action: save) {
                Text("保存")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.brand)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .overlay(Rectangle().fill(Theme.line).frame(height: 0.5), alignment: .bottom)
    }

    // MARK: 封面与原始文件名

    private var previewCard: some View {
        HStack(spacing: 12) {
            CoverView(video: video)
                .frame(width: 76)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 5) {
                Text(store.displayTitle(video))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(video.name)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .cardStyle()
        .padding(.horizontal, 14)
        .padding(.top, 14)
    }

    private var infoRows: some View {
        VStack(spacing: 0) {
            row("所在目录", video.pathText)
            divider
            row("格式", video.extDisplay)
            divider
            row("大小", video.sizeDisplay)
            if let d = video.dateDisplay {
                divider
                row("修改时间", d)
            }
            divider
            row("服务器地址", video.url, monospace: true)
        }
        .cardStyle()
        .padding(.horizontal, 14)
    }

    // MARK: 可编辑字段

    private var editFields: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("自定义显示名").font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.secondaryText)
            TextField(video.title, text: $alias)
                .textFieldStyle(PlainTextFieldStyle())
                .foregroundColor(Theme.text)
                .autocapitalization(.none)
                .disableAutocorrection(true)
                .padding(.horizontal, 12).padding(.vertical, 11)
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Theme.line, lineWidth: 0.5))

            Text("备注").font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.secondaryText)
                .padding(.top, 6)
            TextField("想记住什么都可以写", text: $note)
                .textFieldStyle(PlainTextFieldStyle())
                .foregroundColor(Theme.text)
                .autocapitalization(.none)
                .disableAutocorrection(true)
                .padding(.horizontal, 12).padding(.vertical, 11)
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Theme.line, lineWidth: 0.5))

            Text("显示名留空则用服务器上的文件名。改名只影响本机显示，不会重命名服务器文件。")
                .font(.system(size: 11))
                .foregroundColor(Theme.secondaryText)
                .lineSpacing(2)
        }
        .padding(14)
        .cardStyle()
        .padding(.horizontal, 14)
    }

    // MARK: 管理动作

    private var actionRows: some View {
        VStack(spacing: 0) {
            actionRow(title: store.isFavorite(video.id) ? "取消收藏" : "加入收藏",
                      icon: store.isFavorite(video.id) ? "heart.slash" : "heart",
                      color: Theme.brand) {
                store.toggleFavorite(video.id)
            }
            divider
            actionRow(title: store.isHidden(video.id) ? "取消隐藏" : "隐藏此视频",
                      icon: "eye.slash",
                      color: Theme.text) {
                manageToast(store, store.toggleHidden(video.id).toast)
            }
            divider
            actionRow(title: "从视频库移除", icon: "trash", color: Theme.danger) {
                showRemoveConfirm = true
            }
        }
        .cardStyle()
        .padding(.horizontal, 14)
    }

    private var footerNote: some View {
        Text("提示：隐藏与移除都只在本机生效，服务器上的视频文件不会被删除，随时可以在「设置 → 已隐藏 / 已移除」里恢复。")
            .font(.system(size: 11))
            .foregroundColor(Theme.secondaryText)
            .lineSpacing(3)
            .padding(.horizontal, 22)
    }

    private func save() {
        store.setAlias(video.id, alias)
        store.setNote(video.id, note)
        manageToast(store, "已保存（仅本机显示）")
        presentationMode.wrappedValue.dismiss()
    }

    // MARK: 小件

    private func row(_ title: String, _ value: String, monospace: Bool = false) -> some View {
        HStack(alignment: .top) {
            Text(title).font(.system(size: 13)).foregroundColor(Theme.secondaryText)
            Spacer(minLength: 10)
            Text(value)
                .font(monospace ? .system(size: 11, design: .monospaced) : .system(size: 13))
                .foregroundColor(Theme.text)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .truncationMode(.middle)
        }
        .padding(.horizontal, 14).frame(minHeight: 44)
    }

    private func actionRow(title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 14)).foregroundColor(color)
                Text(title).font(.system(size: 14)).foregroundColor(color)
                Spacer()
            }
            .padding(.horizontal, 14).frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var divider: some View {
        Rectangle().fill(Theme.line).frame(height: 0.5).padding(.leading, 14)
    }
}

// MARK: - 已隐藏 / 已移除管理页

/// 从设置进入，用来把误隐藏或误移除的视频放回视频库
struct VideoManageView: View {
    @ObservedObject var store: LibraryStore
    let onBack: () -> Void

    @State private var segment = 0
    private let titles = ["已隐藏", "已移除"]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Button(action: onBack) {
                    HStack(spacing: 3) {
                        Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold))
                        Text("设置").font(.system(size: 15))
                    }
                    .foregroundColor(Theme.brand)
                }
                .buttonStyle(PlainButtonStyle())
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)

            Text("已隐藏 / 已移除")
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(Theme.text)
                .padding(.horizontal, 20)
                .padding(.top, 6)

            Text("这些视频只是在本机不显示，服务器文件没有被改动。点「恢复」就会重新出现在视频库。")
                .font(.system(size: 11))
                .foregroundColor(Theme.secondaryText)
                .lineSpacing(2)
                .padding(.horizontal, 20)
                .padding(.top, 6)

            segmented.padding(.horizontal, 14).padding(.top, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    list
                }
                .padding(.bottom, 24)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg2)
    }

    private var currentVideos: [Video] {
        segment == 0 ? store.hiddenVideos : store.removedVideos
    }

    @ViewBuilder
    private var list: some View {
        let vids = currentVideos
        if vids.isEmpty {
            EmptyStateView(
                systemImage: segment == 0 ? "eye.slash" : "trash",
                title: segment == 0 ? "没有已隐藏的视频" : "没有已移除的视频",
                message: "在视频库长按任意卡片即可隐藏或移除"
            )
        } else {
            HStack {
                Text("共 \(vids.count) 个").font(.caption).foregroundColor(Theme.secondaryText)
                Spacer()
                Button(action: restoreAll) {
                    Text(segment == 0 ? "全部恢复" : "全部恢复").font(.caption).foregroundColor(Theme.brand)
                }
            }
            .padding(.horizontal, Theme.pagePadding)

            VStack(spacing: 0) {
                ForEach(vids, id: \.id) { v in
                    HStack(spacing: 12) {
                        CoverView(video: v)
                            .frame(width: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(store.displayTitle(v))
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(Theme.text)
                                .lineLimit(1)
                            Text(v.pathText)
                                .font(.system(size: 11))
                                .foregroundColor(Theme.secondaryText)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer(minLength: 8)
                        Button(action: {
                            store.restore(v.id)
                            store.showToast("已恢复：\(store.displayTitle(v))")
                        }) {
                            Text("恢复")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.brand)
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(Capsule().stroke(Theme.brand.opacity(0.55), lineWidth: 0.8))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 12)

                    if v.id != vids.last?.id {
                        Rectangle().fill(Theme.line).frame(height: 0.5).padding(.leading, 12)
                    }
                }
            }
            .cardStyle()
            .padding(.horizontal, 14)
        }
    }

    private func restoreAll() {
        if segment == 0 {
            store.clearHidden()
            store.showToast("已恢复全部隐藏视频")
        } else {
            store.clearRemoved()
            store.showToast("已恢复全部移除视频")
        }
    }

    private var segmented: some View {
        HStack(spacing: 0) {
            ForEach(0..<titles.count, id: \.self) { idx in
                let count = idx == 0 ? store.hiddenIds.count : store.removedIds.count
                Button(action: { segment = idx }) {
                    HStack(spacing: 4) {
                        Text(titles[idx])
                            .font(.system(size: 13, weight: segment == idx ? .semibold : .regular))
                        Text("\(count)").font(.system(size: 11))
                    }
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
    }
}
