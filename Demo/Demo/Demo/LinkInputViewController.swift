import UIKit
import GoogleCast

class LinkInputViewController: UIViewController, UITableViewDelegate, UITableViewDataSource, GCKRemoteMediaClientListener {
    
    // MARK: - Properties
    private var castSession: GCKSession? {
        return GCKCastContext.sharedInstance().sessionManager.currentSession
    }
    
    // Store extracted formats
    private var extractedFormats: [[String: Any]] = []
    private var videoTitle: String = ""
    private var videoThumbnail: String = ""
    private var currentFormatIndex: Int = 0 // Track the currently selected format
    
    // Categorized formats for the UI
    private var categorizedFormats: [String: [[String: Any]]] = [:]
    private var categoryOrder: [String] = []
    
    // Playback control variables
    private var playbackTimer: Timer?
    private var videoTotalTime: TimeInterval = 0
    private var videoCurrentTime: TimeInterval = 0
    private var isVideoPlaying: Bool = false
    private var videoCurrentVolume: Float = 1.0
    
    // MARK: - UI Components
    private lazy var titleLabel: UILabel = {
        let label = UILabel()
        label.text = "Cast Link"
        label.font = UIFont.systemFont(ofSize: 22, weight: .bold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var castButton: GCKUICastButton = {
        let button = GCKUICastButton(frame: .zero)
        button.tintColor = .systemBlue
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private lazy var urlTextField: UITextField = {
        let textField = UITextField()
        textField.placeholder = "Enter link or video URL"
        textField.borderStyle = .roundedRect
        textField.clearButtonMode = .whileEditing
        textField.keyboardType = .URL
        textField.autocapitalizationType = .none
        textField.autocorrectionType = .no
        textField.returnKeyType = .done
        textField.translatesAutoresizingMaskIntoConstraints = false
        return textField
    }()
    
    private lazy var castActionButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Cast to Device", for: .normal)
        button.backgroundColor = .systemBlue
        button.setTitleColor(.white, for: .normal)
        button.layer.cornerRadius = 10
        button.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(castButtonAction), for: .touchUpInside)
        button.isEnabled = false
        return button
    }()
    
    private lazy var statusView: UIView = {
        let view = UIView()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        view.layer.cornerRadius = 10
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private lazy var statusLabel: UILabel = {
        let label = UILabel()
        label.textColor = .white
        label.textAlignment = .center
        label.numberOfLines = 0
        label.font = .systemFont(ofSize: 14)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var instructionsLabel: UILabel = {
        let label = UILabel()
        label.text = "1. Tap the Cast button above to select a device\n2. Enter a link\n3. Tap 'Cast to Device'"
        label.textColor = .secondaryLabel
        label.font = UIFont.systemFont(ofSize: 14)
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    // Format selection UI - redesigned as a bottom sheet
    private lazy var formatBottomSheetView: UIView = {
        let view = UIView()
        view.backgroundColor = .systemBackground
        view.layer.cornerRadius = 15
        view.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        view.layer.shadowColor = UIColor.black.cgColor
        view.layer.shadowOpacity = 0.3
        view.layer.shadowRadius = 10
        view.layer.shadowOffset = CGSize(width: 0, height: -3)
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private lazy var formatTitleLabel: UILabel = {
        let label = UILabel()
        label.text = "Select Video Quality"
        label.font = UIFont.systemFont(ofSize: 18, weight: .bold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var handleView: UIView = {
        let view = UIView()
        view.backgroundColor = .systemGray3
        view.layer.cornerRadius = 2.5
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private lazy var formatTableView: UITableView = {
        let tableView = UITableView()
        tableView.register(FormatTableViewCell.self, forCellReuseIdentifier: "FormatCell")
        tableView.delegate = self
        tableView.dataSource = self
        tableView.layer.cornerRadius = 8
        tableView.backgroundColor = .systemBackground
        tableView.separatorStyle = .singleLine
        tableView.rowHeight = 60
        tableView.translatesAutoresizingMaskIntoConstraints = false
        // Improve touch response
        tableView.delaysContentTouches = false
        tableView.canCancelContentTouches = false
        tableView.allowsSelection = true
        tableView.isUserInteractionEnabled = true
        // Improve scrolling performance
        tableView.estimatedRowHeight = 60
        tableView.estimatedSectionHeaderHeight = 30
        // Improved scrolling behavior
        tableView.showsVerticalScrollIndicator = true
        tableView.bounces = true
        tableView.alwaysBounceVertical = true
        // Make sure content insets are appropriate
        tableView.contentInset = UIEdgeInsets(top: 0, left: 0, bottom: 20, right: 0)
        return tableView
    }()
    
    private lazy var hideBottomSheetButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Done", for: .normal)
        button.backgroundColor = .systemBlue
        button.setTitleColor(.white, for: .normal)
        button.layer.cornerRadius = 8
        button.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(hideFormatBottomSheet), for: .touchUpInside)
        return button
    }()
    
    // Bottom sheet constraints
    private var bottomSheetBottomConstraint: NSLayoutConstraint?
    private let bottomSheetPeekHeight: CGFloat = 300
    private var bottomSheetFullHeight: CGFloat = 400
    private var isBottomSheetVisible = false
    
    // Now playing banner
    private lazy var nowPlayingBanner: UIView = {
        let view = UIView()
        view.backgroundColor = .systemGray6
        view.layer.cornerRadius = 10
        view.layer.shadowColor = UIColor.black.cgColor
        view.layer.shadowOpacity = 0.2
        view.layer.shadowRadius = 5
        view.layer.shadowOffset = CGSize(width: 0, height: 2)
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private lazy var nowPlayingLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        label.textColor = .label
        label.numberOfLines = 2
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var nowPlayingQualityLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.systemFont(ofSize: 14)
        label.textColor = .secondaryLabel
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var changeQualityButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Change", for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        button.addTarget(self, action: #selector(showFormatBottomSheet), for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    // Playback Controls
    private lazy var playbackControlsView: UIView = {
        let view = UIView()
        view.backgroundColor = .systemBackground
        view.layer.cornerRadius = 12
        view.layer.shadowColor = UIColor.black.cgColor
        view.layer.shadowOpacity = 0.2
        view.layer.shadowRadius = 8
        view.layer.shadowOffset = CGSize(width: 0, height: 2)
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private lazy var playPauseButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "pause.fill"), for: .normal)
        button.tintColor = .systemBlue
        button.addTarget(self, action: #selector(togglePlayPause), for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private lazy var progressBar: UISlider = {
        let slider = UISlider()
        slider.minimumValue = 0
        slider.maximumValue = 1
        slider.value = 0
        slider.tintColor = .systemBlue
        slider.addTarget(self, action: #selector(progressBarValueChanged), for: .valueChanged)
        slider.addTarget(self, action: #selector(progressBarTouchEnded), for: [.touchUpInside, .touchUpOutside])
        slider.translatesAutoresizingMaskIntoConstraints = false
        return slider
    }()
    
    private lazy var currentTimeLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.systemFont(ofSize: 12)
        label.textColor = .secondaryLabel
        label.text = "0:00"
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var totalTimeLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.systemFont(ofSize: 12)
        label.textColor = .secondaryLabel
        label.text = "0:00"
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var volumeSlider: UISlider = {
        let slider = UISlider()
        slider.minimumValue = 0
        slider.maximumValue = 1
        slider.value = 1
        slider.tintColor = .systemBlue
        slider.addTarget(self, action: #selector(volumeChanged), for: .valueChanged)
        slider.translatesAutoresizingMaskIntoConstraints = false
        return slider
    }()
    
    private lazy var volumeIcon: UIImageView = {
        let imageView = UIImageView()
        imageView.image = UIImage(systemName: "speaker.wave.3.fill")
        imageView.tintColor = .secondaryLabel
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()
    
    private lazy var closeControlsButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        button.tintColor = .secondaryLabel
        button.addTarget(self, action: #selector(hidePlaybackControls), for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    // MARK: - Lifecycle Methods
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupCastContext()
        setupCastListener()
        setupPanGesture()
        
        // Register for keyboard notifications
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillShow), name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide), name: UIResponder.keyboardWillHideNotification, object: nil)
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
        stopPlaybackTimer()
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        title = "Link Cast"
        view.backgroundColor = .systemBackground
        
        // Add subviews
        view.addSubview(titleLabel)
        view.addSubview(castButton)
        view.addSubview(urlTextField)
        view.addSubview(castActionButton)
        view.addSubview(instructionsLabel)
        view.addSubview(statusView)
        view.addSubview(formatBottomSheetView)
        view.addSubview(nowPlayingBanner)
        view.addSubview(playbackControlsView)
        
        statusView.addSubview(statusLabel)
        
        // Bottom sheet subviews
        formatBottomSheetView.addSubview(handleView)
        formatBottomSheetView.addSubview(formatTitleLabel)
        formatBottomSheetView.addSubview(formatTableView)
        formatBottomSheetView.addSubview(hideBottomSheetButton)
        
        // Now playing banner subviews
        nowPlayingBanner.addSubview(nowPlayingLabel)
        nowPlayingBanner.addSubview(nowPlayingQualityLabel)
        nowPlayingBanner.addSubview(changeQualityButton)
        
        // Playback controls subviews
        playbackControlsView.addSubview(closeControlsButton)
        playbackControlsView.addSubview(playPauseButton)
        playbackControlsView.addSubview(progressBar)
        playbackControlsView.addSubview(currentTimeLabel)
        playbackControlsView.addSubview(totalTimeLabel)
        playbackControlsView.addSubview(volumeIcon)
        playbackControlsView.addSubview(volumeSlider)
        
        // Calculate bottom sheet height based on screen size
        bottomSheetFullHeight = view.bounds.height * 0.7
        
        // Setup constraints
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            castButton.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 20),
            castButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            castButton.widthAnchor.constraint(equalToConstant: 50),
            castButton.heightAnchor.constraint(equalToConstant: 50),
            
            urlTextField.topAnchor.constraint(equalTo: castButton.bottomAnchor, constant: 30),
            urlTextField.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            urlTextField.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            urlTextField.heightAnchor.constraint(equalToConstant: 44),
            
            castActionButton.topAnchor.constraint(equalTo: urlTextField.bottomAnchor, constant: 20),
            castActionButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            castActionButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            castActionButton.heightAnchor.constraint(equalToConstant: 50),
            
            instructionsLabel.topAnchor.constraint(equalTo: castActionButton.bottomAnchor, constant: 30),
            instructionsLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            instructionsLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            statusView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            statusView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            statusView.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.8),
            statusView.heightAnchor.constraint(greaterThanOrEqualToConstant: 100),
            
            statusLabel.topAnchor.constraint(equalTo: statusView.topAnchor, constant: 20),
            statusLabel.leadingAnchor.constraint(equalTo: statusView.leadingAnchor, constant: 20),
            statusLabel.trailingAnchor.constraint(equalTo: statusView.trailingAnchor, constant: -20),
            statusLabel.bottomAnchor.constraint(equalTo: statusView.bottomAnchor, constant: -20),
            
            // Bottom sheet constraints
            formatBottomSheetView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            formatBottomSheetView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            
            handleView.topAnchor.constraint(equalTo: formatBottomSheetView.topAnchor, constant: 10),
            handleView.centerXAnchor.constraint(equalTo: formatBottomSheetView.centerXAnchor),
            handleView.widthAnchor.constraint(equalToConstant: 40),
            handleView.heightAnchor.constraint(equalToConstant: 5),
            
            formatTitleLabel.topAnchor.constraint(equalTo: handleView.bottomAnchor, constant: 15),
            formatTitleLabel.leadingAnchor.constraint(equalTo: formatBottomSheetView.leadingAnchor, constant: 20),
            formatTitleLabel.trailingAnchor.constraint(equalTo: formatBottomSheetView.trailingAnchor, constant: -20),
            
            formatTableView.topAnchor.constraint(equalTo: formatTitleLabel.bottomAnchor, constant: 15),
            formatTableView.leadingAnchor.constraint(equalTo: formatBottomSheetView.leadingAnchor, constant: 20),
            formatTableView.trailingAnchor.constraint(equalTo: formatBottomSheetView.trailingAnchor, constant: -20),
            formatTableView.bottomAnchor.constraint(equalTo: hideBottomSheetButton.topAnchor, constant: -15),
            formatTableView.heightAnchor.constraint(greaterThanOrEqualToConstant: 200),
            
            hideBottomSheetButton.leadingAnchor.constraint(equalTo: formatBottomSheetView.leadingAnchor, constant: 20),
            hideBottomSheetButton.trailingAnchor.constraint(equalTo: formatBottomSheetView.trailingAnchor, constant: -20),
            hideBottomSheetButton.bottomAnchor.constraint(equalTo: formatBottomSheetView.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            hideBottomSheetButton.heightAnchor.constraint(equalToConstant: 50),
            
            // Now playing banner constraints
            nowPlayingBanner.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            nowPlayingBanner.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            nowPlayingBanner.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            nowPlayingBanner.heightAnchor.constraint(equalToConstant: 80),
            
            nowPlayingLabel.topAnchor.constraint(equalTo: nowPlayingBanner.topAnchor, constant: 12),
            nowPlayingLabel.leadingAnchor.constraint(equalTo: nowPlayingBanner.leadingAnchor, constant: 15),
            nowPlayingLabel.trailingAnchor.constraint(equalTo: changeQualityButton.leadingAnchor, constant: -10),
            
            nowPlayingQualityLabel.topAnchor.constraint(equalTo: nowPlayingLabel.bottomAnchor, constant: 4),
            nowPlayingQualityLabel.leadingAnchor.constraint(equalTo: nowPlayingBanner.leadingAnchor, constant: 15),
            nowPlayingQualityLabel.trailingAnchor.constraint(equalTo: changeQualityButton.leadingAnchor, constant: -10),
            
            changeQualityButton.centerYAnchor.constraint(equalTo: nowPlayingBanner.centerYAnchor),
            changeQualityButton.trailingAnchor.constraint(equalTo: nowPlayingBanner.trailingAnchor, constant: -15),
            changeQualityButton.widthAnchor.constraint(equalToConstant: 70),
            changeQualityButton.heightAnchor.constraint(equalToConstant: 40),
            
            // Playback controls constraints
            playbackControlsView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            playbackControlsView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            playbackControlsView.bottomAnchor.constraint(equalTo: nowPlayingBanner.topAnchor, constant: -10),
            playbackControlsView.heightAnchor.constraint(equalToConstant: 150),
            
            closeControlsButton.topAnchor.constraint(equalTo: playbackControlsView.topAnchor, constant: 10),
            closeControlsButton.trailingAnchor.constraint(equalTo: playbackControlsView.trailingAnchor, constant: -10),
            closeControlsButton.widthAnchor.constraint(equalToConstant: 30),
            closeControlsButton.heightAnchor.constraint(equalToConstant: 30),
            
            playPauseButton.leadingAnchor.constraint(equalTo: playbackControlsView.leadingAnchor, constant: 20),
            playPauseButton.centerYAnchor.constraint(equalTo: progressBar.centerYAnchor),
            playPauseButton.widthAnchor.constraint(equalToConstant: 40),
            playPauseButton.heightAnchor.constraint(equalToConstant: 40),
            
            progressBar.leadingAnchor.constraint(equalTo: playPauseButton.trailingAnchor, constant: 15),
            progressBar.trailingAnchor.constraint(equalTo: playbackControlsView.trailingAnchor, constant: -20),
            progressBar.topAnchor.constraint(equalTo: closeControlsButton.bottomAnchor, constant: 15),
            
            currentTimeLabel.leadingAnchor.constraint(equalTo: progressBar.leadingAnchor),
            currentTimeLabel.topAnchor.constraint(equalTo: progressBar.bottomAnchor, constant: 5),
            
            totalTimeLabel.trailingAnchor.constraint(equalTo: progressBar.trailingAnchor),
            totalTimeLabel.topAnchor.constraint(equalTo: progressBar.bottomAnchor, constant: 5),
            
            volumeIcon.leadingAnchor.constraint(equalTo: playbackControlsView.leadingAnchor, constant: 20),
            volumeIcon.topAnchor.constraint(equalTo: currentTimeLabel.bottomAnchor, constant: 20),
            volumeIcon.widthAnchor.constraint(equalToConstant: 24),
            volumeIcon.heightAnchor.constraint(equalToConstant: 24),
            
            volumeSlider.leadingAnchor.constraint(equalTo: volumeIcon.trailingAnchor, constant: 15),
            volumeSlider.trailingAnchor.constraint(equalTo: playbackControlsView.trailingAnchor, constant: -20),
            volumeSlider.centerYAnchor.constraint(equalTo: volumeIcon.centerYAnchor),
        ])
        
        // Add bottom constraint for the bottom sheet
        bottomSheetBottomConstraint = formatBottomSheetView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: bottomSheetFullHeight)
        bottomSheetBottomConstraint?.isActive = true
        
        // Set bottom sheet height
        let heightConstraint = formatBottomSheetView.heightAnchor.constraint(equalToConstant: bottomSheetFullHeight)
        heightConstraint.isActive = true
        
        // Add tap gesture to dismiss keyboard
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapGesture.cancelsTouchesInView = false
        view.addGestureRecognizer(tapGesture)
        
        // Add tap gesture to show playback controls when tapping on now playing banner
        let bannerTapGesture = UITapGestureRecognizer(target: self, action: #selector(showPlaybackControls))
        nowPlayingBanner.addGestureRecognizer(bannerTapGesture)
        nowPlayingBanner.isUserInteractionEnabled = true
    }
    
    private func setupPanGesture() {
        // Add pan gesture to the handle view for interactive dismissal
        let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePanGesture))
        formatBottomSheetView.addGestureRecognizer(panGesture)
    }
    
    private func setupCastContext() {
        // Use default media receiver
        let criteria = GCKDiscoveryCriteria(applicationID: kGCKDefaultMediaReceiverApplicationID)
        let options = GCKCastOptions(discoveryCriteria: criteria)
        
        // Set discovery mode to make sure we're only looking for Google Cast devices
        options.disableDiscoveryAutostart = false
        options.physicalVolumeButtonsWillControlDeviceVolume = true
        
        // Initialize the Google Cast context
        GCKCastContext.setSharedInstanceWith(options)
        GCKCastContext.sharedInstance().useDefaultExpandedMediaControls = true
    }
    
    private func setupCastListener() {
        // Listen for cast session changes
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(castStateDidChange),
            name: NSNotification.Name(rawValue: "com.google.cast.notification.castState"),
            object: nil
        )
        
        // Also listen for session start/end
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(sessionDidStart),
            name: NSNotification.Name(rawValue: "com.google.cast.session.started"),
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(sessionDidEnd),
            name: NSNotification.Name(rawValue: "com.google.cast.session.ended"),
            object: nil
        )
        
        // Add session manager listener
        GCKCastContext.sharedInstance().sessionManager.add(self)
        
        // Update UI initially
        updateCastButton()
    }
    
    // MARK: - Action Methods
    @objc private func castButtonAction() {
        print("Cast action button tapped")
        
        // Dismiss keyboard when casting
        dismissKeyboard()
        
        guard let urlText = urlTextField.text, !urlText.isEmpty else {
            showStatus("Please enter a valid URL")
            return
        }
        
        // Log the attempt
        print("Cast button tapped with URL: \(urlText)")
        
        // Check if we're connected to a device
        if let session = castSession {
            print("Casting to device: \(session.device.friendlyName)")
            
            // Check if this is a YouTube URL
            if isYouTubeURL(urlText) {
                showStatus("Extracting YouTube video formats...", autoHide: false)
                extractYouTubeFormats(urlString: urlText, session: session)
            } else {
                // Regular media URL
                castMedia(urlString: urlText, session: session)
            }
        } else {
            print("No active cast session")
            showStatus("No Cast device connected. Please select a device first.")
        }
    }
    
    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }
    
    @objc private func castStateDidChange() {
        updateCastButton()
    }
    
    @objc private func sessionDidStart(_ notification: Notification) {
        showStatus("Connected to \(GCKCastContext.sharedInstance().sessionManager.currentSession?.device.friendlyName ?? "Cast device")")
        updateCastButton()
    }
    
    @objc private func sessionDidEnd(_ notification: Notification) {
        showStatus("Disconnected from Cast device")
        updateCastButton()
    }
    
    @objc private func keyboardWillShow(notification: NSNotification) {
        // Hide bottom sheet when keyboard appears
        if isBottomSheetVisible {
            hideFormatBottomSheet()
        }
    }
    
    @objc private func keyboardWillHide(notification: NSNotification) {
        // No action needed when keyboard hides
    }
    
    // MARK: - Casting Methods
    private func updateCastButton() {
        let connected = GCKCastContext.sharedInstance().sessionManager.hasConnectedSession()
        
        print("Cast session status: connected=\(connected)")
        
        if connected {
            let deviceName = GCKCastContext.sharedInstance().sessionManager.currentSession?.device.friendlyName ?? "Cast device"
            instructionsLabel.text = "Connected to \(deviceName)\nEnter a link and tap 'Cast to Device'"
            castActionButton.setTitle("Cast to \(deviceName)", for: .normal)
            castActionButton.backgroundColor = .systemBlue
            castActionButton.isEnabled = true
            
            // Ensure we're connected to a valid device
            if let session = castSession {
                print("Device connected: \(session.device.friendlyName)")
            }
        } else {
            instructionsLabel.text = "1. Tap the Cast button above to select a device\n2. Enter a link\n3. Tap 'Cast to Device'"
            castActionButton.setTitle("Connect to a device first", for: .normal)
            castActionButton.backgroundColor = .systemGray
            castActionButton.isEnabled = false
        }
    }
    
    private func showStatus(_ message: String, autoHide: Bool = true, duration: TimeInterval = 3.0) {
        statusLabel.text = message
        statusView.isHidden = false
        
        if autoHide {
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
                self?.statusView.isHidden = true
            }
        }
    }
    
    // MARK: - YouTube Handling
    private func isYouTubeURL(_ urlString: String) -> Bool {
        let lowercased = urlString.lowercased()
        return lowercased.contains("youtube.com") || lowercased.contains("youtu.be")
    }
    
    private func extractYouTubeID(from url: String) -> String? {
        // Try to extract video ID from various YouTube URL formats
        if url.contains("youtube.com/watch") {
            if let queryItems = URLComponents(string: url)?.queryItems {
                return queryItems.first(where: { $0.name == "v" })?.value
            }
        } else if url.contains("youtu.be/") {
            if let range = url.range(of: "youtu.be/") {
                let substr = url[range.upperBound...]
                // Handle URL parameters by taking only the part before any ? character
                if let questionMark = substr.firstIndex(of: "?") {
                    return String(substr[..<questionMark])
                }
                return String(substr)
            }
        } else if url.contains("youtube.com/v/") {
            if let range = url.range(of: "youtube.com/v/") {
                let substr = url[range.upperBound...]
                if let endIndex = substr.firstIndex(where: { $0 == "?" || $0 == "&" || $0 == "#" }) {
                    return String(substr[..<endIndex])
                }
                return String(substr)
            }
        } else if url.contains("youtube.com/shorts/") {
            if let range = url.range(of: "youtube.com/shorts/") {
                let substr = url[range.upperBound...]
                if let endIndex = substr.firstIndex(where: { $0 == "?" || $0 == "&" || $0 == "#" }) {
                    return String(substr[..<endIndex])
                }
                return String(substr)
            }
        }
        return nil
    }
    
    private func extractYouTubeFormats(urlString: String, session: GCKSession) {
        // Clean and normalize the URL
        var urlToUse = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // If URL doesn't start with http/https, add it
        if !urlToUse.lowercased().hasPrefix("http") {
            urlToUse = "https://" + urlToUse
            print("Added https protocol: \(urlToUse)")
        }
        
        // Extract video ID
        guard let videoID = extractYouTubeID(from: urlToUse) else {
            print("Could not extract YouTube video ID from URL: \(urlToUse)")
            showStatus("Invalid YouTube URL format. Please check the URL.")
            return
        }
        
        print("Extracted YouTube video ID: \(videoID)")
        
        // Show loading status
        showStatus("Extracting video formats...", autoHide: false)
        
        // Use our Python microservice to get the direct video URL
        let serverURL = "http://192.168.0.105:5001/extract?url=\(urlToUse)"
        
        // URL encode the server URL
        guard let encodedURLString = serverURL.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: encodedURLString) else {
            showStatus("Failed to create API URL")
            return
        }
        
        print("Requesting formats from microservice: \(url)")
        
        // Clear previous formats
        extractedFormats = []
        formatTableView.reloadData()
        
        let request = URLRequest(url: url)
        
        // Make the API request
        let task = URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                if let error = error {
                    print("API request error: \(error.localizedDescription)")
                    self.showStatus("Failed to extract video: \(error.localizedDescription)", autoHide: false)
                    return
                }
                
                guard let data = data else {
                    self.showStatus("No data received from server", autoHide: false)
                    return
                }
                
                do {
                    // Parse the JSON response
                    if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                        if let error = json["error"] as? String {
                            print("Server error: \(error)")
                            self.showStatus("Server error: \(error)", autoHide: false)
                            return
                        }
                        
                        if let formats = json["formats"] as? [[String: Any]], !formats.isEmpty {
                            print("Extracted \(formats.count) video formats")
                            
                            // Store the formats and metadata
                            self.extractedFormats = formats
                            self.videoTitle = json["title"] as? String ?? "YouTube Video"
                            self.videoThumbnail = json["thumbnail"] as? String ?? ""
                            
                            // Categorize formats by media type and resolution
                            self.categorizeFormats()
                            
                            // Reload the table view to show formats
                            self.formatTableView.reloadData()
                            
                            // Hide status first
                            self.statusView.isHidden = true
                            
                            // Find the best format to play automatically
                            if let bestFormat = self.findBestFormat() {
                                self.currentFormatIndex = self.extractedFormats.firstIndex(where: { format in
                                    guard let formatUrl = format["url"] as? String,
                                          let bestUrl = bestFormat["url"] as? String else {
                                        return false
                                    }
                                    return formatUrl == bestUrl
                                }) ?? 0
                                
                                self.castSelectedFormat(bestFormat, session: session)
                                
                                // Show the now playing banner
                                let quality = bestFormat["quality"] as? String ?? "Unknown"
                                let mediaType = bestFormat["media_type"] as? String ?? ""
                                let displayQuality = "\(quality) (\(mediaType))"
                                self.showNowPlayingBanner(title: self.videoTitle, quality: displayQuality)
                                
                                // Also show the bottom sheet for easy format switching
                                self.showFormatBottomSheet()
                            }
                        } else {
                            print("No formats found in response")
                            self.showStatus("No video formats found", autoHide: false)
                        }
                    } else {
                        print("Invalid JSON response")
                        self.showStatus("Invalid response format", autoHide: false)
                    }
                } catch {
                    print("JSON parsing error: \(error.localizedDescription)")
                    self.showStatus("Failed to parse server response", autoHide: false)
                }
            }
        }
        
        task.resume()
    }
    
    // Find the best format to play automatically
    private func findBestFormat() -> [String: Any]? {
        // First priority: Audio+Video merged formats
        let mergedFormats = extractedFormats.filter { format in
            (format["media_type"] as? String == "Audio+Video (Merged)") ||
            (format["media_type"] as? String == "Audio+Video")
        }
        
        if let bestMerged = mergedFormats.first {
            return bestMerged
        }
        
        // Second priority: Video formats with audio
        let videoWithAudio = extractedFormats.filter { format in
            let acodec = format["acodec"] as? String ?? "none"
            let vcodec = format["vcodec"] as? String ?? "none"
            return acodec != "none" && vcodec != "none"
        }
        
        if let bestVideoWithAudio = videoWithAudio.first {
            return bestVideoWithAudio
        }
        
        // Fallback: Just use the first format
        return extractedFormats.first
    }
    
    // Categorize formats by media type and resolution
    private func categorizeFormats() {
        categorizedFormats = [:]
        
        // Define category order (for UI display)
        categoryOrder = [
            "Audio+Video (Merged)",
            "Audio+Video",
            "Video only - 1080p+",
            "Video only - 720p",
            "Video only - 480p",
            "Video only - 360p",
            "Video only - Low quality",
            "Audio only"
        ]
        
        // Initialize categories
        for category in categoryOrder {
            categorizedFormats[category] = []
        }
        
        // Categorize each format
        for format in extractedFormats {
            let mediaType = format["media_type"] as? String ?? "Unknown"
            let resolutionCategory = format["resolution_category"] as? String ?? ""
            
            if mediaType == "Audio+Video (Merged)" {
                categorizedFormats["Audio+Video (Merged)"]?.append(format)
            } else if mediaType == "Audio+Video" {
                categorizedFormats["Audio+Video"]?.append(format)
            } else if mediaType == "Video only" {
                let categoryKey = "Video only - \(resolutionCategory)"
                if categorizedFormats[categoryKey] != nil {
                    categorizedFormats[categoryKey]?.append(format)
                } else {
                    // Fallback to low quality if category doesn't exist
                    categorizedFormats["Video only - Low quality"]?.append(format)
                }
            } else if mediaType == "Audio only" {
                categorizedFormats["Audio only"]?.append(format)
            }
        }
        
        // Remove empty categories
        categoryOrder = categoryOrder.filter { category in
            return (categorizedFormats[category]?.isEmpty == false)
        }
        
        print("Categorized formats: \(categoryOrder.count) categories")
        for category in categoryOrder {
            print("- \(category): \(categorizedFormats[category]?.count ?? 0) formats")
        }
    }
    
    // MARK: - TableView DataSource & Delegate
    func numberOfSections(in tableView: UITableView) -> Int {
        return categoryOrder.count
    }
    
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if section < categoryOrder.count {
            return categoryOrder[section]
        }
        return nil
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if section < categoryOrder.count {
            let category = categoryOrder[section]
            return categorizedFormats[category]?.count ?? 0
        }
        return 0
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "FormatCell", for: indexPath) as! FormatTableViewCell
        
        if indexPath.section < categoryOrder.count {
            let category = categoryOrder[indexPath.section]
            if let formats = categorizedFormats[category], indexPath.row < formats.count {
                let format = formats[indexPath.row]
                configureCell(cell, with: format)
                return cell
            }
        }
        
        // Fallback for invalid index
        cell.configure(quality: "Unknown", details: "Error", isSelected: false)
        return cell
    }
    
    private func configureCell(_ cell: FormatTableViewCell, with format: [String: Any]) {
        // Create a descriptive label for the format
        var formatLabel = format["quality"] as? String ?? "Unknown"
        var formatDetails = ""
        
        // Get format info
        if let ext = format["ext"] as? String {
            formatDetails += ext.uppercased()
        }
        
        if let tbr = format["tbr"] as? Double, tbr > 0 {
            if !formatDetails.isEmpty {
                formatDetails += " · "
            }
            formatDetails += "\(Int(tbr))kbps"
        }
        
        // Add codec info for technical users
        if let vcodec = format["vcodec"] as? String, vcodec != "none" {
            if !formatDetails.isEmpty {
                formatDetails += " · "
            }
            // Simplify codec name
            let simplifiedCodec = vcodec.components(separatedBy: ".").first ?? vcodec
            formatDetails += simplifiedCodec
        }
        
        // Check if this is the current format
        let isCurrentFormat = isCurrentFormat(format)
        
        print("Setting cell label to: \(formatLabel) (\(formatDetails))")
        cell.configure(quality: formatLabel, details: formatDetails, isSelected: isCurrentFormat)
    }
    
    private func isCurrentFormat(_ format: [String: Any]) -> Bool {
        if currentFormatIndex < extractedFormats.count {
            let currentFormat = extractedFormats[currentFormatIndex]
            // Compare URLs to identify the same format
            guard let formatUrl = format["url"] as? String,
                  let currentUrl = currentFormat["url"] as? String else {
                return false
            }
            return formatUrl == currentUrl
        }
        return false
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        print("Did select row at section \(indexPath.section), row \(indexPath.row)")
        
        // Immediately apply selection styling
        if let cell = tableView.cellForRow(at: indexPath) as? FormatTableViewCell {
            cell.setSelected(true, animated: true)
        }
        
        // Get the selected format
        if indexPath.section < categoryOrder.count {
            let category = categoryOrder[indexPath.section]
            if let formats = categorizedFormats[category], indexPath.row < formats.count {
                let selectedFormat = formats[indexPath.row]
                
                // Find the index in the original formats array
                if let index = extractedFormats.firstIndex(where: { format in
                    guard let formatUrl = format["url"] as? String,
                          let selectedUrl = selectedFormat["url"] as? String else {
                        return false
                    }
                    return formatUrl == selectedUrl
                }) {
                    currentFormatIndex = index
                }
                
                // Cast the selected format
                if let session = castSession {
                    guard let directURL = selectedFormat["url"] as? String else {
                        showStatus("Invalid format URL", autoHide: true)
                        return
                    }
                    
                    // Get quality information
                    let quality = selectedFormat["quality"] as? String ?? "Unknown"
                    let mediaType = selectedFormat["media_type"] as? String ?? ""
                    let displayQuality = "\(quality) (\(mediaType))"
                    
                    print("Casting selected format: \(displayQuality) with URL: \(directURL)")
                    
                    // Cast media
                    castSelectedFormat(selectedFormat, session: session)
                    
                    // Update UI
                    showStatus("Casting \(displayQuality)...", autoHide: true)
                    showNowPlayingBanner(title: videoTitle, quality: displayQuality)
                    
                    // Reload to update checkmarks
                    tableView.reloadData()
                    
                    // Hide bottom sheet with delay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                        self?.hideFormatBottomSheet()
                    }
                }
            }
        }
        
        // Deselect row with delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            tableView.deselectRow(at: indexPath, animated: true)
        }
    }
    
    // MARK: - Media Casting
    private func castMedia(urlString: String, session: GCKSession) {
        // Clean and normalize the URL
        var urlToUse = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // If URL doesn't start with http/https, add it
        if !urlToUse.lowercased().hasPrefix("http") {
            urlToUse = "https://" + urlToUse
            print("Added https protocol: \(urlToUse)")
        }
        
        guard let url = URL(string: urlToUse) else {
            print("Invalid URL format: \(urlToUse)")
            showStatus("Invalid URL format. Please check the URL.")
            return
        }
        
        // Check if cast session is actually connected
        if !(GCKCastContext.sharedInstance().sessionManager.hasConnectedSession()) {
            print("Session exists but not connected")
            showStatus("Cast device not connected properly. Please reconnect.")
            return
        }
        
        showStatus("Preparing to cast...")
        
        // Get the remote media client
        guard let remoteMediaClient = session.remoteMediaClient else {
            print("Unable to get remote media client")
            showStatus("Unable to connect to media client. Please try reconnecting.")
            return
        }
        
        // Determine content type based on URL
        let contentType = getContentType(for: urlToUse)
        print("Content type determined: \(contentType)")
        
        // Create media information
        let mediaInfoBuilder = GCKMediaInformationBuilder()
        mediaInfoBuilder.contentURL = url
        mediaInfoBuilder.streamType = GCKMediaStreamType.buffered
        mediaInfoBuilder.contentType = contentType
        
        // Add metadata
        let metadata = GCKMediaMetadata(metadataType: .movie)
        metadata.setString("Video Content", forKey: kGCKMetadataKeyTitle)
        mediaInfoBuilder.metadata = metadata
        
        let mediaInformation = mediaInfoBuilder.build()
        print("Media information built, attempting to load on device")
        
        // Create load options
        let mediaLoadOptions = GCKMediaLoadOptions()
        mediaLoadOptions.autoplay = true
        mediaLoadOptions.playPosition = 0
        
        print("Attempting to load media with options: autoplay=\(mediaLoadOptions.autoplay)")
        
        do {
            // Load the media on the remote device
            let request = remoteMediaClient.loadMedia(mediaInformation, with: mediaLoadOptions)
            
            if request != nil {
                print("Media load request sent: \(request.requestID)")
                showStatus("Casting to \(session.device.friendlyName)...")
                
                // Set a timer to check playback status
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
                    self?.checkPlaybackStatus(remoteMediaClient: remoteMediaClient, session: session)
                }
            } else {
                print("Failed to send request (nil return value)")
                showStatus("Failed to send request to Cast device")
            }
        } catch let error {
            print("Exception during loadMedia: \(error)")
            showStatus("Error: \(error.localizedDescription)")
        }
    }
    
    private func checkPlaybackStatus(remoteMediaClient: GCKRemoteMediaClient, session: GCKSession) {
        if let playerState = remoteMediaClient.mediaStatus?.playerState {
            print("Player state: \(playerState.rawValue)")
            
            switch playerState {
            case .playing, .buffering:
                self.showStatus("Playing on \(session.device.friendlyName)", autoHide: true)
            case .paused:
                self.showStatus("Paused on \(session.device.friendlyName)", autoHide: true)
            case .idle:
                if let idleReason = remoteMediaClient.mediaStatus?.idleReason {
                    print("Idle reason: \(idleReason.rawValue)")
                    
                    // Provide more specific error messages based on idle reason
                    let errorMessage: String
                    switch idleReason.rawValue {
                    case 4: // FORMAT_ERROR
                        errorMessage = "Unable to play content: Format not supported by device"
                    case 2: // ERROR
                        errorMessage = "Unable to play content: General playback error"
                    case 3: // CANCELLED
                        errorMessage = "Cast cancelled"
                    case 5: // NETWORK_ERROR
                        errorMessage = "Unable to play content: Network error"
                    default:
                        errorMessage = "Unable to play content. Error code: \(idleReason.rawValue)"
                    }
                    
                    self.showStatus(errorMessage, autoHide: false)
                } else {
                    self.showStatus("Media loaded but not playing", autoHide: true)
                }
            default:
                self.showStatus("Media status: \(playerState.rawValue)", autoHide: true)
            }
        } else {
            self.showStatus("Media sent to \(session.device.friendlyName)", autoHide: true)
        }
    }
    
    private func getContentType(for urlString: String) -> String {
        // Simple content type detection based on file extension or domain
        let lowercased = urlString.lowercased()
        
        if lowercased.contains(".mp4") {
            return "video/mp4"
        } else if lowercased.contains(".m3u8") {
            return "application/x-mpegURL"
        } else if lowercased.contains(".mp3") {
            return "audio/mpeg"
        } else if lowercased.contains(".webm") {
            return "video/webm"
        } else {
            return "video/mp4"  // Default to mp4
        }
    }
    
    private func castSelectedFormat(_ format: [String: Any], session: GCKSession) {
        guard let directURL = format["url"] as? String else {
            showStatus("Invalid format data", autoHide: false)
            return
        }
        
        // Get quality information
        let quality = format["quality"] as? String ?? "Unknown"
        let mediaType = format["media_type"] as? String ?? ""
        let displayQuality = "\(quality) (\(mediaType))"
        
        print("Casting selected format: \(displayQuality) with URL: \(directURL)")
        showStatus("Casting \(displayQuality)...", autoHide: true)
        
        // Cast the direct video URL with metadata
        castMediaWithMetadata(
            urlString: directURL,
            title: "\(videoTitle) (\(quality))",
            thumbnail: videoThumbnail,
            session: session
        )
        
        // For changing formats, automatically hide the bottom sheet
        if isBottomSheetVisible {
            // Delay a bit to provide visual feedback of selection
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                self?.hideFormatBottomSheet()
            }
        }
    }
    
    private func castMediaWithMetadata(urlString: String, title: String, thumbnail: String, session: GCKSession) {
        // Clean and normalize the URL
        var urlToUse = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // If URL doesn't start with http/https, add it
        if !urlToUse.lowercased().hasPrefix("http") {
            urlToUse = "https://" + urlToUse
            print("Added https protocol: \(urlToUse)")
        }
        
        guard let url = URL(string: urlToUse) else {
            print("Invalid URL format: \(urlToUse)")
            showStatus("Invalid URL format. Please check the URL.")
            return
        }
        
        // Check if cast session is actually connected
        if !(GCKCastContext.sharedInstance().sessionManager.hasConnectedSession()) {
            print("Session exists but not connected")
            showStatus("Cast device not connected properly. Please reconnect.")
            return
        }
        
        showStatus("Preparing to cast...")
        
        // Get the remote media client
        guard let remoteMediaClient = session.remoteMediaClient else {
            print("Unable to get remote media client")
            showStatus("Unable to connect to media client. Please try reconnecting.")
            return
        }
        
        // Determine content type based on URL
        let contentType = getContentType(for: urlToUse)
        print("Content type determined: \(contentType)")
        
        // Create media information
        let mediaInfoBuilder = GCKMediaInformationBuilder()
        mediaInfoBuilder.contentURL = url
        mediaInfoBuilder.streamType = GCKMediaStreamType.buffered
        mediaInfoBuilder.contentType = contentType
        
        // Add metadata
        let metadata = GCKMediaMetadata(metadataType: .movie)
        metadata.setString(title, forKey: kGCKMetadataKeyTitle)
        
        // Add thumbnail if available
        if !thumbnail.isEmpty, let thumbnailURL = URL(string: thumbnail) {
            let image = GCKImage(url: thumbnailURL, width: 480, height: 360)
            metadata.addImage(image)
        }
        
        mediaInfoBuilder.metadata = metadata
        
        let mediaInformation = mediaInfoBuilder.build()
        print("Media information built, attempting to load on device")
        
        // Create load options
        let mediaLoadOptions = GCKMediaLoadOptions()
        mediaLoadOptions.autoplay = true
        mediaLoadOptions.playPosition = 0
        
        print("Attempting to load media with options: autoplay=\(mediaLoadOptions.autoplay)")
        
        do {
            // Load the media on the remote device
            let request = remoteMediaClient.loadMedia(mediaInformation, with: mediaLoadOptions)
            
            if request != nil {
                print("Media load request sent: \(request.requestID)")
                showStatus("Casting to \(session.device.friendlyName)...")
                
                // Set a timer to check playback status
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
                    self?.checkPlaybackStatus(remoteMediaClient: remoteMediaClient, session: session)
                }
            } else {
                print("Failed to send request (nil return value)")
                showStatus("Failed to send request to Cast device")
            }
        } catch let error {
            print("Exception during loadMedia: \(error)")
            showStatus("Error: \(error.localizedDescription)")
        }
        
        // Add listener for media updates
        if let remoteMediaClient = session.remoteMediaClient {
            remoteMediaClient.add(self)
        }
    }
    
    // MARK: - Bottom Sheet Methods
    @objc private func showFormatBottomSheet() {
        // Ensure we have formats to display
        if extractedFormats.isEmpty {
            print("No formats available to display")
            return
        }

        // Make sure the table view is reloaded before showing
        formatTableView.reloadData()
        
        // Reset scroll position to top
        formatTableView.setContentOffset(.zero, animated: false)
        
        // Print current formats to debug
        print("Showing format sheet with \(extractedFormats.count) formats")
        for (i, format) in extractedFormats.enumerated() {
            if let quality = format["quality"] as? String {
                print("Format \(i): \(quality)")
            }
        }
        
        formatBottomSheetView.isHidden = false
        
        // Adjust bottom sheet height based on the content
        updateBottomSheetHeight()
        
        // Show the bottom sheet with animation
        UIView.animate(withDuration: 0.3, delay: 0, options: .curveEaseOut, animations: {
            self.bottomSheetBottomConstraint?.constant = 0
            self.view.layoutIfNeeded()
        }, completion: { _ in
            self.isBottomSheetVisible = true
        })
    }
    
    private func updateBottomSheetHeight() {
        // Calculate how many formats we have in total
        var totalRows = 0
        for category in categoryOrder {
            totalRows += categorizedFormats[category]?.count ?? 0
        }
        
        // Limit the number of visible rows to avoid the sheet being too tall
        let maxVisibleRows = 8
        let visibleRows = min(totalRows, maxVisibleRows)
        
        // Calculate the content height: header + rows + button + padding
        let headerHeight: CGFloat = 80 // Handle + title + padding
        let rowsHeight: CGFloat = CGFloat(visibleRows) * 60
        let buttonHeight: CGFloat = 50
        let paddingHeight: CGFloat = 60
        
        let contentHeight = headerHeight + rowsHeight + buttonHeight + paddingHeight
        
        // Limit to a percentage of the screen height
        let maxHeight = view.bounds.height * 0.8
        let newHeight = min(contentHeight, maxHeight)
        
        // Update bottom sheet height
        if let constraints = formatBottomSheetView.constraints.filter({ $0.firstAttribute == .height }).first {
            constraints.constant = newHeight
            bottomSheetFullHeight = newHeight
        }
    }
    
    @objc private func hideFormatBottomSheet() {
        // Hide the bottom sheet with animation
        UIView.animate(withDuration: 0.3, delay: 0, options: .curveEaseIn, animations: {
            self.bottomSheetBottomConstraint?.constant = self.bottomSheetFullHeight
            self.view.layoutIfNeeded()
        }, completion: { _ in
            self.isBottomSheetVisible = false
            self.formatBottomSheetView.isHidden = true
        })
    }
    
    @objc private func handlePanGesture(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: view)
        let velocity = gesture.velocity(in: view)
        
        switch gesture.state {
        case .changed:
            // Don't allow pulling up beyond the top position
            let newConstant = min(0, translation.y)
            bottomSheetBottomConstraint?.constant = newConstant
            
        case .ended:
            // If user is swiping down with enough velocity, dismiss the sheet
            if velocity.y > 1000 {
                hideFormatBottomSheet()
                return
            }
            
            // If the sheet is pulled down more than halfway, dismiss it
            if translation.y > bottomSheetPeekHeight / 2 {
                hideFormatBottomSheet()
            } else {
                // Otherwise, snap back to the open position
                UIView.animate(withDuration: 0.2) {
                    self.bottomSheetBottomConstraint?.constant = 0
                    self.view.layoutIfNeeded()
                }
            }
            
        default:
            break
        }
    }
    
    // MARK: - Now Playing Banner Methods
    private func showNowPlayingBanner(title: String, quality: String) {
        nowPlayingLabel.text = title
        nowPlayingQualityLabel.text = "Quality: \(quality)"
        
        // Show the now playing banner with animation
        nowPlayingBanner.alpha = 0
        nowPlayingBanner.isHidden = false
        
        UIView.animate(withDuration: 0.3) {
            self.nowPlayingBanner.alpha = 1
        }
        
        // Ensure the bottom sheet is shown after the now playing banner
        if extractedFormats.count > 1 {
            // Show the "Change" button only if there are multiple formats
            changeQualityButton.isHidden = false
        } else {
            changeQualityButton.isHidden = true
        }
        
        // Add a hint to tap on the banner to show controls
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            self.showStatus("Tap on the banner to show playback controls", autoHide: true)
        }
    }
    
    private func hideNowPlayingBanner() {
        UIView.animate(withDuration: 0.3) {
            self.nowPlayingBanner.alpha = 0
        } completion: { _ in
            self.nowPlayingBanner.isHidden = true
        }
    }
    
    // MARK: - Playback Control Methods
    @objc private func showPlaybackControls() {
        // Show playback controls
        playbackControlsView.alpha = 0
        playbackControlsView.isHidden = false
        
        UIView.animate(withDuration: 0.3) {
            self.playbackControlsView.alpha = 1
        }
        
        // Start timer to update progress
        startPlaybackTimer()
        
        // Initial update of playback info
        updatePlaybackInfo()
    }
    
    @objc private func hidePlaybackControls() {
        UIView.animate(withDuration: 0.3) {
            self.playbackControlsView.alpha = 0
        } completion: { _ in
            self.playbackControlsView.isHidden = true
        }
        
        // Stop timer when hiding controls
        stopPlaybackTimer()
    }
    
    @objc private func togglePlayPause() {
        guard let remoteMediaClient = castSession?.remoteMediaClient else { return }
        
        if isVideoPlaying {
            // Pause the video
            remoteMediaClient.pause()
            playPauseButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
        } else {
            // Play the video
            remoteMediaClient.play()
            playPauseButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
        }
    }
    
    @objc private func progressBarValueChanged(_ slider: UISlider) {
        // Update the current time label while dragging
        let newTime = TimeInterval(slider.value) * videoTotalTime
        currentTimeLabel.text = formatTimeInterval(newTime)
    }
    
    @objc private func progressBarTouchEnded(_ slider: UISlider) {
        guard let remoteMediaClient = castSession?.remoteMediaClient else { return }
        
        // Calculate the time to seek to
        let newTime = TimeInterval(slider.value) * videoTotalTime
        
        // Create media seek options
        let options = GCKMediaSeekOptions()
        options.interval = newTime
        options.resumeState = .play
        
        // Seek to the new position
        remoteMediaClient.seek(with: options)
    }
    
    @objc private func volumeChanged(_ slider: UISlider) {
        guard let remoteMediaClient = castSession?.remoteMediaClient else { return }
        
        // Set the new volume
        let deviceVolume = slider.value
        remoteMediaClient.setStreamVolume(deviceVolume)
        
        // Update volume icon based on level
        updateVolumeIcon(level: deviceVolume)
    }
    
    private func updateVolumeIcon(level: Float) {
        if level == 0 {
            volumeIcon.image = UIImage(systemName: "speaker.slash.fill")
        } else if level < 0.33 {
            volumeIcon.image = UIImage(systemName: "speaker.wave.1.fill")
        } else if level < 0.66 {
            volumeIcon.image = UIImage(systemName: "speaker.wave.2.fill")
        } else {
            volumeIcon.image = UIImage(systemName: "speaker.wave.3.fill")
        }
    }
    
    private func startPlaybackTimer() {
        // Stop any existing timer
        stopPlaybackTimer()
        
        // Create a new timer that fires every 1 second
        playbackTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updatePlaybackInfo()
        }
    }
    
    private func stopPlaybackTimer() {
        playbackTimer?.invalidate()
        playbackTimer = nil
    }
    
    private func updatePlaybackInfo() {
        guard let remoteMediaClient = castSession?.remoteMediaClient,
              let mediaStatus = remoteMediaClient.mediaStatus else {
            return
        }
        
        // Get current playback state
        let playerState = mediaStatus.playerState
        isVideoPlaying = (playerState == .playing || playerState == .buffering)
        
        // Update play/pause button
        if isVideoPlaying {
            playPauseButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
        } else {
            playPauseButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
        }
        
        // Update progress information
        videoTotalTime = mediaStatus.mediaInformation?.streamDuration ?? 0
        videoCurrentTime = mediaStatus.streamPosition
        
        // Update labels
        currentTimeLabel.text = formatTimeInterval(videoCurrentTime)
        totalTimeLabel.text = formatTimeInterval(videoTotalTime)
        
        // Update progress slider
        if videoTotalTime > 0 {
            let progress = Float(videoCurrentTime / videoTotalTime)
            // Only update if user is not currently interacting with the slider
            if !progressBar.isTracking {
                progressBar.value = progress
            }
        }
        
        // Update volume
        let currentVolume = remoteMediaClient.mediaStatus?.volume ?? 1.0
        if !volumeSlider.isTracking && videoCurrentVolume != Float(currentVolume) {
            videoCurrentVolume = Float(currentVolume)
            volumeSlider.value = videoCurrentVolume
            updateVolumeIcon(level: videoCurrentVolume)
        }
    }
    
    private func formatTimeInterval(_ interval: TimeInterval) -> String {
        if interval.isNaN || interval.isInfinite {
            return "0:00"
        }
        
        let totalSeconds = Int(interval)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d", minutes, seconds)
        }
    }
    
    // MARK: - Media Client Listener
    func remoteMediaClientDidUpdateMediaStatus(_ client: GCKRemoteMediaClient) {
        // Update the playback controls if they're visible
        if !playbackControlsView.isHidden {
            updatePlaybackInfo()
        }
    }
    
    // MARK: - New Methods
    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return 40  // Total header height including padding
    }
    
    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        // Create a container view for the header
        let headerView = UIView()
        headerView.backgroundColor = tableView.backgroundColor
        
        // Add a label for the section title
        let label = UILabel()
        label.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        label.textColor = .secondaryLabel
        
        // Get section title
        if section < categoryOrder.count {
            label.text = categoryOrder[section]
        }
        
        // Configure the label
        label.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(label)
        
        // Add constraints - include top padding of 10 points
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -16),
            label.bottomAnchor.constraint(equalTo: headerView.bottomAnchor, constant: -8),
            // This creates the padding at the top
            label.topAnchor.constraint(equalTo: headerView.topAnchor, constant: 10)
        ])
        
        return headerView
    }
}

// MARK: - Custom FormatTableViewCell
class FormatTableViewCell: UITableViewCell {
    
    private let qualityLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let detailsLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.systemFont(ofSize: 14)
        label.textColor = .secondaryLabel
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let checkmarkImage: UIImageView = {
        let imageView = UIImageView()
        imageView.image = UIImage(systemName: "checkmark.circle.fill")
        imageView.tintColor = .systemBlue
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.isHidden = true
        return imageView
    }()
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
        
        // Make cell more responsive to taps
        self.isUserInteractionEnabled = true
        self.contentView.isUserInteractionEnabled = true
        
        // Make sure selection style works
        self.selectionStyle = .default
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        
        // Reset interaction state when cell is reused
        self.isUserInteractionEnabled = true
        self.contentView.isUserInteractionEnabled = true
    }
    
    private func setupUI() {
        contentView.addSubview(qualityLabel)
        contentView.addSubview(detailsLabel)
        contentView.addSubview(checkmarkImage)
        
        NSLayoutConstraint.activate([
            qualityLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            qualityLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            qualityLabel.trailingAnchor.constraint(equalTo: checkmarkImage.leadingAnchor, constant: -10),
            
            detailsLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            detailsLabel.topAnchor.constraint(equalTo: qualityLabel.bottomAnchor, constant: 4),
            detailsLabel.trailingAnchor.constraint(equalTo: checkmarkImage.leadingAnchor, constant: -10),
            detailsLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10),
            
            checkmarkImage.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            checkmarkImage.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            checkmarkImage.widthAnchor.constraint(equalToConstant: 24),
            checkmarkImage.heightAnchor.constraint(equalToConstant: 24)
        ])
    }
    
    func configure(quality: String, details: String, isSelected: Bool) {
        print("Configuring cell with quality: \(quality), details: \(details), selected: \(isSelected)")
        qualityLabel.text = quality
        detailsLabel.text = details
        checkmarkImage.isHidden = !isSelected
        
        // Highlight the selected cell
        if isSelected {
            backgroundColor = UIColor.systemBlue.withAlphaComponent(0.1)
        } else {
            backgroundColor = .systemBackground
        }
    }
    
    // Override to improve touch handling
    override func setHighlighted(_ highlighted: Bool, animated: Bool) {
        super.setHighlighted(highlighted, animated: animated)
        
        // Add visual feedback when cell is touched
        if highlighted {
            backgroundColor = UIColor.systemGray5
        } else {
            backgroundColor = isSelected ? UIColor.systemBlue.withAlphaComponent(0.1) : .systemBackground
        }
    }
    
    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)
        
        // Ensure the checkmark shows when selected
        if selected {
            backgroundColor = UIColor.systemBlue.withAlphaComponent(0.1)
        }
    }
}

// MARK: - GCKSessionManagerListener
extension LinkInputViewController: GCKSessionManagerListener {
    func sessionManager(_ sessionManager: GCKSessionManager, didStart session: GCKSession) {
        showStatus("Connected to \(session.device.friendlyName)")
        updateCastButton()
    }
    
    func sessionManager(_ sessionManager: GCKSessionManager, didResumeSession session: GCKSession) {
        showStatus("Reconnected to \(session.device.friendlyName)")
        updateCastButton()
    }
    
    func sessionManager(_ sessionManager: GCKSessionManager, didEnd session: GCKSession, withError error: Error?) {
        if let error = error {
            showStatus("Disconnected with error: \(error.localizedDescription)")
        } else {
            showStatus("Disconnected from device")
        }
        updateCastButton()
    }
    
    func sessionManager(_ sessionManager: GCKSessionManager, didFailToStart session: GCKSession, withError error: Error) {
        showStatus("Failed to connect: \(error.localizedDescription)")
        updateCastButton()
    }
} 