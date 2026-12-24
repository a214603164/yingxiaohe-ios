import Foundation

/// 服务器地址配置：保存到 UserDefaults，默认指向局域网视频服务器
enum ServerConfig {
    static let hostKey = "yxh_host"
    static let portKey = "yxh_port"
    static let defaultHost = "192.168.1.15"
    static let defaultPort = "8080"

    static var host: String {
        get {
            let v = UserDefaults.standard.string(forKey: hostKey) ?? defaultHost
            return v.isEmpty ? defaultHost : v
        }
        set { UserDefaults.standard.set(newValue, forKey: hostKey) }
    }

    static var port: String {
        get {
            let v = UserDefaults.standard.string(forKey: portKey) ?? defaultPort
            return v.isEmpty ? defaultPort : v
        }
        set { UserDefaults.standard.set(newValue, forKey: portKey) }
    }

    /// 拼出形如 http://192.168.1.15:8080 的基址
    static var baseURL: String {
        var h = host.trimmingCharacters(in: .whitespacesAndNewlines)
        h = h.replacingOccurrences(of: "^https?://", with: "", options: .regularExpression)
        h = h.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if h.contains(":") {
            return "http://" + h
        }
        return "http://" + h + ":" + port
    }
}

/// 服务端返回的单条视频元数据（对应 /api/videos 的字段）
struct Video: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let url: String
    let thumb: String?
    let root: String?
    let rel: String?
    let ext: String?
    let size: Int64?
    let sizeText: String?
    let mtime: Double?

    /// 文件名去掉扩展名当作标题
    var title: String {
        (name as NSString).deletingPathExtension
    }

    /// Windows 路径 "E:\2" / "F:\downloads" 取末段做分类名
    var groupName: String {
        guard let r = root, !r.isEmpty else { return "其他" }
        let norm = r.replacingOccurrences(of: "\\", with: "/")
        let last = (norm as NSString).lastPathComponent
        return last.isEmpty ? r : last
    }

    /// 该视频在库中的完整目录层级：顶层是扫描根目录名，后面依次是 rel 里的各级子目录。
    /// 例：root = "E:\电影"，rel = "2024\科幻\dune.mp4" → ["电影", "2024", "科幻"]
    /// rel 缺失或只含文件名时，退化为单层 [groupName]，不会崩。
    var folderComponents: [String] {
        var parts: [String] = [groupName]
        guard let r = rel, !r.isEmpty else { return parts }
        let norm = r.replacingOccurrences(of: "\\", with: "/")
        let dir = (norm as NSString).deletingLastPathComponent
        if dir.isEmpty || dir == "." { return parts }
        for raw in dir.split(separator: "/") {
            let seg = raw.trimmingCharacters(in: .whitespaces)
            if seg.isEmpty || seg == "." { continue }
            // rel 里若把根目录名又带上了一层，去掉避免重复
            if parts.count == 1 && seg == parts[0] { continue }
            parts.append(seg)
        }
        return parts
    }

    /// 目录层级拼成可读路径，用于修改信息页展示
    var pathText: String {
        folderComponents.joined(separator: " / ")
    }

    /// path 是否落在 prefix 目录这一层或其更深层（prefix 为空表示全部）
    static func isUnder(_ path: [String], _ prefix: [String]) -> Bool {
        guard !prefix.isEmpty else { return true }
        guard path.count >= prefix.count else { return false }
        for i in 0..<prefix.count where path[i] != prefix[i] { return false }
        return true
    }

    var extDisplay: String {
        let e = ext ?? (name as NSString).pathExtension
        return e.isEmpty ? "VIDEO" : e.uppercased()
    }

    var sizeDisplay: String {
        sizeText ?? "—"
    }

    var dateDisplay: String? {
        guard let t = mtime, t > 0 else { return nil }
        let d = Date(timeIntervalSince1970: t / 1000.0)
        let f = DateFormatter()
        f.dateFormat = "yy-MM-dd"
        return f.string(from: d)
    }

    /// 稳定的封面配色种子（不依赖进程随机 hash seed）
    var coverSeed: Int {
        var h = 0
        for u in id.utf8 { h = (h &* 31 &+ Int(u)) & 0x7fffffff }
        return h
    }
}

/// /api/videos 的返回结构
struct VideoListResponse: Decodable {
    let ok: Bool
    let count: Int?
    let videos: [Video]
}

/// 网络请求封装
enum VideoAPI {
    static func fetchVideos(completion: @escaping (Result<[Video], Error>) -> Void) {
        guard let url = URL(string: ServerConfig.baseURL + "/api/videos") else {
            completion(.failure(NSError(domain: "映小盒", code: -1, userInfo: [NSLocalizedDescriptionKey: "地址格式不正确"])))
            return
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                completion(.failure(NSError(domain: "映小盒", code: -2, userInfo: [NSLocalizedDescriptionKey: "服务器返回异常"])))
                return
            }
            guard let data = data else {
                completion(.failure(NSError(domain: "映小盒", code: -3, userInfo: [NSLocalizedDescriptionKey: "服务器无返回数据"])))
                return
            }
            do {
                let decoded = try JSONDecoder().decode(VideoListResponse.self, from: data)
                if decoded.ok {
                    completion(.success(decoded.videos))
                } else {
                    completion(.failure(NSError(domain: "映小盒", code: -4, userInfo: [NSLocalizedDescriptionKey: "服务器返回异常"])))
                }
            } catch {
                completion(.failure(error))
            }
        }.resume()
    }
}
