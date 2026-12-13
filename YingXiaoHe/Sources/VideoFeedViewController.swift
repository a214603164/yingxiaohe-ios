import UIKit

/// 竖屏上下滑动的视频流：UICollectionView 垂直分页 + cell 复用
/// 只创建屏幕附近的几个 cell，6271 个视频也不会撑爆内存
final class VideoFeedViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout {
    private(set) var videos: [Video] = []
    private var collectionView: UICollectionView!
    private var currentIndex: Int = 0

    private let loadingLabel: UILabel = {
        let l = UILabel()
        l.text = "正在加载视频…"
        l.textColor = .white
        l.font = .systemFont(ofSize: 14)
        l.textAlignment = .center
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()

    convenience init(videos: [Video]) {
        self.init(nibName: nil, bundle: nil)
        self.videos = videos
    }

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
        view.addSubview(collectionView)

        view.addSubview(loadingLabel)
        NSLayoutConstraint.activate([
            loadingLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            loadingLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
        loadingLabel.isHidden = !videos.isEmpty

        // 关闭按钮
        let close = UIButton(type: .system)
        close.setTitle("关闭", for: .normal)
        close.setTitleColor(.white, for: .normal)
        close.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        close.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        close.layer.cornerRadius = 16
        close.translatesAutoresizingMaskIntoConstraints = false
        close.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        view.addSubview(close)
        NSLayoutConstraint.activate([
            close.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            close.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            close.widthAnchor.constraint(equalToConstant: 64),
            close.heightAnchor.constraint(equalToConstant: 32)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let layout = collectionView?.collectionViewLayout as? UICollectionViewFlowLayout,
           layout.itemSize != view.bounds.size {
            layout.itemSize = view.bounds.size
            collectionView.reloadData()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // 回到前台时播放当前视频
        if let cell = collectionView.cellForItem(at: IndexPath(item: currentIndex, section: 0)) as? VideoCell {
            cell.play()
        }
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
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

    /// cell 即将显示：播放
    func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        (cell as? VideoCell)?.play()
    }

    /// cell 滑出屏幕：暂停（prepareForReuse 里还会真正释放播放器）
    func collectionView(_ collectionView: UICollectionView, didEndDisplaying cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        (cell as? VideoCell)?.pause()
    }

    /// 滑动结束，记录当前索引 —— 只播放当前这一个
    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        let page = Int(round(scrollView.contentOffset.y / scrollView.bounds.height))
        guard page != currentIndex else { return }
        // 暂停上一个，播放当前
        if let old = collectionView.cellForItem(at: IndexPath(item: currentIndex, section: 0)) as? VideoCell {
            old.pause()
        }
        currentIndex = max(0, min(page, videos.count - 1))
        if let cell = collectionView.cellForItem(at: IndexPath(item: currentIndex, section: 0)) as? VideoCell {
            cell.play()
        }
    }
}
