import UIKit

// MARK: - Colors
extension UIColor {
    static let primaryBackground = UIColor(named: "PrimaryBackground") ?? UIColor.systemBackground
    static let secondaryBackground = UIColor(named: "SecondaryBackground") ?? UIColor.secondarySystemBackground
    static let primaryText = UIColor(named: "PrimaryText") ?? UIColor.label
    static let secondaryText = UIColor(named: "SecondaryText") ?? UIColor.secondaryLabel
    static let accentColor = UIColor(named: "AccentColor") ?? UIColor.systemBlue
    static let customButton = UIColor(named: "ButtonColor") ?? UIColor.systemGray5
    static let customText = UIColor(named: "TextColor") ?? UIColor.label
    
    // Status colors
    static let successColor = UIColor.systemGreen
    static let errorColor = UIColor.systemRed
    static let warningColor = UIColor.systemOrange
    static let infoColor = UIColor.systemBlue
}

// Create a namespace for UI components to avoid naming conflicts
enum UIComponents {
    // MARK: - Remote Button
    class RemoteButton: UIButton {
        enum ButtonStyle {
            case circular
            case rounded
            case pill
        }
        
        private var style: ButtonStyle = .rounded
        private let gradientLayer = CAGradientLayer()
        private let highlightOverlay = UIView()
        
        init(style: ButtonStyle = .rounded) {
            self.style = style
            super.init(frame: .zero)
            setupButton()
        }
        
        required init?(coder: NSCoder) {
            super.init(coder: coder)
            setupButton()
        }
        
        private func setupButton() {
            // Configure base appearance
            setTitleColor(.customText, for: .normal)
            tintColor = .customText
            titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
            
            // Add gradient layer
            gradientLayer.colors = [
                UIColor(white: 1, alpha: 0.1).cgColor,
                UIColor(white: 0, alpha: 0.05).cgColor
            ]
            gradientLayer.locations = [0.0, 1.0]
            gradientLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
            gradientLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
            layer.insertSublayer(gradientLayer, at: 0)
            
            // Add highlight overlay for press effect
            highlightOverlay.backgroundColor = UIColor(white: 1.0, alpha: 0.3)
            highlightOverlay.alpha = 0
            highlightOverlay.isUserInteractionEnabled = false
            addSubview(highlightOverlay)
            highlightOverlay.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                highlightOverlay.topAnchor.constraint(equalTo: topAnchor),
                highlightOverlay.leadingAnchor.constraint(equalTo: leadingAnchor),
                highlightOverlay.trailingAnchor.constraint(equalTo: trailingAnchor),
                highlightOverlay.bottomAnchor.constraint(equalTo: bottomAnchor)
            ])
            
            // Apply shadow
            layer.shadowColor = UIColor.black.cgColor
            layer.shadowOffset = CGSize(width: 0, height: 3)
            layer.shadowRadius = 6
            layer.shadowOpacity = 0.15
            
            // Apply inner shadow (border)
            layer.borderWidth = 1
            layer.borderColor = UIColor(white: 1, alpha: 0.1).cgColor
            
            // Apply style
            switch style {
            case .circular:
                layer.cornerRadius = 30
            case .rounded:
                layer.cornerRadius = 12
            case .pill:
                layer.cornerRadius = 24
            }
            
            highlightOverlay.layer.cornerRadius = layer.cornerRadius
            
            // Set background color
            if backgroundColor == nil {
                backgroundColor = .customButton
            }
            
            // Add haptic feedback
            addTarget(self, action: #selector(buttonPressed), for: .touchDown)
            addTarget(self, action: #selector(buttonReleased), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        }
        
        override func layoutSubviews() {
            super.layoutSubviews()
            gradientLayer.frame = bounds
            
            // Update corner radius for circular buttons to maintain perfect circle
            if style == .circular {
                layer.cornerRadius = min(bounds.width, bounds.height) / 2
                highlightOverlay.layer.cornerRadius = layer.cornerRadius
            }
        }
        
        @objc private func buttonPressed() {
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.impactOccurred()
            
            // Visual feedback
            UIView.animate(withDuration: 0.1, animations: {
                self.transform = CGAffineTransform(scaleX: 0.95, y: 0.95)
                self.highlightOverlay.alpha = 1.0
                self.layer.shadowOpacity = 0.1
            })
        }
        
        @objc private func buttonReleased() {
            UIView.animate(withDuration: 0.2, animations: {
                self.transform = .identity
                self.highlightOverlay.alpha = 0
                self.layer.shadowOpacity = 0.15
            })
        }
        
        override var isHighlighted: Bool {
            didSet {
                // Handled by buttonPressed and buttonReleased
            }
        }
        
        override var isEnabled: Bool {
            didSet {
                UIView.animate(withDuration: 0.2) {
                    self.alpha = self.isEnabled ? 1.0 : 0.5
                }
            }
        }
    }
    
    // MARK: - Custom Text Field
    class CustomTextField: UITextField {
        override init(frame: CGRect) {
            super.init(frame: frame)
            setupTextField()
        }
        
        required init?(coder: NSCoder) {
            super.init(coder: coder)
            setupTextField()
        }
        
        private func setupTextField() {
            backgroundColor = .customButton
            textColor = .customText
            layer.cornerRadius = 10
            borderStyle = .roundedRect
            font = UIFont.systemFont(ofSize: 16)
            
            // Add padding
            let paddingView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: frame.height))
            leftView = paddingView
            leftViewMode = .always
        }
    }
}

// MARK: - Direction Pad
class DirectionPadView: UIView {
    let upButton = UIComponents.RemoteButton(style: .circular)
    let downButton = UIComponents.RemoteButton(style: .circular)
    let leftButton = UIComponents.RemoteButton(style: .circular)
    let rightButton = UIComponents.RemoteButton(style: .circular)
    let centerButton = UIComponents.RemoteButton(style: .circular)
    
    private let backgroundCircle = UIView()
    private let centerRing = UIView()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
        setupButtons()
        setupConstraints()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
        setupButtons()
        setupConstraints()
    }
    
    private func setupView() {
        // Set view background to transparent
        backgroundColor = .clear
        
        // Add background circle
        backgroundCircle.backgroundColor = .clear
        backgroundCircle.layer.cornerRadius = 90
        backgroundCircle.translatesAutoresizingMaskIntoConstraints = false
        addSubview(backgroundCircle)
        
        // Add center ring
        centerRing.backgroundColor = .clear
        centerRing.layer.borderWidth = 2
        centerRing.layer.borderColor = UIColor(white: 1, alpha: 0.1).cgColor
        centerRing.layer.cornerRadius = 35
        centerRing.translatesAutoresizingMaskIntoConstraints = false
        addSubview(centerRing)
    }
    
    private func setupButtons() {
        // Configure button appearance
        [upButton, downButton, leftButton, rightButton].forEach {
            $0.backgroundColor = .customButton
            $0.tintColor = .customText
            $0.layer.shadowOpacity = 0.2
        }
        
        // Configure center button with accent color
        centerButton.backgroundColor = .accentColor
        centerButton.setTitle("OK", for: .normal)
        centerButton.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .bold)
        centerButton.setTitleColor(.white, for: .normal)
        
        // Set button icons with larger size
        let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
        upButton.setImage(UIImage(systemName: "chevron.up", withConfiguration: config), for: .normal)
        downButton.setImage(UIImage(systemName: "chevron.down", withConfiguration: config), for: .normal)
        leftButton.setImage(UIImage(systemName: "chevron.left", withConfiguration: config), for: .normal)
        rightButton.setImage(UIImage(systemName: "chevron.right", withConfiguration: config), for: .normal)
        
        // Add buttons to view
        [upButton, downButton, leftButton, rightButton, centerButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }
    }
    
    private func setupConstraints() {
        // Background circle constraints
        NSLayoutConstraint.activate([
            backgroundCircle.centerXAnchor.constraint(equalTo: centerXAnchor),
            backgroundCircle.centerYAnchor.constraint(equalTo: centerYAnchor),
            backgroundCircle.widthAnchor.constraint(equalToConstant: 180),
            backgroundCircle.heightAnchor.constraint(equalToConstant: 180)
        ])
        
        // Center ring constraints
        NSLayoutConstraint.activate([
            centerRing.centerXAnchor.constraint(equalTo: centerXAnchor),
            centerRing.centerYAnchor.constraint(equalTo: centerYAnchor),
            centerRing.widthAnchor.constraint(equalToConstant: 70),
            centerRing.heightAnchor.constraint(equalToConstant: 70)
        ])
        
        // Button size
        let buttonSize: CGFloat = 50
        let buttonDistance: CGFloat = 60
        
        NSLayoutConstraint.activate([
            // Center button
            centerButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            centerButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            centerButton.widthAnchor.constraint(equalToConstant: buttonSize),
            centerButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            // Up button
            upButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            upButton.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -buttonDistance),
            upButton.widthAnchor.constraint(equalToConstant: buttonSize),
            upButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            // Down button
            downButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            downButton.centerYAnchor.constraint(equalTo: centerYAnchor, constant: buttonDistance),
            downButton.widthAnchor.constraint(equalToConstant: buttonSize),
            downButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            // Left button
            leftButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            leftButton.centerXAnchor.constraint(equalTo: centerXAnchor, constant: -buttonDistance),
            leftButton.widthAnchor.constraint(equalToConstant: buttonSize),
            leftButton.heightAnchor.constraint(equalToConstant: buttonSize),
            
            // Right button
            rightButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            rightButton.centerXAnchor.constraint(equalTo: centerXAnchor, constant: buttonDistance),
            rightButton.widthAnchor.constraint(equalToConstant: buttonSize),
            rightButton.heightAnchor.constraint(equalToConstant: buttonSize)
        ])
    }
}

// MARK: - Status View
class StatusView: UIView {
    let iconImageView = UIImageView()
    let statusLabel = UILabel()
    
    enum StatusType {
        case success
        case error
        case warning
        case info
        case connecting
    }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
    }
    
    private func setupView() {
        backgroundColor = .primaryBackground
        layer.cornerRadius = 8
        layer.borderWidth = 1
        layer.borderColor = UIColor(white: 0, alpha: 0.1).cgColor
        
        iconImageView.contentMode = .scaleAspectFit
        statusLabel.font = UIFont.systemFont(ofSize: 12)
        statusLabel.numberOfLines = 0
        
        [iconImageView, statusLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }
        
        NSLayoutConstraint.activate([
            iconImageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            iconImageView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 20),
            iconImageView.heightAnchor.constraint(equalToConstant: 20),
            
            statusLabel.leadingAnchor.constraint(equalTo: iconImageView.trailingAnchor, constant: 6),
            statusLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            statusLabel.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            statusLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        ])
    }
    
    func updateStatus(type: StatusType, message: String) {
        switch type {
        case .success:
            iconImageView.image = UIImage(systemName: "checkmark.circle.fill")
            iconImageView.tintColor = .successColor
            statusLabel.textColor = .successColor
        case .error:
            iconImageView.image = UIImage(systemName: "exclamationmark.circle.fill")
            iconImageView.tintColor = .errorColor
            statusLabel.textColor = .errorColor
        case .warning:
            iconImageView.image = UIImage(systemName: "exclamationmark.triangle.fill")
            iconImageView.tintColor = .warningColor
            statusLabel.textColor = .warningColor
        case .info:
            iconImageView.image = UIImage(systemName: "info.circle.fill")
            iconImageView.tintColor = .infoColor
            statusLabel.textColor = .infoColor
        case .connecting:
            iconImageView.image = UIImage(systemName: "antenna.radiowaves.left.and.right")
            iconImageView.tintColor = .accentColor
            statusLabel.textColor = .accentColor
        }
        
        statusLabel.text = message
    }
}

// MARK: - App Button
class AppButton: UIButton {
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupButton()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupButton()
    }
    
    private func setupButton() {
        backgroundColor = .customButton
        setTitleColor(.customText, for: .normal)
        tintColor = .customText
        layer.cornerRadius = 12
        
        // Configure content layout
        contentHorizontalAlignment = .center
        contentVerticalAlignment = .center
        imageView?.contentMode = .scaleAspectFit
        
        // Set up title label
        titleLabel?.font = UIFont.systemFont(ofSize: 12, weight: .medium)
        titleLabel?.textAlignment = .center
        titleLabel?.numberOfLines = 1
        
        // Add shadow
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOffset = CGSize(width: 0, height: 2)
        layer.shadowRadius = 4
        layer.shadowOpacity = 0.1
        
        // Set content insets
        contentEdgeInsets = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        
        // Set image to top, text to bottom
        titleEdgeInsets = UIEdgeInsets(top: 60, left: -60, bottom: 0, right: 0)
        imageEdgeInsets = UIEdgeInsets(top: -10, left: 0, bottom: 0, right: 0)
    }
    
    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.1) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.95, y: 0.95) : .identity
                self.alpha = self.isHighlighted ? 0.9 : 1.0
            }
        }
    }
}

// MARK: - Media Control View
class MediaControlView: UIView {
    // Main playback controls
    let playPauseButton = UIComponents.RemoteButton(style: .circular)
    let rewindButton = UIComponents.RemoteButton(style: .circular)
    let forwardButton = UIComponents.RemoteButton(style: .circular)
    
    // Volume controls
    let volumeUpButton = UIComponents.RemoteButton(style: .circular)
    let volumeDownButton = UIComponents.RemoteButton(style: .circular)
    let muteButton = UIComponents.RemoteButton(style: .circular)
    
    // Container views for organization
    private let playbackControlsContainer = UIView()
    private let volumeControlsContainer = UIView()
    
    // Labels for sections
    private let playbackLabel = UILabel()
    private let volumeLabel = UILabel()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
        setupButtons()
        setupConstraints()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
        setupButtons()
        setupConstraints()
    }
    
    private func setupView() {
        // Set view background to transparent
        backgroundColor = .clear
        
        // Configure container views
        [playbackControlsContainer, volumeControlsContainer].forEach {
            $0.backgroundColor = .clear
            $0.layer.cornerRadius = 10
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }
        
        // Configure section labels
        playbackLabel.text = "Playback"
        volumeLabel.text = "Volume"
        
        [playbackLabel, volumeLabel].forEach {
            $0.font = UIFont.systemFont(ofSize: 12, weight: .medium)
            $0.textColor = .secondaryText
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        
        playbackControlsContainer.addSubview(playbackLabel)
        volumeControlsContainer.addSubview(volumeLabel)
    }
    
    private func setupButtons() {
        // Configure button appearance with larger icons
        let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
        
        // Playback controls
        playPauseButton.setImage(UIImage(systemName: "play.pause.fill", withConfiguration: config), for: .normal)
        rewindButton.setImage(UIImage(systemName: "backward.fill", withConfiguration: config), for: .normal)
        forwardButton.setImage(UIImage(systemName: "forward.fill", withConfiguration: config), for: .normal)
        
        // Make play/pause button larger and with accent color
        playPauseButton.backgroundColor = .accentColor
        playPauseButton.tintColor = .white
        
        // Volume controls
        volumeUpButton.setImage(UIImage(systemName: "speaker.wave.2.fill", withConfiguration: config), for: .normal)
        volumeDownButton.setImage(UIImage(systemName: "speaker.wave.1.fill", withConfiguration: config), for: .normal)
        muteButton.setImage(UIImage(systemName: "speaker.slash.fill", withConfiguration: config), for: .normal)
        
        // Add playback buttons to playback container
        [playPauseButton, rewindButton, forwardButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            playbackControlsContainer.addSubview($0)
        }
        
        // Add volume buttons to volume container
        [volumeUpButton, volumeDownButton, muteButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            volumeControlsContainer.addSubview($0)
        }
    }
    
    private func setupConstraints() {
        // Container views
        NSLayoutConstraint.activate([
            // Playback controls container
            playbackControlsContainer.topAnchor.constraint(equalTo: topAnchor),
            playbackControlsContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            playbackControlsContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            playbackControlsContainer.heightAnchor.constraint(equalToConstant: 80),
            
            // Volume controls container
            volumeControlsContainer.topAnchor.constraint(equalTo: playbackControlsContainer.bottomAnchor, constant: 8),
            volumeControlsContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            volumeControlsContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            volumeControlsContainer.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        
        // Section labels
        NSLayoutConstraint.activate([
            playbackLabel.topAnchor.constraint(equalTo: playbackControlsContainer.topAnchor, constant: 8),
            playbackLabel.leadingAnchor.constraint(equalTo: playbackControlsContainer.leadingAnchor, constant: 12),
            
            volumeLabel.topAnchor.constraint(equalTo: volumeControlsContainer.topAnchor, constant: 8),
            volumeLabel.leadingAnchor.constraint(equalTo: volumeControlsContainer.leadingAnchor, constant: 12)
        ])
        
        // Button sizes
        let mainButtonSize: CGFloat = 50
        let secondaryButtonSize: CGFloat = 40
        
        // Playback buttons
        NSLayoutConstraint.activate([
            // Play/Pause button (center)
            playPauseButton.centerXAnchor.constraint(equalTo: playbackControlsContainer.centerXAnchor),
            playPauseButton.centerYAnchor.constraint(equalTo: playbackControlsContainer.centerYAnchor, constant: 8),
            playPauseButton.widthAnchor.constraint(equalToConstant: mainButtonSize),
            playPauseButton.heightAnchor.constraint(equalToConstant: mainButtonSize),
            
            // Rewind button (left)
            rewindButton.centerYAnchor.constraint(equalTo: playPauseButton.centerYAnchor),
            rewindButton.rightAnchor.constraint(equalTo: playPauseButton.leftAnchor, constant: -20),
            rewindButton.widthAnchor.constraint(equalToConstant: secondaryButtonSize),
            rewindButton.heightAnchor.constraint(equalToConstant: secondaryButtonSize),
            
            // Forward button (right)
            forwardButton.centerYAnchor.constraint(equalTo: playPauseButton.centerYAnchor),
            forwardButton.leftAnchor.constraint(equalTo: playPauseButton.rightAnchor, constant: 20),
            forwardButton.widthAnchor.constraint(equalToConstant: secondaryButtonSize),
            forwardButton.heightAnchor.constraint(equalToConstant: secondaryButtonSize)
        ])
        
        // Volume buttons
        NSLayoutConstraint.activate([
            // Volume Up button
            volumeUpButton.topAnchor.constraint(equalTo: volumeLabel.bottomAnchor, constant: 8),
            volumeUpButton.leadingAnchor.constraint(equalTo: volumeControlsContainer.leadingAnchor, constant: 40),
            volumeUpButton.widthAnchor.constraint(equalToConstant: secondaryButtonSize),
            volumeUpButton.heightAnchor.constraint(equalToConstant: secondaryButtonSize),
            
            // Volume Down button
            volumeDownButton.topAnchor.constraint(equalTo: volumeLabel.bottomAnchor, constant: 8),
            volumeDownButton.centerXAnchor.constraint(equalTo: volumeControlsContainer.centerXAnchor),
            volumeDownButton.widthAnchor.constraint(equalToConstant: secondaryButtonSize),
            volumeDownButton.heightAnchor.constraint(equalToConstant: secondaryButtonSize),
            
            // Mute button
            muteButton.topAnchor.constraint(equalTo: volumeLabel.bottomAnchor, constant: 8),
            muteButton.trailingAnchor.constraint(equalTo: volumeControlsContainer.trailingAnchor, constant: -40),
            muteButton.widthAnchor.constraint(equalToConstant: secondaryButtonSize),
            muteButton.heightAnchor.constraint(equalToConstant: secondaryButtonSize),
            muteButton.bottomAnchor.constraint(equalTo: volumeControlsContainer.bottomAnchor, constant: -8)
        ])
    }
} 