import Foundation
import UIKit
import Network

// Protocol for the AndroidTVCastManager delegate
protocol AndroidTVCastManagerDelegate: AnyObject {
    func castManagerDidStart()
    func castManagerDidStop()
    func castManager(didEncounterError error: Error)
    func castManager(didUpdateStatus status: String)
}

// AndroidTVCastManager class that handles image casting to Android TV
class AndroidTVCastManager {
    
    // MARK: - Types
    enum CastError: Error, LocalizedError {
        case serverStartFailure
        case noDeviceSelected
        case networkAddressUnavailable
        case imageSaveFailure
        case castingFailure(String)
        case serviceError(String)
        
        var errorDescription: String? {
            switch self {
            case .serverStartFailure:
                return "Failed to start the local server"
            case .noDeviceSelected:
                return "No Android TV device selected"
            case .networkAddressUnavailable:
                return "Could not determine the device's network address"
            case .imageSaveFailure:
                return "Failed to save the image for casting"
            case .castingFailure(let message):
                return "Failed to cast: \(message)"
            case .serviceError(let message):
                return "Cast service error: \(message)"
            }
        }
    }
    
    // MARK: - Properties
    static let shared = AndroidTVCastManager()
    
    weak var delegate: AndroidTVCastManagerDelegate?
    
    private var httpServer: HttpServer?
    private var tempDirectoryURL: URL?
    private var localServerPort: UInt16 = 8008
    private var ipAddress: String?
    
    // Cast service properties
    private let castServiceURL = "http://192.168.0.105:5001"
    
    // Current image being served
    private var currentImagePath: String?
    
    // Available devices from the cast service
    private(set) var discoveredDevices: [CastDevice] = []
    private(set) var selectedDevice: CastDevice?
    private var connectedTVIPAddress: String?
    
    private init() {
        setupTempDirectory()
        determineIPAddress()
    }
    
    deinit {
        stopServer()
        cleanupTempDirectory()
    }
    
    // MARK: - Public Methods
    
    // Add method to set connected TV
    func setConnectedTV(ipAddress: String?) {
        print("AndroidTVCastManager: Setting connected TV IP to: \(ipAddress ?? "nil")")
        
        if let ipAddress = ipAddress {
            // Create a device for the connected TV
            let device = CastDevice(
                name: "Connected Android TV",
                ipAddress: ipAddress,
                port: 8009,
                uuid: "connected-device"
            )
            
            // Update both the selected device and discovered devices
            self.selectedDevice = device
            self.discoveredDevices = [device]
            self.connectedTVIPAddress = ipAddress  // Store the IP address
            
            print("AndroidTVCastManager: Created and selected device with IP: \(ipAddress)")
            delegate?.castManager(didUpdateStatus: "Connected to \(device.name) at \(ipAddress)")
        } else {
            // Clear all device-related state
            self.selectedDevice = nil
            self.discoveredDevices.removeAll()
            self.connectedTVIPAddress = nil
            
            print("AndroidTVCastManager: Cleared selected device")
            delegate?.castManager(didUpdateStatus: "Disconnected")
        }
    }
    
    /// Start discovery of Android TV devices on the network
    func startDeviceDiscovery() {
        // If we have a connected TV, use that instead of discovering
        if let ipAddress = connectedTVIPAddress {
            setConnectedTV(ipAddress: ipAddress)
            return
        }
        
        delegate?.castManager(didUpdateStatus: "Finding Android TV devices...")
        
        // Query the cast service for available devices
        guard let url = URL(string: "\(castServiceURL)/devices") else { return }
        
        let task = URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            DispatchQueue.main.async {
                if let error = error {
                    self?.delegate?.castManager(didEncounterError: CastError.serviceError(error.localizedDescription))
                    return
                }
                
                guard let data = data,
                      let response = try? JSONDecoder().decode(DevicesResponse.self, from: data) else {
                    self?.delegate?.castManager(didEncounterError: CastError.serviceError("Invalid response from cast service"))
                    return
                }
                
                self?.discoveredDevices = response.devices.map { deviceInfo in
                    CastDevice(
                        name: deviceInfo.name,
                        ipAddress: deviceInfo.address,
                        port: UInt16(deviceInfo.port),
                        uuid: deviceInfo.uuid
                    )
                }
                
                if !(self?.discoveredDevices.isEmpty ?? true) {
                    // Auto-select the first device
                    self?.selectedDevice = self?.discoveredDevices.first
                    self?.delegate?.castManager(didUpdateStatus: "Found \(self?.discoveredDevices.count ?? 0) device(s)")
                } else {
                    self?.delegate?.castManager(didUpdateStatus: "No devices found")
                }
            }
        }
        task.resume()
    }
    
    /// Cast an image to the Android TV device
    func castImage(_ image: UIImage) {
        print("AndroidTVCastManager: Starting cast process...")
        
        // First check if we have a selected device
        if selectedDevice == nil, let lastIP = connectedTVIPAddress {
            print("AndroidTVCastManager: Reconnecting to last known device at \(lastIP)")
            setConnectedTV(ipAddress: lastIP)
        }
        
        // Now check if we have a device
        guard let device = selectedDevice else {
            print("AndroidTVCastManager: Error - No device selected")
            delegate?.castManager(didEncounterError: CastError.noDeviceSelected)
            return
        }
        
        print("AndroidTVCastManager: Selected device: \(device.name) at \(device.ipAddress)")
        delegate?.castManager(didUpdateStatus: "Preparing to cast to \(device.name)...")
        
        // Convert image to Data
        guard let imageData = image.jpegData(compressionQuality: 0.9) else {
            delegate?.castManager(didEncounterError: CastError.imageSaveFailure)
            return
        }
        
        // Create multipart form data request
        var request = URLRequest(url: URL(string: "\(castServiceURL)/cast")!)
        let boundary = "Boundary-\(UUID().uuidString)"
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        
        var body = Data()
        
        // Add device UUID
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"device_uuid\"\r\n\r\n".data(using: .utf8)!)
        body.append("connected-device\r\n".data(using: .utf8)!)
        
        // Add image data
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"image\"; filename=\"image.jpg\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
        body.append(imageData)
        body.append("\r\n".data(using: .utf8)!)
        
        // Add closing boundary
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        
        request.httpBody = body
        
        print("AndroidTVCastManager: Sending image to cast service...")
        delegate?.castManager(didUpdateStatus: "Sending image to cast service...")
        
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            if let error = error {
                print("AndroidTVCastManager: Network error: \(error.localizedDescription)")
                self?.delegate?.castManager(didEncounterError: CastError.castingFailure("Network error: \(error.localizedDescription)"))
                return
            }
            
            guard let data = data else {
                self?.delegate?.castManager(didEncounterError: CastError.castingFailure("No data received from cast service"))
                return
            }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    print("AndroidTVCastManager: Received response - \(json)")
                    
                    if let status = json["status"] as? String {
                        if status == "success" {
                            self?.delegate?.castManager(didUpdateStatus: "Image cast successfully!")
                        } else if let errorMessage = json["error"] as? String {
                            print("AndroidTVCastManager: Cast failed - \(errorMessage)")
                            self?.delegate?.castManager(didEncounterError: CastError.castingFailure(errorMessage))
                        }
                    }
                }
            } catch {
                print("AndroidTVCastManager: Failed to parse response: \(error.localizedDescription)")
                self?.delegate?.castManager(didEncounterError: CastError.castingFailure("Failed to parse response"))
            }
        }.resume()
    }
    
    /// Get a URL for direct access to an image
    func getDirectImageURL(for image: UIImage) -> String? {
        if httpServer == nil {
            startServer()
        }
        
        return saveAndGetImageURL(image)
    }
    
    /// Show a direct URL for accessing the image
    func showDirectImageURL(for image: UIImage) {
        guard let imageURL = getDirectImageURL(for: image) else {
            delegate?.castManager(didUpdateStatus: "Failed to generate direct image URL")
            return
        }
        
        delegate?.castManager(didUpdateStatus: "Direct image URL available: \(imageURL)")
        
        // Show an alert with the URL for easy access
        let alert = UIAlertController(
            title: "Direct Image URL",
            message: """
            Your image is available at:
            
            \(imageURL)
            
            This URL has been copied to your clipboard.
            """,
            preferredStyle: .alert
        )
        
        // Copy the URL to clipboard for convenience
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
    
    // MARK: - Private Helper Methods
    
    private func getServerURL() -> String? {
        guard let ipAddress = ipAddress else { return nil }
        return "http://\(ipAddress):\(localServerPort)"
    }
    
    private func saveImage(_ image: UIImage) -> URL? {
        // Generate a unique filename
        let imageFilename = "image_\(Int(Date().timeIntervalSince1970))"
        var fileExtension = ".jpg"
        var imageData: Data?
        
        // Try PNG format first for better quality
        if let pngData = image.pngData() {
            imageData = pngData
            fileExtension = ".png"
        } else if let jpegData = image.jpegData(compressionQuality: 0.9) {
            imageData = jpegData
        } else {
            return nil
        }
        
        guard let data = imageData,
              let tempDirURL = tempDirectoryURL else {
            return nil
        }
        
        let fullFilename = imageFilename + fileExtension
        let imageFileURL = tempDirURL.appendingPathComponent(fullFilename)
        
        do {
            try data.write(to: imageFileURL)
            print("Image saved to: \(imageFileURL)")
            currentImagePath = fullFilename
            return imageFileURL
        } catch {
            print("Error saving image: \(error)")
            return nil
        }
    }
    
    private func getRelativePath(from url: URL) -> String? {
        guard let tempDirURL = tempDirectoryURL else { return nil }
        return url.lastPathComponent
    }
    
    /// Cast an image URL to the Android TV device using our Python service
    private func castImageToDevice(imageURL: String, device: CastDevice) {
        print("AndroidTVCastManager: Casting to device: \(device.name) at \(device.ipAddress):\(device.port)")
        print("AndroidTVCastManager: Image URL: \(imageURL)")
        
        // Create the payload for the cast request
        let payload: [String: Any] = [
            "url": imageURL,
            "device_uuid": "connected-device"  // Use the fixed UUID for the Mi Box
        ]
        
        print("AndroidTVCastManager: Sending payload: \(payload)")
        
        // Send the request to the cast service
        guard let url = URL(string: "\(castServiceURL)/cast") else {
            delegate?.castManager(didEncounterError: CastError.castingFailure("Invalid service URL"))
            return
        }
        
        print("AndroidTVCastManager: Sending request to cast service...")
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        } catch {
            delegate?.castManager(didEncounterError: CastError.castingFailure("Failed to serialize request: \(error.localizedDescription)"))
            return
        }
        
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            if let error = error {
                print("AndroidTVCastManager: Network error: \(error.localizedDescription)")
                self?.delegate?.castManager(didEncounterError: CastError.castingFailure("Network error: \(error.localizedDescription)"))
                return
            }
            
            guard let data = data else {
                self?.delegate?.castManager(didEncounterError: CastError.castingFailure("No data received from cast service"))
                return
            }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    print("AndroidTVCastManager: Received response - \(json)")
                    
                    if let status = json["status"] as? String {
                        if status == "success" {
                            self?.delegate?.castManager(didUpdateStatus: "Image cast successfully!")
                        } else if let errorMessage = json["error"] as? String {
                            print("AndroidTVCastManager: Cast failed - \(errorMessage)")
                            self?.delegate?.castManager(didEncounterError: CastError.castingFailure(errorMessage))
                        }
                    }
                }
            } catch {
                print("AndroidTVCastManager: Failed to parse response: \(error.localizedDescription)")
                self?.delegate?.castManager(didEncounterError: CastError.castingFailure("Failed to parse response"))
            }
        }.resume()
    }
    
    /// Determine the device's IP address
    private func determineIPAddress() {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        
        guard getifaddrs(&ifaddr) == 0,
              let firstAddr = ifaddr else {
            return
        }
        
        defer { freeifaddrs(ifaddr) }
        
        // Look for the WiFi interface
        var ptr = firstAddr
        while ptr != nil {
            defer { ptr = ptr.pointee.ifa_next }
            
            let interface = ptr.pointee
            let addrFamily = interface.ifa_addr.pointee.sa_family
            let interfaceName = String(cString: interface.ifa_name)
            
            // Check for IPv4 and WiFi interface (en0)
            if addrFamily == UInt8(AF_INET), interfaceName == "en0" {
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                
                getnameinfo(interface.ifa_addr, socklen_t(interface.ifa_addr.pointee.sa_len),
                           &hostname, socklen_t(hostname.count),
                           nil, 0, NI_NUMERICHOST)
                
                if let ipString = String(validatingUTF8: hostname) {
                    ipAddress = ipString
                    print("Found IP address: \(ipString)")
                    break
                }
            }
        }
    }
    
    /// Save an image to a temporary file and return its URL
    private func saveAndGetImageURL(_ image: UIImage) -> String? {
        // Generate a unique filename
        let imageFilename = "image_\(Int(Date().timeIntervalSince1970))"
        var fileExtension = ".jpg"
        var imageData: Data?
        
        // Try PNG format first for better quality
        if let pngData = image.pngData() {
            imageData = pngData
            fileExtension = ".png"
        } else if let jpegData = image.jpegData(compressionQuality: 0.9) {
            imageData = jpegData
        } else {
            return nil
        }
        
        guard let data = imageData,
              let tempDirURL = tempDirectoryURL,
              let ipAddress = ipAddress else {
            return nil
        }
        
        let fullFilename = imageFilename + fileExtension
        let imageFileURL = tempDirURL.appendingPathComponent(fullFilename)
        
        do {
            try data.write(to: imageFileURL)
            print("Image saved to: \(imageFileURL)")
            
            // Update the current image path
            currentImagePath = fullFilename
            
            // Generate the full URL that can be accessed by the Android TV
            return "http://\(ipAddress):\(localServerPort)/\(fullFilename)"
        } catch {
            print("Error saving image: \(error)")
            return nil
        }
    }
    
    /// Start the HTTP server
    private func startServer() {
        httpServer = HttpServer()
        
        guard let server = httpServer,
              let tempDirURL = tempDirectoryURL else {
            delegate?.castManager(didEncounterError: CastError.serverStartFailure)
            return
        }
        
        // Set up the server to serve files from our temp directory
        server["/"] = StaticDirectoryHandler(directoryPath: tempDirURL.path)
        
        // Start the server
        do {
            try server.start(port: localServerPort)
            delegate?.castManagerDidStart()
            print("Server started on port \(localServerPort)")
        } catch {
            httpServer = nil
            delegate?.castManager(didEncounterError: error)
            print("Error starting server: \(error)")
        }
    }
    
    /// Stop the HTTP server
    private func stopServer() {
        httpServer?.stop()
        httpServer = nil
        delegate?.castManagerDidStop()
    }
    
    /// Set up a temporary directory for storing images
    private func setupTempDirectory() {
        let tempBaseURL = FileManager.default.temporaryDirectory
        let castingDirURL = tempBaseURL.appendingPathComponent("AndroidTVImageCasting", isDirectory: true)
        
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
    
    /// Clean up the temporary directory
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
    
    // New method for direct casting (not using the Python service)
    private func castImageDirectToDevice(imageURL: String, device: CastDevice) {
        print("AndroidTVCastManager: Attempting direct cast to \(device.name) at \(device.ipAddress)")
        delegate?.castManager(didUpdateStatus: "Casting directly to \(device.name)...")
        
        // First try using the Python service
        castImageToDevice(imageURL: imageURL, device: device)
    }
}

// MARK: - Response Types

private struct DeviceInfo: Codable {
    let name: String
    let model_name: String
    let uuid: String
    let address: String
    let port: Int
}

private struct DevicesResponse: Codable {
    let devices: [DeviceInfo]
}

private struct CastResponse: Codable {
    let status: String
    let message: String?
    let error: String?
}

/// Structure to represent a Cast device (Android TV)
struct CastDevice {
    let name: String
    let ipAddress: String
    let port: UInt16
    let uuid: String
} 