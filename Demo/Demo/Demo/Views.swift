//
//  Views.swift
//  Demo
//
//  Created by Roman Odyshew on 21.10.2023.
//

import Foundation
import UIKit

extension ViewController {
    class Views {
        let themeToggleButton = ThemeToggleButton()
        let connectButton = RemoteButton()
        let volUpButton = RemoteButton()
        let volDownButton = RemoteButton()
        let netflixButton = RemoteButton()
        let codeTextField = LegacyCustomTextField()
        let sendButton = RemoteButton()
        let sendCodeButton = RemoteButton()
        let runNetflixButton = RemoteButton()
        let backButton = RemoteButton()
        let okButton = RemoteButton()
        let upButton = RemoteButton()
        let downButton = RemoteButton()
        let leftButton = RemoteButton()
        let rightButton = RemoteButton()
        let keypadButton = RemoteButton()
        
        let pairingStateLabel = UILabel()
        let remoteStateLabel = UILabel()
        let statusMessageLabel = UILabel()
        let ipAddressTextField = LegacyCustomTextField()
        
        func viewDidLoad(_ view: UIView) {
            setupViews()
            setupConstraints(in: view)
            setupAppearance()
        }
        
        private func setupViews() {
            [themeToggleButton, connectButton, volUpButton, volDownButton,
             netflixButton, codeTextField, sendButton, sendCodeButton, runNetflixButton,
             pairingStateLabel, remoteStateLabel, backButton, okButton,
             upButton, downButton, leftButton, rightButton, keypadButton,
             statusMessageLabel, ipAddressTextField].forEach {
                $0.translatesAutoresizingMaskIntoConstraints = false
            }
        }
        
        private func setupAppearance() {
            pairingStateLabel.textAlignment = .center
            remoteStateLabel.textAlignment = .center
            
            statusMessageLabel.textAlignment = .center
            statusMessageLabel.numberOfLines = 0
            statusMessageLabel.font = UIFont.systemFont(ofSize: 14)
            statusMessageLabel.isHidden = true
            
            ipAddressTextField.placeholder = "Android TV IP (e.g. 192.168.0.119)"
            ipAddressTextField.keyboardType = .numbersAndPunctuation
            ipAddressTextField.text = "192.168.0.119"
            
            volUpButton.setImage(UIImage(systemName: "speaker.wave.2.fill"), for: .normal)
            volDownButton.setImage(UIImage(systemName: "speaker.wave.1.fill"), for: .normal)
            netflixButton.setTitle("Netflix", for: .normal)
            connectButton.setTitle("Connect", for: .normal)
            sendButton.setTitle("Send", for: .normal)
            
            sendCodeButton.setTitle("Send Code", for: .normal)
            runNetflixButton.setTitle("Run Netflix", for: .normal)
            
            backButton.setImage(UIImage(systemName: "arrow.backward"), for: .normal)
            okButton.setTitle("OK", for: .normal)
            upButton.setImage(UIImage(systemName: "chevron.up"), for: .normal)
            downButton.setImage(UIImage(systemName: "chevron.down"), for: .normal)
            leftButton.setImage(UIImage(systemName: "chevron.left"), for: .normal)
            rightButton.setImage(UIImage(systemName: "chevron.right"), for: .normal)
            keypadButton.setImage(UIImage(systemName: "keyboard"), for: .normal)
            
            codeTextField.placeholder = "Enter code"
        }
        
        private func setupConstraints(in view: UIView) {
            [pairingStateLabel, remoteStateLabel, connectButton, themeToggleButton,
             volUpButton, volDownButton, backButton, netflixButton, okButton,
             upButton, downButton, leftButton, rightButton, keypadButton,
             codeTextField, sendButton, sendCodeButton, runNetflixButton,
             statusMessageLabel, ipAddressTextField].forEach {
                view.addSubview($0)
            }
            
            NSLayoutConstraint.activate([
                pairingStateLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
                pairingStateLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                
                remoteStateLabel.topAnchor.constraint(equalTo: pairingStateLabel.bottomAnchor, constant: 10),
                remoteStateLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                
                statusMessageLabel.topAnchor.constraint(equalTo: remoteStateLabel.bottomAnchor, constant: 10),
                statusMessageLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                statusMessageLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
                statusMessageLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
                
                ipAddressTextField.topAnchor.constraint(equalTo: statusMessageLabel.bottomAnchor, constant: 10),
                ipAddressTextField.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                ipAddressTextField.widthAnchor.constraint(equalToConstant: 250),
                ipAddressTextField.heightAnchor.constraint(equalToConstant: 44),
                
                connectButton.topAnchor.constraint(equalTo: ipAddressTextField.bottomAnchor, constant: 10),
                connectButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
                connectButton.widthAnchor.constraint(equalToConstant: 120),
                connectButton.heightAnchor.constraint(equalToConstant: 44),
                
                themeToggleButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
                themeToggleButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
                themeToggleButton.widthAnchor.constraint(equalToConstant: 44),
                themeToggleButton.heightAnchor.constraint(equalToConstant: 44),
                
                codeTextField.topAnchor.constraint(equalTo: connectButton.bottomAnchor, constant: 20),
                codeTextField.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                codeTextField.widthAnchor.constraint(equalToConstant: 200),
                codeTextField.heightAnchor.constraint(equalToConstant: 44),
                
                sendButton.topAnchor.constraint(equalTo: codeTextField.bottomAnchor, constant: 10),
                sendButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                sendButton.widthAnchor.constraint(equalToConstant: 100),
                sendButton.heightAnchor.constraint(equalToConstant: 44),
                
                volUpButton.topAnchor.constraint(equalTo: sendButton.bottomAnchor, constant: 30),
                volUpButton.trailingAnchor.constraint(equalTo: view.centerXAnchor, constant: -10),
                volUpButton.widthAnchor.constraint(equalToConstant: 50),
                volUpButton.heightAnchor.constraint(equalToConstant: 50),
                
                volDownButton.topAnchor.constraint(equalTo: sendButton.bottomAnchor, constant: 30),
                volDownButton.leadingAnchor.constraint(equalTo: view.centerXAnchor, constant: 10),
                volDownButton.widthAnchor.constraint(equalToConstant: 50),
                volDownButton.heightAnchor.constraint(equalToConstant: 50),
                
                backButton.topAnchor.constraint(equalTo: volUpButton.bottomAnchor, constant: 30),
                backButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                backButton.widthAnchor.constraint(equalToConstant: 50),
                backButton.heightAnchor.constraint(equalToConstant: 50),
                
                netflixButton.topAnchor.constraint(equalTo: backButton.bottomAnchor, constant: 30),
                netflixButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                netflixButton.widthAnchor.constraint(equalToConstant: 120),
                netflixButton.heightAnchor.constraint(equalToConstant: 44),
                
                okButton.topAnchor.constraint(equalTo: netflixButton.bottomAnchor, constant: 30),
                okButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                okButton.widthAnchor.constraint(equalToConstant: 120),
                okButton.heightAnchor.constraint(equalToConstant: 44),
                
                upButton.topAnchor.constraint(equalTo: okButton.bottomAnchor, constant: 30),
                upButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                upButton.widthAnchor.constraint(equalToConstant: 50),
                upButton.heightAnchor.constraint(equalToConstant: 50),
                
                downButton.topAnchor.constraint(equalTo: upButton.bottomAnchor, constant: 60),
                downButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                downButton.widthAnchor.constraint(equalToConstant: 50),
                downButton.heightAnchor.constraint(equalToConstant: 50),
                
                leftButton.centerYAnchor.constraint(equalTo: upButton.bottomAnchor, constant: 30),
                leftButton.trailingAnchor.constraint(equalTo: view.centerXAnchor, constant: -30),
                leftButton.widthAnchor.constraint(equalToConstant: 50),
                leftButton.heightAnchor.constraint(equalToConstant: 50),
                
                rightButton.centerYAnchor.constraint(equalTo: upButton.bottomAnchor, constant: 30),
                rightButton.leadingAnchor.constraint(equalTo: view.centerXAnchor, constant: 30),
                rightButton.widthAnchor.constraint(equalToConstant: 50),
                rightButton.heightAnchor.constraint(equalToConstant: 50),
                
                keypadButton.topAnchor.constraint(equalTo: downButton.bottomAnchor, constant: 30),
                keypadButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                keypadButton.widthAnchor.constraint(equalToConstant: 120),
                keypadButton.heightAnchor.constraint(equalToConstant: 44),
                
                sendCodeButton.topAnchor.constraint(equalTo: codeTextField.bottomAnchor, constant: 10),
                sendCodeButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                sendCodeButton.widthAnchor.constraint(equalToConstant: 120),
                sendCodeButton.heightAnchor.constraint(equalToConstant: 44),
                
                runNetflixButton.topAnchor.constraint(equalTo: backButton.bottomAnchor, constant: 30),
                runNetflixButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                runNetflixButton.widthAnchor.constraint(equalToConstant: 120),
                runNetflixButton.heightAnchor.constraint(equalToConstant: 44)
            ])
        }
    }
}

class CustomButton: UIButton {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .customButton
        setTitleColor(.customText, for: .normal)
        layer.cornerRadius = 8
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

class CustomLabel: UILabel {
    override init(frame: CGRect) {
        super.init(frame: frame)
        textColor = .customText
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

class RemoteButton: UIButton {
    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 25 // Makes button circular
        backgroundColor = .customButton
        setTitleColor(.customText, for: .normal)
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOffset = CGSize(width: 0, height: 2)
        layer.shadowRadius = 4
        layer.shadowOpacity = 0.2
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

// Renamed to avoid conflict with UIComponents.CustomTextField
class LegacyCustomTextField: UITextField {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .customButton
        textColor = .customText
        layer.cornerRadius = 8
        borderStyle = .roundedRect
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
