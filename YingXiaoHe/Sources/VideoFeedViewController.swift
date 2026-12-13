import UIKit

/// 竖屏上下滑动的视频流：UICollectionView 垂直分页 + cell 复用
/// 只创建屏幕附近的几个 cell，6271 个视频也不会撑爆内存
final class VideoFeedViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout {

    private let store: LibraryStore
    private let videos: [Video]
    private let startIndex: Int
    private let onClose: () -> Void

    private var collectionView: UICollectionView!
    private var currentIndex = 0
    private var didApplyStart = false

    private let counterLabel = UILabel()
    private let favButton = UIButton(type: .custom)

    init(store: LibraryStore, videos: [Video], startIndex: Int, onClose: @escaping () -> Void) {
        self.store = store
        self.videos = videos
        self.startIndex = startIndex
        self.onClose = onClose
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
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
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let layout = collectionView?.collectionViewLayout as? UICollectionViewFlowLayout,
           layout.itemSize != view.bounds.size {
            layout.itemSize = view.bounds.size
            layout.invalidateLayout()
        }
        if !didApplyStart, !videos.isEmpty, view.bounds.height > 0 {
            didApplyStart = true
            currentIndex = max(0, min(startIndex, videos.count - 1))
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.collectionView.scrollToItem(
                    at: IndexPath(item: self.currentIndex, section: 0),
                    at: .centeredVertically,
                    animated: false
                )
                self.collectionView.layoutIfNeeded()
                self.playCurrent()
                self.updateUI()
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        playCurrent()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        collectionView?.visibleCells.forEach { ($0 as? VideoCell)?.pause() }
    }

    // MARK: - 悬浮控件

    private func buildOverlay() {
        let close = UIButton(type: .system)
        close.setImage(UIImage(systemName: "xmark"), for: .normal)
        close.tintColor = .white
        close.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        close.layer.cornerRadius = 18
        close.translatesAutoresizingMaskIntoConstraints = false
        close.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        view.addSubview(close)
        NSLayoutConstraint.activate([
            close.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            close.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            close.widthAnchor.constraint(equalToConstant: 36),
            close.heightAnchor.constraint(equalToConstant: 36)
        ])

        counterLabel.textColor = .white
        counterLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        counterLabel.textAlignment = .center
        counterLabel.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        counterLabel.layer.cornerRadius = 14
        counterLabel.clipsToBounds = true
        counterLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(counterLabel)
        NSLayoutConstraint.activate([
            counterLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            counterLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            counterLabel.widthAnchor.constraint(equalToConstant: 150),
            counterLabel.heightAnchor.constraint(equalToConstant: 30)
        ])

        let stack = UIStackView(arrangedSubviews: [
            makeAction(icon: "heart", title: "收藏", selector: #selector(favTapped), usesFavoriteButton: true),
            makeAction(icon: "chevron.up", title: "上一个", selector: #selector(prevTapped), usesFavoriteButton: false),
            makeAction(icon: "chevron.down", title: "下一个", selector: #selector(nextTapped), usesFavoriteButton: false)
        ])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -36)
        ])
    }

    private func makeAction(icon: String, title: String, selector: Selector, usesFavoriteButton: Bool) -> UIView {
        let button: UIButton = usesFavoriteButton ? favButton : UIButton(type: .custom)
        let config = UIImage.SymbolConfiguration(pointSize: 21, weight: .medium)
        button.setImage(UIImage(systemName: icon, withConfiguration: config), for: .normal)
        button.tintColor = .white
        button.backgroundColor = UIColor.black.withAlphaComponent(0.38)
        button.layer.cornerRadius = 26
        button.clipsToBounds = true
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: 52).isActive = true
        button.heightAnchor.constraint(equalToConstant: 52).isActive = true
        button.addTarget(self, action: selector, for: .touchUpInside)

        let label = UILabel()
        label.text = title
        label.textColor = .white
        label.font = .systemFont(ofSize: 11, weight: .medium)
        label.textAlignment = .center

        let wrapper = UIStackView(arrangedSubviews: [button, label])
        wrapper.axis = .vertical
        wrapper.alignment = .center
        wrapper.spacing = 5
        return wrapper
    }

    // MARK: - 交互

    @objc private func closeTapped() {
        collectionView?.visibleCells.forEach { ($0 as? VideoCell)?.pause() }
        onClose()
    }

    @objc private func favTapped() {
        guard videos.indices.contains(currentIndex) else { return }
        store.toggleFavorite(videos[currentIndex].id)
        updateUI()
    }

    @objc private func prevTapped() { scrollToIndex(currentIndex - 1) }
    @objc private func nextTapped() { scrollToIndex(currentIndex + 1) }

    private func scrollToIndex(_ idx: Int) {
        guard !videos.isEmpty else { return }
        let clamped = max(0, min(idx, videos.count - 1))
        currentIndex = clamped
        collectionView.visibleCells.forEach { ($0 as? VideoCell)?.pause() }
        collectionView.scrollToItem(at: IndexPath(item: clamped, section: 0), at: .centeredVertically, animated: true)
        updateUI()
    }

    private func playCurrent() {
        guard videos.indices.contains(currentIndex) else { return }
        collectionView?.visibleCells.forEach { ($0 as? VideoCell)?.pause() }
        (collectionView?.cellForItem(at: IndexPath(item: currentIndex, section: 0)) as? VideoCell)?.play()
    }

    private func updateUI() {
        counterLabel.text = "\(currentIndex + 1) / \(videos.count)"
        guard videos.indices.contains(currentIndex) else { return }
        let video = videos[currentIndex]
        let fav = store.isFavorite(video.id)
        let config = UIImage.SymbolConfiguration(pointSize: 21, weight: .medium)
        favButton.setImage(UIImage(systemName: fav ? "heart.fill" : "heart", withConfiguration: config), for: .normal)
        favButton.tintColor = fav ? .systemPink : .white
        store.markWatched(video.id)
    }

    // MARK: - UICollectionViewDataSource

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        videos.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: VideoCell.reuseId, for: indexPath) as! VideoCell
        cell.configure(with: videos[indexPath.item], index: indexPath.item, total: videos.count)
        return cell
    }

    // MARK: - UICollectionViewDelegate

    func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        if indexPath.item == currentIndex { (cell as? VideoCell)?.play() }
    }

    func collectionView(_ collectionView: UICollectionView, didEndDisplaying cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        (cell as? VideoCell)?.pause()
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        let page = Int(round(scrollView.contentOffset.y / max(scrollView.bounds.height, 1)))
        let next = max(0, min(page, videos.count - 1))
        if next != currentIndex || !didApplyStart {
            currentIndex = next
        }
        playCurrent()
        updateUI()
    }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        playCurrent()
        updateUI()
    }
}
