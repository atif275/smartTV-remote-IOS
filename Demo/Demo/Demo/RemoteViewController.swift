import UIKit

class RemoteViewController: UIViewController {
    // MARK: - Properties
    private let remoteManager = RemoteTVManager()
    private var groupManager: GroupRemoteManager?
    private let contentView = UIView()
    
    // Connection status check timer
    private var connectionCheckTimer: Timer?
    
    // MARK: - UI Components
    private let statusView = StatusView()
    
    // Remote control sections
    private let directionPadContainer = UIView()
    private let directionPad = DirectionPadView()
    
    private let mediaControlsContainer = UIView()
    private let mediaControls = MediaControlView()
    
    private let navigationButtonsContainer = UIView()
    private let backButton = UIComponents.RemoteButton(style: .circular)
    private let homeButton = UIComponents.RemoteButton(style: .circular)
    private let keypadButton = UIComponents.RemoteButton(style: .circular)
    private let powerButton = UIComponents.RemoteButton(style: .circular)
    
    // Connection alert
    private var connectionAlert: ConnectionAlert?
    
    // Connection status indicator
    private let connectionStatusIndicator: UIView = {
        let view = UIView()
        view.backgroundColor = .systemRed
        view.layer.cornerRadius = 6
        view.clipsToBounds = true
        
        // Add pulse animation
        let pulseAnimation = CABasicAnimation(keyPath: "opacity")
        pulseAnimation.duration = 1.5
        pulseAnimation.fromValue = 1.0
        pulseAnimation.toValue = 0.6
        pulseAnimation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pulseAnimation.autoreverses = true
        pulseAnimation.repeatCount = .greatestFiniteMagnitude
        view.layer.add(pulseAnimation, forKey: "pulse")
        
        return view
    }()
    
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
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupConstraints()
        setupActions()
        setupRemoteManager()
        
        // Set up navigation bar
        title = "Remote Control"
        navigationController?.navigationBar.prefersLargeTitles = false
        navigationItem.rightBarButtonItem = connectionButton
        navigationItem.leftBarButtonItem = castingButton
        
        // Add tap gesture to dismiss keyboard
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapGesture.cancelsTouchesInView = false
        view.addGestureRecognizer(tapGesture)
        
        // Start connection status check timer
        startConnectionStatusCheckTimer()
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        // Update connection status based on current state
        _ = updateConnectionStatus(connected: isConnected)
        
        // Navigate to discovery page if not connected
        if !isConnected {
            // Only show the discovery page on first launch or when explicitly requested
            // to avoid creating navigation loops
            if !UserDefaults.standard.bool(forKey: "hasShownInitialConnectionScreen") {
                UserDefaults.standard.set(true, forKey: "hasShownInitialConnectionScreen")
                let discoveryVC = AndroidTVDeviceDiscoveryViewController()
                navigationController?.pushViewController(discoveryVC, animated: true)
            }
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        
        // Stop the timer when the view disappears
        stopConnectionStatusCheckTimer()
    }
    
    // MARK: - Connection Status Check Timer
    private func startConnectionStatusCheckTimer() {
        // Stop any existing timer
        stopConnectionStatusCheckTimer()
        
        // Create a new timer that fires every 2 seconds
        connectionCheckTimer = Timer.scheduledTimer(
            timeInterval: 2.0,
            target: self,
            selector: #selector(checkConnectionStatus),
            userInfo: nil,
            repeats: true
        )
    }
    
    private func stopConnectionStatusCheckTimer() {
        connectionCheckTimer?.invalidate()
        connectionCheckTimer = nil
    }
    
    @objc private func checkConnectionStatus() {
        // Get the current connection status
        let isConnected = self.isConnected
        
        // Update UI based on current connection status
        if updateConnectionStatus(connected: isConnected) {
            print("Connection status check: \(isConnected ? "connected" : "disconnected")")
            
            // If the UI shows connected but we don't think it's connected, update the manager
            if isConnected && connectionStatusIndicator.backgroundColor == .systemGreen {
                if let groupManager = groupManager {
                    // We're in group mode, no need to update
                } else {
                    remoteManager.updateConnectionStatus(connected: true)
                }
            }
        }
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .primaryBackground
        
        // Configure container views with styling
        [directionPadContainer, mediaControlsContainer, navigationButtonsContainer].forEach {
            $0.backgroundColor = .primaryBackground
            $0.layer.cornerRadius = 12
            $0.layer.shadowColor = UIColor.black.cgColor
            $0.layer.shadowOffset = CGSize(width: 0, height: 2)
            $0.layer.shadowRadius = 4
            $0.layer.shadowOpacity = 0.1
        }
        
        // Configure section titles
        let directionPadTitle = createSectionTitle(text: "Navigation")
        let mediaControlsTitle = createSectionTitle(text: "Media Controls")
        let navigationButtonsTitle = createSectionTitle(text: "Quick Actions")
        
        // Configure remote buttons
        backButton.setImage(UIImage(systemName: "arrow.backward"), for: .normal)
        homeButton.setImage(UIImage(systemName: "house.fill"), for: .normal)
        keypadButton.setImage(UIImage(systemName: "keyboard"), for: .normal)
        powerButton.setImage(UIImage(systemName: "power"), for: .normal)
        powerButton.backgroundColor = .systemRed
        
        // Configure status view
        statusView.updateStatus(type: .info, message: "Not connected to Android TV")
        
        // Add all views to the hierarchy
        [statusView, directionPadContainer, mediaControlsContainer, navigationButtonsContainer].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        
        // Add section titles and components to containers
        directionPadContainer.addSubview(directionPadTitle)
        directionPadContainer.addSubview(directionPad)
        
        mediaControlsContainer.addSubview(mediaControlsTitle)
        mediaControlsContainer.addSubview(mediaControls)
        
        navigationButtonsContainer.addSubview(navigationButtonsTitle)
        [backButton, homeButton, keypadButton, powerButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            navigationButtonsContainer.addSubview($0)
        }
        
        // Add connection status indicator to status view
        statusView.addSubview(connectionStatusIndicator)
        connectionStatusIndicator.translatesAutoresizingMaskIntoConstraints = false
        
        // Set up translatesAutoresizingMaskIntoConstraints
        [directionPad, mediaControls, 
         directionPadTitle, mediaControlsTitle, navigationButtonsTitle].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
    }
    
    private func createSectionTitle(text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
        label.textColor = .secondaryText
        label.textAlignment = .left
        return label
    }
    
    // MARK: - Setup Constraints
    private func setupConstraints() {
        // Status view constraints - make it more compact
        NSLayoutConstraint.activate([
            statusView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            statusView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            statusView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            statusView.heightAnchor.constraint(equalToConstant: 40)
        ])
        
        // Connection status indicator constraints
        NSLayoutConstraint.activate([
            connectionStatusIndicator.trailingAnchor.constraint(equalTo: statusView.trailingAnchor, constant: -16),
            connectionStatusIndicator.centerYAnchor.constraint(equalTo: statusView.centerYAnchor),
            connectionStatusIndicator.widthAnchor.constraint(equalToConstant: 12),
            connectionStatusIndicator.heightAnchor.constraint(equalToConstant: 12)
        ])
        
        // Direction pad container constraints - make it more compact
        let directionPadTitle = directionPadContainer.subviews.first(where: { $0 is UILabel }) as! UILabel
        NSLayoutConstraint.activate([
            directionPadContainer.topAnchor.constraint(equalTo: statusView.bottomAnchor, constant: 8),
            directionPadContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            directionPadContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            
            directionPadTitle.topAnchor.constraint(equalTo: directionPadContainer.topAnchor, constant: 8),
            directionPadTitle.leadingAnchor.constraint(equalTo: directionPadContainer.leadingAnchor, constant: 12),
            directionPadTitle.trailingAnchor.constraint(equalTo: directionPadContainer.trailingAnchor, constant: -12),
            
            directionPad.topAnchor.constraint(equalTo: directionPadTitle.bottomAnchor, constant: 8),
            directionPad.centerXAnchor.constraint(equalTo: directionPadContainer.centerXAnchor),
            directionPad.widthAnchor.constraint(equalToConstant: 200),
            directionPad.heightAnchor.constraint(equalToConstant: 200),
            directionPad.bottomAnchor.constraint(equalTo: directionPadContainer.bottomAnchor, constant: -8)
        ])
        
        // Media controls container constraints - make it more compact
        let mediaControlsTitle = mediaControlsContainer.subviews.first(where: { $0 is UILabel }) as! UILabel
        NSLayoutConstraint.activate([
            mediaControlsContainer.topAnchor.constraint(equalTo: directionPadContainer.bottomAnchor, constant: 8),
            mediaControlsContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            mediaControlsContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            
            mediaControlsTitle.topAnchor.constraint(equalTo: mediaControlsContainer.topAnchor, constant: 8),
            mediaControlsTitle.leadingAnchor.constraint(equalTo: mediaControlsContainer.leadingAnchor, constant: 12),
            mediaControlsTitle.trailingAnchor.constraint(equalTo: mediaControlsContainer.trailingAnchor, constant: -12),
            
            mediaControls.topAnchor.constraint(equalTo: mediaControlsTitle.bottomAnchor, constant: 8),
            mediaControls.leadingAnchor.constraint(equalTo: mediaControlsContainer.leadingAnchor, constant: 12),
            mediaControls.trailingAnchor.constraint(equalTo: mediaControlsContainer.trailingAnchor, constant: -12),
            mediaControls.heightAnchor.constraint(equalToConstant: 150),
            mediaControls.bottomAnchor.constraint(equalTo: mediaControlsContainer.bottomAnchor, constant: -8)
        ])
        
        // Navigation buttons container constraints - make it more compact
        let navigationButtonsTitle = navigationButtonsContainer.subviews.first(where: { $0 is UILabel }) as! UILabel
        NSLayoutConstraint.activate([
            navigationButtonsContainer.topAnchor.constraint(equalTo: mediaControlsContainer.bottomAnchor, constant: 8),
            navigationButtonsContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            navigationButtonsContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            navigationButtonsContainer.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            
            navigationButtonsTitle.topAnchor.constraint(equalTo: navigationButtonsContainer.topAnchor, constant: 8),
            navigationButtonsTitle.leadingAnchor.constraint(equalTo: navigationButtonsContainer.leadingAnchor, constant: 12),
            navigationButtonsTitle.trailingAnchor.constraint(equalTo: navigationButtonsContainer.trailingAnchor, constant: -12),
        ])
        
        // Quick action buttons - evenly spaced across the container width
        let buttonSize: CGFloat = 50
        
        // Create a stack view for the buttons to help with even spacing
        let buttonsStackView = UIStackView(arrangedSubviews: [backButton, homeButton, keypadButton, powerButton])
        buttonsStackView.axis = .horizontal
        buttonsStackView.distribution = .equalSpacing
        buttonsStackView.alignment = .center
        buttonsStackView.backgroundColor = .clear
        buttonsStackView.translatesAutoresizingMaskIntoConstraints = false
        navigationButtonsContainer.addSubview(buttonsStackView)
        
        NSLayoutConstraint.activate([
            buttonsStackView.topAnchor.constraint(equalTo: navigationButtonsTitle.bottomAnchor, constant: 12),
            buttonsStackView.leadingAnchor.constraint(equalTo: navigationButtonsContainer.leadingAnchor, constant: 24),
            buttonsStackView.trailingAnchor.constraint(equalTo: navigationButtonsContainer.trailingAnchor, constant: -24),
            buttonsStackView.bottomAnchor.constraint(equalTo: navigationButtonsContainer.bottomAnchor, constant: -12),
            
            // Set equal sizes for all buttons
            backButton.widthAnchor.constraint(equalToConstant: buttonSize),
            backButton.heightAnchor.constraint(equalToConstant: buttonSize),
            homeButton.widthAnchor.constraint(equalToConstant: buttonSize),
            homeButton.heightAnchor.constraint(equalToConstant: buttonSize),
            keypadButton.widthAnchor.constraint(equalToConstant: buttonSize),
            keypadButton.heightAnchor.constraint(equalToConstant: buttonSize),
            powerButton.widthAnchor.constraint(equalToConstant: buttonSize),
            powerButton.heightAnchor.constraint(equalToConstant: buttonSize)
        ])
    }
    
    // MARK: - Setup Actions
    private func setupActions() {
        // Direction pad actions
        directionPad.upButton.addTarget(self, action: #selector(upButtonTapped), for: .touchUpInside)
        directionPad.downButton.addTarget(self, action: #selector(downButtonTapped), for: .touchUpInside)
        directionPad.leftButton.addTarget(self, action: #selector(leftButtonTapped), for: .touchUpInside)
        directionPad.rightButton.addTarget(self, action: #selector(rightButtonTapped), for: .touchUpInside)
        directionPad.centerButton.addTarget(self, action: #selector(okButtonTapped), for: .touchUpInside)
        
        // Media control actions
        mediaControls.volumeUpButton.addTarget(self, action: #selector(volumeUpButtonTapped), for: .touchUpInside)
        mediaControls.volumeDownButton.addTarget(self, action: #selector(volumeDownButtonTapped), for: .touchUpInside)
        mediaControls.playPauseButton.addTarget(self, action: #selector(playPauseButtonTapped), for: .touchUpInside)
        mediaControls.muteButton.addTarget(self, action: #selector(muteButtonTapped), for: .touchUpInside)
        mediaControls.rewindButton.addTarget(self, action: #selector(rewindButtonTapped), for: .touchUpInside)
        mediaControls.forwardButton.addTarget(self, action: #selector(forwardButtonTapped), for: .touchUpInside)
        
        // Additional button actions
        backButton.addTarget(self, action: #selector(backButtonTapped), for: .touchUpInside)
        homeButton.addTarget(self, action: #selector(homeButtonTapped), for: .touchUpInside)
        keypadButton.addTarget(self, action: #selector(keypadButtonTapped), for: .touchUpInside)
        powerButton.addTarget(self, action: #selector(powerButtonTapped), for: .touchUpInside)
    }
    
    // MARK: - Setup Remote Manager
    private func setupRemoteManager() {
        remoteManager.pairingStateChanged = { [weak self] state in
            DispatchQueue.main.async {
                print("Pairing state changed: \(state)")
                
                if state == "Waiting Code" {
                    self?.statusView.updateStatus(type: .info, message: "Please enter the pairing code shown on your TV")
                    // Show pairing code alert
                    self?.showPairingCodeAlert()
                } else if state.contains("Error") {
                    self?.statusView.updateStatus(type: .error, message: "Pairing error: \(state)")
                } else if state.contains("Paired") || state.contains("Success Paired") {
                    self?.statusView.updateStatus(type: .success, message: "Successfully paired with Android TV")
                    // Update connection status to connected when successfully paired
                    _ = self?.updateConnectionStatus(connected: true)
                } else {
                    self?.statusView.updateStatus(type: .info, message: "Pairing state: \(state)")
                }
            }
        }
        
        remoteManager.remoteStateChanged = { [weak self] state in
            DispatchQueue.main.async {
                print("Remote state changed: \(state)")
                
                if state.contains("Error") {
                    self?.statusView.updateStatus(type: .error, message: "Connection failed. Please check network settings.")
                    _ = self?.updateConnectionStatus(connected: false)
                } else if state.lowercased().contains("connected") || state.lowercased().contains("paired") {
                    self?.statusView.updateStatus(type: .success, message: "Successfully connected to Android TV")
                    _ = self?.updateConnectionStatus(connected: true)
                } else if state.contains("Disconnected") {
                    self?.statusView.updateStatus(type: .info, message: "Disconnected from Android TV")
                    _ = self?.updateConnectionStatus(connected: false)
                } else {
                    self?.statusView.updateStatus(type: .connecting, message: "Attempting to connect...")
                }
                
                // Force update the connection status based on the manager's state
                _ = self?.updateConnectionStatus(connected: self?.remoteManager.isConnected ?? false)
            }
        }
    }
    
    // MARK: - Connection Status Methods
    private func updateConnectionStatus(connected: Bool) -> Bool {
        // Check if the status has changed
        let statusIndicatorIsGreen = connectionStatusIndicator.backgroundColor == .systemGreen
        let statusChanged = (connected && !statusIndicatorIsGreen) || (!connected && statusIndicatorIsGreen)
        
        if statusChanged {
            print("Updating UI connection status to: \(connected ? "connected" : "disconnected")")
            
            // Update connection status indicator
            UIView.animate(withDuration: 0.3) {
                self.connectionStatusIndicator.backgroundColor = connected ? .systemGreen : .systemRed
            }
            
            // Update connection button icon
            let iconName = connected ? "antenna.radiowaves.left.and.right.circle.fill" : "antenna.radiowaves.left.and.right"
            connectionButton.image = UIImage(systemName: iconName)
            
            // Enable/disable remote buttons based on connection status
            let buttons: [UIButton] = [
                directionPad.upButton, directionPad.downButton, directionPad.leftButton, 
                directionPad.rightButton, directionPad.centerButton,
                mediaControls.volumeUpButton, mediaControls.volumeDownButton, 
                mediaControls.playPauseButton, mediaControls.muteButton,
                mediaControls.rewindButton, mediaControls.forwardButton,
                backButton, homeButton, keypadButton, powerButton
            ]
            
            buttons.forEach { $0.isEnabled = connected }
            
            // Update status message if needed
            if connected {
                if let groupManager = groupManager {
                    // Group connection
                    let deviceCount = groupManager.connectedDeviceCount
                    statusView.updateStatus(type: .success, message: "Successfully connected to \(deviceCount) Android TV device(s)")
                } else {
                    // Single device connection
                    statusView.updateStatus(type: .success, message: "Successfully connected to Android TV")
                }
            } else if statusView.statusLabel.text?.contains("Successfully connected") == true {
                statusView.updateStatus(type: .info, message: "Not connected to Android TV")
            }
        }
        
        return statusChanged
    }
    
    // MARK: - Connection Button Action
    @objc private func connectionButtonTapped() {
        if isConnected {
            // Show disconnect option if connected
            let alertController = UIAlertController(
                title: "Android TV Connection",
                message: "You are currently connected to Android TV",
                preferredStyle: .actionSheet
            )
            
            alertController.addAction(UIAlertAction(title: "Disconnect", style: .destructive) { [weak self] _ in
                self?.disconnectFromTV()
            })
            
            alertController.addAction(UIAlertAction(title: "Connect to Different TV", style: .default) { [weak self] _ in
                self?.disconnectFromTV()
                self?.showConnectionOptionsAlert()
            })
            
            alertController.addAction(UIAlertAction(title: "Cancel", style: .cancel))
            
            // For iPad support
            if let popoverController = alertController.popoverPresentationController {
                popoverController.barButtonItem = connectionButton
            }
            
            present(alertController, animated: true)
        } else {
            // Show connection options
            showConnectionOptionsAlert()
        }
    }
    
    private func showConnectionOptionsAlert() {
        let alertController = UIAlertController(
            title: "Connect to Android TV",
            message: "Choose a connection method",
            preferredStyle: .actionSheet
        )
        
        // Add option to manually enter IP address
        alertController.addAction(UIAlertAction(title: "Enter IP Address Manually", style: .default) { [weak self] _ in
            self?.showConnectionAlert()
        })
        
        // Add option to use the discovery page
        alertController.addAction(UIAlertAction(title: "Use Discovery Page", style: .default) { [weak self] _ in
            let discoveryVC = AndroidTVDeviceDiscoveryViewController()
            self?.navigationController?.pushViewController(discoveryVC, animated: true)
        })
        
        // Add option for group connection
        alertController.addAction(UIAlertAction(title: "Group Connection", style: .default) { [weak self] _ in
            let groupVC = GroupConnectionViewController()
            self?.navigationController?.pushViewController(groupVC, animated: true)
        })
        
        alertController.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        // For iPad support
        if let popoverController = alertController.popoverPresentationController {
            popoverController.barButtonItem = connectionButton
        }
        
        present(alertController, animated: true)
    }
    
    private func disconnectFromTV() {
        if let groupManager = groupManager {
            // Disconnect from all devices in the group
            groupManager.disconnectAll()
            self.groupManager = nil
        } else {
            // Disconnect from single device
            remoteManager.disconnect()
        }
        
        _ = updateConnectionStatus(connected: false)
        statusView.updateStatus(type: .info, message: "Disconnected from Android TV")
    }
    
    // MARK: - Connection Alert Methods
    @objc private func showConnectionAlert() {
        // Create and configure the connection alert
        let alert = ConnectionAlert(frame: view.bounds)
        alert.configure(for: .ipAddress, defaultValue: "192.168.0.119")
        
        // Set up button actions
        alert.submitButton.addTarget(self, action: #selector(connectWithAlert(_:)), for: .touchUpInside)
        alert.cancelButton.addTarget(self, action: #selector(dismissConnectionAlert(_:)), for: .touchUpInside)
        
        // Show the alert
        alert.show(in: view)
        
        // Store reference to the alert
        connectionAlert = alert
    }
    
    private func showPairingCodeAlert() {
        // Create and configure the pairing code alert
        let alert = ConnectionAlert(frame: view.bounds)
        alert.configure(for: .pairingCode)
        
        // Set up button actions
        alert.submitButton.addTarget(self, action: #selector(sendPairingCode(_:)), for: .touchUpInside)
        alert.cancelButton.addTarget(self, action: #selector(dismissConnectionAlert(_:)), for: .touchUpInside)
        
        // Show the alert
        alert.show(in: view)
        
        // Store reference to the alert
        connectionAlert = alert
    }
    
    @objc private func connectWithAlert(_ sender: UIButton) {
        guard let alert = connectionAlert else { return }
        
        let ipAddress = alert.getText().trimmingCharacters(in: .whitespacesAndNewlines)
        if !ipAddress.isEmpty {
            // Hide the alert
            alert.hide {
                // Connect to the TV
                self.statusView.updateStatus(type: .connecting, message: "Attempting to connect to \(ipAddress)...")
                
                // Start with disconnected status
                _ = self.updateConnectionStatus(connected: false)
                
                // Connect to the TV
                self.remoteManager.connect(host: ipAddress)
                
                // Schedule a check after a short delay to ensure UI is updated
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    print("Scheduled connection status check: \(self.remoteManager.isConnected ? "connected" : "disconnected")")
                    _ = self.updateConnectionStatus(connected: self.remoteManager.isConnected)
                }
            }
        } else {
            // Show error if IP is empty
            self.statusView.updateStatus(type: .warning, message: "Please enter a valid IP address")
        }
    }
    
    @objc private func sendPairingCode(_ sender: UIButton) {
        guard let alert = connectionAlert else { return }
        
        let code = alert.getText().trimmingCharacters(in: .whitespacesAndNewlines)
        if !code.isEmpty {
            // Hide the alert
            alert.hide {
                // Send the pairing code
                self.remoteManager.sendCode(code: code)
            }
        } else {
            // Show error if code is empty
            self.statusView.updateStatus(type: .warning, message: "Please enter the pairing code shown on your TV")
        }
    }
    
    @objc private func dismissConnectionAlert(_ sender: UIButton) {
        connectionAlert?.hide()
    }
    
    // MARK: - Action Methods
    @objc private func upButtonTapped() {
        sendCommand(.up)
    }
    
    @objc private func downButtonTapped() {
        sendCommand(.down)
    }
    
    @objc private func leftButtonTapped() {
        sendCommand(.left)
    }
    
    @objc private func rightButtonTapped() {
        sendCommand(.right)
    }
    
    @objc private func okButtonTapped() {
        sendCommand(.ok)
    }
    
    @objc private func volumeUpButtonTapped() {
        sendCommand(.volumeUp)
    }
    
    @objc private func volumeDownButtonTapped() {
        sendCommand(.volumeDown)
    }
    
    @objc private func playPauseButtonTapped() {
        sendCommand(.playPause)
    }
    
    @objc private func muteButtonTapped() {
        sendCommand(.mute)
    }
    
    @objc private func rewindButtonTapped() {
        sendCommand(.rewind)
    }
    
    @objc private func forwardButtonTapped() {
        sendCommand(.forward)
    }
    
    @objc private func backButtonTapped() {
        sendCommand(.back)
    }
    
    @objc private func homeButtonTapped() {
        sendCommand(.home)
    }
    
    @objc private func keypadButtonTapped() {
        sendCommand(.keyboard)
    }
    
    @objc private func powerButtonTapped() {
        sendCommand(.power)
    }
    
    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }
    
    // Helper method to send commands to either single or group manager
    private func sendCommand(_ command: RemoteCommand) {
        if let groupManager = groupManager {
            // Send to all devices in the group
            groupManager.sendCommand(command)
        } else {
            // Send to single device
            switch command {
            case .up:
                remoteManager.up()
            case .down:
                remoteManager.down()
            case .left:
                remoteManager.left()
            case .right:
                remoteManager.right()
            case .ok:
                remoteManager.ok()
            case .back:
                remoteManager.back()
            case .home:
                remoteManager.home()
            case .volumeUp:
                remoteManager.volUp()
            case .volumeDown:
                remoteManager.volDown()
            case .playPause:
                remoteManager.playPause()
            case .mute:
                remoteManager.mute()
            case .rewind:
                remoteManager.rewind()
            case .forward:
                remoteManager.forward()
            case .power:
                remoteManager.power()
            case .keyboard:
                remoteManager.showKeyboard()
            }
        }
    }
    
    // Public method to connect directly with an IP address
    func connectToIP(_ ipAddress: String) {
        self.statusView.updateStatus(type: .connecting, message: "Attempting to connect to \(ipAddress)...")
        
        // Start with disconnected status
        _ = updateConnectionStatus(connected: false)
        
        // Connect to the TV
        self.remoteManager.connect(host: ipAddress)
        
        // Schedule a check after a short delay to ensure UI is updated
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            print("Scheduled connection status check: \(self.remoteManager.isConnected ? "connected" : "disconnected")")
            _ = self.updateConnectionStatus(connected: self.remoteManager.isConnected)
        }
    }
    
    // Public method to set the group manager
    func setGroupManager(_ manager: GroupRemoteManager) {
        print("Setting group manager with \(manager.connectedDeviceCount) connected devices")
        
        // Disconnect from any existing single connection first
        if remoteManager.isConnected {
            print("Disconnecting from existing single connection")
            remoteManager.disconnect()
        }
        
        self.groupManager = manager
        
        // Update UI to show group connection
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            
            let deviceCount = manager.connectedDeviceCount
            let message = "Successfully connected to \(deviceCount) Android TV device(s)"
            print(message)
            
            self.statusView.updateStatus(type: .success, message: message)
            _ = self.updateConnectionStatus(connected: true)
        }
    }
    
    // Helper to check if we're connected (either single or group)
    private var isConnected: Bool {
        return groupManager != nil || remoteManager.isConnected
    }
    
    // MARK: - Casting Button Action
    @objc private func castingButtonTapped() {
        let actionSheet = UIAlertController(
            title: "Casting Options",
            message: "Choose a casting method",
            preferredStyle: .actionSheet
        )
        
        // Add Google Cast option
        actionSheet.addAction(UIAlertAction(title: "Google Cast", style: .default) { [weak self] _ in
            let googleCastVC = GoogleCastViewController()
            self?.navigationController?.pushViewController(googleCastVC, animated: true)
        })
        
        // Add Gallery Cast option
        // actionSheet.addAction(UIAlertAction(title: "Gallery Cast", style: .default) { [weak self] _ in
        //     let galleryCastVC = AndroidTVGalleryCastViewController()
        //     self?.navigationController?.pushViewController(galleryCastVC, animated: true)
        // })
        
        // Add Link Cast option
        actionSheet.addAction(UIAlertAction(title: "Link Cast", style: .default) { [weak self] _ in
            let linkCastVC = LinkCastViewController()
            self?.navigationController?.pushViewController(linkCastVC, animated: true)
        })
        
        actionSheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        // For iPad support
        if let popoverController = actionSheet.popoverPresentationController {
            popoverController.barButtonItem = castingButton
        }
        
        present(actionSheet, animated: true)
    }
}

// MARK: - Remote Command Enum
enum RemoteCommand {
    case up, down, left, right, ok, back, home
    case volumeUp, volumeDown, playPause, mute
    case rewind, forward, power, keyboard
} 