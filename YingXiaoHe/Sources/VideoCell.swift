import UIKit
import AVFoundation

/// 单个视频 cell：持有一个 AVPlayer，滑走时暂停并释放，滑到时播放
final class VideoCell: UICollectionViewCell {
    static let reuseId = "VideoCell"

    private var player: AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private var endObserver: NSObjectProtocol?

    /// 点击画面时的回调，交给控制器统一管理播放 / 暂停态与图标
    var onToggle: (() -> Void)?

    private var titleLabel: UILabel!
    private var countLabel: UILabel!
    private var metaLabel: UILabel!
    private var hintLabel: UILabel!
    private let shadeView = UIView()
    private let shadeLayer = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = .black

        // 底部压暗渐变（在播放器图层之上、文字之下）
        shadeView.isUserInteractionEnabled = false
        shadeLayer.colors = [UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.72).cgColor]
        shadeLayer.startPoint = CGPoint(x: 0.5, y: 0)
        shadeLayer.endPoint = CGPoint(x: 0.5, y: 1)
        shadeView.layer.addSublayer(shadeLayer)
        contentView.addSubview(shadeView)

        titleLabel = UILabel()
        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLabel.numberOfLines = 2
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(titleLabel)

        metaLabel = UILabel()
        metaLabel.textColor = UIColor.white.withAlphaComponent(0.78)
        metaLabel.font = .systemFont(ofSize: 12)
        metaLabel.numberOfLines = 1
        metaLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(metaLabel)

        countLabel = UILabel()
        countLabel.textColor = UIColor.white.withAlphaComponent(0.85)
        countLabel.font = .systemFont(ofSize: 12, weight: .medium)
        countLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(countLabel)

        hintLabel = UILabel()
        hintLabel.text = "轻点画面 播放 / 暂停 · 上下滑动切换"
        hintLabel.textColor = UIColor.white.withAlphaComponent(0.85)
        hintLabel.font = .systemFont(ofSize: 11)
        hintLabel.textAlignment = .center
        hintLabel.backgroundColor = UIColor.black.withAlphaComponent(0.30)
        hintLabel.layer.cornerRadius = 12
        hintLabel.clipsToBounds = true
        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(hintLabel)

        NSLayoutConstraint.activate([
            countLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            countLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -90),
            countLabel.bottomAnchor.constraint(equalTo: titleLabel.topAnchor, constant: -10),

            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -90),
            titleLabel.bottomAnchor.constraint(equalTo: metaLabel.topAnchor, constant: -5),

            metaLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            metaLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -90),
            metaLabel.bottomAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.bottomAnchor, constant: -26),

            hintLabel.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            hintLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            hintLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 260),
            hintLabel.heightAnchor.constraint(equalToConstant: 24)
        ])

        let tap = UITapGestureRecognizer(target: self, action: #selector(togglePlay))
        tap.delegate = self
        contentView.addGestureRecognizer(tap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with video: Video, index: Int, total: Int) {
        titleLabel.text = video.title
        let host = ServerConfig.baseURL.replacingOccurrences(of: "http://", with: "")
        countLabel.text = "来自 \(host) · 服务器直连"
        var parts = [video.groupName, video.sizeDisplay]
        if let d = video.dateDisplay { parts.append(d) }
        metaLabel.text = parts.joined(separator: "  ·  ")

        hintLabel.alpha = 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in
            UIView.animate(withDuration: 0.5) { self?.hintLabel.alpha = 0 }
        }

        guard let url = URL(string: video.url) else { return }
        let player = AVPlayer(url: url)
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspectFill
        layer.frame = contentView.bounds
        // 播放器图层放最底，shadeView 与文字在其上
        contentView.layer.insertSublayer(layer, at: 0)

        self.player = player
        self.playerLayer = layer

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { [weak self] _ in
            self?.player?.seek(to: .zero)
            self?.player?.play()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer?.frame = contentView.bounds
        shadeView.frame = CGRect(x: 0, y: contentView.bounds.height * 0.55,
                                 width: contentView.bounds.width,
                                 height: contentView.bounds.height * 0.45)
        shadeLayer.frame = shadeView.bounds
    }

    func play() { player?.play() }
    func pause() { player?.pause() }

    @objc private func togglePlay() {
        onToggle?()
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        player?.pause()
        if let observer = endObserver {
            NotificationCenter.default.removeObserver(observer)
            endObserver = nil
        }
        playerLayer?.removeFromSuperlayer()
        playerLayer = nil
        player = nil
        titleLabel.text = nil
        metaLabel.text = nil
        countLabel.text = nil
        hintLabel.alpha = 0
    }

    deinit {
        if let observer = endObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}

extension VideoCell: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }
}
