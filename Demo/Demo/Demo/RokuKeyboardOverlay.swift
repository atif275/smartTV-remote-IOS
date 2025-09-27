import UIKit

protocol RokuKeyboardOverlayDelegate: AnyObject {
    func keyboardOverlay(_ overlay: RokuKeyboardOverlay, didSubmitText text: String)
    func keyboardOverlayDidCancel(_ overlay: RokuKeyboardOverlay)
    func keyboardOverlayDidRequestClear(_ overlay: RokuKeyboardOverlay)
}

class RokuKeyboardOverlay: UIView {
    
    // MARK: - UI Components
    private let containerView = UIView()
    private let textField = UITextField()
    private let sendButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    private let keyboardTypeButton = UIButton(type: .system)
    private let clearButton = UIButton(type: .system)
    
    // MARK: - Properties
    weak var delegate: RokuKeyboardOverlayDelegate?
    private var isNumericKeyboard = false {
        didSet {
            updateKeyboardType()
        }
    }
    
    // MARK: - Initialization
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        backgroundColor = UIColor.black.withAlphaComponent(0.7)
        
        // Configure container view
        containerView.backgroundColor = .secondaryBackground
        containerView.layer.cornerRadius = 16
        containerView.layer.shadowColor = UIColor.black.cgColor
        containerView.layer.shadowOffset = CGSize(width: 0, height: 4)
        containerView.layer.shadowRadius = 8
        containerView.layer.shadowOpacity = 0.3
        
        // Configure text field
        textField.backgroundColor = .primaryBackground
        textField.textColor = .primaryText
        textField.placeholder = "Enter text..."
        textField.font = UIFont.systemFont(ofSize: 16)
        textField.borderStyle = .roundedRect
        textField.returnKeyType = .send
        textField.autocorrectionType = .no
        textField.keyboardType = .default
        textField.delegate = self
        textField.clearButtonMode = .whileEditing
        
        // Configure send button
        sendButton.setTitle("Send", for: .normal)
        sendButton.setTitleColor(.white, for: .normal)
        sendButton.backgroundColor = UIColor.rokuPurple
        sendButton.layer.cornerRadius = 8
        sendButton.addTarget(self, action: #selector(sendButtonTapped), for: .touchUpInside)
        
        // Configure cancel button
        cancelButton.setTitle("Cancel", for: .normal)
        cancelButton.setTitleColor(.primaryText, for: .normal)
        cancelButton.backgroundColor = .clear
        cancelButton.layer.cornerRadius = 8
        cancelButton.layer.borderWidth = 1
        cancelButton.layer.borderColor = UIColor.primaryText.cgColor
        cancelButton.addTarget(self, action: #selector(cancelButtonTapped), for: .touchUpInside)
        
        // Configure keyboard type button
        keyboardTypeButton.setImage(UIImage(systemName: "123.rectangle"), for: .normal)
        keyboardTypeButton.tintColor = .primaryText
        keyboardTypeButton.backgroundColor = .primaryBackground
        keyboardTypeButton.layer.cornerRadius = 8
        keyboardTypeButton.addTarget(self, action: #selector(toggleKeyboardType), for: .touchUpInside)
        
        // Configure clear button
        clearButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        clearButton.tintColor = .systemRed
        clearButton.backgroundColor = .primaryBackground
        clearButton.layer.cornerRadius = 8
        clearButton.addTarget(self, action: #selector(clearButtonTapped), for: .touchUpInside)
        
        // Add tap gesture to dismiss keyboard when tapping outside
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapGesture.cancelsTouchesInView = false
        addGestureRecognizer(tapGesture)
        
        // Add subviews
        [containerView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }
        
        [textField, sendButton, cancelButton, keyboardTypeButton, clearButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            containerView.addSubview($0)
        }
        
        // Set up constraints
        NSLayoutConstraint.activate([
            // Container view
            containerView.centerXAnchor.constraint(equalTo: centerXAnchor),
            containerView.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -100),
            containerView.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.9),
            containerView.heightAnchor.constraint(equalToConstant: 180),
            
            // Text field
            textField.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 20),
            textField.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 20),
            textField.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -20),
            textField.heightAnchor.constraint(equalToConstant: 44),
            
            // Keyboard type button
            keyboardTypeButton.topAnchor.constraint(equalTo: textField.bottomAnchor, constant: 16),
            keyboardTypeButton.leadingAnchor.constraint(equalTo: textField.leadingAnchor),
            keyboardTypeButton.widthAnchor.constraint(equalToConstant: 44),
            keyboardTypeButton.heightAnchor.constraint(equalToConstant: 44),
            
            // Clear button
            clearButton.topAnchor.constraint(equalTo: textField.bottomAnchor, constant: 16),
            clearButton.leadingAnchor.constraint(equalTo: keyboardTypeButton.trailingAnchor, constant: 16),
            clearButton.widthAnchor.constraint(equalToConstant: 44),
            clearButton.heightAnchor.constraint(equalToConstant: 44),
            
            // Cancel button
            cancelButton.topAnchor.constraint(equalTo: textField.bottomAnchor, constant: 16),
            cancelButton.leadingAnchor.constraint(equalTo: clearButton.trailingAnchor, constant: 16),
            cancelButton.widthAnchor.constraint(equalToConstant: 100),
            cancelButton.heightAnchor.constraint(equalToConstant: 44),
            
            // Send button
            sendButton.topAnchor.constraint(equalTo: textField.bottomAnchor, constant: 16),
            sendButton.trailingAnchor.constraint(equalTo: textField.trailingAnchor),
            sendButton.widthAnchor.constraint(equalToConstant: 100),
            sendButton.heightAnchor.constraint(equalToConstant: 44)
        ])
    }
    
    // MARK: - Actions
    @objc private func sendButtonTapped() {
        submitText()
    }
    
    @objc private func cancelButtonTapped() {
        delegate?.keyboardOverlayDidCancel(self)
        removeFromSuperview()
    }
    
    @objc private func dismissKeyboard() {
        textField.resignFirstResponder()
    }
    
    @objc private func toggleKeyboardType() {
        isNumericKeyboard.toggle()
    }
    
    @objc private func clearButtonTapped() {
        textField.text = ""
        delegate?.keyboardOverlayDidRequestClear(self)
    }
    
    private func updateKeyboardType() {
        textField.keyboardType = isNumericKeyboard ? .numberPad : .default
        keyboardTypeButton.setImage(
            UIImage(systemName: isNumericKeyboard ? "textformat.abc" : "123.rectangle"),
            for: .normal
        )
        
        // Force keyboard update
        textField.resignFirstResponder()
        textField.becomeFirstResponder()
    }
    
    private func submitText() {
        guard let text = textField.text, !text.isEmpty else { return }
        delegate?.keyboardOverlay(self, didSubmitText: text)
        removeFromSuperview()
    }
    
    // MARK: - Public Methods
    func show(in view: UIView) {
        frame = view.bounds
        view.addSubview(self)
        textField.becomeFirstResponder()
    }
}

// MARK: - UITextFieldDelegate
extension RokuKeyboardOverlay: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        submitText()
        return true
    }
} 