import UIKit

/// 竖屏上下滑动视频流：UICollectionView 垂直分页 + cell 复用，常驻「播放器」Tab
/// 只创建屏幕附近几个 cell，6271 条也不会撑爆内存
final class VideoFeedViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout {

    private let store: LibraryStore
    private var videos: [Video]
    private var startIndex: Int
    private let onIndexChange: (Int) -> Void

    private var collectionView: UICollectionView!
    private var currentIndex = 0
    private var didApplyStart = false
    private var userPaused = false
    private var boosting = false

    private let favButton = UIButton(type: .custom)
    private let playButton = UIButton(type: .custom)

    init(store: LibraryStore, videos: [Video], startIndex: Int,
         onIndexChange: @escaping (Int) -> Void) {
        self.store = store
        self.videos = videos
        self.startIndex = startIndex
        self.onIndexChange = onIndexChange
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
        if changed {
            collectionView.reloadData()
            didApplyStart = false
            applyStart(animated: false)
        } else if newStart != currentIndex, !newVideos.isEmpty {
            userPaused = false
            scrollToIndex(newStart, animated: true)
        }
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
    }

    private func applyStart(animated: Bool) {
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
        playCurrent()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        endBoost()
        collectionView?.visibleCells.forEach { ($0 as? VideoCell)?.pause() }
    }

    // MARK: - 悬浮控件

    private func buildOverlay() {
        let stack = UIStackView(arrangedSubviews: [
            makeAction(button: playButton, icon: "pause.fill", title: "暂停", selector: #selector(playTapped)),
            makeAction(button: favButton, icon: "heart", title: "收藏", selector: #selector(favTapped)),
            makeAction(button: UIButton(type: .custom), icon: "chevron.up", title: "上一个", selector: #selector(prevTapped)),
            makeAction(button: UIButton(type: .custom), icon: "chevron.down", title: "下一个", selector: #selector(nextTapped))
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
    }

    private func makeAction(button: UIButton, icon: String, title: String, selector: Selector) -> UIView {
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

        let label = UILabel()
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

    @objc private func prevTapped() { scrollToIndex(currentIndex - 1, animated: true) }
    @objc private func nextTapped() { scrollToIndex(currentIndex + 1, animated: true) }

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
        cell.configure(with: videos[indexPath.item], index: indexPath.item, total: videos.count)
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
