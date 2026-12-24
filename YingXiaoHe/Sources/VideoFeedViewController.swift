import UIKit

/// 竖屏上下滑动视频流：UICollectionView 垂直分页 + cell 复用，常驻「播放器」Tab
/// 只创建屏幕附近几个 cell，6271 条也不会撑爆内存
/// 右侧操作：暂停/播放、收藏、全屏（隐藏底栏与状态栏）
final class VideoFeedViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout {

    private let store: LibraryStore
    private var videos: [Video]
    private var startIndex: Int
    private let onIndexChange: (Int) -> Void
    private let onToggleFullscreen: () -> Void

    private var collectionView: UICollectionView!
    private var currentIndex = 0
    private var didApplyStart = false
    private var userPaused = false
    private var boosting = false
    private var isActive = true
    private var isFullscreen = false

    private let playButton = UIButton(type: .custom)
    private let favButton = UIButton(type: .custom)
    private let fullButton = UIButton(type: .custom)
    private let fullLabel = UILabel()

    init(store: LibraryStore, videos: [Video], startIndex: Int,
         isFullscreen: Bool, onIndexChange: @escaping (Int) -> Void,
         onToggleFullscreen: @escaping () -> Void) {
        self.store = store
        self.videos = videos
        self.startIndex = startIndex
        self.isFullscreen = isFullscreen
        self.onIndexChange = onIndexChange
        self.onToggleFullscreen = onToggleFullscreen
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .vertical
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        layout.sectionInset = .zero
        layout.itemSize = view.bounds.size

        collectionView = UICollectionView(frame: view.bounds, collectionViewLayout: layout)
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        collectionView.register(VideoCell.self, forCellWithReuseIdentifier: VideoCell.reuseId)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.isPagingEnabled = true
        collectionView.showsVerticalScrollIndicator = false
        collectionView.backgroundColor = .black
        collectionView.contentInsetAdjustmentBehavior = .never
        view.addSubview(collectionView)

        buildOverlay()

        let lp = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        lp.minimumPressDuration = 0.35
        lp.allowableMovement = 40
        lp.cancelsTouchesInView = false
        collectionView.addGestureRecognizer(lp)
    }

    // MARK: - 由 SwiftUI 同步播放序列与起点

    func apply(videos newVideos: [Video], startIndex newStart: Int) {
        let changed = newVideos.count != videos.count
            || newVideos.first?.id != videos.first?.id
            || newVideos.last?.id != videos.last?.id
        videos = newVideos
        startIndex = newStart
        guard !newVideos.isEmpty else {
            collectionView.reloadData()
            didApplyStart = false
            return
        }
        if changed {
            collectionView.reloadData()
            didApplyStart = false
            applyStart(animated: false)
        } else if newStart != currentIndex {
            userPaused = false
            scrollToIndex(newStart, animated: true)
        }
    }

    /// Tab 切走 / 切回时由外部调用：切走暂停并恢复状态栏，切回继续当前视频
    func setActive(_ active: Bool) {
        guard isActive != active else { return }
        isActive = active
        if active {
            playCurrent()
            updateUI()
        } else {
            endBoost()
            collectionView?.visibleCells.forEach { ($0 as? VideoCell)?.pause() }
        }
        // 状态栏只在「全屏 且 当前 Tab 就是播放器」时隐藏
        setStatus(hidden: isFullscreen && active)
    }

    /// 全屏开关：隐藏底栏由 SwiftUI 侧负责，这里负责状态栏与画面归位
    func applyFullscreen(_ fullscreen: Bool, animate: Bool = true) {
        let changed = isFullscreen != fullscreen
        isFullscreen = fullscreen
        updateFullscreenUI()
        if changed || !didApplyStart {
            setStatus(hidden: fullscreen && isActive)
        }
        guard changed, animate else { return }
        // 底栏收起会让画面变高，等布局真正完成后再吸附回当前这一屏
        pendingSnap = true
    }

    private var pendingSnap = false

    private func snapToCurrent() {
        guard !videos.isEmpty else { return }
        collectionView.layoutIfNeeded()
        collectionView.scrollToItem(at: IndexPath(item: currentIndex, section: 0),
                                    at: .centeredVertically, animated: false)
    }

    /// 本工程 Info.plist 里 UIViewControllerBasedStatusBarAppearance = NO，
    /// 状态栏样式由 Info.plist 统一控制，因此这里用 UIApplication 的全局开关来隐藏。
    /// （UIWindowScene.statusBarManager 并没有 setStatusBarHidden，只有 setStatusBarStyle）
    private func setStatus(hidden: Bool) {
        UIApplication.shared.setStatusBarHidden(hidden, with: .fade)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let layout = collectionView?.collectionViewLayout as? UICollectionViewFlowLayout,
           layout.itemSize != view.bounds.size {
            layout.itemSize = view.bounds.size
            layout.invalidateLayout()
        }
        if !didApplyStart, !videos.isEmpty, view.bounds.height > 0 {
            applyStart(animated: false)
        }
        if pendingSnap, view.bounds.height > 0 {
            pendingSnap = false
            snapToCurrent()
        }
    }

    private func applyStart(animated: Bool) {
        guard !videos.isEmpty else { return }
        didApplyStart = true
        let idx = clamp(startIndex)
        currentIndex = idx
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.collectionView.scrollToItem(at: IndexPath(item: idx, section: 0), at: .centeredVertically, animated: animated)
            self.collectionView.layoutIfNeeded()
            self.playCurrent()
            self.updateUI()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard isActive else { return }
        playCurrent()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        setStatus(hidden: isFullscreen && isActive)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        endBoost()
        collectionView?.visibleCells.forEach { ($0 as? VideoCell)?.pause() }
        setStatus(hidden: false)
    }

    // MARK: - 悬浮控件

    private func buildOverlay() {
        let stack = UIStackView(arrangedSubviews: [
            makeAction(button: playButton, icon: "pause.fill", title: "暂停", selector: #selector(playTapped)),
            makeAction(button: favButton, icon: "heart", title: "收藏", selector: #selector(favTapped)),
            makeAction(button: fullButton, icon: "arrow.up.left.and.arrow.down.right", title: "全屏", selector: #selector(fullscreenTapped), labelHolder: fullLabel)
        ])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 18
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -28)
        ])
        updateFullscreenUI()
    }

    private func makeAction(button: UIButton, icon: String, title: String, selector: Selector, labelHolder: UILabel? = nil) -> UIView {
        let config = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        button.setImage(UIImage(systemName: icon, withConfiguration: config), for: .normal)
        button.tintColor = .white
        button.backgroundColor = UIColor.black.withAlphaComponent(0.34)
        button.layer.cornerRadius = 23
        button.clipsToBounds = true
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: 46).isActive = true
        button.heightAnchor.constraint(equalToConstant: 46).isActive = true
        button.addTarget(self, action: selector, for: .touchUpInside)

        // 传入 labelHolder 时直接复用它作为显示文字，保证后续能改到界面上
        let label = labelHolder ?? UILabel()
        label.text = title
        label.textColor = UIColor.white.withAlphaComponent(0.9)
        label.font = .systemFont(ofSize: 10, weight: .medium)
        label.textAlignment = .center

        let wrapper = UIStackView(arrangedSubviews: [button, label])
        wrapper.axis = .vertical
        wrapper.alignment = .center
        wrapper.spacing = 4
        return wrapper
    }

    private func setButton(_ button: UIButton, icon: String) {
        let config = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        button.setImage(UIImage(systemName: icon, withConfiguration: config), for: .normal)
    }

    private func updateFullscreenUI() {
        let enterIcon = "arrow.up.left.and.arrow.down.right"
        if isFullscreen {
            let config = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
            let shrink = UIImage(systemName: "arrow.down.right.and.arrow.up.left", withConfiguration: config)
                ?? UIImage(systemName: enterIcon, withConfiguration: config)
            fullButton.setImage(shrink, for: .normal)
            fullLabel.text = "退出"
        } else {
            setButton(fullButton, icon: enterIcon)
            fullLabel.text = "全屏"
        }
    }

    // MARK: - 交互

    @objc private func playTapped() { togglePlay() }

    @objc private func handleLongPress(_ g: UILongPressGestureRecognizer) {
        switch g.state {
        case .began:
            if !userPaused {
                boosting = true
                currentCell()?.setSpeed(2.0)
            }
        case .ended, .cancelled, .failed:
            if boosting {
                boosting = false
                currentCell()?.setSpeed(1.0)
            }
        default:
            break
        }
    }

    private func endBoost() {
        guard boosting else { return }
        boosting = false
        currentCell()?.setSpeed(1.0)
    }

    private func togglePlay() {
        endBoost()
        userPaused.toggle()
        let cell = currentCell()
        if userPaused { cell?.pause() } else { cell?.play() }
        updatePlayIcon()
    }

    private func updatePlayIcon() {
        let config = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        playButton.setImage(UIImage(systemName: userPaused ? "play.fill" : "pause.fill", withConfiguration: config), for: .normal)
        playButton.backgroundColor = UIColor.black.withAlphaComponent(userPaused ? 0.5 : 0.34)
    }

    @objc private func favTapped() {
        guard videos.indices.contains(currentIndex) else { return }
        store.toggleFavorite(videos[currentIndex].id)
        updateUI()
    }

    @objc private func fullscreenTapped() {
        onToggleFullscreen()
    }

    private func clamp(_ idx: Int) -> Int {
        max(0, min(idx, max(videos.count - 1, 0)))
    }

    private func scrollToIndex(_ idx: Int, animated: Bool) {
        guard !videos.isEmpty else { return }
        let clamped = clamp(idx)
        if clamped == currentIndex { return }
        endBoost()
        currentIndex = clamped
        userPaused = false
        collectionView.visibleCells.forEach { ($0 as? VideoCell)?.pause() }
        collectionView.scrollToItem(at: IndexPath(item: clamped, section: 0), at: .centeredVertically, animated: animated)
        playCurrent()
        updateUI()
    }

    private func currentCell() -> VideoCell? {
        collectionView?.cellForItem(at: IndexPath(item: currentIndex, section: 0)) as? VideoCell
    }

    private func playCurrent() {
        guard videos.indices.contains(currentIndex) else { return }
        collectionView?.visibleCells.forEach { c in if c !== currentCell() { (c as? VideoCell)?.pause() } }
        let cell = currentCell()
        cell?.onToggle = { [weak self] in self?.togglePlay() }
        if userPaused { cell?.pause() } else { cell?.play() }
        updatePlayIcon()
    }

    private func updateUI() {
        guard videos.indices.contains(currentIndex) else { return }
        let video = videos[currentIndex]
        let fav = store.isFavorite(video.id)
        let config = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        favButton.setImage(UIImage(systemName: fav ? "heart.fill" : "heart", withConfiguration: config), for: .normal)
        favButton.tintColor = fav ? UIColor(red: 1.0, green: 0.286, blue: 0.024, alpha: 1) : .white
        store.markWatched(video.id)
        if currentIndex != store.playerIndex {
            onIndexChange(currentIndex)
        }
    }

    // MARK: - UICollectionViewDataSource

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        videos.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: VideoCell.reuseId, for: indexPath) as! VideoCell
        let video = videos[indexPath.item]
        cell.configure(with: video, index: indexPath.item, total: videos.count,
                       title: store.displayTitle(video), note: store.note(of: video))
        cell.onToggle = { [weak self] in self?.togglePlay() }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        if indexPath.item == currentIndex {
            let vc = cell as? VideoCell
            vc?.onToggle = { [weak self] in self?.togglePlay() }
            if userPaused { vc?.pause() } else { vc?.play() }
        }
    }

    func collectionView(_ collectionView: UICollectionView, didEndDisplaying cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        (cell as? VideoCell)?.pause()
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        let page = Int(round(scrollView.contentOffset.y / max(scrollView.bounds.height, 1)))
        let next = clamp(page)
        if next != currentIndex {
            endBoost()
            currentIndex = next
            userPaused = false
        }
        playCurrent()
        updateUI()
    }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        playCurrent()
        updateUI()
    }
}
