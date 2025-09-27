import UIKit
import Network

class AndroidTVDeviceDiscoveryViewController: UIViewController, UITableViewDelegate, UITableViewDataSource, NetServiceBrowserDelegate, NetServiceDelegate {
    // MARK: - UI Components
    private let tableView = UITableView()
    private let activityIndicator = UIActivityIndicatorView(style: .large)
    private let statusLabel = UILabel()
    private let manualEntryButton = UIButton(type: .system)
    private let progressView = UIProgressView(progressViewStyle: .default)
    
    // MARK: - Discovery Properties
    private var serviceBrowser: NetServiceBrowser!
    private var discoveredDevices = Set<String>() // Store unique IPs
    private var resolvedDevices: [(name: String, ipAddress: String)] = []
    private var scanTimer: Timer?
    private var isScanning = false
    
    // Common Android TV ports
    private let androidPorts = [5555, 8008, 8009, 8443]
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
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
    
    // MARK: - Discovery Implementation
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
        
        // Animate progress bar to show activity
        UIView.animate(withDuration: 15.0) {
            self.progressView.progress = 0.9
        }
        
        // Start mDNS discovery
        serviceBrowser.searchForServices(ofType: "_googlecast._tcp.", inDomain: "local.")
        
        // Set a 15-second timeout to match Python script (which does 5s mDNS + subnet scan)
        scanTimer = Timer.scheduledTimer(withTimeInterval: 15.0, repeats: false) { [weak self] _ in
            self?.finishDiscovery()
        }
        
        // Also try to scan the local subnet using common ports
        DispatchQueue.global(qos: .background).async {
            self.scanLocalSubnet()
        }
    }
    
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
    
    private func checkDeviceWithRetry(_ ip: String) {
        // Try twice with increasing timeout
        if checkDeviceAndAddIfFound(ip, attempt: 1) {
            return // Found on first attempt
        }
        
        // If first attempt fails, try again with a longer timeout
        _ = checkDeviceAndAddIfFound(ip, attempt: 2)
    }
    
    private func checkDeviceAndAddIfFound(_ ip: String, attempt: Int = 1) -> Bool {
        // Increase timeout for second attempt
        let timeout: TimeInterval = attempt == 1 ? 0.5 : 1.0
        
        for port in androidPorts {
            if isPortOpen(ip: ip, port: port, timeout: timeout) {
                print("Found device at \(ip) with open port \(port)")
                DispatchQueue.main.async {
                    if !self.discoveredDevices.contains(ip) {
                        self.discoveredDevices.insert(ip)
                        self.resolvedDevices.append((name: "Android TV Device", ipAddress: ip))
                        self.tableView.reloadData()
                    }
                }
                return true // Found one port open, no need to check others
            }
        }
        return false // No ports open
    }
    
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
            statusLabel.text = "No Android TV devices found. Try manual connection."
        } else {
            statusLabel.text = "Found \(resolvedDevices.count) Android TV device(s)"
        }
        
        progressView.progress = 1.0
        UIView.animate(withDuration: 0.5, delay: 1.0, options: [], animations: {
            self.progressView.alpha = 0.0
        }, completion: nil)
        
        tableView.reloadData()
    }
    
    // MARK: - NetServiceBrowserDelegate
    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        // Set up to resolve the service
        service.delegate = self
        DispatchQueue.main.async {
            service.resolve(withTimeout: 5.0)
        }
    }
    
    // MARK: - NetServiceDelegate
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
                        self.resolvedDevices.append((name: service.name, ipAddress: ip))
                        self.tableView.reloadData()
                    }
                }
            }
        }
    }
    
    // MARK: - Manual Connection
    @objc private func manualEntryButtonTapped() {
        navigationController?.popViewController(animated: true)
    }
    
    // MARK: - UITableViewDataSource
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return resolvedDevices.isEmpty ? (isScanning ? 0 : 1) : resolvedDevices.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "DeviceCell", for: indexPath) as! AndroidTVDeviceCell
        
        if resolvedDevices.isEmpty && !isScanning {
            cell.configure(with: "No devices found")
            cell.disableConnectButton()
            return cell
        }
        
        let device = resolvedDevices[indexPath.row]
        cell.configure(with: device.ipAddress, name: device.name)
        return cell
    }
    
    // MARK: - UITableViewDelegate
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        // Only process selection if we have real devices
        if !resolvedDevices.isEmpty {
            let device = resolvedDevices[indexPath.row]
            
            // Return to RemoteViewController and initiate connection
            if let remoteVC = navigationController?.viewControllers.first(where: { $0 is RemoteViewController }) as? RemoteViewController {
                navigationController?.popToViewController(remoteVC, animated: true)
                
                // Give time for view controller transition
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    remoteVC.connectToIP(device.ipAddress)
                }
            }
        }
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .primaryBackground
        title = "Discover Android Devices"
        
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
        
        // Configure manual entry button
        manualEntryButton.setTitle("Enter IP Address Manually", for: .normal)
        manualEntryButton.setTitleColor(UIColor.androidTVGreen, for: .normal)
        manualEntryButton.backgroundColor = UIColor.androidTVGreen.withAlphaComponent(0.1)
        manualEntryButton.layer.cornerRadius = 8
        manualEntryButton.contentEdgeInsets = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        manualEntryButton.addTarget(self, action: #selector(manualEntryButtonTapped), for: .touchUpInside)
        
        // Add subviews
        [tableView, statusLabel, activityIndicator, progressView, manualEntryButton].forEach {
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
        tableView.register(AndroidTVDeviceCell.self, forCellReuseIdentifier: "DeviceCell")
        tableView.tableFooterView = UIView()
        tableView.separatorStyle = .none
        tableView.rowHeight = 80
    }
}

// MARK: - Device Cell
class AndroidTVDeviceCell: UITableViewCell {
    private let containerView = UIView()
    private let deviceIconView = UIImageView()
    private let deviceNameLabel = UILabel()
    private let deviceIPLabel = UILabel()
    private let connectButton = UIButton(type: .system)
    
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
        
        // Configure connect button
        connectButton.setTitle("Connect", for: .normal)
        connectButton.setTitleColor(.white, for: .normal)
        connectButton.backgroundColor = UIColor.androidTVGreen
        connectButton.layer.cornerRadius = 8
        connectButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 12, bottom: 4, right: 12)
        
        // Add subviews
        [containerView, deviceIconView, deviceNameLabel, deviceIPLabel, connectButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        
        contentView.addSubview(containerView)
        containerView.addSubview(deviceIconView)
        containerView.addSubview(deviceNameLabel)
        containerView.addSubview(deviceIPLabel)
        containerView.addSubview(connectButton)
        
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
            
            deviceIPLabel.topAnchor.constraint(equalTo: deviceNameLabel.bottomAnchor, constant: 4),
            deviceIPLabel.leadingAnchor.constraint(equalTo: deviceIconView.trailingAnchor, constant: 12),
            deviceIPLabel.trailingAnchor.constraint(equalTo: connectButton.leadingAnchor, constant: -12),
            deviceIPLabel.bottomAnchor.constraint(lessThanOrEqualTo: containerView.bottomAnchor, constant: -12),
            
            connectButton.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
            connectButton.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            connectButton.heightAnchor.constraint(equalToConstant: 32)
        ])
    }
    
    func configure(with deviceIP: String, name: String? = nil) {
        deviceNameLabel.text = name ?? "Android TV Device"
        deviceIPLabel.text = "Google TV • \(deviceIP)"
    }
    
    func disableConnectButton() {
        connectButton.isEnabled = false
        connectButton.backgroundColor = UIColor.gray.withAlphaComponent(0.5)
    }
}