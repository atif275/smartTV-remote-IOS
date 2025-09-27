import UIKit

class DeviceSelectionViewController: UIViewController {
    
    // MARK: - UI Components
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.text = "Select Your Device"
        label.font = UIFont.systemFont(ofSize: 24, weight: .bold)
        label.textAlignment = .center
        label.textColor = .customText
        return label
    }()
    
    private let subtitleLabel: UILabel = {
        let label = UILabel()
        label.text = "Choose the device you want to control"
        label.font = UIFont.systemFont(ofSize: 16, weight: .regular)
        label.textAlignment = .center
        label.textColor = .secondaryText
        return label
    }()
    
    private let deviceSelectionView = UIView()
    
    private let deviceTypeLabel: UILabel = {
        let label = UILabel()
        label.text = "Device Type"
        label.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        label.textColor = .secondaryText
        return label
    }()
    
    private let deviceSelectionButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Google Android TV", for: .normal)
        button.contentHorizontalAlignment = .left
        button.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        button.setTitleColor(.customText, for: .normal)
        button.backgroundColor = .secondaryBackground
        button.layer.cornerRadius = 8
        button.contentEdgeInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        
        // Add dropdown icon
        let imageConfig = UIImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        let dropdownImage = UIImage(systemName: "chevron.down", withConfiguration: imageConfig)
        button.setImage(dropdownImage, for: .normal)
        button.semanticContentAttribute = .forceRightToLeft
        button.imageEdgeInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 0)
        
        return button
    }()
    
    private let getRemoteButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Get Remote", for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = .accentColor
        button.layer.cornerRadius = 8
        return button
    }()
    
    private let deviceImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.image = UIImage(systemName: "tv")
        imageView.contentMode = .scaleAspectFit
        imageView.tintColor = .accentColor
        return imageView
    }()
    
    // Selected device type
    private var selectedDeviceType: DeviceType = .androidTV
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupConstraints()
        setupActions()
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .primaryBackground
        title = "Device Selection"
        
        // Add subviews
        [titleLabel, subtitleLabel, deviceSelectionView, deviceImageView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        
        // Setup device selection view
        deviceSelectionView.backgroundColor = .primaryBackground
        deviceSelectionView.layer.cornerRadius = 12
        deviceSelectionView.layer.borderWidth = 1
        deviceSelectionView.layer.borderColor = UIColor(white: 0, alpha: 0.1).cgColor
        
        [deviceTypeLabel, deviceSelectionButton, getRemoteButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            deviceSelectionView.addSubview($0)
        }
    }
    
    private func setupConstraints() {
        NSLayoutConstraint.activate([
            // Title label
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 40),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            // Subtitle label
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            subtitleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            subtitleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            // Device image view
            deviceImageView.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 40),
            deviceImageView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            deviceImageView.widthAnchor.constraint(equalToConstant: 120),
            deviceImageView.heightAnchor.constraint(equalToConstant: 120),
            
            // Device selection view
            deviceSelectionView.topAnchor.constraint(equalTo: deviceImageView.bottomAnchor, constant: 40),
            deviceSelectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            deviceSelectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            deviceSelectionView.heightAnchor.constraint(equalToConstant: 160),
            
            // Device type label
            deviceTypeLabel.topAnchor.constraint(equalTo: deviceSelectionView.topAnchor, constant: 16),
            deviceTypeLabel.leadingAnchor.constraint(equalTo: deviceSelectionView.leadingAnchor, constant: 16),
            deviceTypeLabel.trailingAnchor.constraint(equalTo: deviceSelectionView.trailingAnchor, constant: -16),
            
            // Device selection button
            deviceSelectionButton.topAnchor.constraint(equalTo: deviceTypeLabel.bottomAnchor, constant: 8),
            deviceSelectionButton.leadingAnchor.constraint(equalTo: deviceSelectionView.leadingAnchor, constant: 16),
            deviceSelectionButton.trailingAnchor.constraint(equalTo: deviceSelectionView.trailingAnchor, constant: -16),
            deviceSelectionButton.heightAnchor.constraint(equalToConstant: 44),
            
            // Get remote button
            getRemoteButton.topAnchor.constraint(equalTo: deviceSelectionButton.bottomAnchor, constant: 16),
            getRemoteButton.leadingAnchor.constraint(equalTo: deviceSelectionView.leadingAnchor, constant: 16),
            getRemoteButton.trailingAnchor.constraint(equalTo: deviceSelectionView.trailingAnchor, constant: -16),
            getRemoteButton.heightAnchor.constraint(equalToConstant: 44)
        ])
    }
    
    private func setupActions() {
        deviceSelectionButton.addTarget(self, action: #selector(showDeviceOptions), for: .touchUpInside)
        getRemoteButton.addTarget(self, action: #selector(getRemoteButtonTapped), for: .touchUpInside)
    }
    
    // MARK: - Actions
    @objc private func showDeviceOptions() {
        let alertController = UIAlertController(title: "Select Device Type", message: nil, preferredStyle: .actionSheet)
        
        // Add device options
        alertController.addAction(UIAlertAction(title: "Google Android TV", style: .default) { [weak self] _ in
            self?.updateSelectedDevice(type: .androidTV)
        })
        
        alertController.addAction(UIAlertAction(title: "Roku Device", style: .default) { [weak self] _ in
            self?.updateSelectedDevice(type: .roku)
        })
        
        alertController.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        // For iPad support
        if let popoverController = alertController.popoverPresentationController {
            popoverController.sourceView = deviceSelectionButton
            popoverController.sourceRect = deviceSelectionButton.bounds
        }
        
        present(alertController, animated: true)
    }
    
    @objc private func getRemoteButtonTapped() {
        switch selectedDeviceType {
        case .androidTV:
            // Navigate to Android TV remote
            let tabBarController = MainTabBarController()
            tabBarController.modalPresentationStyle = .fullScreen
            present(tabBarController, animated: true)
            
        case .roku:
            // Navigate to Roku remote (coming soon)
            let rokuTabBarController = RokuTabBarController()
            rokuTabBarController.modalPresentationStyle = .fullScreen
            present(rokuTabBarController, animated: true)
        }
    }
    
    private func updateSelectedDevice(type: DeviceType) {
        selectedDeviceType = type
        
        switch type {
        case .androidTV:
            deviceSelectionButton.setTitle("Google Android TV", for: .normal)
            deviceImageView.image = UIImage(systemName: "tv")
        case .roku:
            deviceSelectionButton.setTitle("Roku Device", for: .normal)
            deviceImageView.image = UIImage(systemName: "tv.and.mediabox")
        }
    }
}

// MARK: - Device Type Enum
enum DeviceType {
    case androidTV
    case roku
} 