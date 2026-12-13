import UIKit
import AVFoundation

/// 单个视频 cell：持有一个 AVPlayer，滑走时暂停并释放，滑到时播放
/// 底部信息只显示标题
final class VideoCell: UICollectionViewCell {
    static let reuseId = "VideoCell"

    private var player: AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private var endObserver: NSObjectProtocol?

    /// 点击画面时的回调，交给控制器统一管理播放 / 暂停态与图标
    var onToggle: (() -> Void)?

    private var titleLabel: UILabel!
    private var hintLabel: UILabel!
    private var speedBadge: UILabel!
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

        hintLabel = UILabel()
        hintLabel.text = "轻点暂停 · 长按 2× · 上下滑切换"
        hintLabel.textColor = UIColor.white.withAlphaComponent(0.85)
        hintLabel.font = .systemFont(ofSize: 11)
        hintLabel.textAlignment = .center
        hintLabel.backgroundColor = UIColor.black.withAlphaComponent(0.30)
        hintLabel.layer.cornerRadius = 12
        hintLabel.clipsToBounds = true
        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(hintLabel)

        speedBadge = UILabel()
        speedBadge.text = "2×"
        speedBadge.textColor = .white
        speedBadge.font = .systemFont(ofSize: 13, weight: .bold)
        speedBadge.textAlignment = .center
        speedBadge.backgroundColor = UIColor(red: 1.0, green: 0.286, blue: 0.024, alpha: 0.88)
        speedBadge.layer.cornerRadius = 14
        speedBadge.clipsToBounds = true
        speedBadge.isHidden = true
        speedBadge.alpha = 0
        speedBadge.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(speedBadge)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -90),
            titleLabel.bottomAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.bottomAnchor, constant: -26),

            hintLabel.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            hintLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            hintLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 260),
            hintLabel.heightAnchor.constraint(equalToConstant: 24)
        ])

        NSLayoutConstraint.activate([
            speedBadge.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            speedBadge.topAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.topAnchor, constant: 44),
            speedBadge.widthAnchor.constraint(equalToConstant: 46),
            speedBadge.heightAnchor.constraint(equalToConstant: 26)
        ])

        let tap = UITapGestureRecognizer(target: self, action: #selector(togglePlay))
        tap.delegate = self
        contentView.addGestureRecognizer(tap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with video: Video, index: Int, total: Int) {
        titleLabel.text = video.title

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

    /// 长按倍速：仅当正在播放时把 rate 设为 s（1.0 或 2.0），并联动顶部徽标
    func setSpeed(_ s: Float) {
        if let p = player, p.rate > 0 { p.rate = s }
        let boosting = s > 1.0
        speedBadge.isHidden = !boosting
        UIView.animate(withDuration: 0.18) { self.speedBadge.alpha = boosting ? 1 : 0 }
    }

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
        hintLabel.alpha = 0
        speedBadge.isHidden = true
        speedBadge.alpha = 0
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
