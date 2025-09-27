import UIKit

class KeypadOverlay: UIView {
    let closeButton: UIButton = {
        let button = UIButton()
        button.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        button.tintColor = .label
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    let keyboardTypeButton: UIButton = {
        let button = UIButton()
        button.setImage(UIImage(systemName: "123.rectangle"), for: .normal)
        button.tintColor = .label
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    let searchButton: UIButton = {
        let button = UIButton()
        button.setImage(UIImage(systemName: "magnifyingglass"), for: .normal)
        button.tintColor = .label
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private let textField: UITextField = {
        let field = UITextField()
        field.backgroundColor = .systemBackground
        field.layer.cornerRadius = 10
        field.keyboardType = .alphabet
        field.returnKeyType = .search
        field.autocapitalizationType = .allCharacters
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.smartQuotesType = .no
        field.smartDashesType = .no
        field.clearButtonMode = .whileEditing
        field.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 0))
        field.leftViewMode = .always
        field.translatesAutoresizingMaskIntoConstraints = false
        return field
    }()
    
    private var isNumericKeyboard = false {
        didSet {
            updateKeyboardType()
        }
    }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
        setupActions()
        textField.delegate = self
        textField.addTarget(self, action: #selector(textFieldDidChange(_:)), for: .editingChanged)
        textField.becomeFirstResponder()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupActions() {
        keyboardTypeButton.addTarget(self, action: #selector(toggleKeyboardType), for: .touchUpInside)
        searchButton.addTarget(self, action: #selector(searchTapped), for: .touchUpInside)
    }
    
    private func updateKeyboardType() {
        textField.text = ""
        textField.keyboardType = isNumericKeyboard ? .numberPad : .alphabet
        keyboardTypeButton.setImage(
            UIImage(systemName: isNumericKeyboard ? "textformat.abc" : "123.rectangle"),
            for: .normal
        )
        
        // Force keyboard update without animation
        textField.endEditing(true)
        textField.becomeFirstResponder()
    }
    
    @objc private func toggleKeyboardType() {
        isNumericKeyboard.toggle()
    }
    
    @objc private func searchTapped() {
        NotificationCenter.default.post(
            name: NotificationNames.keypadSearchPressed,
            object: nil
        )
    }
    
    @objc private func textFieldDidChange(_ textField: UITextField) {
        if let lastChar = textField.text?.last {
            let notificationName = isNumericKeyboard ? 
                NotificationNames.keypadNumberPressed : 
                NotificationNames.keypadKeyPressed
            let charString = String(lastChar).uppercased()
            print("Sending key notification: \(charString), isNumeric: \(isNumericKeyboard)")
            NotificationCenter.default.post(
                name: notificationName,
                object: charString
            )
        }
    }
    
    private func setupView() {
        backgroundColor = UIColor.black.withAlphaComponent(0.5)
        
        addSubview(textField)
        addSubview(closeButton)
        addSubview(keyboardTypeButton)
        addSubview(searchButton)
        
        NSLayoutConstraint.activate([
            textField.centerXAnchor.constraint(equalTo: centerXAnchor),
            textField.centerYAnchor.constraint(equalTo: centerYAnchor),
            textField.widthAnchor.constraint(equalToConstant: 280),
            textField.heightAnchor.constraint(equalToConstant: 44),
            
            closeButton.topAnchor.constraint(equalTo: textField.topAnchor, constant: -50),
            closeButton.trailingAnchor.constraint(equalTo: textField.trailingAnchor),
            closeButton.widthAnchor.constraint(equalToConstant: 44),
            closeButton.heightAnchor.constraint(equalToConstant: 44),
            
            keyboardTypeButton.topAnchor.constraint(equalTo: textField.bottomAnchor, constant: 10),
            keyboardTypeButton.leadingAnchor.constraint(equalTo: textField.leadingAnchor),
            keyboardTypeButton.widthAnchor.constraint(equalToConstant: 44),
            keyboardTypeButton.heightAnchor.constraint(equalToConstant: 44),
            
            searchButton.topAnchor.constraint(equalTo: textField.bottomAnchor, constant: 10),
            searchButton.trailingAnchor.constraint(equalTo: textField.trailingAnchor),
            searchButton.widthAnchor.constraint(equalToConstant: 44),
            searchButton.heightAnchor.constraint(equalToConstant: 44)
        ])
    }
    
    func show(in view: UIView) {
        frame = view.bounds
        view.addSubview(self)
        
        textField.transform = CGAffineTransform(scaleX: 0.1, y: 0.1)
        UIView.animate(withDuration: 0.3) {
            self.textField.transform = .identity
        }
    }
}

extension KeypadOverlay: UITextFieldDelegate {
    func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
        // Handle backspace
        if string.isEmpty {
            NotificationCenter.default.post(
                name: NotificationNames.keypadKeyPressed,
                object: "\u{7F}"
            )
        }
        return true
    }
    
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        searchTapped()
        return true
    }
}

extension Notification.Name {
    static let keypadNumberPressed = Notification.Name("keypadNumberPressed")
    static let keypadSearchPressed = Notification.Name("keypadSearchPressed")
    static let keypadKeyPressed = Notification.Name("keypadKeyPressed")
} 