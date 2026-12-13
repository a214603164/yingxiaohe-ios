import UIKit
import AVFoundation

/// 单个视频 cell：持有一个 AVPlayer，滑走时暂停并释放，滑到时播放
final class VideoCell: UICollectionViewCell {
    static let reuseId = "VideoCell"

    private var player: AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private var titleLabel: UILabel!
    private var countLabel: UILabel!
    private var endObserver: NSObjectProtocol?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = .black

        titleLabel = UILabel()
        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.numberOfLines = 2
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(titleLabel)

        countLabel = UILabel()
        countLabel.textColor = UIColor.white.withAlphaComponent(0.75)
        countLabel.font = .systemFont(ofSize: 12)
        countLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(countLabel)

        NSLayoutConstraint.activate([
            countLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            countLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            countLabel.bottomAnchor.constraint(equalTo: titleLabel.topAnchor, constant: -4),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            titleLabel.bottomAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.bottomAnchor, constant: -24)
        ])

        // 点击视频区域：播放 / 暂停切换
        let tap = UITapGestureRecognizer(target: self, action: #selector(togglePlay))
        tap.delegate = self
        contentView.addGestureRecognizer(tap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// 用视频数据配置 cell。index/total 用于显示"第 X / 共 Y 个"
    func configure(with video: Video, index: Int, total: Int) {
        titleLabel.text = video.title
        countLabel.text = "\(index + 1) / \(total)"

        guard let url = URL(string: video.url) else { return }
        let player = AVPlayer(url: url)
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspectFill
        layer.frame = contentView.bounds
        contentView.layer.insertSublayer(layer, at: 0)

        self.player = player
        self.playerLayer = layer

        // 循环播放：播到结尾回到 0 再播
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
    }

    func play() {
        player?.play()
    }

    func pause() {
        player?.pause()
    }

    @objc private func togglePlay() {
        guard let player = player else { return }
        if player.rate > 0 {
            player.pause()
        } else {
            player.play()
        }
    }

    /// cell 被复用/移出屏幕时清理播放器，避免几千个 AVPlayer 同时存在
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
        countLabel.text = nil
    }

    deinit {
        if let observer = endObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}

// 让点击手势不与 UICollectionView 的滑动冲突
extension VideoCell: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }
}
