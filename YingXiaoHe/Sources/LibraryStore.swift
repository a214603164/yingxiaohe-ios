import Foundation
import SwiftUI

/// 视频排序方式
enum SortMode: Int, CaseIterable, Identifiable {
    case `default` = 0
    case name = 1
    case size = 2
    case newest = 3

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .default: return "默认"
        case .name: return "名称"
        case .size: return "大小"
        case .newest: return "最新"
        }
    }
}

/// 一个视频文件夹分组（正式结构体，方便 SwiftUI ForEach 识别）
struct VideoGroup: Identifiable {
    var id: String { name }
    let name: String
    let count: Int
}

/// 视频在本地的管理动作结果，用于给 UI 一句人话反馈
enum VideoManageResult {
    case hidden
    case removed
    case restored
    case nothing

    var toast: String {
        switch self {
        case .hidden: return "已隐藏（仅本 App 内，服务器文件未动）"
        case .removed: return "已从视频库移除（服务器文件未删除）"
        case .restored: return "已恢复到视频库"
        case .nothing: return "没有变化"
        }
    }
}

/// 全局数据中心：视频库、目录下钻、筛选/排序/分页、收藏、历史、隐藏/移除/别名/备注、连接配置
/// 6271 条视频不会一次性渲染，视图只取 pageItems（默认 60 条），滚动到底再 loadMore
final class LibraryStore: ObservableObject {

    // MARK: - 原始数据
    @Published private(set) var allVideos: [Video] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var lastUpdated: Date?

    // MARK: - 筛选条件
    @Published var keyword: String = "" { didSet { recompute() } }
    /// 当前下钻到的目录层级，空数组 = 全部视频
    @Published var folderPath: [String] = [] { didSet { recompute() } }
    @Published var sortMode: SortMode = .default { didSet { recompute() } }

    /// 筛选后的完整结果（缓存，避免每次 body 重算 6271 条）
    @Published private(set) var filtered: [Video] = []
    /// 当前目录层级的直接子文件夹（含数量），用于逐层下钻
    @Published private(set) var subfolders: [VideoGroup] = []
    /// 顶层扫描根分组（不受下钻影响，供「列表 → 文件夹」使用）
    @Published private(set) var groups: [VideoGroup] = []
    /// 当前已解锁展示的条数（上拉加载更多）
    @Published private(set) var displayCount: Int = 60
    let pageSize = 60

    // MARK: - 本地收藏 / 历史（存 video.id）
    @Published private(set) var favoriteIds: Set<String> = []
    @Published private(set) var historyIds: [String] = []

    // MARK: - 本地视频管理（全部只存手机，不改动服务器文件）
    /// 隐藏：从视频库与播放序列中不显示，可随时恢复
    @Published private(set) var hiddenIds: Set<String> = []
    /// 移除：本地从库里去掉（服务端文件不会被删除），可随时恢复
    @Published private(set) var removedIds: Set<String> = []
    /// 自定义显示名（别名）
    @Published private(set) var aliases: [String: String] = [:]
    /// 备注
    @Published private(set) var notes: [String: String] = [:]

    // MARK: - 播放器 Tab
    @Published private(set) var playerVideos: [Video] = []
    @Published private(set) var playerIndex: Int = 0
    /// 播放页是否处于全屏（隐藏底栏与状态栏）
    @Published var isFullscreen = false

    /// 轻量提示条文案，2.2 秒后自动消失
    @Published var toast: String? = nil
    private var toastToken = 0

    private let favKey = "yxh_fav_v1"
    private let histKey = "yxh_hist_v1"
    private let hiddenKey = "yxh_hidden_v1"
    private let removedKey = "yxh_removed_v1"
    private let aliasKey = "yxh_alias_v1"
    private let noteKey = "yxh_note_v1"
    private let hostKey = "yxh_host"
    private let portKey = "yxh_port"
    private var computeToken = 0

    // MARK: - 连接配置
    @Published var host: String = ServerConfig.host
    @Published var port: String = ServerConfig.port

    init() {
        favoriteIds = Set(UserDefaults.standard.stringArray(forKey: favKey) ?? [])
        historyIds = UserDefaults.standard.stringArray(forKey: histKey) ?? []
        hiddenIds = Set(UserDefaults.standard.stringArray(forKey: hiddenKey) ?? [])
        removedIds = Set(UserDefaults.standard.stringArray(forKey: removedKey) ?? [])
        aliases = (UserDefaults.standard.dictionary(forKey: aliasKey) as? [String: String]) ?? [:]
        notes = (UserDefaults.standard.dictionary(forKey: noteKey) as? [String: String]) ?? [:]
    }

    // MARK: - 派生数据

    /// 被本地排除（隐藏 + 移除）的 id 集合
    private var excludedIds: Set<String> { hiddenIds.union(removedIds) }

    /// 排除隐藏/移除之后真正参与展示的原始集
    var visibleVideos: [Video] {
        let ex = excludedIds
        guard !ex.isEmpty else { return allVideos }
        return allVideos.filter { !ex.contains($0.id) }
    }

    /// 当前页要渲染的视频（轻量）
    var pageItems: [Video] {
        Array(filtered.prefix(displayCount))
    }

    var hasMore: Bool { displayCount < filtered.count }

    /// id → Video 索引（安全构建，重复 id 不崩）
    private var indexMap: [String: Video] = [:]

    var favoriteVideos: [Video] {
        let ex = excludedIds
        return favoriteIds.compactMap { id -> Video? in
            guard !ex.contains(id), let v = indexMap[id] else { return nil }
            return v
        }
    }

    var historyVideos: [Video] {
        let ex = excludedIds
        return historyIds.compactMap { id -> Video? in
            guard !ex.contains(id), let v = indexMap[id] else { return nil }
            return v
        }
    }

    /// 被隐藏 / 移除但服务端仍然存在的视频，按名称排序，供恢复页使用
    func excludedVideos(in set: Set<String>) -> [Video] {
        guard !set.isEmpty else { return [] }
        return allVideos
            .filter { set.contains($0.id) }
            .sorted { displayTitle($0).localizedCaseInsensitiveCompare(displayTitle($1)) == .orderedAscending }
    }

    var hiddenVideos: [Video] { excludedVideos(in: hiddenIds) }
    var removedVideos: [Video] { excludedVideos(in: removedIds) }

    func isFavorite(_ id: String) -> Bool { favoriteIds.contains(id) }
    func isHidden(_ id: String) -> Bool { hiddenIds.contains(id) }
    func isRemoved(_ id: String) -> Bool { removedIds.contains(id) }

    /// 展示标题：优先本地别名，其次文件名去扩展名
    func displayTitle(_ v: Video) -> String {
        if let a = aliases[v.id], !a.isEmpty { return a }
        return v.title
    }

    func alias(of v: Video) -> String { aliases[v.id] ?? "" }
    func note(of v: Video) -> String { notes[v.id] ?? "" }

    /// 当前目录这一层的标题（末段目录名），空层级时返回 nil
    var currentFolderName: String? { folderPath.last }

    // MARK: - 操作

    func load(force: Bool = false) {
        if isLoading { return }
        if !force && !allVideos.isEmpty { return }
        isLoading = true
        errorMessage = nil
        VideoAPI.fetchVideos { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isLoading = false
                switch result {
                case .success(let list):
                    self.allVideos = list
                    self.lastUpdated = Date()
                    self.errorMessage = list.isEmpty ? "服务器里没有视频，请先在服务端添加扫描文件夹" : nil
                    self.rebuildIndex(with: list)
                    self.recompute()
                case .failure(let err):
                    self.errorMessage = "连接失败：\(err.localizedDescription)\n请确认手机与服务器在同一 WiFi、服务端正在运行、防火墙放行端口"
                }
            }
        }
    }

    private func rebuildIndex(with list: [Video]) {
        var map: [String: Video] = [:]
        map.reserveCapacity(list.count)
        for v in list { map[v.id] = v }
        indexMap = map
    }

    func saveConfig() {
        let h = host.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = port.trimmingCharacters(in: .whitespacesAndNewlines)
        ServerConfig.host = h.isEmpty ? ServerConfig.defaultHost : h
        ServerConfig.port = p.isEmpty ? ServerConfig.defaultPort : p
        host = ServerConfig.host
        port = ServerConfig.port
    }

    func clearFilter() {
        keyword = ""
        folderPath = []
        recompute()
    }

    /// 下钻进某个子文件夹
    func enterFolder(_ name: String) {
        folderPath.append(name)
    }

    /// 回到第 keep 层（0 = 全部），用于面包屑与「上一级」
    func jumpToFolderDepth(_ keep: Int) {
        let target = max(0, min(keep, folderPath.count))
        guard target != folderPath.count else { return }
        folderPath = Array(folderPath.prefix(target))
    }

    func loadMore() {
        guard hasMore else { return }
        displayCount = min(displayCount + pageSize, filtered.count)
    }

    func toggleFavorite(_ id: String) {
        if favoriteIds.contains(id) {
            favoriteIds.remove(id)
        } else {
            favoriteIds.insert(id)
        }
        UserDefaults.standard.set(Array(favoriteIds), forKey: favKey)
    }

    func markWatched(_ id: String) {
        historyIds.removeAll { $0 == id }
        historyIds.insert(id, at: 0)
        if historyIds.count > 200 { historyIds = Array(historyIds.prefix(200)) }
        UserDefaults.standard.set(historyIds, forKey: histKey)
    }

    func clearHistory() {
        historyIds = []
        UserDefaults.standard.set([], forKey: histKey)
    }

    func clearFavorites() {
        favoriteIds = []
        UserDefaults.standard.set([], forKey: favKey)
    }

    // MARK: - 隐藏 / 移除 / 修改信息（全部本地生效）

    /// 隐藏卡片动作：本地隐藏 + 一句说明，避免用户误以为删了服务器文件
    func hideVideo(_ v: Video) {
        let r = toggleHidden(v.id)
        showToast(r.toast)
    }

    /// 移除卡片动作：本地从视频库去掉 + 说明
    func removeVideo(_ v: Video) {
        guard !removedIds.contains(v.id) else { return }
        removeVideo(id: v.id)
        showToast(VideoManageResult.removed.toast)
    }

    /// 隐藏或取消隐藏
    @discardableResult
    func toggleHidden(_ id: String) -> VideoManageResult {
        if hiddenIds.contains(id) {
            hiddenIds.remove(id)
            persist(hiddenIds, forKey: hiddenKey)
            sanitizePlayerList()
            recompute()
            return .restored
        }
        hiddenIds.insert(id)
        persist(hiddenIds, forKey: hiddenKey)
        sanitizePlayerList()
        recompute()
        return .hidden
    }

    /// 从视频库移除（仅本地，不删除服务器文件）
    func removeVideo(id: String) {
        guard !removedIds.contains(id) else { return }
        removedIds.insert(id)
        persist(removedIds, forKey: removedKey)
        sanitizePlayerList()
        recompute()
    }

    /// 把已隐藏 / 已移除的视频放回视频库
    func restore(_ id: String) {
        var changed = false
        if hiddenIds.contains(id) {
            hiddenIds.remove(id)
            persist(hiddenIds, forKey: hiddenKey)
            changed = true
        }
        if removedIds.contains(id) {
            removedIds.remove(id)
            persist(removedIds, forKey: removedKey)
            changed = true
        }
        guard changed else { return }
        sanitizePlayerList()
        recompute()
    }

    func clearHidden() {
        guard !hiddenIds.isEmpty else { return }
        hiddenIds = []
        persist(hiddenIds, forKey: hiddenKey)
        sanitizePlayerList()
        recompute()
    }

    func clearRemoved() {
        guard !removedIds.isEmpty else { return }
        removedIds = []
        persist(removedIds, forKey: removedKey)
        sanitizePlayerList()
        recompute()
    }

    /// 设置自定义显示名，传空字符串表示恢复用文件名
    func setAlias(_ id: String, _ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty {
            guard aliases.removeValue(forKey: id) != nil else { return }
        } else {
            guard aliases[id] != t else { return }
            aliases[id] = t
        }
        UserDefaults.standard.set(aliases, forKey: aliasKey)
        recompute()
    }

    func setNote(_ id: String, _ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty {
            guard notes.removeValue(forKey: id) != nil else { return }
        } else {
            guard notes[id] != t else { return }
            notes[id] = t
        }
        UserDefaults.standard.set(notes, forKey: noteKey)
    }

    private func persist(_ set: Set<String>, forKey key: String) {
        UserDefaults.standard.set(Array(set), forKey: key)
    }

    /// 主线程调用：显示一句短提示
    func showToast(_ text: String) {
        toastToken += 1
        let mine = toastToken
        toast = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            guard let self = self, self.toastToken == mine else { return }
            self.toast = nil
        }
    }

    /// 隐藏 / 移除之后，把播放器序列里的对应项剔掉并修正下标
    private func sanitizePlayerList() {
        guard !playerVideos.isEmpty else { return }
        let ex = excludedIds
        guard !ex.isEmpty else { return }
        let kept = playerVideos.filter { !ex.contains($0.id) }
        guard kept.count != playerVideos.count else { return }
        playerVideos = kept
        playerIndex = max(0, min(playerIndex, max(kept.count - 1, 0)))
    }

    /// 设定播放器的当前序列与起点：播放器 Tab 读取 playerVideos / playerIndex
    /// scope 传入则按该列表（如收藏 / 历史 / 当前目录），否则用筛选结果，筛选为空则回退可见全库
    func startPlayback(_ video: Video, scope: [Video]? = nil) {
        let ex = excludedIds
        let base: [Video]
        if let s = scope, !s.isEmpty {
            base = s.filter { !ex.contains($0.id) }
        } else if !filtered.isEmpty {
            base = filtered
        } else {
            base = visibleVideos
        }
        guard !base.isEmpty else { return }
        let idx = base.firstIndex(where: { $0.id == video.id }) ?? 0
        playerVideos = base
        playerIndex = idx
    }

    /// 播放器竖滑切换后回写当前下标
    func setPlayerIndex(_ index: Int) {
        playerIndex = index
    }

    /// 播放器序列被本地管理动作改空时，回退到当前筛选结果
    var playbackList: [Video] {
        playerVideos.isEmpty ? filtered : playerVideos
    }

    // MARK: - 后台筛选 + 排序 + 目录统计

    private func recompute() {
        computeToken += 1
        let token = computeToken
        let source = visibleVideos
        let kw = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        let fp = folderPath
        let mode = sortMode
        let aliasMap = aliases

        DispatchQueue.global(qos: .userInitiated).async {
            var list = source

            // 1. 目录层级下钻：保留当前层及其所有更深层的视频
            if !fp.isEmpty {
                list = list.filter { Video.isUnder($0.folderComponents, fp) }
            }

            // 2. 统计当前层级的直接子文件夹（用于下钻 chips）
            var childDict: [String: Int] = [:]
            for v in list where v.folderComponents.count > fp.count {
                let child = v.folderComponents[fp.count]
                childDict[child, default: 0] += 1
            }
            let children = childDict
                .map { VideoGroup(name: $0.key, count: $0.value) }
                .sorted { $0.count != $1.count ? $0.count > $1.count : $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

            // 3. 顶层根分组（不受下钻影响）
            var gdict: [String: Int] = [:]
            for v in source { gdict[v.groupName, default: 0] += 1 }
            let rootGroups = gdict
                .map { VideoGroup(name: $0.key, count: $0.value) }
                .sorted { $0.count > $1.count }

            // 4. 关键词（含本地别名）
            if !kw.isEmpty {
                let lower = kw.lowercased()
                list = list.filter { v in
                    if v.name.lowercased().contains(lower) { return true }
                    if v.title.lowercased().contains(lower) { return true }
                    if let a = aliasMap[v.id], a.lowercased().contains(lower) { return true }
                    return false
                }
            }

            // 5. 排序（名称排序按本地别名优先，和界面显示一致）
            let displayName: (Video) -> String = { v in
                if let a = aliasMap[v.id], !a.isEmpty { return a }
                return v.title
            }
            switch mode {
            case .default:
                break
            case .name:
                list.sort { displayName($0).localizedCaseInsensitiveCompare(displayName($1)) == .orderedAscending }
            case .size:
                list.sort { ($0.size ?? 0) > ($1.size ?? 0) }
            case .newest:
                list.sort { ($0.mtime ?? 0) > ($1.mtime ?? 0) }
            }

            DispatchQueue.main.async {
                guard token == self.computeToken else { return }
                self.filtered = list
                self.subfolders = children
                self.groups = rootGroups
                self.displayCount = min(self.pageSize, max(list.count, self.pageSize))
            }
        }
    }
}
