import Foundation
import UIKit
import Network
import ObjectiveC  // Add this import for object association

protocol RokuGalleryCastManagerDelegate: AnyObject {
    func castManagerDidStart()
    func castManagerDidStop()
    func castManager(didEncounterError error: Error)
    func castManager(didUpdateStatus status: String)
}

class RokuGalleryCastManager {
    
    // MARK: - Types
    enum CastError: Error, LocalizedError {
        case serverStartFailure
        case noDeviceSelected
        case networkAddressUnavailable
        case imageSaveFailure
        
        var errorDescription: String? {
            switch self {
            case .serverStartFailure:
                return "Failed to start the local server"
            case .noDeviceSelected:
                return "No Roku device selected"
            case .networkAddressUnavailable:
                return "Could not determine the device's network address"
            case .imageSaveFailure:
                return "Failed to save the image for casting"
            }
        }
    }
    
    // MARK: - Properties
    static let shared = RokuGalleryCastManager()
    
    weak var delegate: RokuGalleryCastManagerDelegate?
    
    private var httpServer: HttpServer?
    private var tempDirectoryURL: URL?
    private var localServerPort: UInt16 = 8090
    private var localServerURL: URL?
    private var ipAddress: String?
    
    // Current image being served
    private var currentImagePath: String?
    
    private init() {
        setupTempDirectory()
        determineIPAddress()
    }
    
    deinit {
        stopServer()
        cleanupTempDirectory()
    }
    
    // MARK: - Public Methods
    func castImage(_ image: UIImage) {
        guard let device = RokuDeviceManager.shared.selectedDevice, 
              let ipAddress = self.ipAddress else {
            delegate?.castManager(didUpdateStatus: "No device selected or IP address unavailable")
            return
        }
        
        // Show the direct URL option first with clear instructions
        showDirectImageURL(for: image)
        
        // Then try direct Media Player launch in background
        DispatchQueue.global(qos: .background).async {
            self.launchMediaPlayerForImage(image: image, device: device)
        }
    }
    
    private func launchMediaPlayerForImage(image: UIImage, device: RokuDevice) {
        // Start the server if not already running
        if httpServer == nil {
            startServer()
        }
        
        // Generate a unique filename for this image
        let imageFilename = "image_\(Int(Date().timeIntervalSince1970)).jpg"
        
        // Save image to temp directory with a unique name
        guard let data = image.jpegData(compressionQuality: 0.9),
              let tempDirURL = tempDirectoryURL else {
            delegate?.castManager(didUpdateStatus: "Failed to process image")
            return
        }
        
        let imageFileURL = tempDirURL.appendingPathComponent(imageFilename)
        
        do {
            try data.write(to: imageFileURL)
            print("Image saved to: \(imageFileURL)")
            
            // Generate the full image URL that the Roku device will access
            guard let serverIP = self.ipAddress else {
                delegate?.castManager(didUpdateStatus: "Could not determine server IP address")
                return
            }
            
            let fullImageURL = "http://\(serverIP):\(localServerPort)/\(imageFilename)"
            print("Image will be accessible at: \(fullImageURL)")
            
            // Update the currently displayed image
            self.currentImagePath = imageFilename
            
            // Launch Media Player app and show clear instructions
            launchMediaPlayerWithDirectInstructions(device: device, imageURL: fullImageURL)
        } catch {
            print("Error saving image: \(error)")
            delegate?.castManager(didUpdateStatus: "Failed to save image: \(error.localizedDescription)")
        }
    }
    
    private func launchMediaPlayerWithDirectInstructions(device: RokuDevice, imageURL: String) {
        delegate?.castManager(didUpdateStatus: "Launching Roku Media Player...")
        
        // Launch the Media Player app
        let appLaunchURL = URL(string: "http://\(device.ipAddress):8060/launch/2213")!
        
        var request = URLRequest(url: appLaunchURL)
        request.httpMethod = "POST"
        
        let task = URLSession.shared.dataTask(with: request) { [weak self] _, response, error in
            let succeeded = (response as? HTTPURLResponse)?.statusCode == 200
            
            DispatchQueue.main.async {
                if succeeded && error == nil {
                    self?.showDetailedMediaPlayerInstructions(imageURL: imageURL)
                } else {
                    self?.delegate?.castManager(didUpdateStatus: "Could not launch Media Player app")
                    // Try other browser-based options
                    self?.suggestBrowserInstallation(device: device, imageURL: imageURL)
                }
            }
        }
        task.resume()
    }
    
    private func showDetailedMediaPlayerInstructions(imageURL: String) {
        let alert = UIAlertController(
            title: "Image Available in Roku Media Player",
            message: """
                The Roku Media Player app is now open. To view your image:
                
                1. Select "Photo" category from the top menu
                2. Look for "USB & Local Network"
                3. Your iOS device should appear in the server list
                4. Navigate to find the image
                
                If you can't find your device:
                
                1. Press "Options" (✱) on your remote
                2. Choose "Add Server Manually"
                3. Enter this address manually:
                
                \(imageURL.components(separatedBy: "/").dropLast().joined(separator: "/"))
                
                This URL has been copied to your clipboard.
                """,
            preferredStyle: .alert
        )
        
        // Copy the base URL (without filename) to clipboard for convenience
        if let baseURL = imageURL.components(separatedBy: "/").dropLast().joined(separator: "/") as String? {
            UIPasteboard.general.string = baseURL
        }
        
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        
        // Find the top view controller to present the alert
        if let topController = UIApplication.shared.windows.first?.rootViewController {
            var presentedVC = topController
            while let presented = presentedVC.presentedViewController {
                presentedVC = presented
            }
            presentedVC.present(alert, animated: true)
        }
        
        delegate?.castManager(didUpdateStatus: "Media Player launched with detailed instructions")
    }
    
    // For video casting (to be implemented later)
    func castVideo(url: URL) {
        delegate?.castManager(didUpdateStatus: "Video casting not yet implemented")
    }
    
    func stopCasting() {
        stopServer()
        cleanupTempDirectory()
        setupTempDirectory()
    }
    
    // Add a method to get direct image URL without going through multiple fallbacks
    func getDirectImageURL(for image: UIImage) -> String? {
        // Start server if not already running
        if httpServer == nil {
            startServer()
        }
        
        // Generate a unique filename for this image
        let imageFilename = "image_\(Int(Date().timeIntervalSince1970)).jpg"
        
        // Save image to temp directory
        guard let data = image.jpegData(compressionQuality: 0.9),
              let tempDirURL = tempDirectoryURL,
              let ipAddress = self.ipAddress else {
            return nil
        }
        
        let imageFileURL = tempDirURL.appendingPathComponent(imageFilename)
        
        do {
            try data.write(to: imageFileURL)
            print("Image saved to: \(imageFileURL)")
            
            // Generate the direct URL
            let directURL = "http://\(ipAddress):\(localServerPort)/\(imageFilename)"
            
            // Update the current image path
            self.currentImagePath = imageFilename
            
            return directURL
        } catch {
            print("Error saving image for direct access: \(error)")
            return nil
        }
    }
    
    // Optimized method to show the direct URL to the user
    func showDirectImageURL(for image: UIImage) {
        if let url = getDirectImageURL(for: image) {
            // Put the URL on the clipboard
            UIPasteboard.general.string = url
            
            // Show an alert with instructions
            let alert = UIAlertController(
                title: "Image Ready for Roku Media Player",
                message: """
                Your image is now available at:
                
                \(url)
                
                Next:
                1. The Roku Media Player will launch automatically
                2. Select "Photo" from the top menu
                3. Look for "USB & Local Network"
                4. Select your iOS device from the server list
                
                If your iOS device doesn't appear:
                • Press "Options" (✱) on your remote
                • Select "Add Server Manually"
                • Enter the server address (copied to clipboard)
                
                This URL will remain available until you close the app.
                """,
                preferredStyle: .alert
            )
            
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            
            // Find the top view controller to present the alert
            if let topController = UIApplication.shared.windows.first?.rootViewController {
                var presentedVC = topController
                while let presented = presentedVC.presentedViewController {
                    presentedVC = presented
                }
                presentedVC.present(alert, animated: true)
            }
            
            delegate?.castManager(didUpdateStatus: "Image available at \(url)")
        } else {
            delegate?.castManager(didUpdateStatus: "Failed to create direct image URL")
        }
    }
    
    // MARK: - Private Methods
    private func setupTempDirectory() {
        let tempBaseURL = FileManager.default.temporaryDirectory
        let castingDirURL = tempBaseURL.appendingPathComponent("RokuImageCasting", isDirectory: true)
        
        do {
            // Create directory if it doesn't exist
            if !FileManager.default.fileExists(atPath: castingDirURL.path) {
                try FileManager.default.createDirectory(at: castingDirURL, withIntermediateDirectories: true)
            }
            
            tempDirectoryURL = castingDirURL
        } catch {
            print("Error creating temp directory: \(error)")
        }
    }
    
    private func cleanupTempDirectory() {
        guard let tempDirURL = tempDirectoryURL else { return }
        
        do {
            let fileURLs = try FileManager.default.contentsOfDirectory(
                at: tempDirURL,
                includingPropertiesForKeys: nil
            )
            
            for fileURL in fileURLs {
                try FileManager.default.removeItem(at: fileURL)
            }
        } catch {
            print("Error cleaning up temp directory: \(error)")
        }
    }
    
    private func determineIPAddress() {
        // Get list of all interfaces
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return }
        
        defer { freeifaddrs(ifaddr) }
        
        // For each interface
        var ptr = firstAddr
        while ptr != nil {
            let flags = Int32(ptr.pointee.ifa_flags)
            let addr = ptr.pointee.ifa_addr.pointee
            
            // Check if interface is UP, RUNNING, and not LOOPBACK
            if (flags & (IFF_UP|IFF_RUNNING|IFF_LOOPBACK)) == (IFF_UP|IFF_RUNNING) {
                if addr.sa_family == UInt8(AF_INET) {
                    // Convert interface address to a human readable string
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    if getnameinfo(ptr.pointee.ifa_addr, socklen_t(addr.sa_len), &hostname, socklen_t(hostname.count),
                                   nil, socklen_t(0), NI_NUMERICHOST) == 0 {
                        if let address = String(validatingUTF8: hostname) {
                            // Use the first non-localhost IPv4 address we find
                            if address.starts(with: "192.168.") || address.starts(with: "10.") || address.starts(with: "172.") {
                                ipAddress = address
                                print("Found IP address: \(address)")
                                break
                            }
                        }
                    }
                }
            }
            ptr = ptr.pointee.ifa_next
        }
    }
    
    private func saveImageToTempDirectory(_ image: UIImage) -> URL? {
        guard let tempDirURL = tempDirectoryURL else { return nil }
        
        // Generate unique filename
        let filename = UUID().uuidString + ".jpg"
        let fileURL = tempDirURL.appendingPathComponent(filename)
        
        // Save image as JPEG
        guard let imageData = image.jpegData(compressionQuality: 0.85) else { return nil }
        
        do {
            try imageData.write(to: fileURL)
            return fileURL
        } catch {
            print("Error saving image: \(error)")
            return nil
        }
    }
    
    private func startServer() {
        // Initialize a simple HTTP server
        httpServer = HttpServer()
        guard let server = httpServer, let tempDirURL = tempDirectoryURL else {
            delegate?.castManager(didEncounterError: CastError.serverStartFailure)
            return
        }
        
        // Add DLNA device description XML at /device.xml
        server["/device.xml"] = DeviceXMLHandler(manager: self)
        
        // Add ContentDirectory service description
        server["/ContentDirectory.xml"] = ContentDirectoryHandler()
        
        // Add ConnectionManager service description
        server["/ConnectionManager.xml"] = ConnectionManagerHandler()
        
        // Add ContentDirectory control endpoint for SOAP actions
        server["/ContentDirectory/control"] = ContentDirectoryControlHandler()
        
        // Add ConnectionManager control endpoint for SOAP actions
        server["/ConnectionManager/control"] = ConnectionManagerControlHandler()
        
        // Add an icon file
        if let placeholderIconData = createPlaceholderIcon() {
            server["/icon.png"] = StaticDataHandler(data: placeholderIconData, mimeType: "image/png")
        }
        
        // Serve all files from the temp directory - enhance for better DLNA compatibility
        let staticHandler = StaticDirectoryHandler(directoryPath: tempDirURL.path).addDefaultHandlers()
        staticHandler.enhancedDLNAMode = true // Enable enhanced DLNA compatibility
        server["/"] = staticHandler
        
        // Start the server
        do {
            try server.start(port: localServerPort)
            delegate?.castManagerDidStart()
            print("Server started on port \(localServerPort)")
            
            // Start DLNA advertisement for better discovery
            startDLNAAdvertisements()
        } catch {
            httpServer = nil
            delegate?.castManager(didEncounterError: error)
            print("Error starting server: \(error)")
        }
    }
    
    private func stopServer() {
        // Stop DLNA advertisements
        stopDLNAAdvertisements()
        
        httpServer?.stop()
        httpServer = nil
        delegate?.castManagerDidStop()
    }
    
    // DLNA SSDP advertisement socket
    private var ssdpSocket: NWConnection?
    private var ssdpListenerSocket: NWListener?
    private let ssdpMulticastGroup = "239.255.255.250"
    private let ssdpPort: UInt16 = 1900
    private var advertisementTimer: Timer?
    
    private func startDLNAAdvertisements() {
        // Stop any existing advertisements
        stopDLNAAdvertisements()
        
        guard let ipAddress = self.ipAddress else {
            print("Cannot advertise DLNA server without IP address")
            return
        }
        
        // Create a UDP socket for SSDP announcements
        let endpoint = NWEndpoint.hostPort(
            host: .ipv4(IPv4Address(ssdpMulticastGroup)!),
            port: NWEndpoint.Port(rawValue: ssdpPort)!
        )
        
        let parameters = NWParameters.udp
        parameters.allowLocalEndpointReuse = true
        
        ssdpSocket = NWConnection(to: endpoint, using: parameters)
        ssdpSocket?.stateUpdateHandler = { state in
            switch state {
            case .ready:
                print("SSDP socket ready for announcements")
            case .failed(let error):
                print("SSDP socket failed: \(error)")
            default:
                break
            }
        }
        
        ssdpSocket?.start(queue: .global())
        
        // Setup a listener for incoming M-SEARCH requests
        startSSDPListener()
        
        // Send an initial announcement
        sendSSDPAnnouncement()
        
        // Set up a timer to send periodic announcements
        DispatchQueue.main.async {
            self.advertisementTimer = Timer.scheduledTimer(
                timeInterval: 30.0,
                target: self,
                selector: #selector(self.advertisementTimerFired),
                userInfo: nil,
                repeats: true
            )
        }
    }
    
    private func startSSDPListener() {
        let parameters = NWParameters.udp
        parameters.includePeerToPeer = true
        
        do {
            ssdpListenerSocket = try NWListener(using: parameters, on: NWEndpoint.Port(rawValue: ssdpPort)!)
            ssdpListenerSocket?.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    print("SSDP listener ready")
                case .failed(let error):
                    print("SSDP listener failed: \(error)")
                default:
                    break
                }
            }
            
            ssdpListenerSocket?.newConnectionHandler = { [weak self] connection in
                self?.handleNewSSDPConnection(connection)
            }
            
            ssdpListenerSocket?.start(queue: .global())
        } catch {
            print("Failed to create SSDP listener: \(error)")
        }
    }
    
    private func handleNewSSDPConnection(_ connection: NWConnection) {
        connection.stateUpdateHandler = { state in
            switch state {
            case .ready:
                print("SSDP connection ready")
            case .failed(let error):
                print("SSDP connection failed: \(error)")
                connection.cancel()
            case .cancelled:
                print("SSDP connection cancelled")
            default:
                break
            }
        }
        
        connection.start(queue: .global())
        
        // Process the incoming message
        connection.receive(minimumIncompleteLength: 1, maximumLength: 2048) { [weak self] (data, _, isComplete, error) in
            if let data = data, let message = String(data: data, encoding: .utf8) {
                print("Received SSDP: \(message)")
                
                // Check if this is an M-SEARCH request
                if message.contains("M-SEARCH") && message.contains("ST: ssdp:all") || 
                   message.contains("ST: urn:schemas-upnp-org:device:MediaServer:1") {
                    self?.respondToMSearch(connection: connection)
                }
            }
            
            if isComplete || error != nil {
                connection.cancel()
            }
        }
    }
    
    private func respondToMSearch(connection: NWConnection) {
        guard let ipAddress = self.ipAddress else { return }
        
        let serverAddress = "http://\(ipAddress):\(localServerPort)"
        let deviceXmlUrl = "\(serverAddress)/device.xml"
        let uuid = UUID().uuidString
        
        let response = """
        HTTP/1.1 200 OK
        CACHE-CONTROL: max-age=1800
        DATE: \(ISO8601DateFormatter().string(from: Date()))
        EXT:
        LOCATION: \(deviceXmlUrl)
        SERVER: iOS/16.0 UPnP/1.1 RokuCastApp/1.0
        ST: urn:schemas-upnp-org:device:MediaServer:1
        USN: uuid:\(uuid)::urn:schemas-upnp-org:device:MediaServer:1
        
        """
        
        if let data = response.data(using: .utf8) {
            connection.send(content: data, completion: .contentProcessed({ error in
                if let error = error {
                    print("Error sending M-SEARCH response: \(error)")
                } else {
                    print("M-SEARCH response sent to requesting device")
                }
                
                // Close the connection after responding
                connection.cancel()
            }))
        }
    }
    
    private func stopDLNAAdvertisements() {
        // Send byebye message
        sendSSDPByebye()
        
        // Cancel the timer
        advertisementTimer?.invalidate()
        advertisementTimer = nil
        
        // Close the sockets
        ssdpSocket?.cancel()
        ssdpSocket = nil
        
        ssdpListenerSocket?.cancel()
        ssdpListenerSocket = nil
    }
    
    @objc private func advertisementTimerFired() {
        sendSSDPAnnouncement()
    }
    
    private func sendSSDPAnnouncement() {
        guard let ipAddress = self.ipAddress, let socket = ssdpSocket else { return }
        
        // Construct the SSDP announcement message
        let serverAddress = "http://\(ipAddress):\(localServerPort)"
        let deviceXmlUrl = "\(serverAddress)/device.xml"
        let uuid = UUID().uuidString
        
        let announcement = """
        NOTIFY * HTTP/1.1
        HOST: \(ssdpMulticastGroup):\(ssdpPort)
        CACHE-CONTROL: max-age=1800
        LOCATION: \(deviceXmlUrl)
        NT: urn:schemas-upnp-org:device:MediaServer:1
        NTS: ssdp:alive
        SERVER: iOS/16.0 UPnP/1.1 RokuCastApp/1.0
        USN: uuid:\(uuid)::urn:schemas-upnp-org:device:MediaServer:1
        
        """
        
        if let data = announcement.data(using: .utf8) {
            socket.send(content: data, completion: .contentProcessed({ error in
                if let error = error {
                    print("Error sending SSDP announcement: \(error)")
                } else {
                    print("SSDP announcement sent")
                }
            }))
        }
        
        // Also send M-SEARCH response since Roku might be searching
        let searchResponse = """
        HTTP/1.1 200 OK
        CACHE-CONTROL: max-age=1800
        DATE: \(ISO8601DateFormatter().string(from: Date()))
        EXT:
        LOCATION: \(deviceXmlUrl)
        SERVER: iOS/16.0 UPnP/1.1 RokuCastApp/1.0
        ST: urn:schemas-upnp-org:device:MediaServer:1
        USN: uuid:\(uuid)::urn:schemas-upnp-org:device:MediaServer:1
        
        """
        
        if let data = searchResponse.data(using: .utf8) {
            socket.send(content: data, completion: .contentProcessed({ error in
                if let error = error {
                    print("Error sending M-SEARCH response: \(error)")
                } else {
                    print("M-SEARCH response sent")
                }
            }))
        }
    }
    
    private func sendSSDPByebye() {
        guard let ipAddress = self.ipAddress, let socket = ssdpSocket else { return }
        
        // Construct the SSDP byebye message
        let uuid = UUID().uuidString
        
        let byebye = """
        NOTIFY * HTTP/1.1
        HOST: \(ssdpMulticastGroup):\(ssdpPort)
        NT: urn:schemas-upnp-org:device:MediaServer:1
        NTS: ssdp:byebye
        USN: uuid:\(uuid)::urn:schemas-upnp-org:device:MediaServer:1
        
        """
        
        if let data = byebye.data(using: .utf8) {
            socket.send(content: data, completion: .contentProcessed({ error in
                if let error = error {
                    print("Error sending SSDP byebye: \(error)")
                } else {
                    print("SSDP byebye sent")
                }
            }))
        }
    }
    
    func generateDeviceDescriptionXML() -> String {
        guard let ipAddress = self.ipAddress else {
            return ""
        }
        
        let serverLocation = "http://\(ipAddress):\(localServerPort)"
        let uuid = UUID().uuidString
        
        return """
        <?xml version="1.0"?>
        <root xmlns="urn:schemas-upnp-org:device-1-0">
          <specVersion>
            <major>1</major>
            <minor>0</minor>
          </specVersion>
          <device>
            <deviceType>urn:schemas-upnp-org:device:MediaServer:1</deviceType>
            <friendlyName>iOS Cast App</friendlyName>
            <manufacturer>iOS Media Server</manufacturer>
            <manufacturerURL>http://example.com</manufacturerURL>
            <modelDescription>iOS Media Server for Roku</modelDescription>
            <modelName>iOS Media Cast</modelName>
            <modelNumber>1.0</modelNumber>
            <modelURL>http://example.com</modelURL>
            <serialNumber>\(uuid)</serialNumber>
            <UDN>uuid:\(uuid)</UDN>
            <presentationURL>\(serverLocation)</presentationURL>
            <iconList>
              <icon>
                <mimetype>image/png</mimetype>
                <width>48</width>
                <height>48</height>
                <depth>24</depth>
                <url>/icon.png</url>
              </icon>
            </iconList>
            <serviceList>
              <service>
                <serviceType>urn:schemas-upnp-org:service:ContentDirectory:1</serviceType>
                <serviceId>urn:upnp-org:serviceId:ContentDirectory</serviceId>
                <SCPDURL>/ContentDirectory.xml</SCPDURL>
                <controlURL>/ContentDirectory/control</controlURL>
                <eventSubURL>/ContentDirectory/event</eventSubURL>
              </service>
              <service>
                <serviceType>urn:schemas-upnp-org:service:ConnectionManager:1</serviceType>
                <serviceId>urn:upnp-org:serviceId:ConnectionManager</serviceId>
                <SCPDURL>/ConnectionManager.xml</SCPDURL>
                <controlURL>/ConnectionManager/control</controlURL>
                <eventSubURL>/ConnectionManager/event</eventSubURL>
              </service>
            </serviceList>
          </device>
        </root>
        """
    }
    
    // Add back the suggestBrowserInstallation method
    private func suggestBrowserInstallation(device: RokuDevice, imageURL: String) {
        // When all else fails, show instructions to install a browser
        delegate?.castManager(didUpdateStatus: "Suggesting web browser installation")
        
        let alert = UIAlertController(
            title: "Browser Required",
            message: """
                To view your photos on this Roku, please install a web browser:
                
                1. On your Roku, go to the Channel Store
                2. Search for and install "Web Browser X" or similar
                3. Open the browser and navigate to:
                
                \(imageURL)
                
                This URL has been copied to your clipboard for easy pasting.
                """,
            preferredStyle: .alert
        )
        
        // Copy URL to clipboard
        UIPasteboard.general.string = imageURL
        
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        
        // Find the top view controller to present the alert
        if let topController = UIApplication.shared.windows.first?.rootViewController {
            var presentedVC = topController
            while let presented = presentedVC.presentedViewController {
                presentedVC = presented
            }
            presentedVC.present(alert, animated: true)
        }
    }
    
    // Create a simple placeholder icon for DLNA
    private func createPlaceholderIcon() -> Data? {
        // Create a simple 48x48 icon
        UIGraphicsBeginImageContext(CGSize(width: 48, height: 48))
        defer { UIGraphicsEndImageContext() }
        
        if let context = UIGraphicsGetCurrentContext() {
            // Draw a simple blue square with rounded corners
            let rect = CGRect(x: 0, y: 0, width: 48, height: 48)
            context.setFillColor(UIColor(red: 0.0, green: 0.5, blue: 1.0, alpha: 1.0).cgColor)
            context.fillEllipse(in: rect)
            
            // Add some simple visual element (like a white "i" for "image")
            let textRect = CGRect(x: 10, y: 10, width: 28, height: 28)
            
            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.alignment = .center
            
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 30, weight: .bold),
                .foregroundColor: UIColor.white,
                .paragraphStyle: paragraphStyle
            ]
            
            "i".draw(in: textRect, withAttributes: attributes)
            
            if let image = UIGraphicsGetImageFromCurrentImageContext() {
                return image.pngData()
            }
        }
        
        return nil
    }
}

// Minimal HTTP Server implementation
class HttpServer {
    private var server: NWListener?
    private var connections: [NWConnection] = []
    private var handlers: [String: FileHandler] = [:]
    
    subscript(path: String) -> FileHandler {
        get {
            return handlers[path] ?? FileHandler()
        }
        set {
            handlers[path] = newValue
        }
    }
    
    func start(port: UInt16) throws {
        let parameters = NWParameters.tcp
        server = try NWListener(using: parameters, on: NWEndpoint.Port(integerLiteral: port))
        
        server?.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                print("Server ready on port \(port)")
            case .failed(let error):
                print("Server failed with error: \(error)")
                self?.server?.cancel()
            default:
                break
            }
        }
        
        server?.newConnectionHandler = { [weak self] connection in
            self?.handleNewConnection(connection)
        }
        
        server?.start(queue: .main)
    }
    
    func stop() {
        connections.forEach { $0.cancel() }
        connections.removeAll()
        server?.cancel()
        server = nil
    }
    
    private func handleNewConnection(_ connection: NWConnection) {
        connections.append(connection)
        
        connection.stateUpdateHandler = { [weak self, weak connection] state in
            guard let self = self, let connection = connection else { return }
            
            switch state {
            case .ready:
                self.receiveRequest(on: connection)
            case .failed, .cancelled:
                if let index = self.connections.firstIndex(where: { $0 === connection }) {
                    self.connections.remove(at: index)
                }
            default:
                break
            }
        }
        
        connection.start(queue: .main)
    }
    
    private func receiveRequest(on connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self, weak connection] data, _, isComplete, error in
            guard let self = self, let connection = connection, let data = data, !data.isEmpty, error == nil else {
                connection?.cancel()
                return
            }
            
            // Parse HTTP request
            if let requestString = String(data: data, encoding: .utf8) {
                print("Received HTTP request: \(requestString.prefix(200))...")
                
                let requestLines = requestString.components(separatedBy: "\r\n")
                if let firstLine = requestLines.first {
                    let components = firstLine.components(separatedBy: " ")
                    if components.count >= 2 {
                        let method = components[0]
                        let path = components[1]
                        
                        // Handle both GET and POST methods
                        if method == "GET" || method == "POST" {
                            self.handleRequest(path: path, connection: connection)
                        } else {
                            print("Unsupported HTTP method: \(method)")
                            self.send405Response(connection: connection)
                        }
                    } else {
                        print("Invalid HTTP request format")
                        self.send400Response(connection: connection)
                    }
                } else {
                    print("Empty HTTP request")
                    self.send400Response(connection: connection)
                }
            } else {
                print("Could not decode HTTP request data")
                self.send400Response(connection: connection)
            }
            
            // Continue receiving if needed
            if !isComplete && error == nil {
                self.receiveRequest(on: connection)
            }
        }
    }
    
    private func handleRequest(path: String, connection: NWConnection) {
        // Find a handler for this path
        var matchedHandler: FileHandler?
        var matchedPath: String?
        
        for (handlerPath, handler) in handlers {
            if path.hasPrefix(handlerPath) {
                // If we have multiple matches, take the longest one
                if let current = matchedPath {
                    if handlerPath.count > current.count {
                        matchedPath = handlerPath
                        matchedHandler = handler
                    }
                } else {
                    matchedPath = handlerPath
                    matchedHandler = handler
                }
            }
        }
        
        if let handler = matchedHandler, let basePath = matchedPath {
            let relativePath = String(path.dropFirst(basePath.count))
            handler.handleRequest(path: relativePath, connection: connection)
        } else {
            send404Response(connection: connection)
        }
    }
    
    private func send404Response(connection: NWConnection) {
        let errorMessage = "404 Not Found"
        let headers = [
            "HTTP/1.1 404 Not Found",
            "Content-Type: text/plain; charset=utf-8",
            "Content-Length: \(errorMessage.utf8.count)",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        
        let response = headers + errorMessage
        
        if let data = response.data(using: .utf8) {
            connection.send(content: data, completion: .idempotent)
        }
    }
    
    private func send405Response(connection: NWConnection) {
        let errorMessage = "405 Method Not Allowed"
        let headers = [
            "HTTP/1.1 405 Method Not Allowed",
            "Content-Type: text/plain; charset=utf-8",
            "Content-Length: \(errorMessage.utf8.count)",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        
        let response = headers + errorMessage
        
        if let data = response.data(using: .utf8) {
            connection.send(content: data, completion: .idempotent)
        }
    }
    
    private func send400Response(connection: NWConnection) {
        let errorMessage = "400 Bad Request"
        let headers = [
            "HTTP/1.1 400 Bad Request",
            "Content-Type: text/plain; charset=utf-8",
            "Content-Length: \(errorMessage.utf8.count)",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        
        let response = headers + errorMessage
        
        if let data = response.data(using: .utf8) {
            connection.send(content: data, completion: .idempotent)
        }
    }
}

class FileHandler {
    func handleRequest(path: String, connection: NWConnection) {
        // Default implementation does nothing
        send404Response(connection: connection)
    }
    
    func send404Response(connection: NWConnection) {
        let errorMessage = "404 Not Found"
        let headers = [
            "HTTP/1.1 404 Not Found",
            "Content-Type: text/plain; charset=utf-8",
            "Content-Length: \(errorMessage.utf8.count)",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        
        let response = headers + errorMessage
        
        if let data = response.data(using: .utf8) {
            connection.send(content: data, completion: .idempotent)
        }
    }
}

class StaticDirectoryHandler: FileHandler {
    private let directoryPath: String
    private let fileManager = FileManager.default
    
    init(directoryPath: String) {
        self.directoryPath = directoryPath
    }
    
    override func handleRequest(path: String, connection: NWConnection) {
        // Clean the requested path
        var cleanPath = path
        if cleanPath.hasPrefix("/") {
            cleanPath.removeFirst()
        }
        
        // Check if path is empty or a directory
        if cleanPath.isEmpty {
            sendDirectoryListing(connection: connection)
            return
        }
        
        // Construct file path
        let filePath = (directoryPath as NSString).appendingPathComponent(cleanPath)
        
        // Check if file exists
        if fileManager.fileExists(atPath: filePath) {
            if let fileData = try? Data(contentsOf: URL(fileURLWithPath: filePath)) {
                // Determine content type based on file extension
                let contentType = mimeType(for: filePath)
                
                // Format headers properly with correct line endings
                // Each header line must end with \r\n and the headers must be separated from the body with \r\n\r\n
                let headers = [
                    "HTTP/1.1 200 OK",
                    "Content-Type: \(contentType)",
                    "Content-Length: \(fileData.count)",
                    "Access-Control-Allow-Origin: *",
                    "Content-Disposition: inline; filename=\"\((filePath as NSString).lastPathComponent)\"",
                    "X-Content-Type-Options: nosniff",
                    "Cache-Control: no-cache",
                    "Connection: close",
                    "",
                    ""
                ].joined(separator: "\r\n")
                
                if let headerData = headers.data(using: .utf8) {
                    connection.send(content: headerData, completion: .contentProcessed({ error in
                        if error == nil {
                            connection.send(content: fileData, completion: .idempotent)
                        } else {
                            print("Error sending file header: \(error?.localizedDescription ?? "unknown")")
                        }
                    }))
                }
            } else {
                send500Response(connection: connection)
            }
        } else {
            send404Response(connection: connection)
        }
    }
    
    private func sendDirectoryListing(connection: NWConnection) {
        // Create a simple HTML directory listing that's more DLNA-friendly
        var htmlContent: String
        
        if _enhancedDLNAMode {
            // Enhanced DLNA mode - create directory listing that's optimized for Roku Media Player
            htmlContent = """
            <!DOCTYPE html>
            <html>
            <head>
                <title>Media Server for Roku</title>
                <meta name="viewport" content="width=device-width, initial-scale=1">
                <meta http-equiv="Content-Type" content="text/html; charset=UTF-8">
                <style>
                    body { font-family: sans-serif; margin: 20px; background-color: #f0f0f0; }
                    h1 { color: #0066cc; text-align: center; }
                    .container { max-width: 900px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }
                    .file-list { list-style: none; padding: 0; display: flex; flex-wrap: wrap; justify-content: center; }
                    .file-item { width: 200px; margin: 10px; padding: 15px; background: #f9f9f9; border-radius: 8px; text-align: center; box-shadow: 0 1px 3px rgba(0,0,0,0.08); }
                    .file-item:hover { background: #e9f5ff; }
                    .file-list a { text-decoration: none; color: #0066cc; display: block; }
                    .file-list a:hover { color: #004499; }
                    .image { width: 180px; height: 180px; object-fit: cover; display: block; margin: 0 auto 10px; border-radius: 4px; }
                    .file-name { word-break: break-all; font-size: 14px; }
                    footer { text-align: center; margin-top: 20px; font-size: 12px; color: #666; }
                </style>
            </head>
            <body>
                <div class="container">
                    <h1>Available Media</h1>
                    <div class="file-list">
            """
        } else {
            // Standard mode - simpler listing
            htmlContent = """
            <!DOCTYPE html>
            <html>
            <head>
                <title>Media Server</title>
                <meta name="viewport" content="width=device-width, initial-scale=1">
                <style>
                    body { font-family: Arial, sans-serif; margin: 20px; }
                    h1 { color: #333; }
                    .file-list { list-style: none; padding: 0; }
                    .file-list li { margin: 10px 0; padding: 10px; background: #f5f5f5; border-radius: 5px; }
                    .file-list a { text-decoration: none; color: #0066cc; display: block; }
                    .image { max-width: 200px; height: auto; display: block; margin: 10px 0; border-radius: 5px; }
                </style>
            </head>
            <body>
                <h1>Available Media</h1>
                <ul class="file-list">
            """
        }
        
        do {
            let fileURLs = try FileManager.default.contentsOfDirectory(
                at: URL(fileURLWithPath: directoryPath),
                includingPropertiesForKeys: nil
            )
            
            let sortedURLs = fileURLs.sorted { $0.lastPathComponent > $1.lastPathComponent }
            
            for fileURL in sortedURLs {
                let fileName = fileURL.lastPathComponent
                let isImage = mimeType(for: fileURL.path).hasPrefix("image/")
                
                if isImage {
                    if _enhancedDLNAMode {
                        htmlContent += """
                        <div class="file-item">
                            <a href="/\(fileName)">
                                <img src="/\(fileName)" class="image" alt="\(fileName)">
                                <div class="file-name">\(fileName)</div>
                            </a>
                        </div>
                        """
                    } else {
                        htmlContent += """
                        <li>
                            <a href="/\(fileName)">
                                <img src="/\(fileName)" class="image">
                                \(fileName)
                            </a>
                        </li>
                        """
                    }
                } else {
                    if _enhancedDLNAMode {
                        htmlContent += """
                        <div class="file-item">
                            <a href="/\(fileName)">
                                <div class="file-name">\(fileName)</div>
                            </a>
                        </div>
                        """
                    } else {
                        htmlContent += """
                        <li>
                            <a href="/\(fileName)">\(fileName)</a>
                        </li>
                        """
                    }
                }
            }
        } catch {
            if _enhancedDLNAMode {
                htmlContent += "<div class=\"file-item\">Error reading directory: \(error.localizedDescription)</div>"
            } else {
                htmlContent += "<li>Error reading directory: \(error.localizedDescription)</li>"
            }
        }
        
        if _enhancedDLNAMode {
            htmlContent += """
                    </div>
                    <footer>
                        iOS Media Server | Roku-Compatible
                    </footer>
                </div>
            </body>
            </html>
            """
        } else {
            htmlContent += """
                </ul>
            </body>
            </html>
            """
        }
        
        // Format headers properly with DLNA tags
        let headers = [
            "HTTP/1.1 200 OK",
            "Content-Type: text/html; charset=utf-8",
            "Content-Length: \(htmlContent.utf8.count)",
            "Access-Control-Allow-Origin: *",
            "X-DLNA-Server: 1",
            "X-Content-Type-Options: nosniff",
            "Cache-Control: no-cache",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        
        let response = headers + htmlContent
        
        if let data = response.data(using: .utf8) {
            connection.send(content: data, completion: .idempotent)
        }
    }
    
    private func send500Response(connection: NWConnection) {
        let errorMessage = "500 Internal Server Error"
        let headers = [
            "HTTP/1.1 500 Internal Server Error",
            "Content-Type: text/plain; charset=utf-8",
            "Content-Length: \(errorMessage.utf8.count)",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        
        let response = headers + errorMessage
        
        if let data = response.data(using: .utf8) {
            connection.send(content: data, completion: .idempotent)
        }
    }
    
    private func mimeType(for path: String) -> String {
        let ext = (path as NSString).pathExtension.lowercased()
        
        switch ext {
        case "jpg", "jpeg":
            return "image/jpeg"
        case "png":
            return "image/png"
        case "gif":
            return "image/gif"
        case "html", "htm":
            return "text/html"
        case "txt":
            return "text/plain"
        case "css":
            return "text/css"
        case "js":
            return "application/javascript"
        case "json":
            return "application/json"
        default:
            return "application/octet-stream"
        }
    }
    
    func addDefaultHandlers() -> StaticDirectoryHandler {
        return self
    }
    
    // Add property to enable enhanced DLNA mode
    var enhancedDLNAMode: Bool {
        get {
            return _enhancedDLNAMode
        }
        set {
            _enhancedDLNAMode = newValue
        }
    }
    
    // Helper for send directory listing
    private var _enhancedDLNAMode: Bool {
        get {
            return objc_getAssociatedObject(self, &AssociatedKeys.enhancedDLNAMode) as? Bool ?? false
        }
        set {
            objc_setAssociatedObject(self, &AssociatedKeys.enhancedDLNAMode, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }
}

// Associated keys for property association
private struct AssociatedKeys {
    static var enhancedDLNAMode = "enhancedDLNAMode"
}

class DeviceXMLHandler: FileHandler {
    private weak var manager: RokuGalleryCastManager?
    
    init(manager: RokuGalleryCastManager) {
        self.manager = manager
        super.init()
    }
    
    override func handleRequest(path: String, connection: NWConnection) {
        guard let mgr = manager else {
            sendErrorResponse(connection: connection)
            return
        }
        
        // Get the device XML from the manager
        let deviceXML = mgr.generateDeviceDescriptionXML()
        if deviceXML.isEmpty {
            sendErrorResponse(connection: connection)
            return
        }
        
        // Create response headers with proper formatting
        let headers = [
            "HTTP/1.1 200 OK",
            "Content-Type: text/xml; charset=utf-8",
            "Content-Length: \(deviceXML.count)",
            "Access-Control-Allow-Origin: *",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        
        // Combine headers and XML content
        let fullResponse = headers + deviceXML
        
        // Convert to data and send
        guard let responseData = fullResponse.data(using: .utf8) else {
            sendErrorResponse(connection: connection)
            return
        }
        
        connection.send(content: responseData, completion: .idempotent)
    }
    
    private func sendErrorResponse(connection: NWConnection) {
        let errorMessage = "Internal Server Error"
        let headers = [
            "HTTP/1.1 500 Internal Server Error",
            "Content-Type: text/plain; charset=utf-8",
            "Content-Length: \(errorMessage.utf8.count)",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        
        let response = headers + errorMessage
        
        if let data = response.data(using: .utf8) {
            connection.send(content: data, completion: .idempotent)
        }
    }
}

class ContentDirectoryHandler: FileHandler {
    override func handleRequest(path: String, connection: NWConnection) {
        let contentDirectoryXML = """
        <?xml version="1.0" encoding="utf-8"?>
        <scpd xmlns="urn:schemas-upnp-org:service-1-0">
            <specVersion>
                <major>1</major>
                <minor>0</minor>
            </specVersion>
            <actionList>
                <action>
                    <name>GetSearchCapabilities</name>
                    <argumentList>
                        <argument>
                            <name>SearchCaps</name>
                            <direction>out</direction>
                            <relatedStateVariable>SearchCapabilities</relatedStateVariable>
                        </argument>
                    </argumentList>
                </action>
                <action>
                    <name>GetSortCapabilities</name>
                    <argumentList>
                        <argument>
                            <name>SortCaps</name>
                            <direction>out</direction>
                            <relatedStateVariable>SortCapabilities</relatedStateVariable>
                        </argument>
                    </argumentList>
                </action>
                <action>
                    <name>GetSystemUpdateID</name>
                    <argumentList>
                        <argument>
                            <name>Id</name>
                            <direction>out</direction>
                            <relatedStateVariable>SystemUpdateID</relatedStateVariable>
                        </argument>
                    </argumentList>
                </action>
                <action>
                    <name>Browse</name>
                    <argumentList>
                        <argument>
                            <name>ObjectID</name>
                            <direction>in</direction>
                            <relatedStateVariable>A_ARG_TYPE_ObjectID</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>BrowseFlag</name>
                            <direction>in</direction>
                            <relatedStateVariable>A_ARG_TYPE_BrowseFlag</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>Filter</name>
                            <direction>in</direction>
                            <relatedStateVariable>A_ARG_TYPE_Filter</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>StartingIndex</name>
                            <direction>in</direction>
                            <relatedStateVariable>A_ARG_TYPE_Index</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>RequestedCount</name>
                            <direction>in</direction>
                            <relatedStateVariable>A_ARG_TYPE_Count</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>SortCriteria</name>
                            <direction>in</direction>
                            <relatedStateVariable>A_ARG_TYPE_SortCriteria</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>Result</name>
                            <direction>out</direction>
                            <relatedStateVariable>A_ARG_TYPE_Result</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>NumberReturned</name>
                            <direction>out</direction>
                            <relatedStateVariable>A_ARG_TYPE_Count</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>TotalMatches</name>
                            <direction>out</direction>
                            <relatedStateVariable>A_ARG_TYPE_Count</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>UpdateID</name>
                            <direction>out</direction>
                            <relatedStateVariable>A_ARG_TYPE_UpdateID</relatedStateVariable>
                        </argument>
                    </argumentList>
                </action>
            </actionList>
            <serviceStateTable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_BrowseFlag</name>
                    <dataType>string</dataType>
                    <allowedValueList>
                        <allowedValue>BrowseMetadata</allowedValue>
                        <allowedValue>BrowseDirectChildren</allowedValue>
                    </allowedValueList>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_ObjectID</name>
                    <dataType>string</dataType>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_UpdateID</name>
                    <dataType>ui4</dataType>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_Filter</name>
                    <dataType>string</dataType>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_Result</name>
                    <dataType>string</dataType>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_Index</name>
                    <dataType>ui4</dataType>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_Count</name>
                    <dataType>ui4</dataType>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_SortCriteria</name>
                    <dataType>string</dataType>
                </stateVariable>
                <stateVariable sendEvents="yes">
                    <name>SystemUpdateID</name>
                    <dataType>ui4</dataType>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>SearchCapabilities</name>
                    <dataType>string</dataType>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>SortCapabilities</name>
                    <dataType>string</dataType>
                </stateVariable>
            </serviceStateTable>
        </scpd>
        """
        
        let headers = [
            "HTTP/1.1 200 OK",
            "Content-Type: text/xml; charset=utf-8",
            "Content-Length: \(contentDirectoryXML.count)",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        
        let response = headers + contentDirectoryXML
        
        if let data = response.data(using: .utf8) {
            connection.send(content: data, completion: .idempotent)
        }
    }
}

class ConnectionManagerHandler: FileHandler {
    override func handleRequest(path: String, connection: NWConnection) {
        let connectionManagerXML = """
        <?xml version="1.0" encoding="utf-8"?>
        <scpd xmlns="urn:schemas-upnp-org:service-1-0">
            <specVersion>
                <major>1</major>
                <minor>0</minor>
            </specVersion>
            <actionList>
                <action>
                    <name>GetProtocolInfo</name>
                    <argumentList>
                        <argument>
                            <name>Source</name>
                            <direction>out</direction>
                            <relatedStateVariable>SourceProtocolInfo</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>Sink</name>
                            <direction>out</direction>
                            <relatedStateVariable>SinkProtocolInfo</relatedStateVariable>
                        </argument>
                    </argumentList>
                </action>
                <action>
                    <name>GetCurrentConnectionIDs</name>
                    <argumentList>
                        <argument>
                            <name>ConnectionIDs</name>
                            <direction>out</direction>
                            <relatedStateVariable>CurrentConnectionIDs</relatedStateVariable>
                        </argument>
                    </argumentList>
                </action>
                <action>
                    <name>GetCurrentConnectionInfo</name>
                    <argumentList>
                        <argument>
                            <name>ConnectionID</name>
                            <direction>in</direction>
                            <relatedStateVariable>A_ARG_TYPE_ConnectionID</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>RcsID</name>
                            <direction>out</direction>
                            <relatedStateVariable>A_ARG_TYPE_RcsID</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>AVTransportID</name>
                            <direction>out</direction>
                            <relatedStateVariable>A_ARG_TYPE_AVTransportID</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>ProtocolInfo</name>
                            <direction>out</direction>
                            <relatedStateVariable>A_ARG_TYPE_ProtocolInfo</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>PeerConnectionManager</name>
                            <direction>out</direction>
                            <relatedStateVariable>A_ARG_TYPE_ConnectionManager</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>PeerConnectionID</name>
                            <direction>out</direction>
                            <relatedStateVariable>A_ARG_TYPE_ConnectionID</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>Direction</name>
                            <direction>out</direction>
                            <relatedStateVariable>A_ARG_TYPE_Direction</relatedStateVariable>
                        </argument>
                        <argument>
                            <name>Status</name>
                            <direction>out</direction>
                            <relatedStateVariable>A_ARG_TYPE_ConnectionStatus</relatedStateVariable>
                        </argument>
                    </argumentList>
                </action>
            </actionList>
            <serviceStateTable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_ConnectionStatus</name>
                    <dataType>string</dataType>
                    <allowedValueList>
                        <allowedValue>OK</allowedValue>
                        <allowedValue>ContentFormatMismatch</allowedValue>
                        <allowedValue>InsufficientBandwidth</allowedValue>
                        <allowedValue>UnreliableChannel</allowedValue>
                        <allowedValue>Unknown</allowedValue>
                    </allowedValueList>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_ConnectionManager</name>
                    <dataType>string</dataType>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_Direction</name>
                    <dataType>string</dataType>
                    <allowedValueList>
                        <allowedValue>Input</allowedValue>
                        <allowedValue>Output</allowedValue>
                    </allowedValueList>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_ProtocolInfo</name>
                    <dataType>string</dataType>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_ConnectionID</name>
                    <dataType>i4</dataType>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_AVTransportID</name>
                    <dataType>i4</dataType>
                </stateVariable>
                <stateVariable sendEvents="no">
                    <name>A_ARG_TYPE_RcsID</name>
                    <dataType>i4</dataType>
                </stateVariable>
                <stateVariable sendEvents="yes">
                    <name>SourceProtocolInfo</name>
                    <dataType>string</dataType>
                </stateVariable>
                <stateVariable sendEvents="yes">
                    <name>SinkProtocolInfo</name>
                    <dataType>string</dataType>
                </stateVariable>
                <stateVariable sendEvents="yes">
                    <name>CurrentConnectionIDs</name>
                    <dataType>string</dataType>
                </stateVariable>
            </serviceStateTable>
        </scpd>
        """
        
        let headers = [
            "HTTP/1.1 200 OK",
            "Content-Type: text/xml; charset=utf-8",
            "Content-Length: \(connectionManagerXML.count)",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        
        let response = headers + connectionManagerXML
        
        if let data = response.data(using: .utf8) {
            connection.send(content: data, completion: .idempotent)
        }
    }
}

class ContentDirectoryControlHandler: FileHandler {
    override func handleRequest(path: String, connection: NWConnection) {
        // Handle POST requests to control endpoint
        let responseXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">
            <s:Body>
                <u:BrowseResponse xmlns:u="urn:schemas-upnp-org:service:ContentDirectory:1">
                    <Result>&lt;DIDL-Lite xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/" xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/"&gt;&lt;container id="0" parentID="-1" restricted="1"&gt;&lt;dc:title&gt;Root&lt;/dc:title&gt;&lt;upnp:class&gt;object.container&lt;/upnp:class&gt;&lt;/container&gt;&lt;/DIDL-Lite&gt;</Result>
                    <NumberReturned>1</NumberReturned>
                    <TotalMatches>1</TotalMatches>
                    <UpdateID>1</UpdateID>
                </u:BrowseResponse>
            </s:Body>
        </s:Envelope>
        """
        
        let headers = [
            "HTTP/1.1 200 OK",
            "Content-Type: text/xml; charset=utf-8",
            "Content-Length: \(responseXML.count)",
            "EXT:",
            "Server: iOS/16.0 UPnP/1.1 RokuCastApp/1.0",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        
        let response = headers + responseXML
        
        if let data = response.data(using: .utf8) {
            connection.send(content: data, completion: .idempotent)
        }
    }
}

class ConnectionManagerControlHandler: FileHandler {
    override func handleRequest(path: String, connection: NWConnection) {
        // Handle POST requests to control endpoint
        let responseXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">
            <s:Body>
                <u:GetProtocolInfoResponse xmlns:u="urn:schemas-upnp-org:service:ConnectionManager:1">
                    <Source>http-get:*:image/jpeg:*,http-get:*:image/png:*</Source>
                    <Sink></Sink>
                </u:GetProtocolInfoResponse>
            </s:Body>
        </s:Envelope>
        """
        
        let headers = [
            "HTTP/1.1 200 OK",
            "Content-Type: text/xml; charset=utf-8",
            "Content-Length: \(responseXML.count)",
            "EXT:",
            "Server: iOS/16.0 UPnP/1.1 RokuCastApp/1.0",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        
        let response = headers + responseXML
        
        if let data = response.data(using: .utf8) {
            connection.send(content: data, completion: .idempotent)
        }
    }
}

class StaticDataHandler: FileHandler {
    private let data: Data
    private let mimeType: String
    
    init(data: Data, mimeType: String) {
        self.data = data
        self.mimeType = mimeType
        super.init()
    }
    
    override func handleRequest(path: String, connection: NWConnection) {
        // Create response headers
        let headers = [
            "HTTP/1.1 200 OK",
            "Content-Type: \(mimeType)",
            "Content-Length: \(data.count)",
            "Access-Control-Allow-Origin: *",
            "X-Content-Type-Options: nosniff",
            "Cache-Control: max-age=3600",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        
        if let headerData = headers.data(using: .utf8) {
            connection.send(content: headerData, completion: .contentProcessed({ error in
                if error == nil {
                    connection.send(content: self.data, completion: .idempotent)
                } else {
                    print("Error sending data header: \(error?.localizedDescription ?? "unknown")")
                }
            }))
        }
    }
} 