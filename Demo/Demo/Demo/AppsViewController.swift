import UIKit

class AppsViewController: UIViewController {
    // MARK: - Properties
    private let remoteManager = RemoteTVManager()
    private let scrollView = UIScrollView()
    private let contentView = UIView()
    
    // MARK: - UI Components
    private let statusView = StatusView()
    private let appsCollectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .vertical
        layout.minimumLineSpacing = 20
        layout.minimumInteritemSpacing = 20
        layout.sectionInset = UIEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        
        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.backgroundColor = .clear
        collectionView.showsVerticalScrollIndicator = false
        collectionView.register(AppCollectionViewCell.self, forCellWithReuseIdentifier: "AppCell")
        return collectionView
    }()
    
    // MARK: - App Data
    private let apps: [(name: String, icon: String, action: Selector)] = [
        ("Netflix", "play.tv", #selector(launchNetflix)),
        ("YouTube", "play.rectangle", #selector(launchYouTube)),
        ("Prime Video", "play.circle", #selector(launchPrimeVideo)),
        ("Disney+", "sparkles.tv", #selector(launchDisneyPlus)),
        ("Hulu", "tv", #selector(launchHulu)),
        ("HBO Max", "h.square", #selector(launchHBOMax)),
        ("Spotify", "music.note", #selector(launchSpotify)),
        ("Twitch", "gamecontroller", #selector(launchTwitch)),
        ("Settings", "gear", #selector(launchSettings))
    ]
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupConstraints()
        setupCollectionView()
        setupRemoteManager()
        
        // Set up navigation bar
        title = "Apps"
        navigationController?.navigationBar.prefersLargeTitles = true
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .primaryBackground
        
        // Configure status view
        statusView.updateStatus(type: .info, message: "Select an app to launch on your Android TV")
        
        // Add all views to the hierarchy
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        
        [statusView, appsCollectionView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview($0)
        }
        
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
    }
    
    private func setupConstraints() {
        // Scroll view constraints
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor)
        ])
        
        // Status view constraints
        NSLayoutConstraint.activate([
            statusView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            statusView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            statusView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            statusView.heightAnchor.constraint(greaterThanOrEqualToConstant: 50)
        ])
        
        // Collection view constraints
        NSLayoutConstraint.activate([
            appsCollectionView.topAnchor.constraint(equalTo: statusView.bottomAnchor, constant: 16),
            appsCollectionView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            appsCollectionView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            appsCollectionView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            appsCollectionView.heightAnchor.constraint(equalToConstant: 600) // Adjust as needed
        ])
    }
    
    private func setupCollectionView() {
        appsCollectionView.dataSource = self
        appsCollectionView.delegate = self
    }
    
    private func setupRemoteManager() {
        remoteManager.remoteStateChanged = { [weak self] state in
            DispatchQueue.main.async {
                if state.contains("Error") {
                    self?.statusView.updateStatus(type: .error, message: "Not connected to Android TV. Please connect first in the Remote tab.")
                } else if state.contains("Connected") {
                    self?.statusView.updateStatus(type: .success, message: "Connected to Android TV. Select an app to launch.")
                } else {
                    self?.statusView.updateStatus(type: .info, message: "Select an app to launch on your Android TV")
                }
            }
        }
    }
    
    // MARK: - App Launch Methods
    @objc private func launchNetflix() {
        statusView.updateStatus(type: .info, message: "Launching Netflix...")
        remoteManager.runNetflix()
    }
    
    @objc private func launchYouTube() {
        statusView.updateStatus(type: .info, message: "Launching YouTube...")
        remoteManager.runYouTube()
    }
    
    @objc private func launchPrimeVideo() {
        statusView.updateStatus(type: .info, message: "Launching Prime Video...")
        remoteManager.runPrimeVideo()
    }
    
    @objc private func launchDisneyPlus() {
        statusView.updateStatus(type: .info, message: "Launching Disney+...")
        remoteManager.runDisneyPlus()
    }
    
    @objc private func launchHulu() {
        statusView.updateStatus(type: .info, message: "Launching Hulu...")
        remoteManager.runHulu()
    }
    
    @objc private func launchHBOMax() {
        statusView.updateStatus(type: .info, message: "Launching HBO Max...")
        remoteManager.runHBOMax()
    }
    
    @objc private func launchSpotify() {
        statusView.updateStatus(type: .info, message: "Launching Spotify...")
        remoteManager.runSpotify()
    }
    
    @objc private func launchTwitch() {
        statusView.updateStatus(type: .info, message: "Launching Twitch...")
        remoteManager.runTwitch()
    }
    
    @objc private func launchSettings() {
        statusView.updateStatus(type: .info, message: "Launching Settings...")
        remoteManager.runSettings()
    }
}

// MARK: - UICollectionViewDataSource
extension AppsViewController: UICollectionViewDataSource {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return apps.count
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "AppCell", for: indexPath) as? AppCollectionViewCell else {
            return UICollectionViewCell()
        }
        
        let app = apps[indexPath.item]
        cell.configure(with: app.name, iconName: app.icon)
        return cell
    }
}

// MARK: - UICollectionViewDelegate
extension AppsViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let app = apps[indexPath.item]
        perform(app.action)
    }
}

// MARK: - UICollectionViewDelegateFlowLayout
extension AppsViewController: UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = (collectionView.bounds.width - 60) / 3 // 3 items per row with spacing
        return CGSize(width: width, height: width * 1.2)
    }
}

// MARK: - App Collection View Cell
class AppCollectionViewCell: UICollectionViewCell {
    private let iconImageView = UIImageView()
    private let nameLabel = UILabel()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    private func setupUI() {
        backgroundColor = .customButton
        layer.cornerRadius = 12
        
        // Add shadow
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOffset = CGSize(width: 0, height: 2)
        layer.shadowRadius = 4
        layer.shadowOpacity = 0.1
        
        // Configure icon image view
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.tintColor = .customText
        
        // Configure name label
        nameLabel.textAlignment = .center
        nameLabel.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        nameLabel.textColor = .customText
        nameLabel.numberOfLines = 1
        
        // Add subviews
        [iconImageView, nameLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview($0)
        }
        
        // Set constraints
        NSLayoutConstraint.activate([
            iconImageView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            iconImageView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            iconImageView.widthAnchor.constraint(equalTo: contentView.widthAnchor, multiplier: 0.5),
            iconImageView.heightAnchor.constraint(equalTo: iconImageView.widthAnchor),
            
            nameLabel.topAnchor.constraint(equalTo: iconImageView.bottomAnchor, constant: 8),
            nameLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 8),
            nameLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -8),
            nameLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -8)
        ])
    }
    
    func configure(with name: String, iconName: String) {
        nameLabel.text = name
        iconImageView.image = UIImage(systemName: iconName)
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        nameLabel.text = nil
        iconImageView.image = nil
    }
} 