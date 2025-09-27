//
//  ViewController.swift
//  Demo
//
//  Created by Roman Odyshew on 20.10.2023.
//

import UIKit
import Network

class ViewController: UIViewController {
    private let views = Views()
    private let remoteManager = RemoteTVManager()
    
    init() {
        super.init(nibName: nil, bundle: nil)
        
        remoteManager.pairingStateChanged = { [weak self] state in
            DispatchQueue.main.async {
                self?.views.pairingStateLabel.text = "Pairing state: " + state
                self?.views.sendCodeButton.isEnabled = state == "Waiting Code"
            }
        }
        
        remoteManager.remoteStateChanged = { [weak self] state in
            DispatchQueue.main.async {
                self?.views.remoteStateLabel.text = "Remote state: " + state
                
                // Update the status message based on the remote state
                if state.contains("Error") {
                    self?.views.statusMessageLabel.text = "Connection failed. Please check network settings."
                    self?.views.statusMessageLabel.textColor = .systemRed
                } else if state.contains("Connected") {
                    self?.views.statusMessageLabel.text = "Successfully connected to Android TV"
                    self?.views.statusMessageLabel.textColor = .systemGreen
                } else {
                    self?.views.statusMessageLabel.text = "Attempting to connect..."
                    self?.views.statusMessageLabel.textColor = .systemBlue
                }
                
                self?.views.statusMessageLabel.isHidden = false
            }
        }
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        views.viewDidLoad(view)
        views.sendCodeButton.isEnabled = false
        views.connectButton.addTarget(self, action: #selector(connect), for: .touchUpInside)
        views.sendCodeButton.addTarget(self, action: #selector(sendCode), for: .touchUpInside)
        views.runNetflixButton.addTarget(self, action: #selector(runNetflix), for: .touchUpInside)
        views.volUpButton.addTarget(self, action: #selector(volUp), for: .touchUpInside)
        views.volDownButton.addTarget(self, action: #selector(volDown), for: .touchUpInside)
        
        // Connect directional buttons
        views.backButton.addTarget(self, action: #selector(back), for: .touchUpInside)
        views.okButton.addTarget(self, action: #selector(ok), for: .touchUpInside)
        views.upButton.addTarget(self, action: #selector(up), for: .touchUpInside)
        views.downButton.addTarget(self, action: #selector(down), for: .touchUpInside)
        views.leftButton.addTarget(self, action: #selector(left), for: .touchUpInside)
        views.rightButton.addTarget(self, action: #selector(right), for: .touchUpInside)
        
        // Add tap gesture recognizer to dismiss keyboard
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapGesture.cancelsTouchesInView = false
        view.addGestureRecognizer(tapGesture)
    }
    
    @objc private func connect() {
        // Get the IP address from the text field or use default
        let ipAddress = views.ipAddressTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "192.168.0.119"
        
        // Update status message
        views.statusMessageLabel.text = "Attempting to connect to \(ipAddress)..."
        views.statusMessageLabel.textColor = .systemBlue
        views.statusMessageLabel.isHidden = false
        
        // Connect to the Android TV
        remoteManager.connect(host: ipAddress)
    }
    
    @objc private func volUp() {
        remoteManager.volUp()
    }
    
    @objc private func volDown() {
        remoteManager.volDown()
    }
    
    @objc private func sendCode() {
        guard let code = views.codeTextField.text else {
            return
        }
        remoteManager.sendCode(code: code)
    }
    
    @objc private func runNetflix() {
        remoteManager.runNetflix()
    }
    
    @objc private func back() {
        remoteManager.back()
    }
    
    @objc private func ok() {
        remoteManager.ok()
    }
    
    @objc private func up() {
        remoteManager.up()
    }
    
    @objc private func down() {
        remoteManager.down()
    }
    
    @objc private func left() {
        remoteManager.left()
    }
    
    @objc private func right() {
        remoteManager.right()
    }
    
    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }
}
