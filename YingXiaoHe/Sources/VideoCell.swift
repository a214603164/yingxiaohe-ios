import UIKit
import AVFoundation

/// 单个视频 cell：持有一个 AVPlayer，滑走时暂停并释放，滑到时播放
/// 底部显示标题、备注与细进度条
/// 手势：轻点暂停 / 长按 2× / 画面左右拖动快进快退 / 进度条上拖动直接定位
final class VideoCell: UICollectionViewCell {
    static let reuseId = "VideoCell"

    private var player: AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private var endObserver: NSObjectProtocol?
    private var timeObserver: Any?

    /// 点击画面时的回调，交给控制器统一管理播放 / 暂停态与图标
    var onToggle: (() -> Void)?

    private var titleLabel: UILabel!
    private var noteLabel: UILabel!
    private var hintLabel: UILabel!
    private var speedBadge: UILabel!
    private let shadeView = UIView()
    private let shadeLayer = CAGradientLayer()

    // 进度条
    private let progressTrack = HitAreaView()
    private let progressFill = UIView()
    private let timeLabel = UILabel()
    private let seekBadge = UILabel()

    // 拖动进度
    private var duration: Double = 0
    private var fraction: Double = 0
    private var isScrubbing = false
    private var dragStartSeconds = 0.0
    private var dragOriginX: CGFloat = 0
    private var targetSeconds = 0.0

    private var panVideo: UIPanGestureRecognizer!
    private var panBar: UIPanGestureRecognizer!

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

        // 本地备注（没有内容时不占位）
        noteLabel = UILabel()
        noteLabel.textColor = UIColor.white.withAlphaComponent(0.78)
        noteLabel.font = .systemFont(ofSize: 12)
        noteLabel.numberOfLines = 1
        noteLabel.lineBreakMode = .byTruncatingTail
        noteLabel.isHidden = true
        noteLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(noteLabel)

        hintLabel = UILabel()
        hintLabel.text = "轻点暂停 · 长按 2× · 左右拖快进 · 上下滑切换"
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

        // 时间文字
        timeLabel.font = .systemFont(ofSize: 10, weight: .medium)
        timeLabel.textColor = UIColor.white.withAlphaComponent(0.85)
        timeLabel.isHidden = true
        timeLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(timeLabel)

        // 细进度条
        progressTrack.backgroundColor = UIColor.white.withAlphaComponent(0.22)
        progressTrack.layer.cornerRadius = 2
        progressTrack.clipsToBounds = true
        progressTrack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(progressTrack)

        progressFill.backgroundColor = UIColor(red: 1.0, green: 0.286, blue: 0.024, alpha: 1)
        progressFill.layer.cornerRadius = 2
        progressFill.clipsToBounds = true
        // 填充条用 frame 控制，避免每 0.25 秒重建约束
        progressTrack.addSubview(progressFill)

        // 拖动时的浮层提示
        seekBadge.font = .systemFont(ofSize: 13, weight: .bold)
        seekBadge.textColor = .white
        seekBadge.textAlignment = .center
        seekBadge.backgroundColor = UIColor.black.withAlphaComponent(0.62)
        seekBadge.layer.cornerRadius = 13
        seekBadge.clipsToBounds = true
        seekBadge.isHidden = true
        seekBadge.alpha = 0
        seekBadge.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(seekBadge)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -90),

            noteLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            noteLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -90),
            noteLabel.bottomAnchor.constraint(equalTo: titleLabel.topAnchor, constant: -5),

            progressTrack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            progressTrack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            progressTrack.bottomAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            progressTrack.heightAnchor.constraint(equalToConstant: 4),

            timeLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            timeLabel.bottomAnchor.constraint(equalTo: progressTrack.topAnchor, constant: -5),

            titleLabel.bottomAnchor.constraint(equalTo: timeLabel.topAnchor, constant: -7),

            hintLabel.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            hintLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            hintLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 300),
            hintLabel.heightAnchor.constraint(equalToConstant: 24),

            seekBadge.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            seekBadge.centerYAnchor.constraint(equalTo: contentView.centerYAnchor, constant: 64),
            seekBadge.heightAnchor.constraint(equalToConstant: 28),
            seekBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 96)
        ])

        let tap = UITapGestureRecognizer(target: self, action: #selector(togglePlay))
        tap.delegate = self
        contentView.addGestureRecognizer(tap)

        panVideo = UIPanGestureRecognizer(target: self, action: #selector(handleVideoPan(_:)))
        panVideo.delegate = self
        panVideo.cancelsTouchesInView = false
        contentView.addGestureRecognizer(panVideo)

        panBar = UIPanGestureRecognizer(target: self, action: #selector(handleBarPan(_:)))
        panBar.delegate = self
        progressTrack.addGestureRecognizer(panBar)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with video: Video, index: Int, total: Int, title: String, note: String = "") {
        titleLabel.text = title
        noteLabel.text = note.isEmpty ? nil : note
        noteLabel.isHidden = note.isEmpty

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

        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            self?.tick(time)
        }
    }

    /// 每 0.25 秒回调：补齐时长并刷新进度
    private func tick(_ time: CMTime) {
        if duration <= 0 { resolveDuration() }
        guard duration > 0 else { return }
        let cur = CMTimeGetSeconds(time)
        guard cur.isFinite else { return }
        if isScrubbing { return }
        fraction = max(0, min(1, cur / duration))
        renderProgress(current: cur)
    }

    private func resolveDuration() {
        guard let item = player?.currentItem else { return }
        let a = CMTimeGetSeconds(item.duration)
        if a.isFinite, a > 0 { duration = a; return }
        let b = CMTimeGetSeconds(item.asset.duration)
        if b.isFinite, b > 0 { duration = b }
    }

    private func renderProgress(current: Double) {
        timeLabel.isHidden = false
        timeLabel.text = "\(fmt(current)) / \(fmt(duration))"
        applyFill()
    }

    /// 进度填充条按 frame 走，刷新时不产生约束变更
    private func applyFill() {
        let w = progressTrack.bounds.width * CGFloat(max(0, min(1, fraction)))
        progressFill.frame = CGRect(x: 0, y: 0, width: w, height: progressTrack.bounds.height)
    }

    private func fmt(_ seconds: Double) -> String {
        let total = Int(max(0, seconds).rounded())
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    private func currentSeconds() -> Double {
        guard let p = player else { return 0 }
        let s = CMTimeGetSeconds(p.currentTime())
        return s.isFinite ? max(0, s) : 0
    }

    private func seek(to seconds: Double) {
        guard let p = player, duration > 0 else { return }
        let clamped = max(0, min(seconds, duration))
        p.seek(to: CMTime(seconds: clamped, preferredTimescale: 600),
               toleranceBefore: .zero, toleranceAfter: .zero)
    }

    // MARK: - 画面左右拖动：相对快进 / 快退

    @objc private func handleVideoPan(_ g: UIPanGestureRecognizer) {
        guard duration > 0 else { return }
        switch g.state {
        case .began:
            dragStartSeconds = currentSeconds()
            dragOriginX = g.location(in: contentView).x
            targetSeconds = dragStartSeconds
            isScrubbing = true
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            showSeek(delta: 0, target: targetSeconds)
        case .changed:
            let dx = g.location(in: contentView).x - dragOriginX
            // 满屏宽度 = 全片时长的 20%，长视频也不会拖不动
            let rate = duration * 0.2
            let delta = Double(dx) / Double(max(contentView.bounds.width, 1)) * rate
            targetSeconds = max(0, min(dragStartSeconds + delta, duration))
            fraction = targetSeconds / duration
            renderProgress(current: targetSeconds)
            showSeek(delta: delta, target: targetSeconds)
        case .ended:
            seek(to: targetSeconds)
            endSeek()
        case .cancelled, .failed:
            fraction = duration > 0 ? currentSeconds() / duration : 0
            renderProgress(current: currentSeconds())
            endSeek()
        default:
            break
        }
    }

    private func showSeek(delta: Double, target: Double) {
        let sign = delta >= 0 ? "»" : "«"
        seekBadge.text = " \(sign) \(fmt(abs(delta)))   \(fmt(target)) "
        seekBadge.isHidden = false
        UIView.animate(withDuration: 0.15) { self.seekBadge.alpha = 1 }
    }

    private func endSeek() {
        isScrubbing = false
        UIView.animate(withDuration: 0.25, animations: {
            self.seekBadge.alpha = 0
        }, completion: { _ in
            self.seekBadge.isHidden = true
        })
    }

    // MARK: - 进度条上拖动：直接定位

    @objc private func handleBarPan(_ g: UIPanGestureRecognizer) {
        guard duration > 0 else { return }
        let w = max(progressTrack.bounds.width, 1)
        let x = g.location(in: progressTrack).x
        let frac = max(0, min(1, Double(x) / Double(w)))
        let t = frac * duration
        isScrubbing = true
        fraction = frac
        renderProgress(current: t)
        switch g.state {
        case .began:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            showSeek(delta: 0, target: t)
        case .changed:
            showSeek(delta: 0, target: t)
            seek(to: t)
        default:
            seek(to: t)
            endSeek()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer?.frame = contentView.bounds
        shadeView.frame = CGRect(x: 0, y: contentView.bounds.height * 0.55,
                                 width: contentView.bounds.width,
                                 height: contentView.bounds.height * 0.45)
        shadeLayer.frame = shadeView.bounds
        applyFill()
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
        if let observer = timeObserver {
            player?.removeTimeObserver(observer)
            timeObserver = nil
        }
        playerLayer?.removeFromSuperlayer()
        playerLayer = nil
        player = nil
        titleLabel.text = nil
        noteLabel.text = nil
        noteLabel.isHidden = true
        hintLabel.alpha = 0
        speedBadge.isHidden = true
        speedBadge.alpha = 0
        seekBadge.isHidden = true
        seekBadge.alpha = 0
        duration = 0
        fraction = 0
        isScrubbing = false
        timeLabel.isHidden = true
        timeLabel.text = nil
        renderProgress(current: 0)
    }

    deinit {
        if let observer = endObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = timeObserver {
            player?.removeTimeObserver(observer)
        }
    }
}

extension VideoCell: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        // 长按倍速与竖滑翻页需要能同时识别
        true
    }

    // UIView 自身也有同名方法，这里必须标 override
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === panVideo else { return true }
        // 起点落在进度条上时交给进度条处理
        let loc = panVideo.location(in: contentView)
        if progressTrack.frame.insetBy(dx: -12, dy: -14).contains(loc) { return false }
        // 只有明显横向移动才算快进快退，避免抢掉上下滑翻页
        let t = panVideo.translation(in: contentView)
        return abs(t.x) > abs(t.y)
    }
}

/// 细进度条需要比 4pt 更好点，扩大命中范围但不改变外观
private final class HitAreaView: UIView {
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        return bounds.insetBy(dx: -16, dy: -15).contains(point)
    }
}
