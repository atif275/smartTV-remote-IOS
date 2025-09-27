import UIKit
import Network

class GroupConnectionViewController: UIViewController, UITableViewDelegate, UITableViewDataSource, NetServiceBrowserDelegate, NetServiceDelegate {
    // MARK: - UI Components
    private let tableView = UITableView()
    private let activityIndicator = UIActivityIndicatorView(style: .large)
    private let statusLabel = UILabel()
    private let connectButton = UIButton(type: .system)
    private let progressView = UIProgressView(progressViewStyle: .default)
    
    // MARK: - Discovery Properties
    private var serviceBrowser: NetServiceBrowser!
    private var discoveredDevices = Set<String>() // Store unique IPs
    private var resolvedDevices: [(name: String, ipAddress: String, isSelected: Bool)] = []
    private var scanTimer: Timer?
    private var isScanning = false
    
    // Common Android TV ports - reused from discovery page
    private let androidPorts = [5555, 8008, 8009, 8443]
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Set the title
        title = "Group Connection"
        
        // Setup UI
        setupUI()
        setupTableView()
        
        serviceBrowser = NetServiceBrowser()
        serviceBrowser.delegate = self
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startDiscovery()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopDiscovery()
    }
    
    // MARK: - Setup UI
    private func setupUI() {
        view.backgroundColor = .primaryBackground
        
        // Configure status label
        statusLabel.font = UIFont.systemFont(ofSize: 16)
        statusLabel.textColor = .secondaryText
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        
        // Configure activity indicator
        activityIndicator.hidesWhenStopped = true
        activityIndicator.color = UIColor.androidTVGreen
        
        // Configure progress view
        progressView.progressTintColor = UIColor.androidTVGreen
        progressView.trackTintColor = UIColor.androidTVGreen.withAlphaComponent(0.2)
        progressView.progress = 0.0
        
        // Configure connect button
        connectButton.setTitle("Connect to Selected Devices", for: .normal)
        connectButton.setTitleColor(.white, for: .normal)
        connectButton.backgroundColor = UIColor.androidTVGreen
        connectButton.layer.cornerRadius = 8
        connectButton.isEnabled = false
        connectButton.addTarget(self, action: #selector(connectButtonTapped), for: .touchUpInside)
        
        // Add subviews
        [tableView, statusLabel, activityIndicator, progressView, connectButton].forEach {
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
            
            tableView.topAnchor.constraint(equalTo: progressView.bottomAnchor, constant: 20),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: connectButton.topAnchor, constant: -20),
            
            connectButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            connectButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            connectButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            connectButton.heightAnchor.constraint(equalToConstant: 50)
        ])
    }
    
    private func setupTableView() {
        tableView.delegate = self
        tableView.dataSource = self
        tableView.backgroundColor = .primaryBackground
        tableView.register(GroupTVDeviceCell.self, forCellReuseIdentifier: "GroupDeviceCell")
        tableView.tableFooterView = UIView()
        tableView.separatorStyle = .none
        tableView.rowHeight = 80
    }
    
    // MARK: - Discovery Methods (Reused from AndroidTVDeviceDiscoveryViewController)
    private func startDiscovery() {
        // Clear previous results
        discoveredDevices.removeAll()
        resolvedDevices.removeAll()
        tableView.reloadData()
        
        // Update UI for discovery
        isScanning = true
        statusLabel.text = "Scanning network for Android TV devices..."
        activityIndicator.startAnimating()
        progressView.progress = 0.0
        progressView.alpha = 1.0
        connectButton.isEnabled = false
        
        // Animate progress bar to show activity
        UIView.animate(withDuration: 15.0) {
            self.progressView.progress = 0.9
        }
        
        // Start mDNS discovery
        serviceBrowser.searchForServices(ofType: "_googlecast._tcp.", inDomain: "local.")
        
        // Set a 15-second timeout to match original implementation
        scanTimer = Timer.scheduledTimer(withTimeInterval: 15.0, repeats: false) { [weak self] _ in
            self?.finishDiscovery()
        }
        
        // Also try to scan the local subnet using common ports
        DispatchQueue.global(qos: .background).async {
            self.scanLocalSubnet()
        }
    }
    
    // Reused from discovery page
    private func scanLocalSubnet() {
        // Get the device's Wi-Fi IP address
        guard let ipAddress = self.getWiFiAddress() else { 
            print("Failed to get WiFi address")
            return 
        }
        
        print("Device IP address: \(ipAddress)")
        
        // Convert IP to components
        let components = ipAddress.split(separator: ".").compactMap { Int($0) }
        guard components.count == 4 else { 
            print("Invalid IP format")
            return 
        }
        
        // Scan the same subnet (first 3 parts of IP)
        let subnet = "\(components[0]).\(components[1]).\(components[2])."
        
        print("Scanning subnet: \(subnet)x")
        
        // Try common Android TV IPs first (optimization)
        let commonLastOctets = [100, 101, 115, 116, 117, 118, 119, 120, 150, 155, 197, 200, 201, 202]
        
        // Use a dispatch group to manage concurrent scanning
        let scanGroup = DispatchGroup()
        let scanQueue = DispatchQueue(label: "com.app.deviceScan", attributes: .concurrent)
        
        // First scan common IPs with higher priority
        for lastOctet in commonLastOctets {
            let ip = subnet + String(lastOctet)
            scanGroup.enter()
            scanQueue.async {
                self.checkDeviceWithRetry(ip)
                scanGroup.leave()
            }
        }
        
        // Then scan the rest of the subnet
        for i in 1...255 {
            // Skip the common IPs we already checked
            if commonLastOctets.contains(i) { continue }
            
            let ip = subnet + String(i)
            
            // Skip our own IP
            if ip == ipAddress { continue }
            
            scanGroup.enter()
            scanQueue.async {
                self.checkDeviceWithRetry(ip)
                scanGroup.leave()
            }
        }
        
        // Wait for all scans to complete (with timeout)
        _ = scanGroup.wait(timeout: .now() + 10)
        print("Subnet scan completed")
    }
    
    // Reused from discovery page
    private func checkDeviceWithRetry(_ ip: String) {
        // Try twice with increasing timeout
        if checkDeviceAndAddIfFound(ip, attempt: 1) {
            return // Found on first attempt
        }
        
        // If first attempt fails, try again with a longer timeout
        _ = checkDeviceAndAddIfFound(ip, attempt: 2)
    }
    
    // Reused from discovery page - minor modification to include selection state
    private func checkDeviceAndAddIfFound(_ ip: String, attempt: Int = 1) -> Bool {
        // Increase timeout for second attempt
        let timeout: TimeInterval = attempt == 1 ? 0.5 : 1.0
        
        for port in androidPorts {
            if isPortOpen(ip: ip, port: port, timeout: timeout) {
                print("Found device at \(ip) with open port \(port)")
                DispatchQueue.main.async {
                    if !self.discoveredDevices.contains(ip) {
                        self.discoveredDevices.insert(ip)
                        self.resolvedDevices.append((name: "Android TV Device", ipAddress: ip, isSelected: false))
                        self.tableView.reloadData()
                    }
                }
                return true // Found one port open, no need to check others
            }
        }
        return false // No ports open
    }
    
    // Reused from discovery page
    private func isPortOpen(ip: String, port: Int, timeout: TimeInterval) -> Bool {
        // Create socket file descriptor
        let socketFD = socket(AF_INET, SOCK_STREAM, 0)
        if socketFD == -1 {
            return false
        }
        
        // Set non-blocking socket
        var flags = fcntl(socketFD, F_GETFL, 0)
        if flags < 0 { 
            close(socketFD)
            return false 
        }
        fcntl(socketFD, F_SETFL, flags | O_NONBLOCK)
        
        // Set up server address struct
        var serverAddr = sockaddr_in()
        serverAddr.sin_family = sa_family_t(AF_INET)
        serverAddr.sin_port = in_port_t(port).bigEndian
        
        // Convert IP address string to binary form
        let ipAddressCString = (ip as NSString).utf8String
        if inet_pton(AF_INET, ipAddressCString, &serverAddr.sin_addr) != 1 {
            close(socketFD)
            return false
        }
        
        // Attempt connection
        let result = withUnsafePointer(to: &serverAddr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(socketFD, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        
        // If connection was successful immediately or in progress
        if result == 0 || (result == -1 && errno == EINPROGRESS) {
            // Set up timeout for select
            var tv = timeval()
            tv.tv_sec = __darwin_time_t(timeout)
            tv.tv_usec = __darwin_suseconds_t((timeout.truncatingRemainder(dividingBy: 1)) * 1000000)
            
            var writeFds = fd_set()
            __darwin_fd_set(socketFD, &writeFds)
            
            // Wait for socket to become writable or timeout
            let selectResult = Darwin.select(socketFD + 1, nil, &writeFds, nil, &tv)
            
            // Check if connection was successful
            if selectResult > 0 && __darwin_fd_isset(socketFD, &writeFds) != 0 {
                var error = 0
                var errorLen = socklen_t(MemoryLayout<Int>.size)
                
                // Check if there was an error during connect
                if getsockopt(socketFD, SOL_SOCKET, SO_ERROR, &error, &errorLen) == 0 && error == 0 {
                    close(socketFD)
                    return true
                }
            }
        }
        
        close(socketFD)
        return false
    }
    
    // Reused from discovery page
    private func getWiFiAddress() -> String? {
        var address: String?
        
        // Get list of all interfaces
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return nil }
        
        // Iterate through interfaces
        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            let flags = Int32(ptr.pointee.ifa_flags)
            let addr = ptr.pointee.ifa_addr.pointee
            
            // Check for active, running IPv4 interface (not loopback)
            if (flags & (IFF_UP|IFF_RUNNING|IFF_LOOPBACK)) == (IFF_UP|IFF_RUNNING), addr.sa_family == UInt8(AF_INET) {
                // Convert to IPv4 address
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                getnameinfo(ptr.pointee.ifa_addr, socklen_t(addr.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST)
                
                if let ip = String(cString: hostname, encoding: .utf8) {
                    // Use the "en0" interface on iOS (typically Wi-Fi)
                    let name = String(cString: ptr.pointee.ifa_name)
                    if name == "en0" {
                        address = ip
                        break
                    }
                }
            }
        }
        
        freeifaddrs(ifaddr)
        return address
    }
    
    private func stopDiscovery() {
        isScanning = false
        scanTimer?.invalidate()
        serviceBrowser.stop()
        activityIndicator.stopAnimating()
    }
    
    private func finishDiscovery() {
        stopDiscovery()
        
        // Update UI based on results
        if resolvedDevices.isEmpty {
            statusLabel.text = "No Android TV devices found for group connection."
            connectButton.isEnabled = false
        } else {
            statusLabel.text = "Found \(resolvedDevices.count) Android TV device(s). Select devices to group."
        }
        
        progressView.progress = 1.0
        UIView.animate(withDuration: 0.5, delay: 1.0, options: [], animations: {
            self.progressView.alpha = 0.0
        }, completion: nil)
        
        tableView.reloadData()
    }
    
    // MARK: - NetServiceBrowserDelegate (Reused from discovery page)
    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        // Set up to resolve the service
        service.delegate = self
        DispatchQueue.main.async {
            service.resolve(withTimeout: 5.0)
        }
    }
    
    // MARK: - NetServiceDelegate (Reused from discovery page)
    func netServiceDidResolveAddress(_ service: NetService) {
        guard let addresses = service.addresses else { return }
        
        for addressData in addresses {
            // Try to extract the IP address safely
            var ipAddress: String?
            
            addressData.withUnsafeBytes { (rawBufferPointer: UnsafeRawBufferPointer) -> Void in
                // Check if we can access the buffer
                guard let baseAddr = rawBufferPointer.baseAddress else { return }
                
                // First, handle IPv4
                let sockaddrPtr = baseAddr.assumingMemoryBound(to: sockaddr.self)
                if sockaddrPtr.pointee.sa_family == sa_family_t(AF_INET) {
                    // Convert to sockaddr_in to access IPv4 specific fields
                    let sockaddrIn = UnsafeRawPointer(sockaddrPtr).assumingMemoryBound(to: sockaddr_in.self)
                    var ip = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                    var addr = sockaddrIn.pointee.sin_addr
                    inet_ntop(AF_INET, &addr, &ip, socklen_t(INET_ADDRSTRLEN))
                    ipAddress = String(cString: ip)
                }
            }
            
            // If we got an IP, add the device
            if let ip = ipAddress {
                print("Found mDNS service: \(service.name) at \(ip)")
                DispatchQueue.main.async {
                    if !self.discoveredDevices.contains(ip) {
                        self.discoveredDevices.insert(ip)
                        self.resolvedDevices.append((name: service.name, ipAddress: ip, isSelected: false))
                        self.tableView.reloadData()
                    }
                }
            }
        }
    }
    
    // MARK: - UITableViewDataSource
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return resolvedDevices.isEmpty ? (isScanning ? 0 : 1) : resolvedDevices.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "GroupDeviceCell", for: indexPath) as! GroupTVDeviceCell
        
        if resolvedDevices.isEmpty && !isScanning {
            cell.configure(with: "No devices found", isSelected: false, enableCheckbox: false)
            return cell
        }
        
        let device = resolvedDevices[indexPath.row]
        cell.configure(with: device.ipAddress, name: device.name, isSelected: device.isSelected)
        return cell
    }
    
    // MARK: - UITableViewDelegate
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        // Only process selection if we have real devices
        if !resolvedDevices.isEmpty {
            // Toggle the selection state
            resolvedDevices[indexPath.row].isSelected = !resolvedDevices[indexPath.row].isSelected
            
            // Update the UI
            tableView.reloadRows(at: [indexPath], with: .automatic)
            
            // Update the connect button state
            updateConnectButtonState()
        }
    }
    
    private func updateConnectButtonState() {
        // Enable connect button if at least one device is selected
        let hasSelection = resolvedDevices.contains { $0.isSelected }
        connectButton.isEnabled = hasSelection
        
        if hasSelection {
            connectButton.backgroundColor = UIColor.androidTVGreen
        } else {
            connectButton.backgroundColor = UIColor.androidTVGreen.withAlphaComponent(0.5)
        }
    }
    
    // MARK: - Actions
    @objc private func connectButtonTapped() {
        // Get selected devices
        let selectedDevices = resolvedDevices.filter { $0.isSelected }
        
        // Check if we have any selected devices
        guard !selectedDevices.isEmpty else {
            let alert = UIAlertController(
                title: "No Devices Selected",
                message: "Please select at least one device to connect.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        // Show connecting status
        statusLabel.text = "Connecting to \(selectedDevices.count) device(s)..."
        activityIndicator.startAnimating()
        connectButton.isEnabled = false
        
        // Create a dispatch group to track all connections
        let connectionGroup = DispatchGroup()
        
        // Thread-safe arrays for storing results
        let syncQueue = DispatchQueue(label: "com.app.connectionSync")
        var connectedDevices = [RemoteTVManager]()
        var connectionErrors = [String]()
        
        // Add a timeout to ensure we don't wait forever
        let timeoutSeconds = 15.0
        let attemptedDevices = selectedDevices // Capture for the timeout handler
        var connectionStatus = [String: Bool]() // Track which devices have completed
        
        // Initialize status tracking
        for device in selectedDevices {
            syncQueue.async {
                connectionStatus[device.ipAddress] = false // Not completed yet
            }
        }
        
        DispatchQueue.global().asyncAfter(deadline: .now() + timeoutSeconds) {
            syncQueue.async {
                var timedOutDevices = [String]()
                
                // Check which devices haven't completed yet
                for device in attemptedDevices {
                    if connectionStatus[device.ipAddress] == false {
                        timedOutDevices.append(device.ipAddress)
                        connectionErrors.append("\(device.name) (\(device.ipAddress)) - Timeout")
                        
                        // Mark as completed so we don't double-count
                        connectionStatus[device.ipAddress] = true
                        
                        // Leave the group for this device
                        connectionGroup.leave()
                    }
                }
                
                if !timedOutDevices.isEmpty {
                    print("Timed out waiting for devices: \(timedOutDevices.joined(separator: ", "))")
                }
            }
        }
        
        // Connect to each device in parallel
        for device in selectedDevices {
            connectionGroup.enter()
            
            let remoteManager = RemoteTVManager()
            
            // Set up connection completion handler on main thread
            remoteManager.remoteStateChanged = { [weak self] state in
                guard let self = self else { return }
                
                print("Device \(device.ipAddress) state changed: \(state)")
                
                syncQueue.async {
                    // Skip if we've already processed this device (e.g., via timeout)
                    if connectionStatus[device.ipAddress] == true {
                        print("Ignoring state change for already-processed device: \(device.ipAddress)")
                        return
                    }
                    
                    if state.lowercased().contains("connected") || state.lowercased().contains("paired") {
                        connectedDevices.append(remoteManager)
                        connectionStatus[device.ipAddress] = true
                        connectionGroup.leave()
                    } else if state.contains("Error") || state.contains("Disconnected") {
                        connectionErrors.append("\(device.name) (\(device.ipAddress))")
                        connectionStatus[device.ipAddress] = true
                        connectionGroup.leave()
                    }
                    // For other states, we wait for final connected/error state or timeout
                }
            }
            
            // Connect to the device
            print("Initiating connection to \(device.ipAddress)")
            DispatchQueue.global(qos: .userInitiated).async {
                remoteManager.connect(host: device.ipAddress)
            }
        }
        
        // When all connections are complete (success or failure)
        connectionGroup.notify(queue: .main) { [weak self] in
            guard let self = self else { return }
            
            // Stop activity indicator
            self.activityIndicator.stopAnimating()
            
            print("Connection complete. Connected devices: \(connectedDevices.count), Errors: \(connectionErrors.count)")
            
            // Check if we have any successful connections
            if !connectedDevices.isEmpty {
                do {
                    // Create a group manager to handle commands for all devices
                    let groupManager = GroupRemoteManager(connectedDevices: connectedDevices)
                    
                    // Navigate to the remote control view
                    if let remoteVC = self.navigationController?.viewControllers.first(where: { $0 is RemoteViewController }) as? RemoteViewController {
                        // Set the group manager to the remote view controller
                        print("Setting group manager with \(connectedDevices.count) devices")
                        remoteVC.setGroupManager(groupManager)
                        
                        // Pop back to the remote view controller
                        self.navigationController?.popToViewController(remoteVC, animated: true)
                    } else {
                        // If we can't find the remote view controller, show an error
                        throw NSError(domain: "GroupConnection", code: 100, userInfo: [NSLocalizedDescriptionKey: "Could not find RemoteViewController"])
                    }
                } catch {
                    print("Error navigating to RemoteViewController: \(error)")
                    let alert = UIAlertController(
                        title: "Connection Error",
                        message: "Connected to \(connectedDevices.count) device(s) but couldn't navigate to remote control: \(error.localizedDescription)",
                        preferredStyle: .alert
                    )
                    alert.addAction(UIAlertAction(title: "OK", style: .default))
                    self.present(alert, animated: true)
                }
            } else {
                // No successful connections
                var errorMessage = "Failed to connect to any devices."
                if !connectionErrors.isEmpty {
                    errorMessage += "\n\nFailed devices:\n" + connectionErrors.joined(separator: "\n")
                }
                
                let alert = UIAlertController(
                    title: "Connection Failed",
                    message: errorMessage,
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(alert, animated: true)
                
                // Reset UI
                self.statusLabel.text = "Select devices to connect"
                self.connectButton.isEnabled = true
            }
        }
    }
}

// MARK: - Group Remote Manager
class GroupRemoteManager {
    private let connectedDevices: [RemoteTVManager]
    
    // Add a property to track the number of connected devices
    public var connectedDeviceCount: Int {
        return connectedDevices.count
    }
    
    init(connectedDevices: [RemoteTVManager]) {
        self.connectedDevices = connectedDevices
    }
    
    // Forward all remote control commands to all connected devices
    func sendCommand(_ command: RemoteCommand) {
        for device in connectedDevices {
            switch command {
            case .up:
                device.up()
            case .down:
                device.down()
            case .left:
                device.left()
            case .right:
                device.right()
            case .ok:
                device.ok()
            case .back:
                device.back()
            case .home:
                device.home()
            case .volumeUp:
                device.volUp()
            case .volumeDown:
                device.volDown()
            case .playPause:
                device.playPause()
            case .mute:
                device.mute()
            case .rewind:
                device.rewind()
            case .forward:
                device.forward()
            case .power:
                device.power()
            case .keyboard:
                device.showKeyboard()
            }
        }
    }
    
    // Disconnect from all devices
    func disconnectAll() {
        for device in connectedDevices {
            device.disconnect()
        }
    }
}

// MARK: - Group Device Cell
class GroupTVDeviceCell: UITableViewCell {
    private let containerView = UIView()
    private let deviceIconView = UIImageView()
    private let deviceNameLabel = UILabel()
    private let deviceIPLabel = UILabel()
    private let checkboxView = UIImageView()
    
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
        deviceIconView.tintColor = UIColor.androidTVGreen
        
        // Configure name label
        deviceNameLabel.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        deviceNameLabel.textColor = .primaryText
        
        // Configure info label
        deviceIPLabel.font = UIFont.systemFont(ofSize: 14)
        deviceIPLabel.textColor = .secondaryText
        
        // Configure checkbox
        checkboxView.contentMode = .scaleAspectFit
        checkboxView.image = UIImage(systemName: "square")
        checkboxView.tintColor = UIColor.androidTVGreen
        
        // Add subviews
        [containerView, deviceIconView, deviceNameLabel, deviceIPLabel, checkboxView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        
        contentView.addSubview(containerView)
        containerView.addSubview(deviceIconView)
        containerView.addSubview(deviceNameLabel)
        containerView.addSubview(deviceIPLabel)
        containerView.addSubview(checkboxView)
        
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
            deviceNameLabel.trailingAnchor.constraint(equalTo: checkboxView.leadingAnchor, constant: -12),
            
            deviceIPLabel.topAnchor.constraint(equalTo: deviceNameLabel.bottomAnchor, constant: 4),
            deviceIPLabel.leadingAnchor.constraint(equalTo: deviceIconView.trailingAnchor, constant: 12),
            deviceIPLabel.trailingAnchor.constraint(equalTo: checkboxView.leadingAnchor, constant: -12),
            deviceIPLabel.bottomAnchor.constraint(lessThanOrEqualTo: containerView.bottomAnchor, constant: -12),
            
            checkboxView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            checkboxView.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            checkboxView.widthAnchor.constraint(equalToConstant: 24),
            checkboxView.heightAnchor.constraint(equalToConstant: 24)
        ])
    }
    
    func configure(with deviceIP: String, name: String? = nil, isSelected: Bool, enableCheckbox: Bool = true) {
        deviceNameLabel.text = name ?? "Android TV Device"
        deviceIPLabel.text = "Google TV • \(deviceIP)"
        
        // Set checkbox state
        if enableCheckbox {
            checkboxView.image = isSelected ? 
                UIImage(systemName: "checkmark.square.fill") : 
                UIImage(systemName: "square")
            checkboxView.tintColor = isSelected ? UIColor.androidTVGreen : UIColor.systemGray
            checkboxView.isHidden = false
        } else {
            checkboxView.isHidden = true
        }
    }
} 