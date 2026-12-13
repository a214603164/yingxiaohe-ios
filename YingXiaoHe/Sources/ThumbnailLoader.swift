import UIKit
import AVFoundation

/// 封面加载：渐变占位由 View 负责，这里只负责「服务端 thumb → 客户端截视频首帧」的异步取图。
/// 服务端当前 /thumb/ 返回 404，因此连续失败若干次后不再请求，直接尝试本地截帧。
final class ThumbnailLoader {
    static let shared = ThumbnailLoader()

    private let cache = NSCache<NSString, UIImage>()
    private let lock = NSLock()
    private var tasks: [String: URLSessionDataTask] = [:]
    private var generators: [String: AVAssetImageGenerator] = [:]
    private var failedIds: Set<String> = []
    private var activeFrames = 0
    private var thumbFailures = 0
    private var serverThumbDisabled = false

    private let maxConcurrentFrames = 4

    private init() {
        cache.countLimit = 240
        cache.totalCostLimit = 24 * 1024 * 1024
    }

    func cached(_ id: String) -> UIImage? {
        cache.object(forKey: id as NSString)
    }

    // MARK: - 对外

    func load(video: Video, completion: @escaping (String, UIImage?) -> Void) {
        let id = video.id
        if let img = cached(id) {
            DispatchQueue.main.async { completion(id, img) }
            return
        }

        lock.lock()
        let disabled = serverThumbDisabled
        let alreadyFailed = failedIds.contains(id)
        let hasGenerator = generators[id] != nil
        lock.unlock()

        if alreadyFailed || hasGenerator {
            DispatchQueue.main.async { completion(id, nil) }
            return
        }

        if disabled || video.thumb == nil {
            generateFrame(video: video, completion: completion)
            return
        }

        guard let url = URL(string: video.thumb!) else {
            generateFrame(video: video, completion: completion)
            return
        }

        let task = URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let self = self else { return }
            // 被取消（cell 已滑走）就直接放弃，不再继续截帧
            if (error as? NSError)?.code == NSURLErrorCancelled { return }
            var image: UIImage?
            if let http = response as? HTTPURLResponse, http.statusCode == 200,
               let data = data, let img = UIImage(data: data) {
                image = img
            }
            self.lock.lock(); self.tasks.removeValue(forKey: id); self.lock.unlock()

            if let img = image {
                self.store(img, for: id)
                DispatchQueue.main.async { completion(id, img) }
            } else {
                self.noteThumbFailure()
                self.generateFrame(video: video, completion: completion)
            }
        }
        lock.lock(); tasks[id] = task; lock.unlock()
        task.resume()
    }

    func cancel(_ id: String) {
        lock.lock()
        let task = tasks.removeValue(forKey: id)
        let gen = generators.removeValue(forKey: id)
        // 取消中的截帧不会走 finishFrame，这里同步释放并发额度，避免计数泄漏
        if gen != nil { activeFrames = max(0, activeFrames - 1) }
        lock.unlock()
        task?.cancel()
        gen?.cancelAllCGImageGeneration()
    }

    // MARK: - 内部

    private func store(_ image: UIImage, for id: String) {
        cache.setObject(image, forKey: id as NSString)
    }

    private func noteThumbFailure() {
        lock.lock()
        thumbFailures += 1
        if thumbFailures >= 6 { serverThumbDisabled = true }
        lock.unlock()
    }

    private func generateFrame(video: Video, completion: @escaping (String, UIImage?) -> Void) {
        let id = video.id

        lock.lock()
        if failedIds.contains(id) || generators[id] != nil || activeFrames >= maxConcurrentFrames {
            lock.unlock()
            DispatchQueue.main.async { completion(id, nil) }
            return
        }
        activeFrames += 1
        lock.unlock()

        guard let url = URL(string: video.url) else {
            finishFrame(id: id, image: nil, completion: completion)
            return
        }

        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 320, height: 320)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 3, preferredTimescale: 60)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 3, preferredTimescale: 60)

        lock.lock(); generators[id] = generator; lock.unlock()

        let time = NSValue(time: CMTime(seconds: 1, preferredTimescale: 60))
        // 闭包强引用 generator，确保回调前不被释放
        generator.generateCGImagesAsynchronously(forTimes: [time]) { [weak self] _, cgImage, _, result, _ in
            guard let self = self else { return }
            var image: UIImage?
            if result == .succeeded, let cg = cgImage {
                image = UIImage(cgImage: cg)
            }
            if let img = image { self.store(img, for: id) }
            self.finishFrame(id: id, image: image, completion: completion)
        }
    }

    private func finishFrame(id: String, image: UIImage?, completion: @escaping (String, UIImage?) -> Void) {
        lock.lock()
        // 若该 generator 已被 cancel 移除，说明额度已释放，不重复减
        let existed = generators.removeValue(forKey: id) != nil
        if existed { activeFrames = max(0, activeFrames - 1) }
        if image == nil { failedIds.insert(id) }
        lock.unlock()
        DispatchQueue.main.async { completion(id, image) }
    }
}
