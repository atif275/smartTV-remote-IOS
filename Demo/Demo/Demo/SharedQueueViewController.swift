import UIKit
import GoogleCast
import MultipeerConnectivity

// MARK: - MultipeerManager
class MultipeerManager: NSObject {
    static let shared = MultipeerManager()
    
    // Service type must be a unique string, at most 15 characters long
    // and can contain only ASCII lowercase letters, numbers and hyphens.
    private let serviceType = "sharedqueue"
    
    private var peerID: MCPeerID!
    private var session: MCSession!
    private var nearbyServiceAdvertiser: MCNearbyServiceAdvertiser?
    private var nearbyServiceBrowser: MCNearbyServiceBrowser!
    private var connectedCastDeviceName: String?
    private var isAdvertising: Bool = false
    private var isBrowsing: Bool = false
    
    var onPeerConnected: ((MCPeerID) -> Void)?
    var onPeerDisconnected: ((MCPeerID) -> Void)?
    var onReceivedData: ((Data, MCPeerID) -> Void)?
    var onDebugMessage: ((String) -> Void)?  // Add debug message handler
    
    private override init() {
        super.init()
        setupMultipeerConnectivity()
        setupBackgroundMode()
    }
    
    private func setupBackgroundMode() {
        // Register for background mode notifications
        NotificationCenter.default.addObserver(self,
                                             selector: #selector(handleAppDidEnterBackground),
                                             name: UIApplication.didEnterBackgroundNotification,
                                             object: nil)
        
        NotificationCenter.default.addObserver(self,
                                             selector: #selector(handleAppWillEnterForeground),
                                             name: UIApplication.willEnterForegroundNotification,
                                             object: nil)
    }
    
    @objc private func handleAppDidEnterBackground() {
        // Keep the connection alive in background
        if isAdvertising {
            nearbyServiceAdvertiser?.startAdvertisingPeer()
        }
        if isBrowsing {
            nearbyServiceBrowser.startBrowsingForPeers()
        }
    }
    
    @objc private func handleAppWillEnterForeground() {
        // Ensure connection is still active when app comes to foreground
        if isAdvertising {
            nearbyServiceAdvertiser?.startAdvertisingPeer()
        }
        if isBrowsing {
            nearbyServiceBrowser.startBrowsingForPeers()
        }
        
        // Notify the view controller to restore its state
        NotificationCenter.default.post(name: NSNotification.Name("AppDidEnterForeground"), object: nil)
    }
    
    func setConnectedCastDevice(_ deviceName: String?) {
        let currentDevice = "\(UIDevice.current.name) [\(peerID.hashValue)]"
        addDebugMessage("🎯 [\(currentDevice)] Setting connected Cast device: \(String(describing: deviceName))")
        
        // If we're already connected to this device, don't restart everything
        if connectedCastDeviceName == deviceName {
            addDebugMessage("🎯 [\(currentDevice)] Already connected to this Cast device")
            return
        }
        
        connectedCastDeviceName = deviceName
        
        // Stop current advertising and browsing
        stopAdvertising()
        stopBrowsing()
        
        // If we have a device name, start advertising with it
        if let deviceName = deviceName {
            addDebugMessage("🎯 [\(currentDevice)] Starting advertising and browsing for Cast device: \(deviceName)")
            // Create discovery info with the Cast device name
            let discoveryInfo = ["castDevice": deviceName]
            nearbyServiceAdvertiser = MCNearbyServiceAdvertiser(peer: peerID, discoveryInfo: discoveryInfo, serviceType: serviceType)
            nearbyServiceAdvertiser?.delegate = self
            
            // Start advertising and browsing
            startAdvertising()
            startBrowsing()
        } else {
            addDebugMessage("🎯 [\(currentDevice)] No Cast device name provided, stopping all connections")
        }
    }
    
    private func setupMultipeerConnectivity() {
        // Create a unique peer ID using the device name
        peerID = MCPeerID(displayName: UIDevice.current.name)
        
        // Create the session
        session = MCSession(peer: peerID, securityIdentity: nil, encryptionPreference: .required)
        session.delegate = self
        
        // Create the browser
        nearbyServiceBrowser = MCNearbyServiceBrowser(peer: peerID, serviceType: serviceType)
        nearbyServiceBrowser.delegate = self
    }
    
    func startAdvertising() {
        let currentDevice = "\(UIDevice.current.name) [\(peerID.hashValue)]"
        guard let advertiser = nearbyServiceAdvertiser else {
            addDebugMessage("❌ [\(currentDevice)] Cannot start advertising: advertiser is nil")
            return
        }
        advertiser.startAdvertisingPeer()
        isAdvertising = true
        addDebugMessage("📡 [\(currentDevice)] Started advertising")
    }
    
    func stopAdvertising() {
        let currentDevice = "\(UIDevice.current.name) [\(peerID.hashValue)]"
        nearbyServiceAdvertiser?.stopAdvertisingPeer()
        isAdvertising = false
        addDebugMessage("📡 [\(currentDevice)] Stopped advertising")
    }
    
    func startBrowsing() {
        let currentDevice = "\(UIDevice.current.name) [\(peerID.hashValue)]"
        nearbyServiceBrowser.startBrowsingForPeers()
        isBrowsing = true
        addDebugMessage("🔍 [\(currentDevice)] Started browsing")
    }
    
    func stopBrowsing() {
        let currentDevice = "\(UIDevice.current.name) [\(peerID.hashValue)]"
        nearbyServiceBrowser.stopBrowsingForPeers()
        isBrowsing = false
        addDebugMessage("🔍 [\(currentDevice)] Stopped browsing")
    }
    
    func send(_ data: Data, to peers: [MCPeerID]) {
        do {
            try session.send(data, toPeers: peers, with: .reliable)
        } catch {
            print("Error sending data: \(error.localizedDescription)")
        }
    }
    
    func disconnect() {
        session.disconnect()
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    // Add this new public method
    func isConnectionActive() -> Bool {
        return isAdvertising
    }
    
    // Add method to set debug message handler
    func setDebugMessageHandler(_ handler: @escaping (String) -> Void) {
        onDebugMessage = handler
    }
    
    // Add method to send debug messages
    private func addDebugMessage(_ message: String) {
        onDebugMessage?(message)
    }
}

// MARK: - MCSessionDelegate
extension MultipeerManager: MCSessionDelegate {
    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        let currentDevice = "\(UIDevice.current.name) [\(peerID.hashValue)]"
        let peerDevice = "\(peerID.displayName) [\(peerID.hashValue)]"
        
        switch state {
        case .connected:
            addDebugMessage("✅ [\(currentDevice)] Peer connected: \(peerDevice)")
            onPeerConnected?(peerID)
        case .connecting:
            addDebugMessage("🔄 [\(currentDevice)] Peer connecting: \(peerDevice)")
        case .notConnected:
            addDebugMessage("❌ [\(currentDevice)] Peer disconnected: \(peerDevice)")
            onPeerDisconnected?(peerID)
        @unknown default:
            addDebugMessage("❓ [\(currentDevice)] Unknown state for peer: \(peerDevice)")
        }
    }
    
    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        let currentDevice = "\(UIDevice.current.name) [\(peerID.hashValue)]"
        let peerDevice = "\(peerID.displayName) [\(peerID.hashValue)]"
        addDebugMessage("📨 [\(currentDevice)] Data received from peer: \(peerDevice)")
        onReceivedData?(data, peerID)
    }
    
    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {
        print("Stream received from peer: \(peerID.displayName) [ID: \(peerID.hashValue)]")
    }
    
    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {
        print("Started receiving resource from peer: \(peerID.displayName) [ID: \(peerID.hashValue)]")
    }
    
    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {
        if let error = error {
            print("Error receiving resource from peer \(peerID.displayName) [ID: \(peerID.hashValue)]: \(error)")
        } else {
            print("Finished receiving resource from peer: \(peerID.displayName) [ID: \(peerID.hashValue)]")
        }
    }
}

// MARK: - MCNearbyServiceAdvertiserDelegate
extension MultipeerManager: MCNearbyServiceAdvertiserDelegate {
    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        let currentDevice = "\(UIDevice.current.name) [\(peerID.hashValue)]"
        let peerDevice = "\(peerID.displayName) [\(peerID.hashValue)]"
        
        addDebugMessage("📱 [\(currentDevice)] Received invitation from peer: \(peerDevice)")
        addDebugMessage("📱 [\(currentDevice)] Connected Cast device: \(String(describing: connectedCastDeviceName))")
        
        // Always accept invitations if we're connected to the same Cast device
        if let connectedDevice = connectedCastDeviceName {
            addDebugMessage("📱 [\(currentDevice)] Accepting invitation from peer: \(peerDevice) - Connected to same Cast device: \(connectedDevice)")
            invitationHandler(true, session)
        } else {
            addDebugMessage("📱 [\(currentDevice)] Rejecting invitation from peer: \(peerDevice) - No Cast device connected")
            invitationHandler(false, nil)
        }
    }
}

// MARK: - MCNearbyServiceBrowserDelegate
extension MultipeerManager: MCNearbyServiceBrowserDelegate {
    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String : String]?) {
        let currentDevice = "\(UIDevice.current.name) [\(peerID.hashValue)]"
        let peerDevice = "\(peerID.displayName) [\(peerID.hashValue)]"
        
        addDebugMessage("🔍 [\(currentDevice)] Found peer: \(peerDevice)")
        addDebugMessage("🔍 [\(currentDevice)] Discovery info: \(String(describing: info))")
        addDebugMessage("🔍 [\(currentDevice)] Connected Cast device: \(String(describing: connectedCastDeviceName))")
        
        // Always invite peers if we're connected to the same Cast device
        if let connectedDevice = connectedCastDeviceName {
            addDebugMessage("🔍 [\(currentDevice)] Inviting peer: \(peerDevice) - Connected to same Cast device: \(connectedDevice)")
            browser.invitePeer(peerID, to: session, withContext: nil, timeout: 30)
        }
    }
    
    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        let currentDevice = "\(UIDevice.current.name) [\(peerID.hashValue)]"
        let peerDevice = "\(peerID.displayName) [\(peerID.hashValue)]"
        addDebugMessage("❌ [\(currentDevice)] Lost peer: \(peerDevice)")
    }
}

class SharedQueueViewController: UIViewController {
    
    // MARK: - Singleton
    static let shared = SharedQueueViewController()
    
    // MARK: - Properties
    private var queue: [QueueItem] = [] {
        didSet {
            // Save queue whenever it changes
            saveQueueToUserDefaults()
        }
    }
    private var isMotherDevice: Bool = false
    private var motherDeviceID: String?
    private var localDeviceID: String = UUID().uuidString
    private var connectedPeers: [MCPeerID] = []
    private var debugMessages: [String] = []
    private var backupMotherDeviceID: String?
    private var isBackupMother: Bool = false
    private var connectedDeviceName: String?
    private weak var castingController: CastingConnectionModelViewController?
    
    // Add container view for content
    private lazy var containerView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    // MARK: - UI Components
    private lazy var tableView: UITableView = {
        let table = UITableView()
        table.register(QueueItemCell.self, forCellReuseIdentifier: "QueueItemCell")
        table.delegate = self
        table.dataSource = self
        table.translatesAutoresizingMaskIntoConstraints = false
        return table
    }()
    
    private lazy var addButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Add URL", for: .normal)
        button.addTarget(self, action: #selector(addButtonTapped), for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private lazy var statusLabel: UILabel = {
        let label = UILabel()
        label.textAlignment = .center
        label.textColor = .secondaryLabel
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var debugView: UIView = {
        let view = UIView()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.8)
        view.layer.cornerRadius = 10
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private lazy var debugTextView: UITextView = {
        let textView = UITextView()
        textView.backgroundColor = .clear
        textView.textColor = .white
        textView.font = .systemFont(ofSize: 12)
        textView.isEditable = false
        textView.translatesAutoresizingMaskIntoConstraints = false
        return textView
    }()
    
    private lazy var copyButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Copy Logs", for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = .systemBlue
        button.layer.cornerRadius = 5
        button.addTarget(self, action: #selector(copyDebugLogs), for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private lazy var debugButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Debug", for: .normal)
        button.addTarget(self, action: #selector(toggleDebugView), for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    // MARK: - Lifecycle Methods
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupMultipeerConnectivity()
        setupNotifications()
        loadQueueFromUserDefaults()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Only start if not already started
        if !MultipeerManager.shared.isConnectionActive() {
            startMultipeerConnectivity()
        }
        
        // Restore queue when view appears
        loadQueueFromUserDefaults()
        
        // If we have a connected device, ensure we're still connected
        if let deviceName = connectedDeviceName {
            MultipeerManager.shared.setConnectedCastDevice(deviceName)
        }
        
        // If we're the mother device, broadcast our queue
        if isMotherDevice {
            broadcastQueue()
        } else if let motherPeer = connectedPeers.first(where: { $0.displayName == motherDeviceID }) {
            // If we're not the mother, request sync from mother
            sendMessage(.requestSync, to: motherPeer)
        }
        
        tableView.reloadData()
        updateStatusLabel()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Don't stop the connection when view disappears
        // This allows the connection to persist across view controller changes
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .systemBackground
        
        // Add container view
        view.addSubview(containerView)
        
        // Add all UI components to container view instead of main view
        containerView.addSubview(tableView)
        containerView.addSubview(addButton)
        containerView.addSubview(statusLabel)
        containerView.addSubview(debugButton)
        containerView.addSubview(debugView)
        debugView.addSubview(debugTextView)
        debugView.addSubview(copyButton)
        
        // Update constraints to use container view
        NSLayoutConstraint.activate([
            // Container view constraints
            containerView.topAnchor.constraint(equalTo: view.topAnchor),
            containerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            containerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            containerView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            // Status label constraints
            statusLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 10),
            statusLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 20),
            statusLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20),
            
            // Debug button constraints
            debugButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 10),
            debugButton.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20),
            
            // Table view constraints
            tableView.topAnchor.constraint(equalTo: debugButton.bottomAnchor, constant: 10),
            tableView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: addButton.topAnchor, constant: -10),
            
            // Add button constraints
            addButton.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 20),
            addButton.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20),
            addButton.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -20),
            addButton.heightAnchor.constraint(equalToConstant: 44),
            
            // Debug view constraints
            debugView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 20),
            debugView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20),
            debugView.bottomAnchor.constraint(equalTo: addButton.topAnchor, constant: -10),
            debugView.heightAnchor.constraint(equalToConstant: 200),
            
            // Debug text view constraints
            debugTextView.topAnchor.constraint(equalTo: debugView.topAnchor, constant: 10),
            debugTextView.leadingAnchor.constraint(equalTo: debugView.leadingAnchor, constant: 10),
            debugTextView.trailingAnchor.constraint(equalTo: debugView.trailingAnchor, constant: -10),
            debugTextView.bottomAnchor.constraint(equalTo: copyButton.topAnchor, constant: -10),
            
            // Copy button constraints
            copyButton.leadingAnchor.constraint(equalTo: debugView.leadingAnchor, constant: 10),
            copyButton.trailingAnchor.constraint(equalTo: debugView.trailingAnchor, constant: -10),
            copyButton.bottomAnchor.constraint(equalTo: debugView.bottomAnchor, constant: -10),
            copyButton.heightAnchor.constraint(equalToConstant: 30)
        ])
    }
    
    // MARK: - Multipeer Connectivity Setup
    private func setupMultipeerConnectivity() {
        // Set debug message handler
        MultipeerManager.shared.setDebugMessageHandler { [weak self] message in
            self?.addDebugMessage(message)
        }
        
        MultipeerManager.shared.onPeerConnected = { [weak self] peer in
            self?.handlePeerConnected(peer)
        }
        
        MultipeerManager.shared.onPeerDisconnected = { [weak self] peer in
            self?.handlePeerDisconnected(peer)
        }
        
        MultipeerManager.shared.onReceivedData = { [weak self] data, peer in
            self?.handleReceivedData(data, from: peer)
        }
    }
    
    private func startMultipeerConnectivity() {
        MultipeerManager.shared.startAdvertising()
        MultipeerManager.shared.startBrowsing()
        addDebugMessage("Started advertising and browsing for peers")
        
        // If no peers are connected, become mother device
        if connectedPeers.isEmpty {
            addDebugMessage("No peers connected, becoming mother device")
            becomeMotherDevice()
        }
    }
    
    private func stopMultipeerConnectivity() {
        MultipeerManager.shared.stopAdvertising()
        MultipeerManager.shared.stopBrowsing()
        MultipeerManager.shared.disconnect()
        addDebugMessage("Stopped advertising and browsing")
    }
    
    private func handlePeerConnected(_ peer: MCPeerID) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            
            // Add debug message with device identification
            self.addDebugMessage("Connected to peer: \(peer.displayName) [ID: \(peer.hashValue)]")
            self.addDebugMessage("Current device: \(UIDevice.current.name) [ID: \(self.localDeviceID)]")
            
            // Only add peer if not already in the list
            if !self.connectedPeers.contains(where: { $0.displayName == peer.displayName }) {
                self.connectedPeers.append(peer)
            }
            
            // Mother device election logic
            if self.connectedPeers.count == 1 {
                // If this is the first peer and we're not already a mother device
                if !self.isMotherDevice && self.motherDeviceID == nil {
                    // Check if the other device is already a mother
                    if let otherDeviceMotherStatus = self.connectedPeers.first?.displayName {
                        self.addDebugMessage("Checking mother status of peer: \(otherDeviceMotherStatus)")
                        // Request mother status from the other device
                        self.sendMessage(.requestMotherStatus, to: peer)
                    } else {
                        self.addDebugMessage("First peer connected, becoming mother device")
                        self.becomeMotherDevice()
                    }
                }
            }
            
            // Always sync queues when a new peer connects
            self.syncQueuesWithPeer(peer)
            self.updateStatusLabel()
        }
    }
    
    private func syncQueuesWithPeer(_ peer: MCPeerID) {
        // Send our queue to the peer
        sendQueueToPeer(peer)
        
        // Request their queue
        sendMessage(.requestSync, to: peer)
        addDebugMessage("Requested queue sync from peer: \(peer.displayName)")
    }
    
    private func handlePeerDisconnected(_ peer: MCPeerID) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.connectedPeers.removeAll { $0 == peer }
            self.addDebugMessage("Disconnected from peer: \(peer.displayName)")
            
            // Check if the disconnected peer was the mother device
            if peer.displayName == self.motherDeviceID {
                self.addDebugMessage("Mother device disconnected")
                self.motherDeviceID = nil
                
                // If we're the backup mother, become the new mother immediately
                if self.isBackupMother {
                    self.addDebugMessage("Backup mother taking over as new mother")
                    self.becomeMotherDevice()
                } else if self.connectedPeers.isEmpty {
                    // If no peers left, become mother
                    self.addDebugMessage("No peers left, becoming mother device")
                    self.becomeMotherDevice()
                } else {
                    // Otherwise, check if we need to elect a new mother
                    self.checkMotherDeviceStatus()
                }
            }
            // Check if the disconnected peer was the backup mother
            else if peer.displayName == self.backupMotherDeviceID {
                self.addDebugMessage("Backup mother device disconnected")
                self.backupMotherDeviceID = nil
                self.isBackupMother = false
                
                // If we're the mother device, select a new backup
                if self.isMotherDevice {
                    self.selectBackupMother()
                }
            }
            
            self.updateStatusLabel()
        }
    }
    
    private func handleReceivedData(_ data: Data, from peer: MCPeerID) {
        do {
            let message = try JSONDecoder().decode(QueueMessage.self, from: data)
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                
                switch message {
                case .add(let item):
                    self.addDebugMessage("Received add message from \(peer.displayName)")
                    // Only add if item doesn't exist
                    if !self.queue.contains(where: { $0.id == item.id }) {
                        self.queue.append(item)
                        self.tableView.reloadData()
                    }
                    
                case .remove(let id):
                    self.addDebugMessage("Received remove message from \(peer.displayName)")
                    self.queue.removeAll { $0.id == id }
                    self.tableView.reloadData()
                    
                case .sync(let items):
                    self.addDebugMessage("Received sync message from \(peer.displayName)")
                    // Merge the received queue with our queue
                    self.mergeQueues(items)
                    self.tableView.reloadData()
                    
                case .requestSync:
                    self.addDebugMessage("Received sync request from \(peer.displayName)")
                    // Always send our queue when requested
                    self.sendQueueToPeer(peer)
                    
                case .backupMother:
                    self.addDebugMessage("Selected as backup mother device")
                    self.isBackupMother = true
                    self.backupMotherDeviceID = self.localDeviceID
                    
                case .requestMotherStatus:
                    self.addDebugMessage("Received mother status request from \(peer.displayName)")
                    // Send our mother status
                    self.sendMessage(.motherStatus(self.isMotherDevice), to: peer)
                    
                case .motherStatus(let isMother):
                    self.addDebugMessage("Received mother status from \(peer.displayName): \(isMother)")
                    if isMother {
                        // If the other device is mother, we should not be mother
                        if self.isMotherDevice {
                            self.addDebugMessage("Stepping down as mother device")
                            self.isMotherDevice = false
                            self.motherDeviceID = peer.displayName
                        }
                    } else if !self.isMotherDevice && self.motherDeviceID == nil {
                        // If neither device is mother, we can become mother
                        self.addDebugMessage("No mother device found, becoming mother")
                        self.becomeMotherDevice()
                    }
                }
            }
        } catch {
            addDebugMessage("Failed to decode message from \(peer.displayName): \(error)")
        }
    }
    
    private func mergeQueues(_ receivedItems: [QueueItem]) {
        addDebugMessage("Merging queues - Current items: \(queue.count), Received items: \(receivedItems.count)")
        
        // Create a dictionary of existing items for quick lookup
        var existingItems = Dictionary(uniqueKeysWithValues: queue.map { ($0.id, $0) })
        
        // Add new items that don't exist in our queue
        for item in receivedItems {
            if existingItems[item.id] == nil {
                queue.append(item)
                addDebugMessage("Added new item to queue: \(item.url)")
            }
        }
        
        // Sort queue by timestamp
        queue.sort { $0.timestamp < $1.timestamp }
        
        // Ensure only the first item is playing
        for (index, item) in queue.enumerated() {
            var updatedItem = item
            updatedItem.status = index == 0 ? .playing : .queued
            queue[index] = updatedItem
        }
        
        addDebugMessage("Queue merged - Total items: \(queue.count)")
    }
    
    private func sendQueueToPeer(_ peer: MCPeerID) {
        do {
            let message = QueueMessage.sync(queue)
            let data = try JSONEncoder().encode(message)
            MultipeerManager.shared.send(data, to: [peer])
            addDebugMessage("Sent queue to peer: \(peer.displayName)")
        } catch {
            addDebugMessage("Failed to send queue to peer: \(error)")
        }
    }
    
    // MARK: - Queue Management
    private func addToQueue(url: String) {
        let item = QueueItem(
            id: UUID().uuidString,
            url: url,
            addedBy: localDeviceID,
            timestamp: Date(),
            status: queue.isEmpty ? .pending : .queued
        )
        
        // If this is the first item, update any existing items to queued
        if queue.isEmpty {
            queue.forEach { existingItem in
                var updatedItem = existingItem
                updatedItem.status = .queued
                if let index = queue.firstIndex(where: { $0.id == existingItem.id }) {
                    queue[index] = updatedItem
                }
            }
            
            // If this is the first item and we have a casting controller, cast it
            if let castingController = castingController {
                castingController.castMedia(urlString: url, session: castingController.castSession!)
            }
        }
        
        queue.append(item)
        
        // Broadcast to all peers
        do {
            let message = QueueMessage.add(item)
            let data = try JSONEncoder().encode(message)
            MultipeerManager.shared.send(data, to: connectedPeers)
            addDebugMessage("Broadcasted new item to \(connectedPeers.count) peers")
        } catch {
            addDebugMessage("Failed to broadcast new item: \(error)")
        }
        
        tableView.reloadData()
    }
    
    private func removeFromQueue(at index: Int) {
        guard index < queue.count else { return }
        let item = queue[index]
        queue.remove(at: index)
        
        // If we removed the playing item and there are more items, update the next item to playing
        if item.status == .playing && !queue.isEmpty {
            var nextItem = queue[0]
            nextItem.status = .playing
            queue[0] = nextItem
        }
        
        // Broadcast removal to all peers
        do {
            let message = QueueMessage.remove(item.id)
            let data = try JSONEncoder().encode(message)
            MultipeerManager.shared.send(data, to: connectedPeers)
            addDebugMessage("Broadcasted removal to \(connectedPeers.count) peers")
        } catch {
            addDebugMessage("Failed to broadcast removal: \(error)")
        }
        
        tableView.reloadData()
    }
    
    // MARK: - Mother Device Management
    private func checkMotherDeviceStatus() {
        if motherDeviceID == nil {
            // If no mother device exists, become one
            addDebugMessage("No mother device exists, becoming mother device")
            becomeMotherDevice()
        } else if motherDeviceID == localDeviceID {
            isMotherDevice = true
            // If we're the mother device, broadcast our queue to all connected devices
            broadcastQueue()
            // Select a backup mother if we haven't already
            selectBackupMother()
        } else if motherDeviceID == backupMotherDeviceID {
            // If we're the backup mother and the main mother is gone, become the mother
            addDebugMessage("Backup mother taking over as main mother")
            becomeMotherDevice()
        } else {
            isMotherDevice = false
            // If we're not the mother device, request a sync from the mother
            if let motherPeer = connectedPeers.first(where: { $0.displayName == motherDeviceID }) {
                sendMessage(.requestSync, to: motherPeer)
            } else {
                // If we can't find the mother device, become one
                addDebugMessage("Mother device not found, becoming mother device")
                becomeMotherDevice()
            }
        }
        updateStatusLabel()
    }
    
    private func selectBackupMother() {
        // Only the mother device can select a backup
        guard isMotherDevice else { return }
        
        // If we already have a backup, don't change it
        if backupMotherDeviceID != nil { return }
        
        // Select the first connected peer as backup
        if let firstPeer = connectedPeers.first {
            backupMotherDeviceID = firstPeer.displayName
            addDebugMessage("Selected backup mother device: \(firstPeer.displayName)")
            
            // Notify the backup device
            do {
                let message = QueueMessage.backupMother
                let data = try JSONEncoder().encode(message)
                MultipeerManager.shared.send(data, to: [firstPeer])
                addDebugMessage("Sent backup mother notification to: \(firstPeer.displayName)")
            } catch {
                addDebugMessage("Failed to notify backup mother: \(error)")
            }
        } else {
            addDebugMessage("No peers available to select as backup mother")
        }
    }
    
    private func becomeMotherDevice() {
        addDebugMessage("Becoming mother device")
        isMotherDevice = true
        motherDeviceID = localDeviceID
        backupMotherDeviceID = nil // Clear backup when becoming mother
        isBackupMother = false // Clear backup status
        
        // Broadcast our queue to all connected peers
        broadcastQueue()
        
        // Select a new backup mother if we have peers
        if !connectedPeers.isEmpty {
            selectBackupMother()
        }
        
        // Update UI
        updateStatusLabel()
        
        addDebugMessage("Successfully became mother device")
    }
    
    // MARK: - UI Actions
    @objc private func addButtonTapped() {
        let alert = UIAlertController(title: "Add URL", message: "Enter the URL to add to the queue", preferredStyle: .alert)
        alert.addTextField { textField in
            textField.placeholder = "https://"
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Add", style: .default) { [weak self] _ in
            guard let url = alert.textFields?.first?.text, !url.isEmpty else { return }
            self?.addToQueue(url: url)
        })
        
        present(alert, animated: true)
    }
    
    private func updateStatusLabel() {
        var status = isMotherDevice ? "Mother Device" : "Connected Device"
        if isBackupMother {
            status += " (Backup)"
        }
        statusLabel.text = "Status: \(status) • \(connectedPeers.count) peers connected"
    }
    
    // MARK: - Debug Methods
    private func addDebugMessage(_ message: String) {
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        let debugMessage = "[\(timestamp)] \(message)"
        debugMessages.append(debugMessage)
        
        // Keep only last 50 messages
        if debugMessages.count > 50 {
            debugMessages.removeFirst()
        }
        
        // Update debug view
        DispatchQueue.main.async {
            self.debugTextView.text = self.debugMessages.joined(separator: "\n")
            // Scroll to bottom
            let range = NSRange(location: self.debugTextView.text.count - 1, length: 1)
            self.debugTextView.scrollRangeToVisible(range)
        }
    }
    
    @objc private func toggleDebugView() {
        debugView.isHidden.toggle()
    }
    
    @objc private func copyDebugLogs() {
        UIPasteboard.general.string = debugMessages.joined(separator: "\n")
        
        // Show feedback
        let feedbackLabel = UILabel()
        feedbackLabel.text = "Logs Copied!"
        feedbackLabel.textColor = .white
        feedbackLabel.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        feedbackLabel.textAlignment = .center
        feedbackLabel.layer.cornerRadius = 5
        feedbackLabel.clipsToBounds = true
        feedbackLabel.translatesAutoresizingMaskIntoConstraints = false
        
        view.addSubview(feedbackLabel)
        
        NSLayoutConstraint.activate([
            feedbackLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            feedbackLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            feedbackLabel.widthAnchor.constraint(equalToConstant: 120),
            feedbackLabel.heightAnchor.constraint(equalToConstant: 40)
        ])
        
        // Animate feedback
        feedbackLabel.alpha = 0
        UIView.animate(withDuration: 0.3, animations: {
            feedbackLabel.alpha = 1
        }) { _ in
            UIView.animate(withDuration: 0.3, delay: 1.0, options: [], animations: {
                feedbackLabel.alpha = 0
            }) { _ in
                feedbackLabel.removeFromSuperview()
            }
        }
    }
    
    // MARK: - Networking Handlers
    private func broadcastQueue() {
        guard isMotherDevice else { return }
        
        do {
            let message = QueueMessage.sync(queue)
            let data = try JSONEncoder().encode(message)
            MultipeerManager.shared.send(data, to: connectedPeers)
            addDebugMessage("Broadcasted queue to \(connectedPeers.count) peers")
        } catch {
            addDebugMessage("Failed to broadcast queue: \(error)")
        }
    }
    
    private func sendMessage(_ message: QueueMessage, to peer: MCPeerID) {
        do {
            let data = try JSONEncoder().encode(message)
            MultipeerManager.shared.send(data, to: [peer])
            addDebugMessage("Message sent to peer: \(peer.displayName)")
        } catch {
            addDebugMessage("Failed to send message: \(error)")
        }
    }
    
    private func sendQueue(to peer: MCPeerID) {
        sendMessage(.sync(queue), to: peer)
    }
    
    private func sendToMotherDevice(_ message: QueueMessage) {
        if isMotherDevice {
            broadcastQueue()
            return
        }
        
        guard let motherID = motherDeviceID, 
              let motherPeer = connectedPeers.first(where: { $0.displayName == motherID }) else {
            addDebugMessage("Mother device not found, becoming mother device")
            becomeMotherDevice()
            return
        }
        
        sendMessage(message, to: motherPeer)
    }
    
    // Add method to handle connected device
    func handleConnectedDevice(_ deviceName: String) {
        // Only clear queue and peers if connecting to a different device
        if connectedDeviceName != deviceName {
            addDebugMessage("Switching to new Cast device: \(deviceName)")
            queue.removeAll()
            // Only clear peers if we're switching to a different device
            if connectedDeviceName != nil {
                connectedPeers.removeAll()
            }
        } else {
            addDebugMessage("Reconnected to Cast device: \(deviceName)")
        }
        
        connectedDeviceName = deviceName
        print("SharedQueueViewController: Connected to Cast device: \(deviceName)")
        
        // Update MultipeerManager with the connected Cast device
        MultipeerManager.shared.setConnectedCastDevice(deviceName)
        
        // If queue is empty, try to restore from UserDefaults
        if queue.isEmpty {
            loadQueueFromUserDefaults()
        }
        
        // If we're the mother device, broadcast our queue
        if isMotherDevice {
            broadcastQueue()
        } else if let motherPeer = connectedPeers.first(where: { $0.displayName == motherDeviceID }) {
            // If we're not the mother, request sync from mother
            sendMessage(.requestSync, to: motherPeer)
        }
        
        tableView.reloadData()
        updateStatusLabel()
    }
    
    // Add method to set casting controller
    func setCastingController(_ controller: CastingConnectionModelViewController) {
        castingController = controller
    }
    
    // MARK: - Casting Status Handlers
    func updateItemStatus(url: String, status: QueueItemStatus) {
        // Find the item in the queue
        if let index = queue.firstIndex(where: { $0.url == url }) {
            // Update the item's status
            queue[index].status = status
            tableView.reloadData()
            
            // If the item is finished (error or cancelled), handle the next item
            if status == .error || status == .cancelled {
                if let nextItem = queue.first {
                    castNextItem(nextItem)
                }
            }
        }
    }
    
    func handlePlayerStateChanged(to state: GCKMediaPlayerState) {
        // Only update status if we have items in the queue
        guard let firstItem = queue.first else { return }
        
        switch state {
        case .playing:
            // Update the first item's status to playing
            if let index = queue.firstIndex(where: { $0.id == firstItem.id }) {
                queue[index].status = .playing
                tableView.reloadData()
            }
        case .paused:
            // Update the first item's status to paused
            if let index = queue.firstIndex(where: { $0.id == firstItem.id }) {
                queue[index].status = .paused
                tableView.reloadData()
            }
        case .idle:
            // If the player is idle, check if we need to move to the next item
            if firstItem.status == .playing {
                handleCastingFinished(for: firstItem.url)
            }
        case .buffering, .loading:
            // These states don't require any special handling
            break
        @unknown default:
            break
        }
    }
    
    func handleCastingFinished(for url: String) {
        // Find and remove only the finished item from the queue
        if let index = queue.firstIndex(where: { $0.url == url }) {
            queue.remove(at: index)
            
            // If there are more items in the queue, update the next item's status to pending
            if let nextItem = queue.first {
                var updatedItem = nextItem
                updatedItem.status = .pending
                queue[0] = updatedItem
                
                // Cast the next item
                castNextItem(nextItem)
            }
            
            tableView.reloadData()
        }
    }
    
    func handleCastingError(for url: String) {
        // Find the item in the queue
        if let index = queue.firstIndex(where: { $0.url == url }) {
            // Update the item's status to error
            queue[index].status = .error
            tableView.reloadData()
            
            // If there are more items in the queue, start casting the next one
            if let nextItem = queue.first {
                castNextItem(nextItem)
            }
        }
    }
    
    func handleCastingCancelled(for url: String) {
        // Find the item in the queue
        if let index = queue.firstIndex(where: { $0.url == url }) {
            // Update the item's status to cancelled
            queue[index].status = .cancelled
            tableView.reloadData()
            
            // If there are more items in the queue, start casting the next one
            if let nextItem = queue.first {
                castNextItem(nextItem)
            }
        }
    }
    
    private func castNextItem(_ item: QueueItem) {
        // Update the item's status to pending if it's not already
        if let index = queue.firstIndex(where: { $0.id == item.id }) {
            if queue[index].status != .pending {
                queue[index].status = .pending
                tableView.reloadData()
            }
            
            // Cast the item using the casting controller
            if let castingController = castingController,
               let session = castingController.castSession {
                // Add a small delay to ensure the previous cast has fully finished
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    castingController.castMedia(urlString: item.url, session: session)
                }
            }
        }
    }
    
    // Add these new methods for queue persistence
    private func saveQueueToUserDefaults() {
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(queue)
            UserDefaults.standard.set(data, forKey: "savedQueue")
        } catch {
            addDebugMessage("Failed to save queue: \(error)")
        }
    }
    
    private func loadQueueFromUserDefaults() {
        guard let data = UserDefaults.standard.data(forKey: "savedQueue") else {
            return
        }
        
        do {
            let decoder = JSONDecoder()
            queue = try decoder.decode([QueueItem].self, from: data)
            tableView.reloadData()
            addDebugMessage("Restored queue with \(queue.count) items")
        } catch {
            addDebugMessage("Failed to load saved queue: \(error)")
        }
    }
    
    // Add observer for foreground notification in SharedQueueViewController
    private func setupNotifications() {
        NotificationCenter.default.addObserver(self,
                                             selector: #selector(handleAppDidEnterForeground),
                                             name: NSNotification.Name("AppDidEnterForeground"),
                                             object: nil)
    }
    
    @objc private func handleAppDidEnterForeground() {
        // First restore queue from UserDefaults
        loadQueueFromUserDefaults()
        
        // If we have a connected device, ensure we're still connected
        if let deviceName = connectedDeviceName {
            // Re-establish connection with the Cast device
            MultipeerManager.shared.setConnectedCastDevice(deviceName)
        }
        
        // If we're the mother device, broadcast our queue
        if isMotherDevice {
            broadcastQueue()
        } else if let motherPeer = connectedPeers.first(where: { $0.displayName == motherDeviceID }) {
            // If we're not the mother, request sync from mother
            sendMessage(.requestSync, to: motherPeer)
        }
    }
}

// MARK: - UITableViewDelegate & DataSource
extension SharedQueueViewController: UITableViewDelegate, UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return queue.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "QueueItemCell", for: indexPath) as! QueueItemCell
        let item = queue[indexPath.row]
        cell.configure(with: item)
        return cell
    }
    
    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        if editingStyle == .delete {
            removeFromQueue(at: indexPath.row)
        }
    }
}

// MARK: - Supporting Types
struct QueueItem: Codable {
    let id: String
    let url: String
    let addedBy: String
    let timestamp: Date
    var status: QueueItemStatus
    
    init(id: String, url: String, addedBy: String, timestamp: Date, status: QueueItemStatus = .queued) {
        self.id = id
        self.url = url
        self.addedBy = addedBy
        self.timestamp = timestamp
        self.status = status
    }
}

enum QueueItemStatus: String, Codable {
    case pending
    case playing
    case paused
    case queued
    case error
    case cancelled
    
    var color: UIColor {
        switch self {
        case .pending:
            return .systemBlue
        case .playing:
            return .systemGreen
        case .paused:
            return .systemYellow
        case .queued:
            return .systemOrange
        case .error:
            return .systemRed
        case .cancelled:
            return .systemGray
        }
    }
}

enum QueueMessage: Codable {
    case add(QueueItem)
    case remove(String)
    case sync([QueueItem])
    case requestSync
    case backupMother
    case requestMotherStatus
    case motherStatus(Bool)
}

class QueueItemCell: UITableViewCell {
    private let urlLabel: UILabel = {
        let label = UILabel()
        label.numberOfLines = 2
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let timestampLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 12)
        label.textColor = .secondaryLabel
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let statusLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 12, weight: .medium)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        contentView.addSubview(urlLabel)
        contentView.addSubview(timestampLabel)
        contentView.addSubview(statusLabel)
        
        NSLayoutConstraint.activate([
            urlLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            urlLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            urlLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            
            timestampLabel.topAnchor.constraint(equalTo: urlLabel.bottomAnchor, constant: 4),
            timestampLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            timestampLabel.trailingAnchor.constraint(equalTo: statusLabel.leadingAnchor, constant: -8),
            
            statusLabel.centerYAnchor.constraint(equalTo: timestampLabel.centerYAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            
            timestampLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8)
        ])
    }
    
    func configure(with item: QueueItem) {
        urlLabel.text = item.url
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        timestampLabel.text = "Added: \(formatter.string(from: item.timestamp))"
        
        // Update status text to be more descriptive
        let statusText: String
        switch item.status {
        case .playing:
            statusText = "Playing"
        case .paused:
            statusText = "Paused"
        case .pending:
            statusText = "Pending"
        case .queued:
            statusText = "Queued"
        case .error:
            statusText = "Error"
        case .cancelled:
            statusText = "Cancelled"
        }
        
        statusLabel.text = "Status: \(statusText)"
        statusLabel.textColor = item.status.color
    }
}

// MARK: - NetServiceDelegate
extension SharedQueueViewController: NetServiceDelegate {
    func netServiceDidPublish(_ sender: NetService) {
        addDebugMessage("Service published successfully: \(sender.name)")
    }
    
    func netService(_ sender: NetService, didNotPublish errorDict: [String : NSNumber]) {
        addDebugMessage("Failed to publish service: \(errorDict)")
    }
    
    func netServiceDidStop(_ sender: NetService) {
        addDebugMessage("Service stopped: \(sender.name)")
    }
} 