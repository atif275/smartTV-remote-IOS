import UIKit

class RokuDeviceDiscoveryViewController: UIViewController, UITableViewDelegate, UITableViewDataSource {
    // MARK: - UI Components
    private let tableView = UITableView()
    private let activityIndicator = UIActivityIndicatorView(style: .large)
    private let statusLabel = UILabel()
    private let manualEntryButton = UIButton(type: .system)
    private let progressView = UIProgressView(progressViewStyle: .default)
    private let retryButton = UIButton(type: .system)
    private let forceDiscoveryButton = UIButton(type: .system)
    
    // MARK: - Properties
    private var devices: [RokuDevice] = []
    private var scanTimer: Timer?
    private var scanProgress: Float = 0.0
    private var isForceDiscoveryInProgress = false
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupTableView()
        setupCallbacks()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        // Reset UI
        progressView.alpha = 1.0
        forceDiscoveryButton.isHidden = false
        
        // Check if there's already a connected device
        if let connectedDevice = RokuDeviceManager.shared.selectedDevice, RokuDeviceManager.shared.isConnected {
            // Add the connected device to the devices list if not already there
            if !devices.contains(where: { $0.ipAddress == connectedDevice.ipAddress }) {
                devices = [connectedDevice] // Start with just the connected device
                tableView.reloadData()
            }
            
            // Show a status message
            statusLabel.text = "Currently connected to \(connectedDevice.name). Use Force Discovery to find all devices."
            retryButton.isHidden = false
        } else {
            // No device connected, start discovery
            startDiscovery()
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopDiscovery()
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .primaryBackground
        title = "Discover Roku Devices"
        
        // Configure status label
        statusLabel.font = UIFont.systemFont(ofSize: 16)
        statusLabel.textColor = .secondaryText
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        
        // Configure activity indicator
        activityIndicator.hidesWhenStopped = true
        activityIndicator.color = UIColor.rokuPurple
        
        // Configure progress view
        progressView.progressTintColor = UIColor.rokuPurple
        progressView.trackTintColor = UIColor.rokuPurple.withAlphaComponent(0.2)
        progressView.progress = 0.0
        
        // Configure manual entry button
        manualEntryButton.setTitle("Enter IP Address Manually", for: .normal)
        manualEntryButton.setTitleColor(UIColor.rokuPurple, for: .normal)
        manualEntryButton.backgroundColor = UIColor.rokuPurple.withAlphaComponent(0.1)
        manualEntryButton.layer.cornerRadius = 8
        manualEntryButton.contentEdgeInsets = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        manualEntryButton.addTarget(self, action: #selector(showManualEntryAlert), for: .touchUpInside)
        
        // Configure retry button
        retryButton.setTitle("Retry Discovery", for: .normal)
        retryButton.setImage(UIImage(systemName: "arrow.clockwise"), for: .normal)
        retryButton.setTitleColor(UIColor.rokuPurple, for: .normal)
        retryButton.backgroundColor = UIColor.rokuPurple.withAlphaComponent(0.1)
        retryButton.layer.cornerRadius = 8
        retryButton.contentEdgeInsets = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        retryButton.addTarget(self, action: #selector(retryDiscovery), for: .touchUpInside)
        retryButton.isHidden = true // Initially hidden
        
        // Configure force discovery button
        forceDiscoveryButton.setTitle("Force Discovery", for: .normal)
        forceDiscoveryButton.setImage(UIImage(systemName: "network"), for: .normal)
        forceDiscoveryButton.setTitleColor(.white, for: .normal)
        forceDiscoveryButton.backgroundColor = UIColor.rokuPurple
        forceDiscoveryButton.layer.cornerRadius = 8
        forceDiscoveryButton.contentEdgeInsets = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        forceDiscoveryButton.addTarget(self, action: #selector(forceDiscoveryButtonTapped), for: .touchUpInside)
        
        // Add subviews
        [tableView, statusLabel, activityIndicator, progressView, manualEntryButton, retryButton, forceDiscoveryButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        
        // Set up constraints
        NSLayoutConstraint.activate([
            statusLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            activityIndicator.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 10),
            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            
            progressView.topAnchor.constraint(equalTo: activityIndicator.bottomAnchor, constant: 10),
            progressView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 40),
            progressView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -40),
            
            forceDiscoveryButton.topAnchor.constraint(equalTo: progressView.bottomAnchor, constant: 10),
            forceDiscoveryButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            forceDiscoveryButton.widthAnchor.constraint(equalToConstant: 180),
            
            retryButton.topAnchor.constraint(equalTo: forceDiscoveryButton.bottomAnchor, constant: 10),
            retryButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            
            tableView.topAnchor.constraint(equalTo: retryButton.bottomAnchor, constant: 10),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: manualEntryButton.topAnchor, constant: -20),
            
            manualEntryButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            manualEntryButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            manualEntryButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            manualEntryButton.heightAnchor.constraint(equalToConstant: 50)
        ])
    }
    
    private func setupTableView() {
        tableView.delegate = self
        tableView.dataSource = self
        tableView.backgroundColor = .primaryBackground
        tableView.register(RokuDeviceCell.self, forCellReuseIdentifier: "DeviceCell")
        tableView.tableFooterView = UIView()
        tableView.separatorStyle = .none
        tableView.rowHeight = 80
    }
    
    private func setupCallbacks() {
        RokuDeviceManager.shared.devicesDiscovered = { [weak self] devices in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                // Check if we're doing a force discovery
                if self.isForceDiscoveryInProgress {
                    self.devices = devices
                } else {
                    // Merge new devices with any existing connected device
                    var updatedDevices = devices
                    
                    // Check if a device already exists in the list
                    if let connectedDevice = RokuDeviceManager.shared.selectedDevice {
                        // If connected device is not in the new list, add it
                        if !updatedDevices.contains(where: { $0.ipAddress == connectedDevice.ipAddress }) {
                            updatedDevices.append(connectedDevice)
                        }
                    }
                    
                    self.devices = updatedDevices
                }
                
                self.tableView.reloadData()
                
                if !devices.isEmpty {
                    self.stopScanAnimation()
                }
            }
        }
        
        RokuDeviceManager.shared.discoveryStatusChanged = { [weak self] status in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                self.statusLabel.text = status
                
                // Update progress based on status message
                if status.contains("Scanning subnet") {
                    let components = status.components(separatedBy: " ")
                    if components.count > 2, let subnet = components.last?.replacingOccurrences(of: "...", with: "") {
                        // Update progress based on which subnet we're scanning
                        if subnet.contains("192.168.0") {
                            self.updateProgress(0.2)
                        } else if subnet.contains("192.168.1") {
                            self.updateProgress(0.4)
                        } else if subnet.contains("192.168.2") {
                            self.updateProgress(0.6)
                        } else if subnet.contains("10.0.0") {
                            self.updateProgress(0.8)
                        } else {
                            self.updateProgress(0.9)
                        }
                    }
                } else if status.contains("Found") {
                    self.updateProgress(1.0)
                    self.stopScanAnimation()
                    self.retryButton.isHidden = false
                    self.isForceDiscoveryInProgress = false
                } else if status.contains("No Roku devices found") {
                    // If we're forcing discovery, keep the UI clean
                    if !self.isForceDiscoveryInProgress {
                        // Check if we have a connected device at least
                        if let connectedDevice = RokuDeviceManager.shared.selectedDevice, 
                           RokuDeviceManager.shared.isConnected,
                           !self.devices.contains(where: { $0.ipAddress == connectedDevice.ipAddress }) {
                            self.devices.append(connectedDevice)
                            self.tableView.reloadData()
                            self.statusLabel.text = "No new devices found. Currently connected to \(connectedDevice.name)."
                        }
                    } else {
                        self.statusLabel.text = "No Roku devices found on the network. Try manual entry."
                        self.isForceDiscoveryInProgress = false
                    }
                    
                    self.updateProgress(1.0)
                    self.stopScanAnimation()
                    self.retryButton.isHidden = false
                }
            }
        }
        
        RokuDeviceManager.shared.connectionStatusChanged = { [weak self] connected in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                self.activityIndicator.stopAnimating()
                
                if connected, let device = RokuDeviceManager.shared.selectedDevice {
                    // Update UI for connected device
                    self.tableView.reloadData()
                    
                    // Navigate to Roku remote control screen
                    let rokuRemoteVC = RokuRemoteViewController()
                    rokuRemoteVC.title = device.name
                    self.navigationController?.pushViewController(rokuRemoteVC, animated: true)
                } else {
                    let alert = UIAlertController(
                        title: "Connection Failed",
                        message: "Failed to connect to the selected Roku device. Please try again.",
                        preferredStyle: .alert
                    )
                    alert.addAction(UIAlertAction(title: "OK", style: .default))
                    self.present(alert, animated: true)
                }
            }
        }
    }
    
    private func startDiscovery() {
        // Keep currently connected device in the list
        var connectedDevice: RokuDevice? = nil
        if let device = RokuDeviceManager.shared.selectedDevice, RokuDeviceManager.shared.isConnected {
            connectedDevice = device
        }
        
        devices.removeAll()
        
        // Re-add connected device if it exists
        if let device = connectedDevice {
            devices.append(device)
        }
        
        tableView.reloadData()
        
        retryButton.isHidden = true
        activityIndicator.startAnimating()
        progressView.alpha = 1.0
        startScanAnimation()
        RokuDeviceManager.shared.discoverDevices()
    }
    
    private func stopDiscovery() {
        RokuDeviceManager.shared.stopDiscovery()
        stopScanAnimation()
    }
    
    private func startScanAnimation() {
        scanProgress = 0.0
        progressView.progress = 0.0
        progressView.isHidden = false
        
        // Create a timer to animate the progress
        scanTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            
            // Slowly increment progress to show activity
            if self.scanProgress < 0.95 {
                self.scanProgress += 0.005
                self.progressView.progress = self.scanProgress
            }
        }
    }
    
    private func stopScanAnimation() {
        scanTimer?.invalidate()
        scanTimer = nil
        
        // Animate to completion
        UIView.animate(withDuration: 0.3) {
            self.progressView.progress = 1.0
        } completion: { _ in
            UIView.animate(withDuration: 0.5, delay: 0.5) {
                self.progressView.alpha = 0.0
            }
        }
        
        activityIndicator.stopAnimating()
    }
    
    private func updateProgress(_ progress: Float) {
        UIView.animate(withDuration: 0.2) {
            self.progressView.progress = progress
        }
        self.scanProgress = progress
    }
    
    @objc private func showManualEntryAlert() {
        let alert = UIAlertController(
            title: "Enter Roku IP Address",
            message: "Please enter the IP address of your Roku device",
            preferredStyle: .alert
        )
        
        alert.addTextField { textField in
            textField.placeholder = "e.g., 192.168.1.100"
            textField.keyboardType = .numbersAndPunctuation
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        alert.addAction(UIAlertAction(title: "Connect", style: .default) { [weak self, weak alert] _ in
            guard let self = self, let ipAddress = alert?.textFields?.first?.text, !ipAddress.isEmpty else { return }
            
            self.activityIndicator.startAnimating()
            self.statusLabel.text = "Connecting to \(ipAddress)..."
            
            RokuDeviceManager.shared.addDeviceManually(ipAddress: ipAddress)
        })
        
        present(alert, animated: true)
    }
    
    @objc private func retryDiscovery() {
        // Show alert with retry options
        let alert = UIAlertController(
            title: "Retry Discovery",
            message: "Choose a discovery method",
            preferredStyle: .actionSheet
        )
        
        alert.addAction(UIAlertAction(title: "Standard Discovery", style: .default) { [weak self] _ in
            self?.startDiscovery()
        })
        
        alert.addAction(UIAlertAction(title: "Thorough Scan (Slower)", style: .default) { [weak self] _ in
            guard let self = self else { return }
            
            // Keep currently connected device in the list
            var connectedDevice: RokuDevice? = nil
            if let device = RokuDeviceManager.shared.selectedDevice, RokuDeviceManager.shared.isConnected {
                connectedDevice = device
            }
            
            self.devices.removeAll()
            
            // Re-add connected device if it exists
            if let device = connectedDevice {
                self.devices.append(device)
            }
            
            self.tableView.reloadData()
            
            self.retryButton.isHidden = true
            self.activityIndicator.startAnimating()
            self.progressView.alpha = 1.0
            self.startScanAnimation()
            
            // First check if we can make network requests
            let testURL = URL(string: "https://www.google.com")!
            let session = URLSession.shared
            let task = session.dataTask(with: testURL) { _, response, error in
                DispatchQueue.main.async {
                    if error != nil {
                        // Network might be unavailable
                        self.statusLabel.text = "Network connection issue. Please check your WiFi."
                        self.stopScanAnimation()
                        self.retryButton.isHidden = false
                    } else {
                        // Network is available, start a thorough scan
                        self.statusLabel.text = "Starting thorough network scan..."
                        RokuDeviceManager.shared.discoverDevices()
                    }
                }
            }
            task.resume()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        // For iPad
        if let popoverController = alert.popoverPresentationController {
            popoverController.sourceView = retryButton
            popoverController.sourceRect = retryButton.bounds
        }
        
        present(alert, animated: true)
    }
    
    @objc private func forceDiscoveryButtonTapped() {
        let alert = UIAlertController(
            title: "Force Discovery",
            message: "This will perform a deep scan of your network for all Roku devices. Continue?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        alert.addAction(UIAlertAction(title: "Continue", style: .default) { [weak self] _ in
            self?.forceDiscover()
        })
        
        present(alert, animated: true)
    }
    
    private func forceDiscover() {
        isForceDiscoveryInProgress = true
        devices.removeAll()
        tableView.reloadData()
        
        retryButton.isHidden = true
        activityIndicator.startAnimating()
        progressView.alpha = 1.0
        startScanAnimation()
        statusLabel.text = "Force scanning network for all Roku devices..."
        
        // Reset discovery manager state
        RokuDeviceManager.shared.stopDiscovery()
        
        // Start a deep scan on multiple subnets
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            RokuDeviceManager.shared.discoverDevices()
        }
    }
    
    // MARK: - UITableViewDataSource
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return devices.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "DeviceCell", for: indexPath) as! RokuDeviceCell
        let device = devices[indexPath.row]
        
        // Check if this device is currently connected
        let isConnected = RokuDeviceManager.shared.selectedDevice?.ipAddress == device.ipAddress && 
                          RokuDeviceManager.shared.isConnected
        
        cell.configure(with: device, isConnected: isConnected)
        return cell
    }
    
    // MARK: - UITableViewDelegate
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        let selectedDevice = devices[indexPath.row]
        
        // Check if this device is already connected
        if RokuDeviceManager.shared.selectedDevice?.ipAddress == selectedDevice.ipAddress && 
           RokuDeviceManager.shared.isConnected {
            // Already connected, just navigate to remote
            let rokuRemoteVC = RokuRemoteViewController()
            rokuRemoteVC.title = selectedDevice.name
            navigationController?.pushViewController(rokuRemoteVC, animated: true)
            return
        }
        
        // Show connecting indicator
        statusLabel.text = "Connecting to \(selectedDevice.name)..."
        activityIndicator.startAnimating()
        
        RokuDeviceManager.shared.connectToDevice(selectedDevice)
    }
}

// MARK: - Custom Cell for Roku Devices
class RokuDeviceCell: UITableViewCell {
    private let containerView = UIView()
    private let deviceIconView = UIImageView()
    private let deviceNameLabel = UILabel()
    private let deviceInfoLabel = UILabel()
    private let connectButton = UIButton(type: .system)
    private let connectedLabel = UILabel()
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupCell()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupCell() {
        backgroundColor = .clear
        selectionStyle = .none
        
        // Configure container view
        containerView.backgroundColor = .secondaryBackground
        containerView.layer.cornerRadius = 12
        containerView.layer.shadowColor = UIColor.black.cgColor
        containerView.layer.shadowOpacity = 0.1
        containerView.layer.shadowOffset = CGSize(width: 0, height: 2)
        containerView.layer.shadowRadius = 4
        
        // Configure icon view
        deviceIconView.image = UIImage(systemName: "tv")
        deviceIconView.contentMode = .scaleAspectFit
        deviceIconView.tintColor = UIColor.rokuPurple
        
        // Configure name label
        deviceNameLabel.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        deviceNameLabel.textColor = .primaryText
        
        // Configure info label
        deviceInfoLabel.font = UIFont.systemFont(ofSize: 14)
        deviceInfoLabel.textColor = .secondaryText
        
        // Configure connect button
        connectButton.setTitle("Connect", for: .normal)
        connectButton.setTitleColor(.white, for: .normal)
        connectButton.backgroundColor = UIColor.rokuPurple
        connectButton.layer.cornerRadius = 8
        connectButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 12, bottom: 4, right: 12)
        connectButton.addTarget(self, action: #selector(connectButtonTapped), for: .touchUpInside)
        
        // Configure connected label
        connectedLabel.text = "Connected"
        connectedLabel.font = UIFont.systemFont(ofSize: 12, weight: .medium)
        connectedLabel.textColor = .systemGreen
        connectedLabel.textAlignment = .center
        connectedLabel.isHidden = true
        
        // Add subviews
        [containerView, deviceIconView, deviceNameLabel, deviceInfoLabel, connectButton, connectedLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        
        contentView.addSubview(containerView)
        containerView.addSubview(deviceIconView)
        containerView.addSubview(deviceNameLabel)
        containerView.addSubview(deviceInfoLabel)
        containerView.addSubview(connectButton)
        containerView.addSubview(connectedLabel)
        
        // Set up constraints
        NSLayoutConstraint.activate([
            containerView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            containerView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            containerView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            containerView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            
            deviceIconView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 16),
            deviceIconView.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            deviceIconView.widthAnchor.constraint(equalToConstant: 32),
            deviceIconView.heightAnchor.constraint(equalToConstant: 32),
            
            deviceNameLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 12),
            deviceNameLabel.leadingAnchor.constraint(equalTo: deviceIconView.trailingAnchor, constant: 12),
            deviceNameLabel.trailingAnchor.constraint(equalTo: connectButton.leadingAnchor, constant: -12),
            
            deviceInfoLabel.topAnchor.constraint(equalTo: deviceNameLabel.bottomAnchor, constant: 4),
            deviceInfoLabel.leadingAnchor.constraint(equalTo: deviceIconView.trailingAnchor, constant: 12),
            deviceInfoLabel.trailingAnchor.constraint(equalTo: connectButton.leadingAnchor, constant: -12),
            deviceInfoLabel.bottomAnchor.constraint(lessThanOrEqualTo: containerView.bottomAnchor, constant: -12),
            
            connectButton.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            connectButton.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            connectButton.heightAnchor.constraint(equalToConstant: 32),
            
            connectedLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            connectedLabel.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            connectedLabel.heightAnchor.constraint(equalToConstant: 32)
        ])
    }
    
    func configure(with device: RokuDevice, isConnected: Bool = false) {
        deviceNameLabel.text = device.name
        deviceInfoLabel.text = "\(device.model) • \(device.ipAddress)"
        
        // Update the UI based on connection status
        if isConnected {
            connectButton.isHidden = true
            connectedLabel.isHidden = false
            containerView.layer.borderWidth = 1
            containerView.layer.borderColor = UIColor.systemGreen.cgColor
        } else {
            connectButton.isHidden = false
            connectedLabel.isHidden = true
            containerView.layer.borderWidth = 0
        }
    }
    
    @objc private func connectButtonTapped() {
        // Simulate a tap on the cell to trigger the connection
        if let tableView = self.superview as? UITableView,
           let indexPath = tableView.indexPath(for: self) {
            tableView.delegate?.tableView?(tableView, didSelectRowAt: indexPath)
        }
    }
} 