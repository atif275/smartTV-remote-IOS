//
//  RemoteTVManager.swift
//  Demo
//
//  Created by Roman Odyshew on 20.10.2023.
//

import Foundation
import Network
import UIKit

class RemoteTVManager {
    private let queue = DispatchQueue(label: "queue")
    
    private let pairingManager: PairingManager
    private let remoteManager: RemoteManager
    
    public var pairingStateChanged: ((String)->())?
    public var remoteStateChanged: ((String)->())?
    
    private let isMockMode = false
    
    // Track connection state
    private var _isConnected = false
    public var isConnected: Bool {
        return _isConnected
    }
    
    // Track connected host
    private var _connectedHost: String?
    public var connectedHost: String? {
        return _connectedHost
    }
    
    init() {
        let cryptoManager = CryptoManager()
        
        cryptoManager.clientPublicCertificate = {
            guard let url = Bundle.main.url(forResource: "cert", withExtension: "der") else {
                print("Failed to find cert.der")
                return .Error(.loadCertFromURLError(MyError.certNotFound))
            }
            print("Found cert.der at: \(url.path)")
            return CertManager().getSecKey(url)
        }
        
        let tlsManager = TLSManager {
            guard let url = Bundle.main.url(forResource: "cert", withExtension: "p12") else {
                print("Failed to find cert.p12")
                return .Error(.loadCertFromURLError(MyError.certNotFound))
            }
            print("Found cert.p12 at: \(url.path)")
            
            // Use empty password which worked in the logs
            let result = CertManager().cert(url, "")
            if case .Error = result {
                print("Failed to load cert.p12 with empty password")
            } else {
                print("Successfully loaded cert.p12 with empty password")
            }
            return result
        }
        
        tlsManager.secTrustClosure = { secTrust in
            cryptoManager.serverPublicCertificate = {
                if #available(iOS 14.0, *) {
                    guard let key = SecTrustCopyKey(secTrust) else {
                        return .Error(.secTrustCopyKeyError)
                    }
                    return .Result(key)
                } else {
                    guard let key = SecTrustCopyPublicKey(secTrust) else {
                        return .Error(.secTrustCopyKeyError)
                    }
                    return .Result(key)
                }
            }
        }
        
        pairingManager = PairingManager(tlsManager, cryptoManager, DefaultLogger())
        remoteManager = RemoteManager(tlsManager, CommandNetwork.DeviceInfo("client", "iPhone", "1.0.0", "example_app", "235"), DefaultLogger())
    }
    
    func connect(host: String) {
        if isMockMode {
            DispatchQueue.main.async {
                self._isConnected = true
                self._connectedHost = host
                self.remoteStateChanged?("Connected (Mock)")
                self.pairingStateChanged?("Waiting Code")
            }
            return
        }
        
        // Reset connection state at the start of connection attempt
        DispatchQueue.main.async {
            self._isConnected = false
            self._connectedHost = nil
            print("Connection status reset to: disconnected (connection attempt started)")
        }
        
        // Add some additional logging
        print("Attempting to connect to Android TV at \(host)")
        print("Make sure your iPhone and Android TV are on the same WiFi network")
        
        // Validate IP address format
        guard isValidIPAddress(host) else {
            print("Invalid IP address format: \(host)")
            DispatchQueue.main.async {
                self._isConnected = false
                self._connectedHost = nil
                self.remoteStateChanged?("Error: Invalid IP address format")
            }
            return
        }
        
        self.queue.async {
            self.remoteManager.stateChanged = { [weak self] remoteState in
                guard let self = self else { return }
                
                // Ensure callback happens on main thread
                let stateString = remoteState.toString()
                DispatchQueue.main.async {
                    self.remoteStateChanged?(stateString)
                    
                    // Update connection state
                    if stateString.lowercased().contains("connected") || 
                       stateString.lowercased().contains("paired") {
                        self._isConnected = true
                        self._connectedHost = host
                        print("Connection status updated to: connected")
                    } else if stateString.contains("Error") || stateString.contains("Disconnected") {
                        self._isConnected = false
                        self._connectedHost = nil
                        print("Connection status updated to: disconnected")
                    }
                }
                
                // Check for connection waiting errors
                if case .error(.connectionWaitingError) = remoteState {
                    print("Connection waiting error detected, initiating pairing process")
                    self.initiatePairingProcess(host)
                }
                // Check for connection failed errors with certificate issues
                else if case .error(.connectionFailed(let error)) = remoteState {
                    print("Connection failed error detected: \(error.localizedDescription)")
                    if error.localizedDescription.contains("certificate") || 
                       error.localizedDescription.contains("misc. bad certificate") {
                        print("Certificate error detected, initiating pairing process")
                        self.initiatePairingProcess(host)
                    }
                }
                // Check for any receive data errors with certificate issues 
                else if case .error(.receiveDataError(let error)) = remoteState {
                    print("Receive data error detected: \(error.localizedDescription)")
                    if error.localizedDescription.contains("certificate") ||
                       error.localizedDescription.contains("misc. bad certificate") {
                        print("Certificate error detected, initiating pairing process")
                        self.initiatePairingProcess(host)
                    }
                }
            }
            
            print("Starting remote connection to \(host)")
            self.remoteManager.connect(host)
        }
    }
    
    // Helper method to start the pairing process
    func initiatePairingProcess(_ host: String) {
        print("Initiating pairing process for host: \(host)")
        
        // Reset connection state at the start of pairing
        DispatchQueue.main.async {
            self._isConnected = false
            self._connectedHost = nil
            print("Connection status reset to: disconnected (pairing started)")
        }
        
        var retryCount = 0
        let maxRetries = 2
        
        // Set up the pairingManager callback before starting the pairing process
        self.pairingManager.stateChanged = { [weak self] pairingState in
            guard let self = self else { return }
            
            // Ensure callback happens on main thread
            let pairingStateString = pairingState.toString()
            print("Pairing state changed: \(pairingStateString)")
            
            DispatchQueue.main.async {
                self.pairingStateChanged?(pairingStateString)
                
                // Important: When we get to the waitingCode state, make sure to tell the UI
                if case .waitingCode = pairingState {
                    print("Pairing code requested from TV - showing code input UI")
                    self.pairingStateChanged?("Waiting Code")
                    
                    // FORCE ALERT: If the UI doesn't show a prompt, force show an alert
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        let rootViewController = UIApplication.shared.windows.first?.rootViewController
                        
                        // Check if the UI has already shown a prompt for the code
                        var hasPromptShown = false
                        
                        // Function to find alert controllers in the view hierarchy
                        func findAlertController(in viewController: UIViewController?) -> Bool {
                            if viewController is UIAlertController {
                                return true
                            }
                            
                            if let presented = viewController?.presentedViewController {
                                return findAlertController(in: presented)
                            }
                            
                            if let tabController = viewController as? UITabBarController {
                                if let selected = tabController.selectedViewController {
                                    return findAlertController(in: selected)
                                }
                            }
                            
                            if let navController = viewController as? UINavigationController {
                                if let topVC = navController.topViewController {
                                    return findAlertController(in: topVC)
                                }
                            }
                            
                            return false
                        }
                        
                        hasPromptShown = findAlertController(in: rootViewController)
                        
                        // If no prompt is shown, show a fallback alert
                        if !hasPromptShown {
                            print("No pairing code input UI detected - showing fallback alert")
                            
                            let alertController = UIAlertController(
                                title: "Enter Pairing Code",
                                message: "Enter the code displayed on your Android TV",
                                preferredStyle: .alert
                            )
                            
                            alertController.addTextField { textField in
                                textField.placeholder = "Pairing Code"
                                textField.keyboardType = .numberPad
                            }
                            
                            let submitAction = UIAlertAction(title: "Pair", style: .default) { [weak self] _ in
                                guard let code = alertController.textFields?.first?.text, !code.isEmpty else {
                                    return
                                }
                                
                                print("Sending pairing code from fallback alert: \(code)")
                                self?.sendCode(code: code)
                            }
                            
                            let cancelAction = UIAlertAction(title: "Cancel", style: .cancel)
                            
                            alertController.addAction(submitAction)
                            alertController.addAction(cancelAction)
                            
                            rootViewController?.present(alertController, animated: true)
                        }
                    }
                }
                
                // When pairing is successful, connect with the remote manager
                if case .successPaired = pairingState {
                    print("Successfully paired! Now connecting with remote manager")
                    self._isConnected = true
                    self._connectedHost = host
                    print("Connection status updated to: connected (pairing successful)")
                    // Connect using the remote manager after successful pairing
                    self.queue.async {
                        self.remoteManager.connect(host)
                    }
                }
                
                // Handle pairing errors
                if case .error(let error) = pairingState {
                    print("Pairing error: \(error.toString())")
                    
                    // If we haven't exceeded max retries, try again
                    if retryCount < maxRetries {
                        retryCount += 1
                        print("Retrying pairing with different approach (attempt \(retryCount + 1))")
                        
                        // Wait a bit before retrying
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            if retryCount == 1 {
                                // Try with pairingManager again but with a different approach
                                print("Retrying with pairingManager")
                                self.pairingManager.connect(host, "iPhone", "AndroidTV Remote")
                            } else {
                                // Try connecting directly as a last resort
                                print("Trying direct connection as last resort")
                                self.remoteManager.connect(host)
                            }
                        }
                    } else {
                        print("Max retries exceeded, pairing failed")
                        self._isConnected = false
                        self._connectedHost = nil
                        print("Connection status updated to: disconnected (pairing failed after max retries)")
                        self.pairingStateChanged?("Error: Pairing failed after \(maxRetries + 1) attempts")
                    }
                }
            }
        }
        
        // Set up remoteManager callback for the pairing process
        self.remoteManager.stateChanged = { [weak self] remoteState in
            guard let self = self else { return }
            
            // Ensure callback happens on main thread
            let stateString = remoteState.toString()
            DispatchQueue.main.async {
                self.remoteStateChanged?(stateString)
                
                // Update connection state
                if stateString.lowercased().contains("connected") || 
                   stateString.lowercased().contains("paired") {
                    self._isConnected = true
                    self._connectedHost = host
                    print("Connection status updated to: connected (remote manager)")
                } else if stateString.contains("Error") || stateString.contains("Disconnected") {
                    if self._isConnected {
                        self._isConnected = false
                        self._connectedHost = nil
                        print("Connection status updated to: disconnected (remote manager error)")
                    }
                }
            }
        }
        
        // Start the pairing process
        print("Starting initial pairing attempt with pairingManager")
        self.pairingManager.connect(host, "client", "iPhone")
    }
    
    func disconnect() {
        if isMockMode {
            DispatchQueue.main.async {
                self._isConnected = false
                self._connectedHost = nil
                self.remoteStateChanged?("Disconnected (Mock)")
            }
            return
        }
        
        self.queue.async {
            self.remoteManager.disconnect()
            DispatchQueue.main.async {
                self._isConnected = false
                self._connectedHost = nil
                self.remoteStateChanged?("Disconnected")
            }
        }
    }
    
    // Force update the connection status and notify listeners
    func updateConnectionStatus(connected: Bool) {
        DispatchQueue.main.async {
            let oldValue = self._isConnected
            self._isConnected = connected
            
            if oldValue != connected {
                print("Connection status manually updated to: \(connected ? "connected" : "disconnected")")
                self.remoteStateChanged?(connected ? "Connected (Manual Update)" : "Disconnected (Manual Update)")
            }
        }
    }
    
    // Helper function to validate IP address format
    private func isValidIPAddress(_ ipAddress: String) -> Bool {
        let ipAddressRegex = "^(([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])\\.){3}([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])$"
        let ipPredicate = NSPredicate(format: "SELF MATCHES %@", ipAddressRegex)
        return ipPredicate.evaluate(with: ipAddress)
    }
    
    func sendCode(code: String) {
        if isMockMode {
            self.pairingStateChanged?("Success Paired")
            return
        }
        
        print("Sending pairing code: \(code) to the TV")
        queue.async {
            self.pairingManager.sendSecret(code)
        }
    }
    
    func runNetflix() {
        queue.async {
            self.remoteManager.send(DeepLink("https://www.netflix.com/title"))
        }
    }
    
    func volUp() {
        if isMockMode {
            print("Volume Up (Mock)")
            return
        }
        
        queue.async {
            self.remoteManager.send(KeyPress(.KEYCODE_VOLUME_UP))
        }
    }
    
    func volDown() {
        if isMockMode {
            print("Volume Down (Mock)")
            return
        }
        
        queue.async {
            self.remoteManager.send(KeyPress(.KEYCODE_VOLUME_DOWN))
        }
    }
    
    func send(_ keyPress: KeyPress) {
        queue.async {
            self.remoteManager.send(keyPress)
        }
    }
    
    func back() {
        if isMockMode {
            print("Back (Mock)")
            return
        }
        
        queue.async {
            self.remoteManager.send(KeyPress(.KEYCODE_BACK))
        }
    }
    
    func ok() {
        if isMockMode {
            print("OK (Mock)")
            return
        }
        
        queue.async {
            self.remoteManager.send(KeyPress(.KEYCODE_ENTER))
        }
    }
    
    func up() {
        if isMockMode {
            print("Up (Mock)")
            return
        }
        
        queue.async {
            self.remoteManager.send(KeyPress(.KEYCODE_DPAD_UP))
        }
    }
    
    func down() {
        if isMockMode {
            print("Down (Mock)")
            return
        }
        
        queue.async {
            self.remoteManager.send(KeyPress(.KEYCODE_DPAD_DOWN))
        }
    }
    
    func left() {
        if isMockMode {
            print("Left (Mock)")
            return
        }
        
        queue.async {
            self.remoteManager.send(KeyPress(.KEYCODE_DPAD_LEFT))
        }
    }
    
    func right() {
        if isMockMode {
            print("Right (Mock)")
            return
        }
        
        queue.async {
            self.remoteManager.send(KeyPress(.KEYCODE_DPAD_RIGHT))
        }
    }
    
    func playPause() {
        // Implement play/pause functionality
        print("Play/Pause pressed")
    }
    
    func mute() {
        // Implement mute functionality
        print("Mute pressed")
    }
    
    func rewind() {
        // Implement rewind functionality
        print("Rewind pressed")
    }
    
    func forward() {
        // Implement forward functionality
        print("Forward pressed")
    }
    
    func home() {
        // Implement home functionality
        print("Home pressed")
    }
    
    func power() {
        // Implement power functionality
        print("Power pressed")
    }
    
    func showKeyboard() {
        // Implement keyboard functionality
        print("Keyboard pressed")
    }
    
    func runYouTube() {
        // Implement YouTube launch
        print("Launching YouTube")
    }
    
    func runPrimeVideo() {
        // Implement Prime Video launch
        print("Launching Prime Video")
    }
    
    func runDisneyPlus() {
        // Implement Disney+ launch
        print("Launching Disney+")
    }
    
    func runHulu() {
        // Implement Hulu launch
        print("Launching Hulu")
    }
    
    func runHBOMax() {
        // Implement HBO Max launch
        print("Launching HBO Max")
    }
    
    func runSpotify() {
        // Implement Spotify launch
        print("Launching Spotify")
    }
    
    func runTwitch() {
        // Implement Twitch launch
        print("Launching Twitch")
    }
    
    func runSettings() {
        // Implement Settings launch
        print("Launching Settings")
    }
}

public enum MyError: Error {
    case certNotFound
}

extension RemoteManager.RemoteState {
    func toString() -> String {
        switch self {
        case .idle:
            return "idle"
        case .connectionSetUp:
            return "connection Set Up"
        case .connectionPrepairing:
            return "connection Prepairing"
        case .connected:
            return "connected"
        case .fisrtConfigMessageReceived(let info):
            return "fisrt Config Message Received: vendor: \(info.vendor) model: \(info.model)"
        case .firstConfigSent:
            return "first Config Sent"
        case .secondConfigSent:
            return "second Config Sent"
        case .paired(let runningApp):
            return "Paired! Current runned app " + (runningApp ?? "")
        case .error(let error):
            return "Error: " + error.toString()
        }
    }
}

extension PairingManager.PairingState {
    func toString() -> String {
        switch self {
        case .idle:
            return "idle"
        case .extractTLSparams:
            return "Extract TLS params"
        case .connectionSetUp:
            return "Connection Set Up"
        case .connectionPrepairing:
            return "Connection Prepairing"
        case .connected:
            return "Connected"
        case .pairingRequestSent:
            return "Pairing Request Sent"
        case .pairingResponseSuccess:
            return "Pairing Response Success"
        case .optionRequestSent:
            return "Option Request Sent"
        case .optionResponseSuccess:
            return "Option Response Success"
        case .confirmationRequestSent:
            return "Confirmation Request Sent"
        case .confirmationResponseSuccess:
            return "Confirmation Response Success"
        case .waitingCode:
            return "Waiting Code"
        case .secretSent:
            return "Secret Sent"
        case .successPaired:
            return "Success Paired"
        case .error(let error):
            return "Error: " + error.toString()
        }
    }
}

extension AndroidTVRemoteControlError {
    func toString() -> String {
        switch self {
        case .unexpectedCertData:
            return "unexpected Cert Data"
        case .extractCFTypeRefError:
            return "extract CFTypeRef Error"
        case .secIdentityCreateError:
            return "sec Identity Create Error"
        case .toLongNames(let description):
            return "to Long Names" + description
        case .connectionCanceled:
            return "connection Canceled"
        case .pairingNotSuccess:
            return "pairing Not Success"
        case .optionNotSuccess:
            return "option Not Success"
        case .configurationNotSuccess:
            return "configuration Not Success"
        case .secretNotSuccess:
            return "secret Not Success"
        case .connectionWaitingError(let error):
            return "connection Waiting Error: " + error.localizedDescription
        case .connectionFailed:
            return "connection Failed"
        case .receiveDataError:
            return "receive Data Error"
        case .sendDataError:
            return "send Data Error"
        case .invalidCode(let description):
            return "invalid Code " + description
        case .wrongCode:
            return "wrong Code"
        case .noSecAttributes:
            return "no SecAttributes"
        case .notRSAKey:
            return "not RSA Key"
        case .notPublicKey:
            return "not Public Key"
        case .noKeySizeAttribute:
            return "no Key Size Attribute"
        case .noValueData:
            return "no Value Data"
        case .invalidCertData:
            return "invalid Cert Data"
        case .createCertFromDataError:
            return "create Cert From Data Error"
        case .noClientPublicCertificate:
            return "no Client Public Certificate"
        case .noServerPublicCertificate:
            return "no Server Public Certificate"
        case .secTrustCopyKeyError:
            return "sec Trust Copy Key Error"
        case .loadCertFromURLError:
            return "load Cert From URL Error"
        case .secPKCS12ImportNotSuccess:
            return "secPKCS12Import Not Success"
        case .createTrustObjectError:
            return "create Trust Object Error"
        case .secTrustCreateWithCertificatesNotSuccess:
            return "secTrust Create With Certificates Not Success"
        }
    }
}
