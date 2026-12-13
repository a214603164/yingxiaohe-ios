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

/// 全局数据中心：视频库、筛选/排序/分页、收藏、观看历史、连接配置
/// 6271 条视频不会一次性渲染，视图只取 pageItems（默认 60 条），滚动到底再 loadMore
final class LibraryStore: ObservableObject {

    // MARK: - 原始数据
    @Published private(set) var allVideos: [Video] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var lastUpdated: Date?

    // MARK: - 筛选条件
    @Published var keyword: String = "" { didSet { recompute() } }
    @Published var selectedGroup: String? = nil { didSet { recompute() } }
    @Published var sortMode: SortMode = .default { didSet { recompute() } }

    /// 筛选后的完整结果（缓存，避免每次 body 重算 6271 条）
    @Published private(set) var filtered: [Video] = []
    /// 当前已解锁展示的条数（上拉加载更多）
    @Published private(set) var displayCount: Int = 60
    let pageSize = 60

    // MARK: - 本地收藏 / 历史（存 video.id）
    @Published private(set) var favoriteIds: Set<String> = []
    @Published private(set) var historyIds: [String] = []

    // MARK: - 播放器 Tab（首屏竖滑）当前序列与下标
    @Published private(set) var playerVideos: [Video] = []
    @Published private(set) var playerIndex: Int = 0

    private let favKey = "yxh_fav_v1"
    private let histKey = "yxh_hist_v1"
    private let hostKey = "yxh_host"
    private let portKey = "yxh_port"
    private var computeToken = 0

    // MARK: - 连接配置
    @Published var host: String = ServerConfig.host
    @Published var port: String = ServerConfig.port

    init() {
        favoriteIds = Set(UserDefaults.standard.stringArray(forKey: favKey) ?? [])
        historyIds = UserDefaults.standard.stringArray(forKey: histKey) ?? []
    }

    // MARK: - 派生数据

    /// 当前页要渲染的视频（轻量）
    var pageItems: [Video] {
        Array(filtered.prefix(displayCount))
    }

    var hasMore: Bool { displayCount < filtered.count }

    /// 分类分组信息（名称 + 数量），按数量降序；load 后缓存，避免每次 body 遍历 6271 条
    @Published private(set) var groups: [VideoGroup] = []

    /// id → Video 索引（安全构建，重复 id 不崩）
    private var indexMap: [String: Video] = [:]

    var favoriteVideos: [Video] {
        favoriteIds.compactMap { indexMap[$0] }
    }

    var historyVideos: [Video] {
        historyIds.compactMap { indexMap[$0] }
    }

    func isFavorite(_ id: String) -> Bool { favoriteIds.contains(id) }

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
                    // 构建 id 索引
                    var map: [String: Video] = [:]
                    map.reserveCapacity(list.count)
                    for v in list { map[v.id] = v }
                    self.indexMap = map
                    // 统计分组
                    var dict: [String: Int] = [:]
                    for v in list { dict[v.groupName, default: 0] += 1 }
                    self.groups = dict.map { VideoGroup(name: $0.key, count: $0.value) }
                        .sorted { $0.count > $1.count }
                    self.recompute()
                case .failure(let err):
                    self.errorMessage = "连接失败：\(err.localizedDescription)\n请确认手机与服务器在同一 WiFi、服务端正在运行、防火墙放行端口"
                }
            }
        }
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
        selectedGroup = nil
        recompute()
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

    /// 设定播放器的当前序列与起点：播放器 Tab 读取 playerVideos / playerIndex
    /// scope 传入则按该列表（如收藏 / 历史 / 分组），否则用筛选结果，筛选为空则回退全库
    func startPlayback(_ video: Video, scope: [Video]? = nil) {
        let base: [Video]
        if let s = scope, !s.isEmpty {
            base = s
        } else if !filtered.isEmpty {
            base = filtered
        } else {
            base = allVideos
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

    // MARK: - 后台筛选 + 排序

    private func recompute() {
        computeToken += 1
        let token = computeToken
        let source = allVideos
        let kw = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        let grp = selectedGroup
        let mode = sortMode

        DispatchQueue.global(qos: .userInitiated).async {
            var list = source
            if let g = grp {
                list = list.filter { $0.groupName == g }
            }
            if !kw.isEmpty {
                let lower = kw.lowercased()
                list = list.filter { $0.name.lowercased().contains(lower) || $0.title.lowercased().contains(lower) }
            }
            switch mode {
            case .default:
                break
            case .name:
                list.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            case .size:
                list.sort { ($0.size ?? 0) > ($1.size ?? 0) }
            case .newest:
                list.sort { ($0.mtime ?? 0) > ($1.mtime ?? 0) }
            }
            DispatchQueue.main.async {
                guard token == self.computeToken else { return }
                self.filtered = list
                self.displayCount = min(self.pageSize, max(list.count, self.pageSize))
            }
        }
    }
}
