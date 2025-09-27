import UIKit

class AndroidTVRemoteViewController: UIViewController {
    
    // MARK: - UI Components
    private let statusView = UIView()
    private let statusLabel = UILabel()
    private let connectionStatusIndicator = UIView()
    
    // Remote control sections
    private let directionPadContainer = UIView()
    private let navigationPadView = UIView()
    private let upButton = UIButton(type: .system)
    private let downButton = UIButton(type: .system)
    private let leftButton = UIButton(type: .system)
    private let rightButton = UIButton(type: .system)
    private let selectButton = UIButton(type: .system)
    private let backButton = UIButton(type: .system)
    private let homeButton = UIButton(type: .system)
    
    private let mediaControlsContainer = UIView()
    private let playPauseButton = UIButton(type: .system)
    private let rewindButton = UIButton(type: .system)
    private let forwardButton = UIButton(type: .system)
    private let volumeUpButton = UIButton(type: .system)
    private let volumeDownButton = UIButton(type: .system)
    private let muteButton = UIButton(type: .system)
    
    private let quickActionsContainer = UIView()
    private let powerButton = UIButton(type: .system)
    private let keyboardButton = UIButton(type: .system)
    
    // Section titles
    private let directionPadTitle = UILabel()
    private let mediaControlsTitle = UILabel()
    private let quickActionsTitle = UILabel()
    
    // Connection button for the navigation bar
    private lazy var connectionButton: UIBarButtonItem = {
        let button = UIBarButtonItem(
            image: UIImage(systemName: "antenna.radiowaves.left.and.right"),
            style: .plain,
            target: self,
            action: #selector(connectionButtonTapped)
        )
        return button
    }()
    
    // Casting button for the navigation bar
    private lazy var castingButton: UIBarButtonItem = {
        let button = UIBarButtonItem(
            image: UIImage(systemName: "airplayvideo"),
            style: .plain,
            target: self,
            action: #selector(castingButtonTapped)
        )
        return button
    }()
    
    // MARK: - Properties
    private let androidTVGreen = UIColor.androidTVGreen
    private let remoteTVManager = RemoteTVManager()
    private var initialConnectionIP: String?
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupRemoteManager()
        updateDeviceInfo()
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .systemBackground
        
        // Set up navigation bar
        title = "Remote Control"
        navigationController?.navigationBar.prefersLargeTitles = false
        navigationItem.rightBarButtonItem = connectionButton
        navigationItem.leftBarButtonItem = castingButton
        
        // Configure status view
        statusView.backgroundColor = .secondarySystemBackground
        statusView.layer.cornerRadius = 8
        statusView.layer.borderWidth = 1
        statusView.layer.borderColor = UIColor(white: 0, alpha: 0.1).cgColor
        
        statusLabel.text = "Not connected to Android TV device"
        statusLabel.font = UIFont.systemFont(ofSize: 12)
        statusLabel.textColor = .secondaryLabel
        statusLabel.numberOfLines = 0
        
        connectionStatusIndicator.backgroundColor = .systemRed
        connectionStatusIndicator.layer.cornerRadius = 6
        connectionStatusIndicator.clipsToBounds = true
        
        // Add pulse animation to connection indicator
        let pulseAnimation = CABasicAnimation(keyPath: "opacity")
        pulseAnimation.duration = 1.5
        pulseAnimation.fromValue = 1.0
        pulseAnimation.toValue = 0.6
        pulseAnimation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pulseAnimation.autoreverses = true
        pulseAnimation.repeatCount = .greatestFiniteMagnitude
        connectionStatusIndicator.layer.add(pulseAnimation, forKey: "pulse")
        
        // Configure container views with styling
        [directionPadContainer, mediaControlsContainer, quickActionsContainer].forEach {
            $0.backgroundColor = .secondarySystemBackground
            $0.layer.cornerRadius = 12
            $0.layer.shadowColor = UIColor.black.cgColor
            $0.layer.shadowOffset = CGSize(width: 0, height: 2)
            $0.layer.shadowRadius = 4
            $0.layer.shadowOpacity = 0.1
        }
        
        // Configure section titles
        configureLabel(directionPadTitle, withText: "Navigation")
        configureLabel(mediaControlsTitle, withText: "Media Controls")
        configureLabel(quickActionsTitle, withText: "Quick Actions")
        
        // Configure navigation buttons
        [upButton, downButton, leftButton, rightButton, selectButton, backButton, homeButton].forEach {
            $0.backgroundColor = androidTVGreen.withAlphaComponent(0.1)
            $0.setTitleColor(androidTVGreen, for: .normal)
            $0.layer.cornerRadius = 25
            $0.layer.shadowColor = UIColor.black.cgColor
            $0.layer.shadowOffset = CGSize(width: 0, height: 2)
            $0.layer.shadowRadius = 2
            $0.layer.shadowOpacity = 0.1
        }
        
        // Make select button stand out
        selectButton.backgroundColor = androidTVGreen
        selectButton.setTitleColor(.white, for: .normal)
        
        // Set button icons
        upButton.setImage(UIImage(systemName: "chevron.up"), for: .normal)
        downButton.setImage(UIImage(systemName: "chevron.down"), for: .normal)
        leftButton.setImage(UIImage(systemName: "chevron.left"), for: .normal)
        rightButton.setImage(UIImage(systemName: "chevron.right"), for: .normal)
        selectButton.setTitle("OK", for: .normal)
        backButton.setImage(UIImage(systemName: "arrow.backward"), for: .normal)
        homeButton.setImage(UIImage(systemName: "house.fill"), for: .normal)
        
        // Configure media control buttons
        [playPauseButton, rewindButton, forwardButton, volumeUpButton, volumeDownButton, muteButton].forEach {
            $0.backgroundColor = androidTVGreen.withAlphaComponent(0.1)
            $0.setTitleColor(androidTVGreen, for: .normal)
            $0.layer.cornerRadius = 25
            $0.layer.shadowColor = UIColor.black.cgColor
            $0.layer.shadowOffset = CGSize(width: 0, height: 2)
            $0.layer.shadowRadius = 2
            $0.layer.shadowOpacity = 0.1
        }
        
        // Make play/pause button stand out
        playPauseButton.backgroundColor = androidTVGreen
        playPauseButton.setTitleColor(.white, for: .normal)
        
        // Set media control icons
        playPauseButton.setImage(UIImage(systemName: "playpause.fill"), for: .normal)
        rewindButton.setImage(UIImage(systemName: "backward.fill"), for: .normal)
        forwardButton.setImage(UIImage(systemName: "forward.fill"), for: .normal)
        volumeUpButton.setImage(UIImage(systemName: "speaker.wave.2.fill"), for: .normal)
        volumeDownButton.setImage(UIImage(systemName: "speaker.wave.1.fill"), for: .normal)
        muteButton.setImage(UIImage(systemName: "speaker.slash.fill"), for: .normal)
        
        // Configure quick action buttons
        [powerButton, keyboardButton].forEach {
            $0.backgroundColor = androidTVGreen.withAlphaComponent(0.1)
            $0.setTitleColor(androidTVGreen, for: .normal)
            $0.layer.cornerRadius = 25
            $0.layer.shadowColor = UIColor.black.cgColor
            $0.layer.shadowOffset = CGSize(width: 0, height: 2)
            $0.layer.shadowRadius = 2
            $0.layer.shadowOpacity = 0.1
        }
        
        // Configure power button
        powerButton.backgroundColor = .systemRed
        powerButton.setImage(UIImage(systemName: "power"), for: .normal)
        powerButton.tintColor = .white
        
        // Configure keyboard button
        keyboardButton.setImage(UIImage(systemName: "keyboard"), for: .normal)
        keyboardButton.tintColor = androidTVGreen
        
        // Add all views to the hierarchy
        [statusView, directionPadContainer, mediaControlsContainer, quickActionsContainer].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        
        // Add status components
        [statusLabel, connectionStatusIndicator].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            statusView.addSubview($0)
        }
        
        // Add section titles and components to containers
        directionPadContainer.addSubview(directionPadTitle)
        [upButton, downButton, leftButton, rightButton, selectButton, backButton, homeButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            directionPadContainer.addSubview($0)
        }
        
        mediaControlsContainer.addSubview(mediaControlsTitle)
        [playPauseButton, rewindButton, forwardButton, volumeUpButton, volumeDownButton, muteButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            mediaControlsContainer.addSubview($0)
        }
        
        quickActionsContainer.addSubview(quickActionsTitle)
        [powerButton, keyboardButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            quickActionsContainer.addSubview($0)
        }
        
        // Set up translatesAutoresizingMaskIntoConstraints
        [directionPadTitle, mediaControlsTitle, quickActionsTitle].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        
        // Set up constraints
        setupConstraints()
    }
    
    private func configureLabel(_ label: UILabel, withText text: String) {
        label.text = text
        label.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
        label.textColor = .secondaryLabel
        label.textAlignment = .left
    }
    
    private func setupConstraints() {
        // Status view constraints - same layout as in Roku remote
        NSLayoutConstraint.activate([
            statusView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            statusView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            statusView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            statusView.heightAnchor.constraint(equalToConstant: 40),
            
            statusLabel.leadingAnchor.constraint(equalTo: statusView.leadingAnchor, constant: 16),
            statusLabel.centerYAnchor.constraint(equalTo: statusView.centerYAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: connectionStatusIndicator.leadingAnchor, constant: -8),
            
            connectionStatusIndicator.trailingAnchor.constraint(equalTo: statusView.trailingAnchor, constant: -16),
            connectionStatusIndicator.centerYAnchor.constraint(equalTo: statusView.centerYAnchor),
            connectionStatusIndicator.widthAnchor.constraint(equalToConstant: 12),
            connectionStatusIndicator.heightAnchor.constraint(equalToConstant: 12)
        ])
        
        // Direction pad container constraints
        NSLayoutConstraint.activate([
            directionPadContainer.topAnchor.constraint(equalTo: statusView.bottomAnchor, constant: 8),
            directionPadContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            directionPadContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            
            directionPadTitle.topAnchor.constraint(equalTo: directionPadContainer.topAnchor, constant: 8),
            directionPadTitle.leadingAnchor.constraint(equalTo: directionPadContainer.leadingAnchor, constant: 12),
            directionPadTitle.trailingAnchor.constraint(equalTo: directionPadContainer.trailingAnchor, constant: -12)
        ])
        
        // Navigation buttons constraints
        let buttonSize: CGFloat = 50
        
        NSLayoutConstraint.activate([
            // Center button
            selectButton.centerXAnchor.constraint(equalTo: directionPadContainer.centerXAnchor),
            selectButton.topAnchor.constraint(equalTo: directionPadTitle.bottomAnchor, constant: 40),
            selectButton.widthAnchor.constraint(equalToConstant: buttonSize),
            selectButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            // Up button
            upButton.centerXAnchor.constraint(equalTo: directionPadContainer.centerXAnchor),
            upButton.bottomAnchor.constraint(equalTo: selectButton.topAnchor, constant: -20),
            upButton.widthAnchor.constraint(equalToConstant: buttonSize),
            upButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            // Down button
            downButton.centerXAnchor.constraint(equalTo: directionPadContainer.centerXAnchor),
            downButton.topAnchor.constraint(equalTo: selectButton.bottomAnchor, constant: 20),
            downButton.widthAnchor.constraint(equalToConstant: buttonSize),
            downButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            // Left button
            leftButton.centerYAnchor.constraint(equalTo: selectButton.centerYAnchor),
            leftButton.trailingAnchor.constraint(equalTo: selectButton.leadingAnchor, constant: -20),
            leftButton.widthAnchor.constraint(equalToConstant: buttonSize),
            leftButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            // Right button
            rightButton.centerYAnchor.constraint(equalTo: selectButton.centerYAnchor),
            rightButton.leadingAnchor.constraint(equalTo: selectButton.trailingAnchor, constant: 20),
            rightButton.widthAnchor.constraint(equalToConstant: buttonSize),
            rightButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            // Back button
            backButton.topAnchor.constraint(equalTo: downButton.bottomAnchor, constant: 20),
            backButton.leadingAnchor.constraint(equalTo: directionPadContainer.leadingAnchor, constant: 20),
            backButton.widthAnchor.constraint(equalToConstant: buttonSize),
            backButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            // Home button
            homeButton.topAnchor.constraint(equalTo: downButton.bottomAnchor, constant: 20),
            homeButton.trailingAnchor.constraint(equalTo: directionPadContainer.trailingAnchor, constant: -20),
            homeButton.widthAnchor.constraint(equalToConstant: buttonSize),
            homeButton.heightAnchor.constraint(equalToConstant: buttonSize),
            homeButton.bottomAnchor.constraint(equalTo: directionPadContainer.bottomAnchor, constant: -20)
        ])
        
        // Media controls container constraints - same layout as Roku
        NSLayoutConstraint.activate([
            mediaControlsContainer.topAnchor.constraint(equalTo: directionPadContainer.bottomAnchor, constant: 8),
            mediaControlsContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            mediaControlsContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            
            mediaControlsTitle.topAnchor.constraint(equalTo: mediaControlsContainer.topAnchor, constant: 8),
            mediaControlsTitle.leadingAnchor.constraint(equalTo: mediaControlsContainer.leadingAnchor, constant: 12),
            mediaControlsTitle.trailingAnchor.constraint(equalTo: mediaControlsContainer.trailingAnchor, constant: -12),
            
            // Playback controls
            playPauseButton.topAnchor.constraint(equalTo: mediaControlsTitle.bottomAnchor, constant: 16),
            playPauseButton.centerXAnchor.constraint(equalTo: mediaControlsContainer.centerXAnchor),
            playPauseButton.widthAnchor.constraint(equalToConstant: buttonSize),
            playPauseButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            rewindButton.topAnchor.constraint(equalTo: mediaControlsTitle.bottomAnchor, constant: 16),
            rewindButton.trailingAnchor.constraint(equalTo: playPauseButton.leadingAnchor, constant: -20),
            rewindButton.widthAnchor.constraint(equalToConstant: buttonSize),
            rewindButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            forwardButton.topAnchor.constraint(equalTo: mediaControlsTitle.bottomAnchor, constant: 16),
            forwardButton.leadingAnchor.constraint(equalTo: playPauseButton.trailingAnchor, constant: 20),
            forwardButton.widthAnchor.constraint(equalToConstant: buttonSize),
            forwardButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            // Volume controls
            volumeUpButton.topAnchor.constraint(equalTo: playPauseButton.bottomAnchor, constant: 20),
            volumeUpButton.leadingAnchor.constraint(equalTo: mediaControlsContainer.leadingAnchor, constant: 20),
            volumeUpButton.widthAnchor.constraint(equalToConstant: buttonSize),
            volumeUpButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            volumeDownButton.topAnchor.constraint(equalTo: playPauseButton.bottomAnchor, constant: 20),
            volumeDownButton.centerXAnchor.constraint(equalTo: mediaControlsContainer.centerXAnchor),
            volumeDownButton.widthAnchor.constraint(equalToConstant: buttonSize),
            volumeDownButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            muteButton.topAnchor.constraint(equalTo: playPauseButton.bottomAnchor, constant: 20),
            muteButton.trailingAnchor.constraint(equalTo: mediaControlsContainer.trailingAnchor, constant: -20),
            muteButton.widthAnchor.constraint(equalToConstant: buttonSize),
            muteButton.heightAnchor.constraint(equalToConstant: buttonSize),
            muteButton.bottomAnchor.constraint(equalTo: mediaControlsContainer.bottomAnchor, constant: -16)
        ])
        
        // Quick actions container constraints
        NSLayoutConstraint.activate([
            quickActionsContainer.topAnchor.constraint(equalTo: mediaControlsContainer.bottomAnchor, constant: 8),
            quickActionsContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            quickActionsContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            quickActionsContainer.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            
            quickActionsTitle.topAnchor.constraint(equalTo: quickActionsContainer.topAnchor, constant: 8),
            quickActionsTitle.leadingAnchor.constraint(equalTo: quickActionsContainer.leadingAnchor, constant: 12),
            quickActionsTitle.trailingAnchor.constraint(equalTo: quickActionsContainer.trailingAnchor, constant: -12),
            
            // Power button
            powerButton.topAnchor.constraint(equalTo: quickActionsTitle.bottomAnchor, constant: 16),
            powerButton.leadingAnchor.constraint(equalTo: quickActionsContainer.leadingAnchor, constant: 20),
            powerButton.widthAnchor.constraint(equalToConstant: buttonSize),
            powerButton.heightAnchor.constraint(equalToConstant: buttonSize),
            powerButton.bottomAnchor.constraint(equalTo: quickActionsContainer.bottomAnchor, constant: -16),
            
            // Keyboard button
            keyboardButton.topAnchor.constraint(equalTo: quickActionsTitle.bottomAnchor, constant: 16),
            keyboardButton.trailingAnchor.constraint(equalTo: quickActionsContainer.trailingAnchor, constant: -20),
            keyboardButton.widthAnchor.constraint(equalToConstant: buttonSize),
            keyboardButton.heightAnchor.constraint(equalToConstant: buttonSize),
            keyboardButton.bottomAnchor.constraint(equalTo: quickActionsContainer.bottomAnchor, constant: -16)
        ])
    }
    
    private func setupRemoteManager() {
        // Set up remote manager callbacks
        remoteTVManager.remoteStateChanged = { [weak self] status in
            self?.handleRemoteStateChange(status)
        }
        
        remoteTVManager.pairingStateChanged = { [weak self] status in
            print("Pairing state changed: \(status)")
        }
    }
    
    private func handleRemoteStateChange(_ status: String) {
        print("AndroidTVRemoteViewController: Remote state changed - \(status)")
        
        // Update UI
        updateConnectionStatus(status)
        
        // Handle IP address changes
        if let newIP = extractIPAddress(from: status) {
            print("AndroidTVRemoteViewController: Found IP address in status - \(newIP)")
            initialConnectionIP = newIP
            AndroidTVCastManager.shared.setConnectedTV(ipAddress: newIP)
        }
        
        // Check if we're connected
        let isConnected = status.lowercased().contains("connected") ||
                         status.lowercased().contains("paired") ||
                         status.contains("Current runned app")
        
        if isConnected {
            // Ensure we have the latest IP
            if let ip = remoteTVManager.connectedHost ?? initialConnectionIP {
                print("AndroidTVRemoteViewController: Using latest IP - \(ip)")
                AndroidTVCastManager.shared.setConnectedTV(ipAddress: ip)
            }
        } else if status.contains("Error") || status.contains("disconnected") {
            print("AndroidTVRemoteViewController: Device disconnected - clearing cast manager")
            AndroidTVCastManager.shared.setConnectedTV(ipAddress: nil)
            initialConnectionIP = nil
        }
    }
    
    private func extractIPAddress(from status: String) -> String? {
        // Try to extract IP address from status string
        let pattern = #"(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})"#
        if let range = status.range(of: pattern, options: .regularExpression) {
            let ipAddress = String(status[range])
            print("AndroidTVRemoteViewController: Found IP address in text - \(ipAddress)")
            return ipAddress
        }
        return nil
    }
    
    private func updateConnectionStatus(_ status: String) {
        print("AndroidTVRemoteViewController: Connection status update - \(status)")
        statusLabel.text = status
        
        // Update connection indicator based on various success states
        let isConnected = status.lowercased().contains("connected") ||
                         status.lowercased().contains("paired") ||
                         status.contains("Current runned app")
        
        connectionStatusIndicator.backgroundColor = isConnected ? .systemGreen : .systemRed
        
        if !isConnected {
            print("AndroidTVRemoteViewController: Device disconnected")
        }
    }
    
    private func updateDeviceInfo() {
        // Placeholder - would be connected to actual Android TV device manager
        statusLabel.text = "Android TV Device (Placeholder)"
        connectionStatusIndicator.backgroundColor = .systemRed
    }
    
    // MARK: - Button Actions
    @objc private func connectionButtonTapped() {
        // Create and show connection alert directly
        let connectionAlert = ConnectionAlert(frame: view.bounds)
        connectionAlert.configure(for: .ipAddress)
        
        connectionAlert.submitButton.addTarget(self, action: #selector(connectToManualIP(_:)), for: .touchUpInside)
        connectionAlert.cancelButton.addTarget(self, action: #selector(dismissConnectionAlert(_:)), for: .touchUpInside)
        
        connectionAlert.show(in: view)
    }
    
    @objc private func dismissConnectionAlert(_ sender: UIButton) {
        if let alert = sender.superview?.superview?.superview as? ConnectionAlert {
            alert.hide()
        }
    }
    
    @objc private func connectToManualIP(_ sender: UIButton) {
        guard let alert = sender.superview?.superview?.superview as? ConnectionAlert else {
            return
        }
        
        let ipAddressText = alert.getText()
        if ipAddressText.isEmpty {
            return
        }
        
        // Hide the alert
        alert.hide {
            // Connect to the device
            let remoteTVManager = RemoteTVManager()
            remoteTVManager.connect(host: ipAddressText)
            
            // Update the initial connection IP
            self.initialConnectionIP = ipAddressText
        }
    }
    
    @objc private func castingButtonTapped() {
        // Create action sheet for casting options (ONLY show these two options)
        let actionSheet = UIAlertController(
            title: "Casting Options",
            message: "Select a casting option",
            preferredStyle: .actionSheet
        )
        
        // Add Gallery Casting option
        // actionSheet.addAction(UIAlertAction(title: "Gallery Casting", style: .default) { [weak self] _ in
        //     // Present Gallery Casting view controller
        //     let galleryCastVC = AndroidTVGalleryCastViewController()
        //     self?.navigationController?.pushViewController(galleryCastVC, animated: true)
        // })
        
        // Add Link Casting option
        actionSheet.addAction(UIAlertAction(title: "Link Casting", style: .default) { [weak self] _ in
            // Placeholder for link casting functionality
            let alert = UIAlertController(
                title: "Link Casting",
                message: "Link casting functionality will be implemented in a future version.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            self?.present(alert, animated: true)
        })
        
        // Add cancel option
        actionSheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        // For iPad support
        if let popoverController = actionSheet.popoverPresentationController {
            popoverController.barButtonItem = castingButton
        }
        
        present(actionSheet, animated: true)
    }
    
    // Add a method to verify cast manager state
    private func verifyCastManagerState() {
        if let ip = initialConnectionIP {
            print("AndroidTVRemoteViewController: Verifying cast manager state with IP - \(ip)")
            AndroidTVCastManager.shared.setConnectedTV(ipAddress: ip)
        }
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Verify cast manager state when view appears
        verifyCastManagerState()
    }
} 