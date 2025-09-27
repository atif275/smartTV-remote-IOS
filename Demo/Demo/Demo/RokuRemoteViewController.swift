import UIKit

class RokuRemoteViewController: UIViewController {
    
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
    private let rokuPurple = UIColor.rokuPurple
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        updateDeviceInfo()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        // Update device info when view appears
        updateDeviceInfo()
        
        // If no device is connected, show an alert
        if RokuDeviceManager.shared.selectedDevice == nil {
            let alert = UIAlertController(
                title: "No Device Connected",
                message: "Please connect to a Roku device to use the remote.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "Connect", style: .default) { [weak self] _ in
                let discoveryVC = RokuDeviceDiscoveryViewController()
                self?.navigationController?.pushViewController(discoveryVC, animated: true)
            })
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
            present(alert, animated: true)
        }
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .primaryBackground
        
        // Set up navigation bar
        title = "Remote Control"
        navigationController?.navigationBar.prefersLargeTitles = false
        navigationItem.rightBarButtonItem = connectionButton
        navigationItem.leftBarButtonItem = castingButton
        
        // Configure status view
        statusView.backgroundColor = .secondaryBackground
        statusView.layer.cornerRadius = 8
        statusView.layer.borderWidth = 1
        statusView.layer.borderColor = UIColor(white: 0, alpha: 0.1).cgColor
        
        statusLabel.text = "Not connected to Roku device"
        statusLabel.font = UIFont.systemFont(ofSize: 12)
        statusLabel.textColor = .secondaryText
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
            $0.backgroundColor = .secondaryBackground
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
            $0.backgroundColor = rokuPurple.withAlphaComponent(0.1)
            $0.setTitleColor(rokuPurple, for: .normal)
            $0.layer.cornerRadius = 25
            $0.layer.shadowColor = UIColor.black.cgColor
            $0.layer.shadowOffset = CGSize(width: 0, height: 2)
            $0.layer.shadowRadius = 2
            $0.layer.shadowOpacity = 0.1
        }
        
        // Make select button stand out
        selectButton.backgroundColor = rokuPurple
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
            $0.backgroundColor = rokuPurple.withAlphaComponent(0.1)
            $0.setTitleColor(rokuPurple, for: .normal)
            $0.layer.cornerRadius = 25
            $0.layer.shadowColor = UIColor.black.cgColor
            $0.layer.shadowOffset = CGSize(width: 0, height: 2)
            $0.layer.shadowRadius = 2
            $0.layer.shadowOpacity = 0.1
        }
        
        // Make play/pause button stand out
        playPauseButton.backgroundColor = rokuPurple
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
            $0.backgroundColor = rokuPurple.withAlphaComponent(0.1)
            $0.setTitleColor(rokuPurple, for: .normal)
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
        keyboardButton.tintColor = rokuPurple
        
        // Add actions
        upButton.addTarget(self, action: #selector(upButtonTapped), for: .touchUpInside)
        downButton.addTarget(self, action: #selector(downButtonTapped), for: .touchUpInside)
        leftButton.addTarget(self, action: #selector(leftButtonTapped), for: .touchUpInside)
        rightButton.addTarget(self, action: #selector(rightButtonTapped), for: .touchUpInside)
        selectButton.addTarget(self, action: #selector(selectButtonTapped), for: .touchUpInside)
        backButton.addTarget(self, action: #selector(backButtonTapped), for: .touchUpInside)
        homeButton.addTarget(self, action: #selector(homeButtonTapped), for: .touchUpInside)
        
        playPauseButton.addTarget(self, action: #selector(playPauseButtonTapped), for: .touchUpInside)
        rewindButton.addTarget(self, action: #selector(rewindButtonTapped), for: .touchUpInside)
        forwardButton.addTarget(self, action: #selector(forwardButtonTapped), for: .touchUpInside)
        volumeUpButton.addTarget(self, action: #selector(volumeUpButtonTapped), for: .touchUpInside)
        volumeDownButton.addTarget(self, action: #selector(volumeDownButtonTapped), for: .touchUpInside)
        muteButton.addTarget(self, action: #selector(muteButtonTapped), for: .touchUpInside)
        
        powerButton.addTarget(self, action: #selector(powerButtonTapped), for: .touchUpInside)
        keyboardButton.addTarget(self, action: #selector(keyboardButtonTapped), for: .touchUpInside)
        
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
        label.textColor = .secondaryText
        label.textAlignment = .left
    }
    
    private func setupConstraints() {
        // Status view constraints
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
        let buttonDistance: CGFloat = 60
        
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
        
        // Media controls container constraints
        NSLayoutConstraint.activate([
            mediaControlsContainer.topAnchor.constraint(equalTo: directionPadContainer.bottomAnchor, constant: 8),
            mediaControlsContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            mediaControlsContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            
            mediaControlsTitle.topAnchor.constraint(equalTo: mediaControlsContainer.topAnchor, constant: 8),
            mediaControlsTitle.leadingAnchor.constraint(equalTo: mediaControlsContainer.leadingAnchor, constant: 12),
            mediaControlsTitle.trailingAnchor.constraint(equalTo: mediaControlsContainer.trailingAnchor, constant: -12)
        ])
        
        // Media control buttons constraints
        NSLayoutConstraint.activate([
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
    
    private func updateDeviceInfo() {
        if let device = RokuDeviceManager.shared.selectedDevice {
            statusLabel.text = "\(device.name) • \(device.model) • \(device.ipAddress)"
            connectionStatusIndicator.backgroundColor = RokuDeviceManager.shared.isConnected ? .systemGreen : .systemRed
        } else {
            statusLabel.text = "Not connected to Roku device"
            connectionStatusIndicator.backgroundColor = .systemRed
        }
    }
    
    // MARK: - Button Actions
    @objc private func connectionButtonTapped() {
        let discoveryVC = RokuDeviceDiscoveryViewController()
        navigationController?.pushViewController(discoveryVC, animated: true)
    }
    
    @objc private func castingButtonTapped() {
        // Create action sheet for casting options
        let actionSheet = UIAlertController(
            title: "Casting Options",
            message: "Select a casting option",
            preferredStyle: .actionSheet
        )
        
        // Add Gallery Casting option
        actionSheet.addAction(UIAlertAction(title: "Gallery Casting", style: .default) { [weak self] _ in
            // Present Gallery Casting view controller
            let galleryCastVC = RokuGalleryCastViewController()
            self?.navigationController?.pushViewController(galleryCastVC, animated: true)
        })
        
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
    
    @objc private func upButtonTapped() {
        sendKeyPress(.up)
    }
    
    @objc private func downButtonTapped() {
        sendKeyPress(.down)
    }
    
    @objc private func leftButtonTapped() {
        sendKeyPress(.left)
    }
    
    @objc private func rightButtonTapped() {
        sendKeyPress(.right)
    }
    
    @objc private func selectButtonTapped() {
        sendKeyPress(.select)
    }
    
    @objc private func backButtonTapped() {
        sendKeyPress(.back)
    }
    
    @objc private func homeButtonTapped() {
        sendKeyPress(.home)
    }
    
    @objc private func playPauseButtonTapped() {
        sendKeyPress(.play)
    }
    
    @objc private func rewindButtonTapped() {
        sendKeyPress(.rev)
    }
    
    @objc private func forwardButtonTapped() {
        sendKeyPress(.fwd)
    }
    
    @objc private func volumeUpButtonTapped() {
        sendKeyPress(.volumeUp)
    }
    
    @objc private func volumeDownButtonTapped() {
        sendKeyPress(.volumeDown)
    }
    
    @objc private func muteButtonTapped() {
        sendKeyPress(.volumeMute)
    }
    
    @objc private func powerButtonTapped() {
        sendKeyPress(.powerOff)
    }
    
    @objc private func keyboardButtonTapped() {
        showKeyboard()
    }
    
    // MARK: - Helper Methods
    private func sendKeyPress(_ key: RokuKeypress) {
        // Add haptic feedback
        let feedbackGenerator = UIImpactFeedbackGenerator(style: .medium)
        feedbackGenerator.prepare()
        feedbackGenerator.impactOccurred()
        
        // Send keypress to Roku device
        RokuDeviceManager.shared.sendKeyPress(key)
        
        // Animate button press
        animateButtonPress(for: key)
    }
    
    private func animateButtonPress(for key: RokuKeypress) {
        var button: UIButton?
        
        switch key {
        case .up: button = upButton
        case .down: button = downButton
        case .left: button = leftButton
        case .right: button = rightButton
        case .select: button = selectButton
        case .back: button = backButton
        case .home: button = homeButton
        case .play, .pause: button = playPauseButton
        case .rev: button = rewindButton
        case .fwd: button = forwardButton
        case .volumeUp: button = volumeUpButton
        case .volumeDown: button = volumeDownButton
        case .volumeMute: button = muteButton
        case .powerOff: button = powerButton
        default: break
        }
        
        UIView.animate(withDuration: 0.1, animations: {
            button?.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
            button?.alpha = 0.7
        }) { _ in
            UIView.animate(withDuration: 0.1) {
                button?.transform = .identity
                button?.alpha = 1.0
            }
        }
    }
    
    private func showKeyboard() {
        // Check if device is connected
        guard RokuDeviceManager.shared.selectedDevice != nil, RokuDeviceManager.shared.isConnected else {
            let alert = UIAlertController(
                title: "Not Connected",
                message: "Please connect to a Roku device to use the keyboard.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        // Create and show keyboard overlay
        let keyboardOverlay = RokuKeyboardOverlay(frame: view.bounds)
        keyboardOverlay.delegate = self
        keyboardOverlay.show(in: view)
    }
}

// MARK: - RokuKeyboardOverlayDelegate
extension RokuRemoteViewController: RokuKeyboardOverlayDelegate {
    func keyboardOverlay(_ overlay: RokuKeyboardOverlay, didSubmitText text: String) {
        // Send text to Roku device
        RokuDeviceManager.shared.sendText(text)
    }
    
    func keyboardOverlayDidCancel(_ overlay: RokuKeyboardOverlay) {
        // Nothing to do here
    }
    
    func keyboardOverlayDidRequestClear(_ overlay: RokuKeyboardOverlay) {
        // Send multiple backspace keypresses to clear the field on the Roku device
        for _ in 0..<20 {
            RokuDeviceManager.shared.sendKeyPress(.backspace)
            // Small delay between keypresses
            Thread.sleep(forTimeInterval: 0.05)
        }
    }
} 