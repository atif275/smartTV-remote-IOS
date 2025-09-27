import UIKit

enum ConnectionAlertType {
    case ipAddress
    case pairingCode
}

class ConnectionAlert: UIView {
    private let containerView: UIView = {
        let view = UIView()
        view.backgroundColor = .customButton
        view.layer.cornerRadius = 20
        view.clipsToBounds = true
        view.layer.shadowColor = UIColor.black.cgColor
        view.layer.shadowOffset = CGSize(width: 0, height: 4)
        view.layer.shadowRadius = 8
        view.layer.shadowOpacity = 0.3
        return view
    }()
    
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.textColor = .customText
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 18, weight: .bold)
        return label
    }()
    
    private let subtitleLabel: UILabel = {
        let label = UILabel()
        label.textColor = .secondaryText
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 14)
        label.numberOfLines = 0
        return label
    }()
    
    private let textField: UITextField = {
        let textField = UITextField()
        textField.backgroundColor = .secondaryBackground
        textField.textColor = .customText
        textField.layer.cornerRadius = 10
        textField.textAlignment = .center
        textField.font = .systemFont(ofSize: 18)
        textField.returnKeyType = .done
        return textField
    }()
    
    let submitButton: UIComponents.RemoteButton = {
        let button = UIComponents.RemoteButton(style: .rounded)
        button.setTitle("Pair", for: .normal)
        return button
    }()
    
    let cancelButton: UIComponents.RemoteButton = {
        let button = UIComponents.RemoteButton(style: .rounded)
        button.setTitle("Cancel", for: .normal)
        button.backgroundColor = .systemGray4
        return button
    }()
    
    private var alertType: ConnectionAlertType = .ipAddress
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupView() {
        backgroundColor = UIColor.black.withAlphaComponent(0.6)
        
        addSubview(containerView)
        containerView.addSubview(titleLabel)
        containerView.addSubview(subtitleLabel)
        containerView.addSubview(textField)
        containerView.addSubview(submitButton)
        containerView.addSubview(cancelButton)
        
        [containerView, titleLabel, subtitleLabel, textField, submitButton, cancelButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        
        NSLayoutConstraint.activate([
            containerView.centerXAnchor.constraint(equalTo: centerXAnchor),
            containerView.centerYAnchor.constraint(equalTo: centerYAnchor),
            containerView.widthAnchor.constraint(equalToConstant: 300),
            containerView.heightAnchor.constraint(greaterThanOrEqualToConstant: 220),
            
            titleLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20),
            
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            subtitleLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 20),
            subtitleLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20),
            
            textField.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 16),
            textField.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 20),
            textField.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20),
            textField.heightAnchor.constraint(equalToConstant: 44),
            
            submitButton.topAnchor.constraint(equalTo: textField.bottomAnchor, constant: 20),
            submitButton.trailingAnchor.constraint(equalTo: containerView.centerXAnchor, constant: -10),
            submitButton.widthAnchor.constraint(equalToConstant: 120),
            submitButton.heightAnchor.constraint(equalToConstant: 44),
            submitButton.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -20),
            
            cancelButton.topAnchor.constraint(equalTo: textField.bottomAnchor, constant: 20),
            cancelButton.leadingAnchor.constraint(equalTo: containerView.centerXAnchor, constant: 10),
            cancelButton.widthAnchor.constraint(equalToConstant: 120),
            cancelButton.heightAnchor.constraint(equalToConstant: 44),
            cancelButton.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -20)
        ])
        
        // Add tap gesture to dismiss keyboard
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        addGestureRecognizer(tapGesture)
        
        // Add keyboard notifications
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillShow), name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide), name: UIResponder.keyboardWillHideNotification, object: nil)
    }
    
    @objc private func dismissKeyboard() {
        textField.resignFirstResponder()
    }
    
    @objc private func keyboardWillShow(notification: NSNotification) {
        if let keyboardSize = (notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue {
            let containerBottom = containerView.frame.origin.y + containerView.frame.size.height
            let screenHeight = UIScreen.main.bounds.height
            let keyboardTop = screenHeight - keyboardSize.height
            
            if containerBottom > keyboardTop {
                let offset = containerBottom - keyboardTop + 20
                UIView.animate(withDuration: 0.3) {
                    self.containerView.transform = CGAffineTransform(translationX: 0, y: -offset)
                }
            }
        }
    }
    
    @objc private func keyboardWillHide(notification: NSNotification) {
        UIView.animate(withDuration: 0.3) {
            self.containerView.transform = .identity
        }
    }
    
    func configure(for type: ConnectionAlertType, defaultValue: String = "") {
        self.alertType = type
        
        switch type {
        case .ipAddress:
            titleLabel.text = "Connect to Android TV"
            subtitleLabel.text = "Enter the IP address of your Android TV device"
            textField.placeholder = "192.168.0.119"
            textField.keyboardType = .numbersAndPunctuation
            submitButton.setTitle("Connect", for: .normal)
            
        case .pairingCode:
            titleLabel.text = "Enter Pairing Code"
            subtitleLabel.text = "Enter the code displayed on your TV screen"
            textField.placeholder = "1234"
            textField.keyboardType = .numberPad
            submitButton.setTitle("Pair", for: .normal)
        }
        
        textField.text = defaultValue
    }
    
    func getText() -> String {
        return textField.text ?? ""
    }
    
    func show(in view: UIView) {
        frame = view.bounds
        view.addSubview(self)
        
        containerView.transform = CGAffineTransform(scaleX: 0.1, y: 0.1)
        UIView.animate(withDuration: 0.3, animations: {
            self.containerView.transform = .identity
        }) { _ in
            self.textField.becomeFirstResponder()
        }
    }
    
    @objc func hide(completion: (() -> Void)? = nil) {
        textField.resignFirstResponder()
        
        UIView.animate(withDuration: 0.3, animations: {
            self.containerView.transform = CGAffineTransform(scaleX: 0.1, y: 0.1)
            self.alpha = 0
        }) { _ in
            self.removeFromSuperview()
            completion?()
        }
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
} 