import UIKit
import GoogleCast
import PhotosUI
import AVKit
import UniformTypeIdentifiers

class GoogleCastViewController: UIViewController {
    
    // MARK: - Properties
    private enum MediaItem {
        case image(UIImage)
        case video(URL)
    }
    
    private var mediaItems: [MediaItem] = []
    private let maxItemCount = 50
    private var castSession: GCKSession?
    
    // MARK: - UI Components
    private lazy var titleLabel: UILabel = {
        let label = UILabel()
        label.text = "Google Cast"
        label.font = UIFont.systemFont(ofSize: 22, weight: .bold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var castButton: GCKUICastButton = {
        let button = GCKUICastButton(frame: .zero)
        button.tintColor = .systemBlue
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private lazy var selectMediaButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Select Photos & Videos", for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        button.backgroundColor = .systemBlue
        button.setTitleColor(.white, for: .normal)
        button.layer.cornerRadius = 10
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(selectMediaButtonTapped), for: .touchUpInside)
        return button
    }()
    
    private lazy var slideshowControlsView: UIView = {
        let view = UIView()
        view.backgroundColor = .secondarySystemBackground
        view.layer.cornerRadius = 10
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private lazy var playPauseButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "play.fill"), for: .normal)
        button.tintColor = .systemBlue
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(playPauseButtonTapped), for: .touchUpInside)
        return button
    }()
    
    private lazy var previousButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "backward.fill"), for: .normal)
        button.tintColor = .systemBlue
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(previousButtonTapped), for: .touchUpInside)
        return button
    }()
    
    private lazy var nextButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "forward.fill"), for: .normal)
        button.tintColor = .systemBlue
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(nextButtonTapped), for: .touchUpInside)
        return button
    }()
    
    private lazy var collectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .vertical
        layout.minimumLineSpacing = 10
        layout.minimumInteritemSpacing = 10
        
        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.backgroundColor = .systemBackground
        collectionView.delegate = self
        collectionView.dataSource = self
        collectionView.register(MediaCell.self, forCellWithReuseIdentifier: "MediaCell")
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        return collectionView
    }()
    
    private lazy var emptyStateLabel: UILabel = {
        let label = UILabel()
        label.text = "No media selected. Tap 'Select Photos & Videos' to begin."
        label.font = UIFont.systemFont(ofSize: 16)
        label.textColor = .systemGray
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var statusView: UIView = {
        let view = UIView()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        view.layer.cornerRadius = 10
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private lazy var statusLabel: UILabel = {
        let label = UILabel()
        label.textColor = .white
        label.textAlignment = .center
        label.numberOfLines = 0
        label.font = .systemFont(ofSize: 14)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    // MARK: - Lifecycle Methods
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupCastContext()
        setupMediaQueueManager()
        
        // Check if there's an existing active session
        if let existingSession = GCKCastContext.sharedInstance().sessionManager.currentSession {
            self.castSession = existingSession
            MediaQueueManager.shared.castSession = existingSession
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Don't end the session when the view controller is dismissed
        if isMovingFromParent || isBeingDismissed {
            MediaQueueManager.shared.stopSlideshow()
        }
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .systemBackground
        
        // Add subviews
        view.addSubview(titleLabel)
        view.addSubview(castButton)
        view.addSubview(selectMediaButton)
        view.addSubview(slideshowControlsView)
        view.addSubview(collectionView)
        view.addSubview(emptyStateLabel)
        view.addSubview(statusView)
        
        slideshowControlsView.addSubview(previousButton)
        slideshowControlsView.addSubview(playPauseButton)
        slideshowControlsView.addSubview(nextButton)
        
        statusView.addSubview(statusLabel)
        
        // Setup constraints
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            castButton.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 20),
            castButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            castButton.widthAnchor.constraint(equalToConstant: 40),
            castButton.heightAnchor.constraint(equalToConstant: 40),
            
            selectMediaButton.topAnchor.constraint(equalTo: castButton.bottomAnchor, constant: 20),
            selectMediaButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            selectMediaButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            selectMediaButton.heightAnchor.constraint(equalToConstant: 50),
            
            slideshowControlsView.topAnchor.constraint(equalTo: selectMediaButton.bottomAnchor, constant: 20),
            slideshowControlsView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            slideshowControlsView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            slideshowControlsView.heightAnchor.constraint(equalToConstant: 60),
            
            previousButton.leadingAnchor.constraint(equalTo: slideshowControlsView.leadingAnchor, constant: 20),
            previousButton.centerYAnchor.constraint(equalTo: slideshowControlsView.centerYAnchor),
            previousButton.widthAnchor.constraint(equalToConstant: 44),
            previousButton.heightAnchor.constraint(equalToConstant: 44),
            
            playPauseButton.centerXAnchor.constraint(equalTo: slideshowControlsView.centerXAnchor),
            playPauseButton.centerYAnchor.constraint(equalTo: slideshowControlsView.centerYAnchor),
            playPauseButton.widthAnchor.constraint(equalToConstant: 44),
            playPauseButton.heightAnchor.constraint(equalToConstant: 44),
            
            nextButton.trailingAnchor.constraint(equalTo: slideshowControlsView.trailingAnchor, constant: -20),
            nextButton.centerYAnchor.constraint(equalTo: slideshowControlsView.centerYAnchor),
            nextButton.widthAnchor.constraint(equalToConstant: 44),
            nextButton.heightAnchor.constraint(equalToConstant: 44),
            
            collectionView.topAnchor.constraint(equalTo: slideshowControlsView.bottomAnchor, constant: 20),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            collectionView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            
            emptyStateLabel.centerXAnchor.constraint(equalTo: collectionView.centerXAnchor),
            emptyStateLabel.centerYAnchor.constraint(equalTo: collectionView.centerYAnchor),
            emptyStateLabel.leadingAnchor.constraint(equalTo: collectionView.leadingAnchor, constant: 20),
            emptyStateLabel.trailingAnchor.constraint(equalTo: collectionView.trailingAnchor, constant: -20),
            
            statusView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            statusView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            statusView.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.8),
            statusView.heightAnchor.constraint(greaterThanOrEqualToConstant: 100),
            
            statusLabel.topAnchor.constraint(equalTo: statusView.topAnchor, constant: 20),
            statusLabel.leadingAnchor.constraint(equalTo: statusView.leadingAnchor, constant: 20),
            statusLabel.trailingAnchor.constraint(equalTo: statusView.trailingAnchor, constant: -20),
            statusLabel.bottomAnchor.constraint(equalTo: statusView.bottomAnchor, constant: -20)
        ])
    }
    
    private func setupCastContext() {
        let criteria = GCKDiscoveryCriteria(applicationID: kGCKDefaultMediaReceiverApplicationID)
        let options = GCKCastOptions(discoveryCriteria: criteria)
        
        // Set discovery mode to make sure we're only looking for Google Cast devices
        options.disableDiscoveryAutostart = false
        options.physicalVolumeButtonsWillControlDeviceVolume = true
        
        // Configure to continue in background
        options.suspendSessionsWhenBackgrounded = false
        
        // Initialize the Google Cast context
        GCKCastContext.setSharedInstanceWith(options)
        GCKCastContext.sharedInstance().sessionManager.add(self)
        
        // Ensure the cast button is properly configured
        GCKCastContext.sharedInstance().useDefaultExpandedMediaControls = true
    }
    
    private func setupMediaQueueManager() {
        MediaQueueManager.shared.delegate = self
    }
    
    // MARK: - Actions
    @objc private func selectMediaButtonTapped() {
        var config = PHPickerConfiguration()
        config.selectionLimit = maxItemCount
        config.filter = PHPickerFilter.any(of: [.images, .videos])
        
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }
    
    @objc private func playPauseButtonTapped() {
        if MediaQueueManager.shared.isPlaying {
            MediaQueueManager.shared.stopSlideshow()
            playPauseButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
        } else {
            MediaQueueManager.shared.startSlideshow()
            playPauseButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
        }
    }
    
    @objc private func previousButtonTapped() {
        MediaQueueManager.shared.previous()
    }
    
    @objc private func nextButtonTapped() {
        MediaQueueManager.shared.next()
    }
    
    private func updateUI() {
        let hasMedia = !mediaItems.isEmpty
        emptyStateLabel.isHidden = hasMedia
        slideshowControlsView.isHidden = !hasMedia
    }
    
    private func showStatus(_ message: String, autoHide: Bool = true) {
        statusLabel.text = message
        statusView.isHidden = false
        
        if autoHide {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                self?.statusView.isHidden = true
            }
        }
    }
}

// MARK: - UICollectionViewDelegate & DataSource
extension GoogleCastViewController: UICollectionViewDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return mediaItems.count
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "MediaCell", for: indexPath) as? MediaCell else {
            return UICollectionViewCell()
        }
        
        let mediaItem = mediaItems[indexPath.item]
        switch mediaItem {
        case .image(let image):
            cell.configure(with: image, isVideo: false)
        case .video(let url):
            cell.configure(with: url)
        }
        
        return cell
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = (collectionView.bounds.width - 20) / 3
        return CGSize(width: width, height: width)
    }
    
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        MediaQueueManager.shared.playFromIndex(indexPath.item)
    }
}

// MARK: - PHPickerViewControllerDelegate
extension GoogleCastViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        
        guard !results.isEmpty else { return }
        
        // Clear previous selections
        mediaItems.removeAll()
        MediaQueueManager.shared.clearQueue()
        
        let dispatchGroup = DispatchGroup()
        
        for result in results {
            dispatchGroup.enter()
            
            if result.itemProvider.canLoadObject(ofClass: UIImage.self) {
                result.itemProvider.loadObject(ofClass: UIImage.self) { [weak self] object, error in
                    defer { dispatchGroup.leave() }
                    
                    if let image = object as? UIImage {
                        DispatchQueue.main.async {
                            self?.mediaItems.append(.image(image))
                            MediaQueueManager.shared.addToQueue(image: image)
                        }
                    }
                }
            } else if result.itemProvider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) {
                result.itemProvider.loadFileRepresentation(forTypeIdentifier: UTType.movie.identifier) { [weak self] url, error in
                    defer { dispatchGroup.leave() }
                    
                    if let url = url {
                        // Copy video to temporary directory
                        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(url.lastPathComponent)
                        try? FileManager.default.copyItem(at: url, to: tempURL)
                        
                        DispatchQueue.main.async {
                            self?.mediaItems.append(.video(tempURL))
                            MediaQueueManager.shared.addToQueue(videoURL: tempURL)
                        }
                    }
                }
            } else {
                dispatchGroup.leave()
            }
        }
        
        dispatchGroup.notify(queue: .main) { [weak self] in
            self?.collectionView.reloadData()
            self?.updateUI()
        }
    }
}

// MARK: - GCKSessionManagerListener
extension GoogleCastViewController: GCKSessionManagerListener {
    func sessionManager(_ sessionManager: GCKSessionManager, didStart session: GCKSession) {
        self.castSession = session
        MediaQueueManager.shared.castSession = session
        showStatus("Connected to cast device")
    }
    
    func sessionManager(_ sessionManager: GCKSessionManager, willEnd session: GCKSession) {
        self.castSession = nil
        MediaQueueManager.shared.castSession = nil
        MediaQueueManager.shared.stopSlideshow()
        showStatus("Disconnected from cast device")
    }
}

// MARK: - MediaQueueManagerDelegate
extension GoogleCastViewController: MediaQueueManagerDelegate {
    func queueDidUpdate(itemCount: Int) {
        updateUI()
    }
    
    func currentItemDidChange(index: Int, total: Int) {
        collectionView.selectItem(at: IndexPath(item: index, section: 0), animated: true, scrollPosition: .centeredVertically)
    }
    
    func slideshowStateDidChange(isPlaying: Bool) {
        playPauseButton.setImage(UIImage(systemName: isPlaying ? "pause.fill" : "play.fill"), for: .normal)
    }
    
    func castingDidSucceed() {
        showStatus("Media cast successfully")
    }
    
    func castingDidFail(error: String) {
        showStatus("Casting failed: \(error)")
    }
}

// MARK: - MediaCell
class MediaCell: UICollectionViewCell {
    private let imageView: UIImageView = {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 6
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()
    
    private let videoIndicator: UIImageView = {
        let imageView = UIImageView(image: UIImage(systemName: "play.circle.fill"))
        imageView.tintColor = .white
        imageView.isHidden = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()
    
    override var isSelected: Bool {
        didSet {
            layer.borderWidth = isSelected ? 3 : 0
            layer.borderColor = isSelected ? UIColor.systemBlue.cgColor : nil
        }
    }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        contentView.addSubview(imageView)
        contentView.addSubview(videoIndicator)
        
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            
            videoIndicator.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            videoIndicator.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            videoIndicator.widthAnchor.constraint(equalToConstant: 30),
            videoIndicator.heightAnchor.constraint(equalToConstant: 30)
        ])
    }
    
    func configure(with image: UIImage, isVideo: Bool = false) {
        imageView.image = image
        videoIndicator.isHidden = !isVideo
    }
    
    func configure(with videoURL: URL) {
        // Generate thumbnail for video
        let asset = AVAsset(url: videoURL)
        let imageGenerator = AVAssetImageGenerator(asset: asset)
        imageGenerator.appliesPreferredTrackTransform = true
        
        do {
            let cgImage = try imageGenerator.copyCGImage(at: .zero, actualTime: nil)
            imageView.image = UIImage(cgImage: cgImage)
        } catch {
            imageView.image = UIImage(systemName: "video")
        }
        
        videoIndicator.isHidden = false
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        imageView.image = nil
        videoIndicator.isHidden = true
        isSelected = false
    }
} 