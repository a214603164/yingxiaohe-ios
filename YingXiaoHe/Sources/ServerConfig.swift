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
    /// 用户在输入框里可能填 "192.168.1.15"、"http://192.168.1.15" 或 "192.168.1.15:8080"，这里都兼容
    static var baseURL: String {
        var h = host.trimmingCharacters(in: .whitespacesAndNewlines)
        h = h.replacingOccurrences(of: "^https?://", with: "", options: .regularExpression)
        h = h.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if h.contains(":") {
            // 用户把 host:port 整段填进来了，直接用，不再拼端口
            return "http://" + h
        }
        return "http://" + h + ":" + port
    }
}

/// 服务端返回的单条视频元数据（对应 /api/videos 的字段）
struct Video: Decodable, Identifiable {
    let id: String
    let name: String
    let url: String
    let thumb: String?
    let root: String?

    /// 文件名去掉扩展名当作标题
    var title: String {
        (name as NSString).deletingPathExtension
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
        request.timeoutInterval = 10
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
