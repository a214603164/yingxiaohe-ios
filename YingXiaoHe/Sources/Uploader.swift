import SwiftUI
import UIKit
import PhotosUI
import UniformTypeIdentifiers

/// 上传：底部「+」触发，从相册选一个视频，分块拼 multipart 后流式 POST 到服务器的 /api/upload
struct UploadFlowView: UIViewControllerRepresentable {
    @ObservedObject var store: LibraryStore
    var onDone: () -> Void

    func makeUIViewController(context: Context) -> UploadViewController {
        UploadViewController(store: store, onDone: onDone)
    }
    func updateUIViewController(_ uiViewController: UploadViewController, context: Context) {}
}

final class UploadViewController: UIViewController, PHPickerViewControllerDelegate, URLSessionTaskDelegate {

    private let store: LibraryStore
    private let onDone: () -> Void

    private let statusLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var session: URLSession?
    private var presentedPicker = false

    init(store: LibraryStore, onDone: @escaping () -> Void) {
        self.store = store
        self.onDone = onDone
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.04, green: 0.04, blue: 0.04, alpha: 1)
        spinner.color = .white
        spinner.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.textColor = .white
        statusLabel.font = .systemFont(ofSize: 14)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(spinner)
        view.addSubview(statusLabel)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -18),
            statusLabel.topAnchor.constraint(equalTo: spinner.bottomAnchor, constant: 12),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 28),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28)
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !presentedPicker else { return }
        presentedPicker = true
        presentPicker()
    }

    private func presentPicker() {
        var config = PHPickerConfiguration()
        config.selectionLimit = 1
        config.filter = .videos
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }

    // MARK: - 选择结果

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider else {
            finish(message: "已取消"); return
        }
        let type = UTType.movie.identifier
        guard provider.hasItemConformingToTypeIdentifier(type) else {
            finish(message: "所选内容不是可上传的视频"); return
        }
        show(message: "正在准备文件…")
        provider.loadFileRepresentation(forTypeIdentifier: type) { [weak self] url, error in
            guard let self = self else { return }
            if let error = error { self.finish(message: "读取失败：\(error.localizedDescription)"); return }
            guard let src = url else { self.finish(message: "读取失败：无文件"); return }
            // 临时文件在回调返回后会消失，先复制到 App 沙盒
            let dest = FileManager.default.temporaryDirectory
                .appendingPathComponent("yxh_up_\(UUID().uuidString)_\(src.lastPathComponent)")
            do {
                try FileManager.default.copyItem(at: src, to: dest)
            } catch {
                self.finish(message: "复制失败：\(error.localizedDescription)"); return
            }
            self.upload(fileURL: dest, name: src.lastPathComponent)
        }
    }

    // MARK: - 上传

    private func upload(fileURL: URL, name: String) {
        show(message: "正在打包上传…")
        let boundary = "YXH-\(UUID().uuidString)"
        guard let body = try? Self.makeMultipart(videoURL: fileURL, folder: "upload", boundary: boundary) else {
            cleanup(fileURL); finish(message: "打包失败"); return
        }
        guard let url = URL(string: ServerConfig.baseURL + "/api/upload") else {
            cleanup(body); cleanup(fileURL); finish(message: "服务器地址无效"); return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 600

        let cfg = URLSessionConfiguration.default
        session = URLSession(configuration: cfg, delegate: self, delegateQueue: .main)
        let task = session?.uploadTask(with: req, fromFile: body)
        task?.resume()
        show(message: "上传中 0%")
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64, totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
        guard totalBytesExpectedToSend > 0 else { return }
        let pct = Int(Double(totalBytesSent) / Double(totalBytesExpectedToSend) * 100)
        statusLabel.text = "上传中 \(pct)%"
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let err = error {
            finish(message: "上传失败：\(err.localizedDescription)")
        } else if let http = task.response as? HTTPURLResponse, (200...299).contains(http.statusCode) {
            store.load(force: true)
            finish(message: "上传成功，已刷新视频库")
        } else {
            let code = (task.response as? HTTPURLResponse)?.statusCode ?? -1
            finish(message: "服务器返回 \(code)，请确认服务端已支持 /api/upload")
        }
    }

    private func show(message: String) { spinner.startAnimating(); statusLabel.text = message }
    private func finish(message: String) {
        spinner.stopAnimating()
        statusLabel.text = message
        session?.finishTasksAndInvalidate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            self?.dismiss(animated: true) { self?.onDone() }
        }
    }
    private func cleanup(_ url: URL) { try? FileManager.default.removeItem(at: url) }

    // 流式拼 multipart（避免整段视频读入内存）
    static func makeMultipart(videoURL: URL, folder: String, boundary: String) throws -> URL {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("yxh_body_\(UUID().uuidString).multipart")
        FileManager.default.createFile(atPath: tmp.path, contents: nil, attributes: nil)
        let out = try FileHandle(forWritingTo: tmp)
        defer { out.closeFile() }
        func write(_ s: String) { out.write(Data(s.utf8)) }

        write("--\(boundary)\r\n")
        write("Content-Disposition: form-data; name=\"folder\"\r\n\r\n\(folder)\r\n")
        write("--\(boundary)\r\n")
        write("Content-Disposition: form-data; name=\"file\"; filename=\"\(videoURL.lastPathComponent)\"\r\n")
        write("Content-Type: \(mime(for: videoURL))\r\n\r\n")

        let vin = try FileHandle(forReadingFrom: videoURL)
        defer { vin.closeFile() }
        while true {
            let chunk = vin.readData(ofLength: 1_048_576)
            if chunk.isEmpty { break }
            out.write(chunk)
        }
        write("\r\n--\(boundary)--\r\n")
        return tmp
    }

    private static func mime(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "mov": return "video/quicktime"
        case "m4v": return "video/x-m4v"
        case "mkv": return "video/x-matroska"
        case "avi": return "video/x-msvideo"
        default: return "video/mp4"
        }
    }
}
