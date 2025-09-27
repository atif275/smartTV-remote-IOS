import Foundation
import Network
import os.log

class RokuDeviceManager {
    // Singleton instance
    static let shared = RokuDeviceManager()
    
    // Properties
    private(set) var discoveredDevices: [RokuDevice] = []
    private(set) var selectedDevice: RokuDevice?
    private(set) var isConnected: Bool = false
    
    // Callbacks
    var devicesDiscovered: (([RokuDevice]) -> Void)?
    var connectionStatusChanged: ((Bool) -> Void)?
    var discoveryStatusChanged: ((String) -> Void)?
    
    private var discoverySocket: NWConnection?
    private let discoveryGroup = DispatchGroup()
    private let logger = OSLog(subsystem: "com.rokuremote", category: "Discovery")
    private var isScanning = false
    
    private init() {}
    
    // MARK: - Device Discovery
    func discoverDevices() {
        // Clear previous state but not devices - important for UI consistency
        isScanning = false
        discoverySocket?.cancel()
        discoverySocket = nil
        
        // Notify that discovery has started
        DispatchQueue.main.async {
            self.discoveryStatusChanged?("Searching for Roku devices...")
        }
        os_log("Starting Roku device discovery", log: logger, type: .info)
        
        // Skip SSDP and go directly to IP scanning which is more reliable
        startDirectScan()
    }
    
    private func startDirectScan() {
        guard !isScanning else { 
            os_log("Scan already in progress, stopping current scan first", log: logger, type: .info)
            stopDiscovery()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.startDirectScan()
            }
            return 
        }
        
        isScanning = true
        
        os_log("Starting direct IP scan for Roku devices", log: logger, type: .info)
        DispatchQueue.main.async {
            self.discoveryStatusChanged?("Scanning network for Roku devices...")
        }
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            
            // Get the device's IP address to determine the subnet
            let subnet = self.getCurrentSubnet() ?? "192.168.1"
            os_log("Using subnet for scan: %{public}@", log: self.logger, type: .info, subnet)
            
            // Create a list of possible subnet addresses to try, prioritizing the current subnet
            var possibleSubnets = [subnet]
            
            // Add other common subnets as fallbacks
            for otherSubnet in ["192.168.0", "192.168.1", "192.168.2", "10.0.0", "10.0.1"] {
                if otherSubnet != subnet && !possibleSubnets.contains(otherSubnet) {
                    possibleSubnets.append(otherSubnet)
                }
            }
            
            // Create a dispatch group to track completion
            let scanGroup = DispatchGroup()
            var foundDevice = false
            var discoveredInScan = false
            
            for subnet in possibleSubnets {
                // Update UI to show current subnet being scanned
                DispatchQueue.main.async {
                    self.discoveryStatusChanged?("Scanning subnet \(subnet)...")
                }
                
                // Scan a smaller range first for faster results (common router-assigned IPs)
                let initialRange = 1...20
                discoveredInScan = self.scanIPRange(subnet: subnet, range: initialRange, group: scanGroup)
                foundDevice = foundDevice || discoveredInScan
                
                // Even if we found devices, continue scanning for more on this subnet
                // If no devices found in the initial range, scan the rest
                let remainingRange = 21...254
                discoveredInScan = self.scanIPRange(subnet: subnet, range: remainingRange, group: scanGroup)
                foundDevice = foundDevice || discoveredInScan
            }
            
            // Wait for all scans to complete
            scanGroup.wait()
            
            // Update UI based on results
            DispatchQueue.main.async {
                if self.discoveredDevices.isEmpty {
                    self.discoveryStatusChanged?("No Roku devices found. Please enter an IP address manually.")
                } else {
                    self.discoveryStatusChanged?("Found \(self.discoveredDevices.count) Roku device(s)")
                }
                
                // Make sure we notify about any discovered devices
                self.devicesDiscovered?(self.discoveredDevices)
            }
            
            self.isScanning = false
        }
    }
    
    private func scanIPRange(subnet: String, range: ClosedRange<Int>, group: DispatchGroup) -> Bool {
        var foundDevice = false
        let scanSemaphore = DispatchSemaphore(value: 0)
        
        for i in range {
            let ipToTry = "\(subnet).\(i)"
            os_log("Trying IP: %{public}@", log: self.logger, type: .debug, ipToTry)
            
            group.enter()
            
            // Create a URL for the device info endpoint
            guard let url = URL(string: "http://\(ipToTry):8060/query/device-info") else {
                group.leave()
                continue
            }
            
            var request = URLRequest(url: url)
            request.timeoutInterval = 0.5 // Increase timeout slightly to be more reliable
            
            let task = URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
                defer { group.leave() }
                guard let self = self else { return }
                
                if let data = data,
                   let xmlString = String(data: data, encoding: .utf8),
                   xmlString.lowercased().contains("roku") {
                    os_log("Found Roku device at: %{public}@", log: self.logger, type: .info, ipToTry)
                    foundDevice = true
                    
                    // Create a device and parse the XML directly
                    var device = RokuDevice(ipAddress: ipToTry, port: 8060)
                    
                    // Extract device name
                    if let nameRange = xmlString.range(of: "<friendly-name>(.*?)</friendly-name>", options: .regularExpression),
                       let name = xmlString[nameRange].components(separatedBy: ">").last?.components(separatedBy: "<").first {
                        device.name = name
                    }
                    
                    // Extract model name
                    if let modelRange = xmlString.range(of: "<model-name>(.*?)</model-name>", options: .regularExpression),
                       let model = xmlString[modelRange].components(separatedBy: ">").last?.components(separatedBy: "<").first {
                        device.model = model
                    }
                    
                    // Extract serial number
                    if let serialRange = xmlString.range(of: "<serial-number>(.*?)</serial-number>", options: .regularExpression),
                       let serial = xmlString[serialRange].components(separatedBy: ">").last?.components(separatedBy: "<").first {
                        device.serialNumber = serial
                    }
                    
                    DispatchQueue.main.async {
                        if !self.discoveredDevices.contains(where: { $0.ipAddress == device.ipAddress }) {
                            self.discoveredDevices.append(device)
                            self.devicesDiscovered?(self.discoveredDevices)
                            self.discoveryStatusChanged?("Found Roku device: \(device.name)")
                        }
                    }
                    
                    scanSemaphore.signal()
                }
            }
            
            task.resume()
        }
        
        // Wait for a short time to see if any devices are found before moving on
        _ = scanSemaphore.wait(timeout: .now() + 0.2)
        
        return foundDevice
    }
    
    private func getCurrentSubnet() -> String? {
        // Get list of network interfaces
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0 else { return nil }
        defer { freeifaddrs(ifaddr) }
        
        var ptr = ifaddr
        while ptr != nil {
            defer { ptr = ptr?.pointee.ifa_next }
            
            let interface = ptr?.pointee
            let addrFamily = interface?.ifa_addr.pointee.sa_family
            
            // Check for IPv4 or IPv6 interface
            if addrFamily == UInt8(AF_INET) || addrFamily == UInt8(AF_INET6) {
                // Get interface name
                let name = String(cString: (interface?.ifa_name)!)
                
                // Check if it's a WiFi or ethernet interface
                if name == "en0" || name == "en1" {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    getnameinfo(interface?.ifa_addr, socklen_t((interface?.ifa_addr.pointee.sa_len)!),
                                &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST)
                    
                    if let ipAddress = String(cString: hostname, encoding: .utf8) {
                        // Extract subnet from IP (e.g., 192.168.1.x -> 192.168.1)
                        let components = ipAddress.components(separatedBy: ".")
                        if components.count >= 3 {
                            let subnet = components[0...2].joined(separator: ".")
                            return subnet
                        }
                    }
                }
            }
        }
        
        return nil
    }
    
    // MARK: - Manual Device Addition
    func addDeviceManually(ipAddress: String, port: Int = 8060) {
        os_log("Manually adding device with IP: %{public}@", log: logger, type: .info, ipAddress)
        let device = RokuDevice(ipAddress: ipAddress, port: port)
        
        // Test connection by requesting device info
        fetchDeviceInfo(device) { [weak self] success, updatedDevice in
            guard let self = self else { return }
            
            if success, let updatedDevice = updatedDevice {
                os_log("Successfully connected to manual device: %{public}@", log: self.logger, type: .info, updatedDevice.name)
                
                // Check if device is already in the list
                if !self.discoveredDevices.contains(where: { $0.ipAddress == updatedDevice.ipAddress }) {
                    self.discoveredDevices.append(updatedDevice)
                    DispatchQueue.main.async {
                        self.devicesDiscovered?(self.discoveredDevices)
                        self.discoveryStatusChanged?("Added device: \(updatedDevice.name)")
                    }
                }
                
                // Connect to the device
                self.connectToDevice(updatedDevice)
            } else {
                os_log("Failed to connect to manual device at: %{public}@", log: self.logger, type: .error, ipAddress)
                DispatchQueue.main.async {
                    self.discoveryStatusChanged?("Failed to connect to device at \(ipAddress)")
                    self.connectionStatusChanged?(false)
                }
            }
        }
    }
    
    // MARK: - Device Connection
    func connectToDevice(_ device: RokuDevice) {
        selectedDevice = device
        
        // Fetch device info to verify connection
        let urlString = "http://\(device.ipAddress):8060/query/device-info"
        guard let url = URL(string: urlString) else {
            os_log("Invalid URL for device info: %{public}@", log: logger, type: .error, urlString)
            connectionStatusChanged?(false)
            return
        }
        
        os_log("Connecting to device: %{public}@", log: logger, type: .info, device.ipAddress)
        
        let task = URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let self = self else { return }
            
            if let error = error {
                os_log("Error connecting to device: %{public}@", log: logger, type: .error, error.localizedDescription)
                self.isConnected = false
                self.connectionStatusChanged?(false)
                return
            }
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                os_log("Successfully connected to device: %{public}@", log: logger, type: .info, device.ipAddress)
                self.isConnected = true
                self.connectionStatusChanged?(true)
                
                // Stop discovery once connected
                self.stopDiscovery()
            } else {
                os_log("Failed to connect to device: %{public}@", log: logger, type: .error, device.ipAddress)
                self.isConnected = false
                self.connectionStatusChanged?(false)
            }
        }
        
        task.resume()
    }
    
    // MARK: - Device Info
    private func fetchDeviceInfo(_ device: RokuDevice, completion: @escaping (Bool, RokuDevice?) -> Void) {
        guard let baseURL = device.baseURL else {
            os_log("Invalid base URL for device: %{public}@", log: logger, type: .error, device.ipAddress)
            completion(false, nil)
            return
        }
        
        let deviceInfoURL = baseURL.appendingPathComponent("query/device-info")
        os_log("Fetching device info from: %{public}@", log: logger, type: .debug, deviceInfoURL.absoluteString)
        
        let task = URLSession.shared.dataTask(with: deviceInfoURL) { [weak self] data, response, error in
            guard let self = self else { return }
            
            if let error = error {
                os_log("Error fetching device info: %{public}@", log: self.logger, type: .error, error.localizedDescription)
                DispatchQueue.main.async {
                    completion(false, nil)
                }
                return
            }
            
            guard let httpResponse = response as? HTTPURLResponse else {
                os_log("Invalid HTTP response", log: self.logger, type: .error)
                DispatchQueue.main.async {
                    completion(false, nil)
                }
                return
            }
            
            os_log("Device info HTTP status: %d", log: self.logger, type: .debug, httpResponse.statusCode)
            
            guard httpResponse.statusCode == 200, let data = data else {
                os_log("HTTP error or no data", log: self.logger, type: .error)
                DispatchQueue.main.async {
                    completion(false, nil)
                }
                return
            }
            
            // Parse XML response
            if let xmlString = String(data: data, encoding: .utf8) {
                os_log("Received XML response: %{public}@", log: self.logger, type: .debug, xmlString)
                
                var updatedDevice = device
                
                // Extract device name
                if let nameRange = xmlString.range(of: "<friendly-name>(.*?)</friendly-name>", options: .regularExpression),
                   let name = xmlString[nameRange].components(separatedBy: ">").last?.components(separatedBy: "<").first {
                    updatedDevice.name = name
                    os_log("Extracted device name: %{public}@", log: self.logger, type: .debug, name)
                }
                
                // Extract model name
                if let modelRange = xmlString.range(of: "<model-name>(.*?)</model-name>", options: .regularExpression),
                   let model = xmlString[modelRange].components(separatedBy: ">").last?.components(separatedBy: "<").first {
                    updatedDevice.model = model
                    os_log("Extracted model name: %{public}@", log: self.logger, type: .debug, model)
                }
                
                // Extract serial number
                if let serialRange = xmlString.range(of: "<serial-number>(.*?)</serial-number>", options: .regularExpression),
                   let serial = xmlString[serialRange].components(separatedBy: ">").last?.components(separatedBy: "<").first {
                    updatedDevice.serialNumber = serial
                    os_log("Extracted serial number: %{public}@", log: self.logger, type: .debug, serial)
                }
                
                DispatchQueue.main.async {
                    completion(true, updatedDevice)
                }
            } else {
                os_log("Could not convert data to string", log: self.logger, type: .error)
                DispatchQueue.main.async {
                    completion(false, nil)
                }
            }
        }
        
        task.resume()
    }
    
    // MARK: - Remote Control Commands
    func sendKeyPress(_ keypress: RokuKeypress) {
        guard let selectedDevice = selectedDevice else {
            os_log("No device selected", log: logger, type: .error)
            return
        }
        
        let urlString = "http://\(selectedDevice.ipAddress):8060/keypress/\(keypress.rawValue)"
        guard let url = URL(string: urlString) else {
            os_log("Invalid URL for keypress: %{public}@", log: logger, type: .error, urlString)
            return
        }
        
        os_log("Sending keypress: %{public}@ to %{public}@", log: logger, type: .info, keypress.rawValue, selectedDevice.ipAddress)
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        
        let task = URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            
            if let error = error {
                os_log("Error sending keypress: %{public}@", log: self.logger, type: .error, error.localizedDescription)
                return
            }
            
            if let httpResponse = response as? HTTPURLResponse {
                os_log("Keypress response: %d", log: self.logger, type: .debug, httpResponse.statusCode)
            }
        }
        
        task.resume()
    }
    
    // Send text input to Roku device
    func sendText(_ text: String) {
        guard let selectedDevice = selectedDevice else {
            os_log("No device selected", log: logger, type: .error)
            return
        }
        
        // First clear any existing text by sending multiple Backspace keypresses
        for _ in 0..<20 { // Send enough backspaces to clear most reasonable length inputs
            sendKeyPress(.backspace)
            // Small delay between keypresses
            Thread.sleep(forTimeInterval: 0.05)
        }
        
        // Roku requires each character to be sent as a separate Lit_X request
        for char in text {
            // Encode the character for URL
            guard let encodedChar = String(char).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
                os_log("Failed to encode character: %{public}@", log: logger, type: .error, String(char))
                continue
            }
            
            let urlString = "http://\(selectedDevice.ipAddress):8060/keypress/Lit_\(encodedChar)"
            guard let url = URL(string: urlString) else {
                os_log("Invalid URL for text input: %{public}@", log: logger, type: .error, urlString)
                continue
            }
            
            os_log("Sending text input: %{public}@ to %{public}@", log: logger, type: .info, String(char), selectedDevice.ipAddress)
            
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            
            let task = URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
                guard let self = self else { return }
                
                if let error = error {
                    os_log("Error sending text input: %{public}@", log: self.logger, type: .error, error.localizedDescription)
                    return
                }
                
                if let httpResponse = response as? HTTPURLResponse {
                    os_log("Text input response: %d", log: self.logger, type: .debug, httpResponse.statusCode)
                }
            }
            
            task.resume()
            
            // Add a small delay between characters to prevent overwhelming the device
            Thread.sleep(forTimeInterval: 0.1)
        }
    }
    
    // MARK: - Cleanup
    func stopDiscovery() {
        os_log("Stopping discovery", log: logger, type: .info)
        isScanning = false
        discoverySocket?.cancel()
        discoverySocket = nil
        
        DispatchQueue.main.async {
            self.discoveryStatusChanged?("Discovery stopped")
        }
    }
} 