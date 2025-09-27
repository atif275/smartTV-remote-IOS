import UIKit
import GoogleCast

class CastingConnectionModelViewController: UIViewController, UITableViewDelegate, UITableViewDataSource, GCKRemoteMediaClientListener, GCKLoggerDelegate, GCKRequestDelegate {
    
    // MARK: - Properties
    var castSession: GCKSession? {
        return connectedSessions.first ?? GCKCastContext.sharedInstance().sessionManager.currentSession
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
    
    // Custom device selection UI
    private var deviceSelectionView: UIView = {
        let view = UIView()
        view.backgroundColor = .systemBackground
        view.layer.cornerRadius = 16
        view.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]  // Round top corners only
        view.layer.shadowColor = UIColor.black.cgColor
        view.layer.shadowOpacity = 0.3
        view.layer.shadowRadius = 10
        view.layer.shadowOffset = CGSize(width: 0, height: -5)
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private var deviceSelectionHeader: UIView = {
        let view = UIView()
        view.backgroundColor = .systemBackground
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private var deviceSelectionDragHandle: UIView = {
        let view = UIView()
        view.backgroundColor = .systemGray4
        view.layer.cornerRadius = 2.5
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private var deviceTableView: UITableView = {
        let tableView = UITableView(frame: .zero, style: .plain)
        tableView.backgroundColor = .systemBackground
        tableView.separatorStyle = .singleLine
        tableView.rowHeight = 70  // Taller rows for better touch targets
        tableView.layer.cornerRadius = 0
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.contentInset = UIEdgeInsets(top: 0, left: 0, bottom: 16, right: 0)
        tableView.showsVerticalScrollIndicator = true
        return tableView
    }()
    
    private var deviceSelectionTitle: UILabel = {
        let label = UILabel()
        label.text = "Cast to"
        label.font = UIFont.systemFont(ofSize: 22, weight: .bold)
        label.textAlignment = .left
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private var closeDeviceSelectionButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "xmark"), for: .normal)
        button.tintColor = .systemGray
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(hideDeviceSelection), for: .touchUpInside)
        return button
    }()
    
    private var connectDeviceButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Connect", for: .normal)
        button.backgroundColor = .systemBlue
        button.setTitleColor(.white, for: .normal)
        button.layer.cornerRadius = 8
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(connectToSelectedDevice), for: .touchUpInside)
        button.isEnabled = false
        return button
    }()
    
    private var castDevices: [GCKDevice] = []
    private var selectedDeviceIndices: Set<Int> = []  // Using Set to avoid duplicates
    // We'll keep this for backward compatibility but won't use it for multi-select
    private var selectedDeviceIndex: Int? = nil
    
    // Add the required properties and update setupUI method
    private var deviceSelectionBottomConstraint: NSLayoutConstraint?
    
    private var dimBackgroundView: UIView = {
        let view = UIView()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        view.alpha = 0
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    // Add a refresh button property
    private var refreshDevicesButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "arrow.clockwise"), for: .normal)
        button.tintColor = .systemBlue
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(refreshDeviceList), for: .touchUpInside)
        return button
    }()
    
    // Add a property to store multiple sessions
    private var connectedSessions: [GCKSession] = []
    private var connectedDeviceIDs: Set<String> = []
    private var currentConnectionIndex: Int = 0
    private var isConnecting: Bool = false
    
    // Add properties to track devices we want to connect to
    private var devicesToConnect: [GCKDevice] = []
    private var connectionInProgress = false
    
    // Add properties to separately track our device connections
    private var selectedDevicesToConnect = [Int]()
    private var connectedDeviceDetails = [String: String]() // deviceID: friendlyName
    
    // Add property for shared queue view controller
    private var sharedQueueViewController: SharedQueueViewController = {
        return SharedQueueViewController.shared
    }()
    
    // Add property to track current casting status
    private var isCurrentlyCasting: Bool = false
    private var currentCastingURL: String?
    
    // Add property to track if we're connected to a device
    private var isConnectedToCastDevice: Bool = false
    
    // MARK: - UI Components
    private lazy var titleLabel: UILabel = {
        let label = UILabel()
        label.text = "Shared Queue Casting"
        label.font = UIFont.systemFont(ofSize: 22, weight: .bold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var castButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "airplayvideo"), for: .normal)
        button.tintColor = .systemBlue
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(showDeviceSelection), for: .touchUpInside)
        return button
    }()
    
    // Add playback control buttons
    private lazy var playbackControlsStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()
    
    private lazy var stopCastingButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "stop.fill"), for: .normal)
        button.tintColor = .systemRed
        button.backgroundColor = .systemGray6
        button.layer.cornerRadius = 25
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(stopCastingButtonTapped), for: .touchUpInside)
        return button
    }()
    
    private lazy var playPauseControlButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "play.fill"), for: .normal)
        button.tintColor = .systemBlue
        button.backgroundColor = .systemGray6
        button.layer.cornerRadius = 25
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(playPauseButtonTapped), for: .touchUpInside)
        return button
    }()
    
    private lazy var nextControlButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "forward.fill"), for: .normal)
        button.tintColor = .systemBlue
        button.backgroundColor = .systemGray6
        button.layer.cornerRadius = 25
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(nextButtonTapped), for: .touchUpInside)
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
        button.setTitle("Cast to Group", for: .normal)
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
    
    // Add new properties for test cast button and popup view
    private lazy var testCastButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "airplayvideo.circle.fill"), for: .normal)
        button.tintColor = .systemBlue
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(showCastPopup), for: .touchUpInside)
        return button
    }()
    
    private lazy var castPopupView: UIView = {
        let view = UIView()
        view.backgroundColor = .systemBackground
        view.layer.cornerRadius = 16
        view.layer.shadowColor = UIColor.black.cgColor
        view.layer.shadowOpacity = 0.3
        view.layer.shadowRadius = 10
        view.layer.shadowOffset = CGSize(width: 0, height: -5)
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private lazy var closePopupButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        button.tintColor = .systemGray
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(hideCastPopup), for: .touchUpInside)
        return button
    }()
    
    // Add a dimming view for the popup
    private lazy var popupDimmingView: UIView = {
        let view = UIView()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        view.alpha = 0
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    // MARK: - Lifecycle Methods
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Check for required capabilities
        checkCastingRequirements()
        
        // Register as session manager listener
        let sessionManager = GCKCastContext.sharedInstance().sessionManager
        sessionManager.add(self)
        
        setupUI()
        setupCastContext()
        setupSharedQueueViewController()
        setupCustomCastUI()
        setupCastListener()
        setupPanGesture()
        
        // Initialize casting
        updateCastButton()
        
        // Register for keyboard notifications
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillShow), name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide), name: UIResponder.keyboardWillHideNotification, object: nil)
        
        // Special fix for Google Cast multiple connections
        patchCastMultiConnectionSupport()
        
        setupPopupGestures()
        
        // Add background/foreground observers
        setupBackgroundHandling()
    }
    
    private func setupBackgroundHandling() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
    }
    
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    private var isBackgroundTaskRunning = false
    private var backgroundUpdateTimer: Timer?
    private var lastKnownSession: GCKSession?
    private var sessionRetryCount = 0
    private let maxSessionRetries = 3
    
    @objc private func handleAppDidEnterBackground() {
        // Store the current session
        lastKnownSession = castSession
        
        // Start a background task to keep the app running
        if !isBackgroundTaskRunning {
            backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in
                self?.endBackgroundTask()
            }
            isBackgroundTaskRunning = true
        }
        
        // Keep the session active
        if let session = castSession {
            // Ensure we're still connected
            if session.connectionState != .connected {
                print("Session not connected in background, attempting to reconnect...")
                // Try to maintain the session
                maintainSession(session)
            }
            
            // Keep the media client listener active
            if let remoteMediaClient = session.remoteMediaClient {
                remoteMediaClient.add(self)
            }
        }
        
        // Keep discovery active but in passive mode
        let discoveryManager = GCKCastContext.sharedInstance().discoveryManager
        discoveryManager.passiveScan = true
        discoveryManager.startDiscovery()
        
        // Start a background timer to check connection status
        startBackgroundUpdateTimer()
    }
    
    private func maintainSession(_ session: GCKSession) {
        // Reset retry count if we have a new session
        if lastKnownSession?.device.deviceID != session.device.deviceID {
            sessionRetryCount = 0
        }
        
        // Check if we've exceeded retry attempts
        if sessionRetryCount >= maxSessionRetries {
            print("Max session retry attempts reached")
            return
        }
        
        sessionRetryCount += 1
        
        // Try to maintain the session by requesting status
        if let remoteMediaClient = session.remoteMediaClient {
            // Request status to keep the connection alive
            remoteMediaClient.requestStatus()
            
            // If we're currently casting, request status again after a short delay
            if isCurrentlyCasting {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    remoteMediaClient.requestStatus()
                }
            }
        }
    }
    
    @objc private func handleAppWillEnterForeground() {
        print("App will enter foreground")
        
        // End background task if it's still running
        endBackgroundTask()
        
        // Stop background timer
        stopBackgroundUpdateTimer()
        
        // Reset session retry count
        sessionRetryCount = 0
        
        // Switch back to active scanning
        let discoveryManager = GCKCastContext.sharedInstance().discoveryManager
        discoveryManager.passiveScan = false
        discoveryManager.startDiscovery()
        
        // Ensure we're still connected and listening
        if let session = castSession {
            print("Found existing session in foreground")
            // Check connection state
            if session.connectionState != .connected {
                print("Session not connected in foreground, attempting to reconnect...")
                maintainSession(session)
            } else {
                print("Session is connected in foreground")
            }
            
            if let remoteMediaClient = session.remoteMediaClient {
                print("Remote media client available")
                remoteMediaClient.add(self)
                
                // Update UI state
                updatePlaybackInfo()
                
                // Show now playing banner if we're currently casting
                if isCurrentlyCasting, let currentURL = currentCastingURL {
                    showNowPlayingBanner(title: videoTitle, quality: "Resumed")
                }
                
                // Update button states based on current media status
                if let mediaStatus = remoteMediaClient.mediaStatus {
                    print("Media status available - player state: \(mediaStatus.playerState.rawValue)")
                    isVideoPlaying = (mediaStatus.playerState == .playing)
                    updatePlaybackControlsState()
                    
                    // Update play/pause button icon
                    if mediaStatus.playerState == .playing {
                        playPauseControlButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
                    } else {
                        playPauseControlButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
                    }
                }
            }
        } else {
            print("No active session found in foreground")
        }
        
        // Update cast button and playback controls state
        updateCastButton()
        updatePlaybackControlsState()
    }
    
    private func startBackgroundUpdateTimer() {
        // Stop any existing timer
        stopBackgroundUpdateTimer()
        
        // Create a new timer that fires every 30 seconds
        backgroundUpdateTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
            self?.checkBackgroundConnection()
        }
    }
    
    private func stopBackgroundUpdateTimer() {
        backgroundUpdateTimer?.invalidate()
        backgroundUpdateTimer = nil
    }
    
    private func checkBackgroundConnection() {
        guard let session = castSession else { return }
        
        // Check if we need to reconnect
        if session.connectionState != .connected {
            print("Background connection check: Session not connected, attempting to reconnect...")
            maintainSession(session)
        }
        
        // Check if we need to refresh the media client
        if let remoteMediaClient = session.remoteMediaClient {
            // Request a status update to keep the connection alive
            remoteMediaClient.requestStatus()
            
            // If we're currently casting, request status again after a short delay
            if isCurrentlyCasting {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    remoteMediaClient.requestStatus()
                }
            }
        }
    }
    
    private func endBackgroundTask() {
        if isBackgroundTaskRunning {
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
            isBackgroundTaskRunning = false
        }
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        // Check if we have an active session
        if let session = GCKCastContext.sharedInstance().sessionManager.currentSession,
           session.connectionState == .connected {
            isConnectedToCastDevice = true
            restoreSharedQueueView()
            sharedQueueViewController.handleConnectedDevice(session.device.friendlyName ?? "Cast device")
        } else {
            isConnectedToCastDevice = false
            sharedQueueViewController.view.isHidden = true
        }
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        // If we're connected to a device, ensure the shared queue view is visible
        if isConnectedToCastDevice {
            restoreSharedQueueView()
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Don't remove the shared queue view controller, just hide it
        sharedQueueViewController.view.isHidden = true
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
        stopPlaybackTimer()
        stopBackgroundUpdateTimer()
        endBackgroundTask()
        
        // Clean up media client listener
        if let session = castSession,
           let remoteMediaClient = session.remoteMediaClient {
            remoteMediaClient.remove(self)
        }
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        title = "Shared Queue Casting"
        view.backgroundColor = .systemBackground
        
        // First add the dimming view to the main view
        view.addSubview(popupDimmingView)
        
        // Then add the popup view to the dimming view
        popupDimmingView.addSubview(castPopupView)
        
        // Add other subviews to the main view
        view.addSubview(titleLabel)
        view.addSubview(castButton)
        view.addSubview(playbackControlsStack)
        view.addSubview(testCastButton)
        view.addSubview(statusView)
        view.addSubview(formatBottomSheetView)
        view.addSubview(nowPlayingBanner)
        view.addSubview(playbackControlsView)
        
        // Add buttons to the stack view
        playbackControlsStack.addArrangedSubview(stopCastingButton)
        playbackControlsStack.addArrangedSubview(playPauseControlButton)
        playbackControlsStack.addArrangedSubview(nextControlButton)
        
        // Add the debug red rectangle before constraints
        view.addSubview(debugRedRectangle)
        
        // Setup shared queue view controller
        setupSharedQueueViewController()
        
        // Add popup subviews
        castPopupView.addSubview(closePopupButton)
        castPopupView.addSubview(urlTextField)
        castPopupView.addSubview(castActionButton)
        
        // Add the dimming background and device selection view
        view.addSubview(dimBackgroundView)
        view.addSubview(deviceSelectionView)
        
        statusView.addSubview(statusLabel)
        
        // Add subviews for the device selection
        deviceSelectionView.addSubview(deviceSelectionHeader)
        deviceSelectionHeader.addSubview(deviceSelectionDragHandle)
        deviceSelectionHeader.addSubview(deviceSelectionTitle)
        deviceSelectionHeader.addSubview(refreshDevicesButton)
        deviceSelectionHeader.addSubview(closeDeviceSelectionButton)
        deviceSelectionView.addSubview(deviceTableView)
        deviceSelectionView.addSubview(connectDeviceButton)
        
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
            titleLabel.trailingAnchor.constraint(equalTo: testCastButton.leadingAnchor, constant: -10),
            
            testCastButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            testCastButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            testCastButton.widthAnchor.constraint(equalToConstant: 40),
            testCastButton.heightAnchor.constraint(equalToConstant: 40),
            
            castButton.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 20),
            castButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            castButton.widthAnchor.constraint(equalToConstant: 50),
            castButton.heightAnchor.constraint(equalToConstant: 50),
            
            // Add constraints for playback controls stack
            playbackControlsStack.topAnchor.constraint(equalTo: castButton.bottomAnchor, constant: 20),
            playbackControlsStack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            playbackControlsStack.widthAnchor.constraint(equalToConstant: 210), // Increased width for three buttons
            playbackControlsStack.heightAnchor.constraint(equalToConstant: 50),
            
            // Add constraints for individual buttons
            stopCastingButton.widthAnchor.constraint(equalToConstant: 50),
            stopCastingButton.heightAnchor.constraint(equalToConstant: 50),
            
            playPauseControlButton.widthAnchor.constraint(equalToConstant: 50),
            playPauseControlButton.heightAnchor.constraint(equalToConstant: 50),
            
            nextControlButton.widthAnchor.constraint(equalToConstant: 50),
            nextControlButton.heightAnchor.constraint(equalToConstant: 50),
            
            // Debug red rectangle constraints - modified to use 10-point spacing
            debugRedRectangle.topAnchor.constraint(equalTo: playbackControlsStack.bottomAnchor, constant: 10),
            debugRedRectangle.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 10),
            debugRedRectangle.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),
            debugRedRectangle.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10),
            
            // Popup view constraints
            castPopupView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            castPopupView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            castPopupView.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.9),
            
            // Close button constraints
            closePopupButton.topAnchor.constraint(equalTo: castPopupView.topAnchor, constant: 10),
            closePopupButton.trailingAnchor.constraint(equalTo: castPopupView.trailingAnchor, constant: -10),
            closePopupButton.widthAnchor.constraint(equalToConstant: 30),
            closePopupButton.heightAnchor.constraint(equalToConstant: 30),
            
            // URL text field constraints in popup
            urlTextField.topAnchor.constraint(equalTo: closePopupButton.bottomAnchor, constant: 20),
            urlTextField.leadingAnchor.constraint(equalTo: castPopupView.leadingAnchor, constant: 20),
            urlTextField.trailingAnchor.constraint(equalTo: castPopupView.trailingAnchor, constant: -20),
            urlTextField.heightAnchor.constraint(equalToConstant: 44),
            
            // Cast button constraints in popup
            castActionButton.topAnchor.constraint(equalTo: urlTextField.bottomAnchor, constant: 20),
            castActionButton.leadingAnchor.constraint(equalTo: castPopupView.leadingAnchor, constant: 20),
            castActionButton.trailingAnchor.constraint(equalTo: castPopupView.trailingAnchor, constant: -20),
            castActionButton.heightAnchor.constraint(equalToConstant: 50),
            castActionButton.bottomAnchor.constraint(equalTo: castPopupView.bottomAnchor, constant: -20),
            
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
            
            // Dimming background view
            dimBackgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            dimBackgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimBackgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimBackgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            // Device selection view constraints
            deviceSelectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            deviceSelectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            deviceSelectionView.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.75), // 3/4 screen height
            // Bottom constraint will be set dynamically for animation
            
            // Header and drag handle
            deviceSelectionHeader.topAnchor.constraint(equalTo: deviceSelectionView.topAnchor),
            deviceSelectionHeader.leadingAnchor.constraint(equalTo: deviceSelectionView.leadingAnchor),
            deviceSelectionHeader.trailingAnchor.constraint(equalTo: deviceSelectionView.trailingAnchor),
            deviceSelectionHeader.heightAnchor.constraint(equalToConstant: 70),
            
            deviceSelectionDragHandle.centerXAnchor.constraint(equalTo: deviceSelectionHeader.centerXAnchor),
            deviceSelectionDragHandle.topAnchor.constraint(equalTo: deviceSelectionHeader.topAnchor, constant: 10),
            deviceSelectionDragHandle.widthAnchor.constraint(equalToConstant: 40),
            deviceSelectionDragHandle.heightAnchor.constraint(equalToConstant: 5),
            
            deviceSelectionTitle.leadingAnchor.constraint(equalTo: deviceSelectionHeader.leadingAnchor, constant: 20),
            deviceSelectionTitle.bottomAnchor.constraint(equalTo: deviceSelectionHeader.bottomAnchor, constant: -16),
            deviceSelectionTitle.trailingAnchor.constraint(equalTo: refreshDevicesButton.leadingAnchor, constant: -10),
            
            refreshDevicesButton.centerYAnchor.constraint(equalTo: deviceSelectionTitle.centerYAnchor),
            refreshDevicesButton.trailingAnchor.constraint(equalTo: closeDeviceSelectionButton.leadingAnchor, constant: -16),
            refreshDevicesButton.widthAnchor.constraint(equalToConstant: 32),
            refreshDevicesButton.heightAnchor.constraint(equalToConstant: 32),
            
            closeDeviceSelectionButton.trailingAnchor.constraint(equalTo: deviceSelectionHeader.trailingAnchor, constant: -20),
            closeDeviceSelectionButton.centerYAnchor.constraint(equalTo: deviceSelectionTitle.centerYAnchor),
            closeDeviceSelectionButton.widthAnchor.constraint(equalToConstant: 30),
            closeDeviceSelectionButton.heightAnchor.constraint(equalToConstant: 30),
            
            // Device table view
            deviceTableView.topAnchor.constraint(equalTo: deviceSelectionHeader.bottomAnchor),
            deviceTableView.leadingAnchor.constraint(equalTo: deviceSelectionView.leadingAnchor),
            deviceTableView.trailingAnchor.constraint(equalTo: deviceSelectionView.trailingAnchor),
            deviceTableView.bottomAnchor.constraint(equalTo: connectDeviceButton.topAnchor, constant: -16),
            
            // Connect button
            connectDeviceButton.leadingAnchor.constraint(equalTo: deviceSelectionView.leadingAnchor, constant: 20),
            connectDeviceButton.trailingAnchor.constraint(equalTo: deviceSelectionView.trailingAnchor, constant: -20),
            connectDeviceButton.bottomAnchor.constraint(equalTo: deviceSelectionView.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            connectDeviceButton.heightAnchor.constraint(equalToConstant: 50),
            
            // Add dimming view constraints
            popupDimmingView.topAnchor.constraint(equalTo: view.topAnchor),
            popupDimmingView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            popupDimmingView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            popupDimmingView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        
        // Prepare the device selection view position (off-screen)
        deviceSelectionBottomConstraint = deviceSelectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: view.bounds.height)
        deviceSelectionBottomConstraint?.isActive = true
        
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
        
        // Add tap gesture to dismiss the device selection view when tapping the background
        let dismissDeviceSelectionTapGesture = UITapGestureRecognizer(target: self, action: #selector(hideDeviceSelection))
        dimBackgroundView.addGestureRecognizer(dismissDeviceSelectionTapGesture)
        
        // Add pan gesture to dismiss the device selection view
        let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handleDeviceSelectionPan(_:)))
        deviceSelectionView.addGestureRecognizer(panGesture)
    }
    
    private func setupSharedQueueViewController() {
        // No need to create a new instance since we're using the singleton
        sharedQueueViewController = SharedQueueViewController.shared
        
        // Set the casting controller reference
        sharedQueueViewController.setCastingController(self)
        
        // Add as child view controller
        addChild(sharedQueueViewController)
        debugRedRectangle.addSubview(sharedQueueViewController.view)
        sharedQueueViewController.didMove(toParent: self)
        
        // Set constraints to fill the red rectangle
        sharedQueueViewController.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            sharedQueueViewController.view.topAnchor.constraint(equalTo: debugRedRectangle.topAnchor),
            sharedQueueViewController.view.leadingAnchor.constraint(equalTo: debugRedRectangle.leadingAnchor),
            sharedQueueViewController.view.trailingAnchor.constraint(equalTo: debugRedRectangle.trailingAnchor),
            sharedQueueViewController.view.bottomAnchor.constraint(equalTo: debugRedRectangle.bottomAnchor)
        ])
        
        // Initially hide the view
        sharedQueueViewController.view.isHidden = true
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
        
        // Configure Cast options - Make sure discovery autostart is enabled
        options.disableDiscoveryAutostart = false
        options.physicalVolumeButtonsWillControlDeviceVolume = true
        
        // Log the discovery settings
        print("Setting up Cast context with applicationID: \(kGCKDefaultMediaReceiverApplicationID)")
        print("Discovery autostart disabled: \(options.disableDiscoveryAutostart)")
        
        // Initialize the Google Cast context
        GCKCastContext.setSharedInstanceWith(options)
        GCKCastContext.sharedInstance().useDefaultExpandedMediaControls = false
        
        // Enable verbose logging
        GCKLogger.sharedInstance().delegate = self
        GCKLogger.sharedInstance().minimumLevel = .debug
        
        // Force device discovery to start now
        let discoveryManager = GCKCastContext.sharedInstance().discoveryManager
        discoveryManager.passiveScan = false // Use active scan to find devices
        discoveryManager.startDiscovery()
        print("Discovery state after explicit start: \(discoveryManager.discoveryState.rawValue)")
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
        
        // Add discovery manager listener
        GCKCastContext.sharedInstance().discoveryManager.add(self)
        
        // Update UI initially
        updateCastButton()
    }
    
    // Setup custom cast discovery UI
    private func setupCustomCastUI() {
        // Set table view delegates
        deviceTableView.delegate = self
        deviceTableView.dataSource = self
        
        // Ensure table view is properly configured
        deviceTableView.register(DeviceTableViewCell.self, forCellReuseIdentifier: "DeviceCell")
        
        // Debug - verify registration
        print("DEBUG: Registered DeviceTableViewCell class")
        
        // Set up tableView appearance
        deviceTableView.rowHeight = 60
        deviceTableView.estimatedRowHeight = 60
        deviceTableView.separatorStyle = .singleLine
        deviceTableView.allowsSelection = true
        deviceTableView.backgroundColor = .systemBackground
        
        // Add border for debugging
        deviceTableView.layer.borderWidth = 1
        deviceTableView.layer.borderColor = UIColor.red.cgColor
        
        // Force layout to ensure tableView is ready to display content
        deviceTableView.layoutIfNeeded()
        
        // Override the cast button action to show our custom UI
        castButton.addTarget(self, action: #selector(showDeviceSelection), for: .touchUpInside)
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
        if let session = GCKCastContext.sharedInstance().sessionManager.currentSession {
            showStatus("Connected to \(session.device.friendlyName ?? "Cast device")")
            updateCastButton()
            sharedQueueViewController.handleConnectedDevice(session.device.friendlyName ?? "Cast device")
        }
    }
    
    @objc private func sessionDidEnd(_ notification: Notification) {
        showStatus("Disconnected from Cast device")
        updateCastButton()
        sharedQueueViewController.view.isHidden = true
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
            castActionButton.setTitle("Cast to \(deviceName)", for: .normal)
            castActionButton.backgroundColor = .systemBlue
            castActionButton.isEnabled = true
            
            // Ensure we're connected to a valid device
            if let session = castSession {
                print("Device connected: \(session.device.friendlyName)")
            }
        } else {
            castActionButton.setTitle("Connect to a device first", for: .normal)
            castActionButton.backgroundColor = .systemGray
            castActionButton.isEnabled = false
        }
        
        // Update playback controls state
        updatePlaybackControlsState()
    }
    
    private func updatePlaybackControlsState() {
        let isConnected = isConnectedToDevice()
        print("Updating playback controls - isConnected: \(isConnected)")
        
        // Update button states
        stopCastingButton.isEnabled = isConnected
        playPauseControlButton.isEnabled = isConnected
        nextControlButton.isEnabled = isConnected
        
        // Update button colors
        let tintColor = isConnected ? UIColor.systemBlue : UIColor.systemGray
        let stopTintColor = isConnected ? UIColor.systemRed : UIColor.systemGray
        
        playPauseControlButton.tintColor = tintColor
        nextControlButton.tintColor = tintColor
        stopCastingButton.tintColor = stopTintColor
        
        // Update background colors
        let backgroundColor = isConnected ? UIColor.systemGray6 : UIColor.systemGray5
        stopCastingButton.backgroundColor = backgroundColor
        playPauseControlButton.backgroundColor = backgroundColor
        nextControlButton.backgroundColor = backgroundColor
        
        // If connected, update play/pause button icon based on current state
        if isConnected, let remoteMediaClient = castSession?.remoteMediaClient,
           let mediaStatus = remoteMediaClient.mediaStatus {
            print("Media status - player state: \(mediaStatus.playerState.rawValue)")
            if mediaStatus.playerState == .playing {
                playPauseControlButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
            } else {
                playPauseControlButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
            }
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
        if tableView == deviceTableView {
            // Always return 1 section for the device table
            print("DEBUG: Device table asking for number of sections, returning 1")
            return 1
        }
        
        // For the format table view, use the existing category-based logic
        return categoryOrder.count
    }
    
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if tableView == deviceTableView {
            return nil  // No section header for device table
        }
        
        if section < categoryOrder.count {
            return categoryOrder[section]
        }
        return nil
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if tableView == deviceTableView {
            // Safety check - we only have 1 section
            guard section == 0 else {
                print("DEBUG: Error - Device table asked for section \(section) but we only have section 0")
                return 0
            }
            
            // Return the number of devices
            let count = castDevices.count
            print("DEBUG: Device table requesting number of rows in section \(section): \(count)")
            return count
        }
        
        // Format table view logic - add safety check
        if section < categoryOrder.count {
            let category = categoryOrder[section]
            return categorizedFormats[category]?.count ?? 0
        }
        return 0
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if tableView == deviceTableView {
            // Create a reusable cell with the standard style
            let cell = UITableViewCell(style: .subtitle, reuseIdentifier: "DeviceCell")
            cell.backgroundColor = .systemBackground
            
            if indexPath.row < castDevices.count {
                let device = castDevices[indexPath.row]
                let deviceID = device.deviceID
                let isConnected = connectedDeviceDetails[deviceID] != nil
                let isSelected = selectedDeviceIndices.contains(indexPath.row)
                
                // Configure cell appearance
                cell.textLabel?.text = device.friendlyName ?? "Unknown Device"
                cell.textLabel?.font = UIFont.systemFont(ofSize: 17, weight: .medium)
                
                if isConnected {
                    // Configure the cell to show it's connected
                    cell.textLabel?.textColor = .systemGreen
                    cell.detailTextLabel?.text = "Connected"
                    cell.detailTextLabel?.textColor = .systemGreen
                    cell.tintColor = .systemGreen
                    
                    // Add a disconnect button to the cell
                    let disconnectButton = UIButton(type: .system)
                    disconnectButton.setTitle("Disconnect", for: .normal)
                    disconnectButton.setTitleColor(.systemRed, for: .normal)
                    disconnectButton.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .regular)
                    disconnectButton.sizeToFit()
                    disconnectButton.tag = indexPath.row // Store the row index in the tag
                    disconnectButton.addTarget(self, action: #selector(disconnectDevice(_:)), for: .touchUpInside)
                    cell.accessoryView = disconnectButton
                    
                    // Use connected icon
                    cell.imageView?.image = UIImage(systemName: "tv.fill")
                    cell.imageView?.tintColor = .systemGreen
                } else {
                    // Standard non-connected appearance
                    cell.detailTextLabel?.text = "Ready to cast"
                    cell.detailTextLabel?.textColor = .systemGray
                    cell.textLabel?.textColor = .label
                    
                    // Use standard Cast icon
                    cell.imageView?.image = UIImage(systemName: "tv")
                    cell.imageView?.tintColor = .systemBlue
                    
                    // Show selection with checkmark
                    if isSelected {
                        cell.accessoryType = .checkmark
                        cell.tintColor = .systemBlue
                    } else {
                        cell.accessoryType = .none
                    }
                }
            } else {
                cell.textLabel?.text = "No devices found"
                cell.textLabel?.textColor = .systemGray
            }
            
            return cell
        }
        
        // Existing code for format table view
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
        if tableView == deviceTableView {
            // Deselect the row immediately for better UX
            tableView.deselectRow(at: indexPath, animated: true)
            
            print("Did select row at section \(indexPath.section), row \(indexPath.row)")
            
            // Handle device selection
            if indexPath.row < castDevices.count {
                // Check if this is already the connected device
                let device = castDevices[indexPath.row]
                let isConnected = connectedDeviceDetails[device.deviceID] != nil
                
                if isConnected {
                    // Already connected to this device, no action needed
                    return
                }
                
                // Toggle selection
                if selectedDeviceIndices.contains(indexPath.row) {
                    selectedDeviceIndices.remove(indexPath.row)
                } else {
                    selectedDeviceIndices.insert(indexPath.row)
                }
                
                // Also update the single selection for backward compatibility
                selectedDeviceIndex = selectedDeviceIndices.first
                
                // Update UI based on selection
                updateSelectionUI()
                
                deviceTableView.reloadData()
            }
            return
        }
        
        // Handle selection in the format tableView
        if tableView == formatTableView {
            // Deselect the row immediately for better UX
            tableView.deselectRow(at: indexPath, animated: true)
            
            handleFormatSelection(indexPath.row)
            
            // Hide the device selection UI
            hideDeviceSelection()
        }
    }
    
    // MARK: - Media Casting
    func castMedia(urlString: String, session: GCKSession) {
        // Store the current URL being cast
        currentCastingURL = urlString
        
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
        
        // Create load options with more specific settings
        let mediaLoadOptions = GCKMediaLoadOptions()
        mediaLoadOptions.autoplay = true
        mediaLoadOptions.playPosition = 0
        mediaLoadOptions.customData = nil // Clear any custom data that might cause issues
        
        print("Attempting to load media with options: autoplay=\(mediaLoadOptions.autoplay)")
        
        // Add error handling for the load request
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
                
                // Add request listener to handle errors
                request.delegate = self
            } else {
                print("Failed to send request (nil return value)")
                showStatus("Failed to send request to Cast device")
                handleCastingError()
            }
        } catch let error {
            print("Exception during loadMedia: \(error)")
            showStatus("Error: \(error.localizedDescription)")
            handleCastingError()
        }
        
        // Add media status listener
        remoteMediaClient.add(self)
    }

    // MARK: - GCKRequestDelegate
    func requestDidComplete(_ request: GCKRequest) {
        print("Media load request completed successfully")
    }
    
    func request(_ request: GCKRequest, didFailWithError error: Error) {
        print("Media load request failed: \(error.localizedDescription)")
        showStatus("Failed to cast: \(error.localizedDescription)", autoHide: false)
        handleCastingError()
    }
    
    // MARK: - GCKRemoteMediaClientListener
    func remoteMediaClient(_ client: GCKRemoteMediaClient, didUpdate mediaStatus: GCKMediaStatus?) {
        guard let mediaStatus = mediaStatus else { return }
        
        // Update the playback controls if they're visible
        if !playbackControlsView.isHidden {
            updatePlaybackInfo()
        }
        
        // Notify SharedQueueViewController of player state change
        sharedQueueViewController.handlePlayerStateChanged(to: mediaStatus.playerState)
        
        // Update play/pause button state
        switch mediaStatus.playerState {
        case .playing:
            print("Player state changed to playing")
            isCurrentlyCasting = true
            isVideoPlaying = true
            playPauseControlButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
            // Update status in SharedQueueViewController
            if let currentURL = currentCastingURL {
                sharedQueueViewController.updateItemStatus(url: currentURL, status: QueueItemStatus.playing)
            }
        case .paused:
            print("Player state changed to paused")
            isCurrentlyCasting = false
            isVideoPlaying = false
            playPauseControlButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
            // Update status in SharedQueueViewController
            if let currentURL = currentCastingURL {
                sharedQueueViewController.updateItemStatus(url: currentURL, status: QueueItemStatus.paused)
            }
        case .buffering:
            print("Player state changed to buffering")
        case .idle:
            let idleReason = mediaStatus.idleReason
            print("Player state changed to idle with reason: \(idleReason.rawValue)")
            
            switch idleReason {
            case .finished:
                print("Casting finished normally")
                handleCastingFinished()
            case .error:
                print("Casting failed with error")
                handleCastingError()
            case .cancelled:
                print("Casting was cancelled")
                handleCastingCancelled()
            case .interrupted:
                print("Casting was interrupted")
                handleCastingCancelled()
            default:
                print("Player idle with unknown reason: \(idleReason.rawValue)")
                break
            }
        default:
            print("Player state changed to: \(mediaStatus.playerState.rawValue)")
            break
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
        // Store the current URL being cast
        currentCastingURL = urlString
        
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
        
        // Get current media status
        if let mediaStatus = remoteMediaClient.mediaStatus {
            switch mediaStatus.playerState {
            case .playing:
                // If currently playing, pause the video
                remoteMediaClient.pause()
                playPauseControlButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
                isVideoPlaying = false
            case .paused, .idle:
                // If paused or idle, play the video
                remoteMediaClient.play()
                playPauseControlButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
                isVideoPlaying = true
            default:
                break
            }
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
        
        // Update play/pause button if controls are visible
        if !playbackControlsView.isHidden {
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
        
        // Check for casting completion
        if let mediaStatus = client.mediaStatus {
            switch mediaStatus.playerState {
            case .idle:
                let idleReason = mediaStatus.idleReason
                switch idleReason {
                case .finished:
                    // Casting finished normally
                    handleCastingFinished()
                case .error:
                    // Casting failed
                    handleCastingError()
                case .cancelled:
                    // Casting was cancelled
                    handleCastingCancelled()
                default:
                    break
                }
            case .playing:
                isCurrentlyCasting = true
            case .paused:
                isCurrentlyCasting = false
            default:
                break
            }
        }
    }
    
    // MARK: - Casting Status Handlers
    private func handleCastingFinished() {
        isCurrentlyCasting = false
        
        // Store the current URL before clearing it
        let finishedURL = currentCastingURL
        
        // Clear the current URL
        currentCastingURL = nil
        
        // Notify shared queue to remove the finished item and play next
        if let url = finishedURL {
            sharedQueueViewController.handleCastingFinished(for: url)
        }
        
        // Update UI
        hideNowPlayingBanner()
        hidePlaybackControls()
    }
    
    private func handleCastingError() {
        isCurrentlyCasting = false
        
        // Notify shared queue about the error
        if let currentURL = currentCastingURL {
            sharedQueueViewController.handleCastingError(for: currentURL)
            currentCastingURL = nil
        }
        
        // Update UI
        hideNowPlayingBanner()
        hidePlaybackControls()
        showStatus("Casting failed", autoHide: true)
    }
    
    private func handleCastingCancelled() {
        isCurrentlyCasting = false
        
        // Notify shared queue about the cancellation
        if let currentURL = currentCastingURL {
            sharedQueueViewController.handleCastingCancelled(for: currentURL)
            currentCastingURL = nil
        }
        
        // Update UI
        hideNowPlayingBanner()
        hidePlaybackControls()
        showStatus("Casting cancelled", autoHide: true)
    }
    
    // MARK: - Table View Methods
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
    
    // MARK: - Device Selection Methods
    @objc private func showDeviceSelection() {
        // Force restart discovery to ensure fresh results
        let discoveryManager = GCKCastContext.sharedInstance().discoveryManager
        
        // Always restart discovery when showing the UI
        discoveryManager.stopDiscovery()
        discoveryManager.passiveScan = false // Ensure active scanning
        discoveryManager.startDiscovery()
        
        // Ensure we have the latest devices
        updateCastDevicesList()
        
        // Check if we have an active session that's not in our tracking
        let sessionManager = GCKCastContext.sharedInstance().sessionManager
        if sessionManager.hasConnectedSession(), 
           let currentSession = sessionManager.currentSession,
           connectedDeviceDetails[currentSession.device.deviceID] == nil {
            
            // Add this device to our tracking
            let deviceName = currentSession.device.friendlyName ?? "Unknown device"
            connectedDeviceDetails[currentSession.device.deviceID] = deviceName
            print("🔍 Found active session with \(deviceName), adding to tracking")
        }
        
        // Reset selections
        selectedDeviceIndices.removeAll()
        
        // Set initial UI state
        updateSelectionUI()
        
        // Setup UI elements
        deviceSelectionView.isHidden = false
        dimBackgroundView.isHidden = false
        
        // Update the position constraint for animation
        deviceSelectionBottomConstraint?.constant = 0
        
        // Animate the presentation
        UIView.animate(withDuration: 0.5, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.5, options: .curveEaseOut, animations: {
            self.dimBackgroundView.alpha = 1
            self.view.layoutIfNeeded() // Animate constraint change
        })
    }
    
    @objc private func hideDeviceSelection() {
        // Update constraint to move the view off screen
        deviceSelectionBottomConstraint?.constant = view.bounds.height
        
        // Animate out
        UIView.animate(withDuration: 0.3, delay: 0, options: .curveEaseIn, animations: {
            self.dimBackgroundView.alpha = 0
            self.view.layoutIfNeeded() // Animate constraint change
        }, completion: { _ in
            self.deviceSelectionView.isHidden = true
            self.dimBackgroundView.isHidden = true
        })
    }
    
    @objc private func handleDeviceSelectionPan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: view)
        let velocity = gesture.velocity(in: view)
        
        switch gesture.state {
        case .changed:
            // Don't allow pulling up beyond original position
            if translation.y > 0 {
                deviceSelectionBottomConstraint?.constant = translation.y
            }
            
        case .ended:
            // If user is swiping down with enough velocity or dragged more than halfway, dismiss
            let dismissThreshold = deviceSelectionView.bounds.height / 2
            if velocity.y > 500 || translation.y > dismissThreshold {
                hideDeviceSelection()
            } else {
                // Otherwise snap back to original position
                deviceSelectionBottomConstraint?.constant = 0
                UIView.animate(withDuration: 0.3) {
                    self.view.layoutIfNeeded()
                }
            }
            
        default:
            break
        }
    }
    
    @objc private func connectToSelectedDevice() {
        // Check if we have devices selected
        guard !selectedDeviceIndices.isEmpty else {
            showStatus("No devices selected")
            return
        }
        
        // Hide the device selection UI
        hideDeviceSelection()
        
        // Store the list of selected devices
        selectedDevicesToConnect = Array(selectedDeviceIndices).sorted()
        
        // Connect to the first device in the list
        connectToNextDeviceInQueue()
    }
    
    // Method to connect to the next device in our queue
    private func connectToNextDeviceInQueue() {
        // Check if there are more devices to connect to
        if selectedDevicesToConnect.isEmpty {
            // All done
            let count = connectedDeviceDetails.count
            showStatus("Connected to \(count) device\(count != 1 ? "s" : "")", autoHide: true)
            updateCastButton()
            return
        }
        
        // Get the next device index
        let deviceIndex = selectedDevicesToConnect.removeFirst()
        
        // Make sure it's a valid index
        guard deviceIndex < castDevices.count else {
            // Skip invalid index
            connectToNextDeviceInQueue()
            return
        }
        
        // Get the device
        let device = castDevices[deviceIndex]
        let deviceName = device.friendlyName ?? "Unknown device"
        let deviceID = device.deviceID
        
        // Check if already in our connected list
        if connectedDeviceDetails[deviceID] != nil {
            print("🔄 Device \(deviceName) already in connected list, skipping")
            connectToNextDeviceInQueue()
            return
        }
        
        // Try to connect
        print("🔌 Attempting to connect to \(deviceName)...")
        showStatus("Connecting to \(deviceName)...", autoHide: false)
        
        // Get session manager
        let sessionManager = GCKCastContext.sharedInstance().sessionManager
        
        // Start the session
        sessionManager.startSession(with: device)
        
        // Set a timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 8.0) { [weak self] in
            guard let self = self else { return }
            
            // Check if the session is connected and it's for the expected device
            if let currentSession = sessionManager.currentSession,
               sessionManager.hasConnectedSession(),
               currentSession.device.deviceID == deviceID {
                // Successfully connected
                self.handleSuccessfulConnection(device: device)
            } else {
                // Failed to connect
                print("❌ Failed to connect to \(deviceName)")
                showStatus("Failed to connect to \(deviceName)", autoHide: true)
                
                // Try the next device
                self.connectToNextDeviceInQueue()
            }
        }
    }
    
    // Method to handle a successful connection
    private func handleSuccessfulConnection(device: GCKDevice) {
        let deviceName = device.friendlyName ?? "Unknown device"
        let deviceID = device.deviceID
        
        // Add to our connected list
        print("✅ Successfully connected to \(deviceName)")
        connectedDeviceDetails[deviceID] = deviceName
        showStatus("Connected to \(deviceName)", autoHide: true)
        
        // Continue to the next device with a delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            guard let self = self else { return }
            self.connectToNextDeviceInQueue()
        }
    }
    
    // Update the disconnectDevice method to work with our simplified tracking
    @objc private func disconnectDevice(_ sender: UIButton) {
        // Get the device index from the button's tag
        let deviceIndex = sender.tag
        
        // Make sure it's a valid index
        guard deviceIndex < castDevices.count else { return }
        
        let deviceToDisconnect = castDevices[deviceIndex]
        let deviceID = deviceToDisconnect.deviceID
        
        // Check if it's in our connected list
        guard connectedDeviceDetails[deviceID] != nil else { return }
        
        // Remove from our connected list
        connectedDeviceDetails.removeValue(forKey: deviceID)
        
        // End the session if it's the current one
        let sessionManager = GCKCastContext.sharedInstance().sessionManager
        if sessionManager.hasConnectedSession() && 
           sessionManager.currentSession?.device.deviceID == deviceID {
            print("🔌 Disconnecting from \(deviceToDisconnect.friendlyName ?? "device")")
            sessionManager.endSession()
        }
        
        // Hide the device selection UI and show status
        hideDeviceSelection()
        showStatus("Disconnected from \(deviceToDisconnect.friendlyName ?? "device")")
        
        // Update the UI
        updateCastButton()
    }
    
    private func updateCastDevicesList() {
        // Clear existing devices
        castDevices = []
        
        // Get all available devices from the discovery manager
        let discoveryManager = GCKCastContext.sharedInstance().discoveryManager
        print("Updating device list... discovered count: \(discoveryManager.deviceCount)")
        
        for i in 0..<discoveryManager.deviceCount {
            let device = discoveryManager.device(at: i)
            print("Found device \(i): \(device.friendlyName) (\(device.deviceID))")
            castDevices.append(device)
        }
        
        // We won't add a test device since GCKDevice doesn't have a public constructor
        // that we can use directly. Let's use the real devices that we found.
        
        // Reset selected device
        selectedDeviceIndices.removeAll()
        selectedDeviceIndex = nil
        connectDeviceButton.isEnabled = false
        
        // Debug check
        print("Devices in castDevices array: \(castDevices.count)")
        for (index, device) in castDevices.enumerated() {
            print("Device \(index) in array: \(device.friendlyName ?? "Unnamed") (\(device.deviceID))")
        }
        
        // Ensure UI updates happen on main thread
        DispatchQueue.main.async {
            // Reload the table
            self.deviceTableView.reloadData()
            
            // Update the table appearance
            self.deviceTableView.isHidden = self.castDevices.isEmpty
            
            // Update title based on available devices
            if self.castDevices.isEmpty {
                self.deviceSelectionTitle.text = "No devices found"
            } else {
                self.deviceSelectionTitle.text = "Select Cast Device (\(self.castDevices.count))"
            }
        }
    }
    
    // MARK: - Custom Cell for Devices
    class DeviceTableViewCell: UITableViewCell {
        private let deviceNameLabel: UILabel = {
            let label = UILabel()
            label.font = UIFont.systemFont(ofSize: 16)
            label.textColor = .label
            label.numberOfLines = 1
            label.translatesAutoresizingMaskIntoConstraints = false
            return label
        }()
        
        private let checkboxView: UIImageView = {
            let imageView = UIImageView()
            imageView.contentMode = .scaleAspectFit
            imageView.translatesAutoresizingMaskIntoConstraints = false
            imageView.tintColor = .systemBlue
            return imageView
        }()
        
        override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
            super.init(style: style, reuseIdentifier: reuseIdentifier)
            setupUI()
            
            // For debugging, add a background color
            contentView.backgroundColor = .systemGray6
        }
        
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }
        
        override func prepareForReuse() {
            super.prepareForReuse()
            // Clear any existing content when cell is reused
            deviceNameLabel.text = nil
            checkboxView.image = nil
        }
        
        private func setupUI() {
            selectionStyle = .none // Disable default selection style
            contentView.addSubview(deviceNameLabel)
            contentView.addSubview(checkboxView)
            
            // Make sure label has content hugging priorities set properly
            deviceNameLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
            checkboxView.setContentHuggingPriority(.required, for: .horizontal)
            
            NSLayoutConstraint.activate([
                deviceNameLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
                deviceNameLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
                deviceNameLabel.trailingAnchor.constraint(equalTo: checkboxView.leadingAnchor, constant: -16),
                
                checkboxView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
                checkboxView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
                checkboxView.widthAnchor.constraint(equalToConstant: 24),
                checkboxView.heightAnchor.constraint(equalToConstant: 24)
            ])
        }
        
        func configure(with deviceName: String, isSelected: Bool) {
            // Set background color for debugging
            backgroundColor = .systemBackground
            
            // Configure label
            deviceNameLabel.text = deviceName
            
            // Configure checkbox
            if isSelected {
                checkboxView.image = UIImage(systemName: "checkmark.square.fill")
                checkboxView.tintColor = .systemBlue
            } else {
                checkboxView.image = UIImage(systemName: "square")
                checkboxView.tintColor = .systemGray
            }
            
            // Debug - make sure we're being configured properly
            print("DEBUG: Cell configured with name: \(deviceName), selected: \(isSelected)")
        }
    }
    
    private func checkCastingRequirements() {
        // Check for Local Network Usage Description
        let localNetworkUsageDescription = Bundle.main.object(forInfoDictionaryKey: "NSLocalNetworkUsageDescription") as? String
        print("Local Network Usage Description: \(localNetworkUsageDescription ?? "MISSING")")
        
        // Check for Bonjour services
        let bonjourServices = Bundle.main.object(forInfoDictionaryKey: "NSBonjourServices") as? [String]
        print("Bonjour Services: \(bonjourServices?.joined(separator: ", ") ?? "MISSING")")
        
        // Alert if missing
        if localNetworkUsageDescription == nil || bonjourServices == nil {
            print("⚠️ WARNING: Missing required Cast capabilities in Info.plist")
            print("Please ensure you have NSLocalNetworkUsageDescription and NSBonjourServices with _googlecast._tcp")
        }
    }
    
    // MARK: - GCKLoggerDelegate
    func logMessage(_ message: String, at level: GCKLoggerLevel, fromFunction function: String, location: String) {
        if level.rawValue >= GCKLoggerLevel.error.rawValue {
            print("Cast SDK Error: \(message), from: \(function), location: \(location)")
        } else if level.rawValue >= GCKLoggerLevel.warning.rawValue {
            print("Cast SDK Warning: \(message)")
        } else if level.rawValue >= GCKLoggerLevel.info.rawValue {
            print("Cast SDK Info: \(message)")
        } else {
            // Skip debug and verbose messages to avoid console flood
        }
    }
    
    // Add the refresh method
    @objc private func refreshDeviceList() {
        // Show a loading indicator on the refresh button
        let originalImage = refreshDevicesButton.imageView?.image
        let activityIndicator = UIActivityIndicatorView(style: .medium)
        activityIndicator.color = .systemBlue
        activityIndicator.startAnimating()
        refreshDevicesButton.setImage(nil, for: .normal)
        refreshDevicesButton.addSubview(activityIndicator)
        activityIndicator.center = CGPoint(x: refreshDevicesButton.bounds.width/2, y: refreshDevicesButton.bounds.height/2)
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            activityIndicator.centerXAnchor.constraint(equalTo: refreshDevicesButton.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: refreshDevicesButton.centerYAnchor)
        ])
        
        // Temporarily disable the button
        refreshDevicesButton.isEnabled = false
        
        // Update the title to show searching
        deviceSelectionTitle.text = "Searching for devices..."
        
        // Force restart discovery
        let discoveryManager = GCKCastContext.sharedInstance().discoveryManager
        discoveryManager.stopDiscovery()
        discoveryManager.passiveScan = false
        discoveryManager.startDiscovery()
        
        // Add a small delay to allow for discovery
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            guard let self = self else { return }
            
            // Update the device list
            self.updateCastDevicesList()
            
            // Reset the refresh button
            activityIndicator.removeFromSuperview()
            self.refreshDevicesButton.setImage(originalImage, for: .normal)
            self.refreshDevicesButton.isEnabled = true
            
            // Update the title
            if self.castDevices.isEmpty {
                self.deviceSelectionTitle.text = "No devices found"
            } else {
                self.deviceSelectionTitle.text = "Cast to"
            }
            
            // Show a temporary status
            let devicesCount = self.castDevices.count
            let statusMessage = devicesCount > 0 ? "Found \(devicesCount) devices" : "No devices found"
            
            // Show an indicator in the table view
            let feedbackLabel = UILabel()
            feedbackLabel.text = statusMessage
            feedbackLabel.textAlignment = .center
            feedbackLabel.textColor = .systemGray
            feedbackLabel.alpha = 0
            
            self.deviceTableView.addSubview(feedbackLabel)
            feedbackLabel.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                feedbackLabel.centerXAnchor.constraint(equalTo: self.deviceTableView.centerXAnchor),
                feedbackLabel.topAnchor.constraint(equalTo: self.deviceTableView.topAnchor, constant: 20),
                feedbackLabel.widthAnchor.constraint(equalTo: self.deviceTableView.widthAnchor)
            ])
            
            // Animate the feedback
            UIView.animate(withDuration: 0.3, animations: {
                feedbackLabel.alpha = 1
            }, completion: { _ in
                UIView.animate(withDuration: 0.3, delay: 1.5, options: [], animations: {
                    feedbackLabel.alpha = 0
                }, completion: { _ in
                    feedbackLabel.removeFromSuperview()
                })
            })
        }
    }
    
    // Add a method to find the connected device index
    private func findConnectedDeviceIndex() -> Int? {
        // Check if we have an active session
        guard let session = castSession else {
            return nil
        }
        
        // Find the device in our list that matches the connected device
        return castDevices.firstIndex(where: { $0.deviceID == session.device.deviceID })
    }
    
    // Add handleFormatSelection method to handle format selection events
    private func handleFormatSelection(_ row: Int) {
        // Get the selected format from the categorized formats
        if let indexPath = formatTableView.indexPathForSelectedRow {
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
                        formatTableView.reloadData()
                        
                        // Hide bottom sheet with delay
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                            self?.hideFormatBottomSheet()
                        }
                    }
                }
            }
        } else {
            // Handle direct row selection (if indexPath is not available)
            // This is a fallback if the indexPath is not available
            if row < extractedFormats.count {
                let selectedFormat = extractedFormats[row]
                currentFormatIndex = row
                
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
                    
                    // Hide bottom sheet with delay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                        self?.hideFormatBottomSheet()
                    }
                }
            }
        }
    }
    
    // Add method to patch Cast SDK for multiple connections
    private func patchCastMultiConnectionSupport() {
        // Clear any existing observers
        NotificationCenter.default.removeObserver(self, name: NSNotification.Name(rawValue: "com.google.cast.session.started"), object: nil)
        NotificationCenter.default.removeObserver(self, name: NSNotification.Name(rawValue: "com.google.cast.session.startFailed"), object: nil)
        
        // Register for Cast-specific notifications
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleCastSessionStarted(_:)),
            name: NSNotification.Name(rawValue: "com.google.cast.session.started"),
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleCastSessionFailed(_:)),
            name: NSNotification.Name(rawValue: "com.google.cast.session.startFailed"),
            object: nil
        )
        
        print("🛠️ Multi-device connection support patched")
    }
    
    // Method to check if we're connected to any device
    private func isConnectedToDevice() -> Bool {
        // Check if we have an active session
        let hasSession = GCKCastContext.sharedInstance().sessionManager.hasConnectedSession()
        let currentSession = GCKCastContext.sharedInstance().sessionManager.currentSession
        
        print("Connection check - hasSession: \(hasSession), currentSession: \(currentSession != nil)")
        print("Connected device details count: \(connectedDeviceDetails.count)")
        
        // Check if the session is actually connected
        if let session = currentSession {
            print("Session state: \(session.connectionState.rawValue)")
            return session.connectionState == .connected
        }
        
        return false
    }
    
    // Add the missing updateSelectionUI method
    private func updateSelectionUI() {
        if castDevices.isEmpty {
            deviceSelectionTitle.text = "Searching for devices..."
            connectDeviceButton.setTitle("No devices found", for: .normal)
            connectDeviceButton.isEnabled = false
        } else {
            deviceSelectionTitle.text = "Select Cast Devices"
            
            if selectedDeviceIndices.isEmpty {
                connectDeviceButton.setTitle("Select devices to connect", for: .normal)
                connectDeviceButton.isEnabled = false
            } else if selectedDeviceIndices.count == 1 {
                connectDeviceButton.setTitle("Connect", for: .normal)
                connectDeviceButton.isEnabled = true
            } else {
                connectDeviceButton.setTitle("Connect to \(selectedDeviceIndices.count) devices", for: .normal)
                connectDeviceButton.isEnabled = true
            }
        }
        
        // Ensure consistent button styling
        connectDeviceButton.backgroundColor = connectDeviceButton.isEnabled ? .systemBlue : .systemGray
        connectDeviceButton.setTitleColor(.white, for: .normal)
        connectDeviceButton.layer.cornerRadius = 12
        connectDeviceButton.titleLabel?.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
    }
    
    // Add methods to show/hide popup
    @objc private func showCastPopup() {
        // Ensure popup is on top
        view.bringSubviewToFront(popupDimmingView)
        view.bringSubviewToFront(castPopupView)
        
        // Show dimming view first
        popupDimmingView.isHidden = false
        popupDimmingView.alpha = 0
        
        // Prepare popup for animation
        castPopupView.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        castPopupView.alpha = 0
        castPopupView.isHidden = false
        
        // Animate both views
        UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.5, options: .curveEaseOut, animations: {
            self.popupDimmingView.alpha = 1
            self.castPopupView.transform = .identity
            self.castPopupView.alpha = 1
        })
    }
    
    @objc private func hideCastPopup() {
        UIView.animate(withDuration: 0.2, delay: 0, options: .curveEaseIn, animations: {
            self.popupDimmingView.alpha = 0
            self.castPopupView.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
            self.castPopupView.alpha = 0
        }, completion: { _ in
            self.castPopupView.isHidden = true
            self.popupDimmingView.isHidden = true
        })
    }
    
    // Add tap gesture to dismiss popup when tapping outside
    private func setupPopupGestures() {
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(hideCastPopup))
        popupDimmingView.addGestureRecognizer(tapGesture)
        popupDimmingView.isUserInteractionEnabled = true
    }
    
    // MARK: - UI Components
    private lazy var debugRedRectangle: UIView = {
        let view = UIView()
        view.backgroundColor = .systemGray6
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    // Add new method to restore shared queue view
    private func restoreSharedQueueView() {
        // No need for optional binding since we're using the singleton
        let sharedQueueVC = sharedQueueViewController
        
        // Ensure the view is properly configured
        sharedQueueVC.view.isHidden = false
        
        // Force layout update
        sharedQueueVC.view.setNeedsLayout()
        sharedQueueVC.view.layoutIfNeeded()
        
        // Ensure the view is visible and properly positioned
        debugRedRectangle.isHidden = false
        sharedQueueVC.view.isHidden = false
        
        // If we have an active session, ensure the queue is synced
        if let session = GCKCastContext.sharedInstance().sessionManager.currentSession,
           session.connectionState == .connected {
            sharedQueueVC.handleConnectedDevice(session.device.friendlyName ?? "Cast device")
        }
    }
    
    // Add method to set shared queue view controller
    func setSharedQueueViewController(_ viewController: SharedQueueViewController) {
        sharedQueueViewController = viewController
    }
    
    // Add button action methods
    @objc private func playPauseButtonTapped() {
        guard let remoteMediaClient = castSession?.remoteMediaClient else { return }
        
        // Get current media status
        if let mediaStatus = remoteMediaClient.mediaStatus {
            switch mediaStatus.playerState {
            case .playing:
                // If currently playing, pause the video
                remoteMediaClient.pause()
                playPauseControlButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
                isVideoPlaying = false
            case .paused, .idle:
                // If paused or idle, play the video
                remoteMediaClient.play()
                playPauseControlButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
                isVideoPlaying = true
            default:
                break
            }
        }
    }
    
    @objc private func nextButtonTapped() {
        // Will implement functionality later
        print("Next button tapped")
    }
    
    // Add stop casting button action method
    @objc private func stopCastingButtonTapped() {
        // Will implement functionality later
        print("Stop casting button tapped")
    }
}

// MARK: - GCKSessionManagerListener
extension CastingConnectionModelViewController: GCKSessionManagerListener {
    func sessionManager(_ sessionManager: GCKSessionManager, didStart session: GCKSession) {
        isConnectedToCastDevice = true
        lastKnownSession = session
        sessionRetryCount = 0
        showStatus("Connected to \(session.device.friendlyName ?? "Cast device")")
        updateCastButton()
        updatePlaybackControlsState()
        restoreSharedQueueView()
        sharedQueueViewController.handleConnectedDevice(session.device.friendlyName ?? "Cast device")
        
        // Ensure media client listener is added
        if let remoteMediaClient = session.remoteMediaClient {
            remoteMediaClient.add(self)
        }
    }
    
    func sessionManager(_ sessionManager: GCKSessionManager, didResumeSession session: GCKSession) {
        isConnectedToCastDevice = true
        lastKnownSession = session
        sessionRetryCount = 0
        showStatus("Reconnected to \(session.device.friendlyName ?? "Cast device")")
        updateCastButton()
        updatePlaybackControlsState()
        restoreSharedQueueView()
        sharedQueueViewController.handleConnectedDevice(session.device.friendlyName ?? "Cast device")
        
        // Ensure media client listener is added
        if let remoteMediaClient = session.remoteMediaClient {
            remoteMediaClient.add(self)
        }
    }
    
    func sessionManager(_ sessionManager: GCKSessionManager, didEnd session: GCKSession, withError error: Error?) {
        isConnectedToCastDevice = false
        lastKnownSession = nil
        sessionRetryCount = 0
        if let error = error {
            showStatus("Disconnected with error: \(error.localizedDescription)")
        } else {
            showStatus("Disconnected from device")
        }
        updateCastButton()
        updatePlaybackControlsState()
        sharedQueueViewController.view.isHidden = true
        debugRedRectangle.isHidden = true
        
        // Clean up background task if running
        endBackgroundTask()
    }
    
    func sessionManager(_ sessionManager: GCKSessionManager, didFailToStart session: GCKSession, withError error: Error) {
        isConnectedToCastDevice = false
        showStatus("Failed to connect: \(error.localizedDescription)")
        updateCastButton()
        updatePlaybackControlsState()
        sharedQueueViewController.view.isHidden = true
        debugRedRectangle.isHidden = true
    }
}

// MARK: - GCKDiscoveryManagerListener
extension CastingConnectionModelViewController: GCKDiscoveryManagerListener {
    func didUpdateDeviceList() {
        // Update the device list when devices are discovered or lost
        print("Device list updated! Current count: \(GCKCastContext.sharedInstance().discoveryManager.deviceCount)")
        
        if deviceSelectionView.isHidden == false {
            updateCastDevicesList()
            
            // Also update the title based on available devices
            DispatchQueue.main.async {
                if self.castDevices.isEmpty {
                    self.deviceSelectionTitle.text = "No devices found"
                } else {
                    self.deviceSelectionTitle.text = "Select Cast Device (\(self.castDevices.count))"
                }
            }
        }
    }

    func didStartDiscovery() {
        print("Cast device discovery started")
    }
    
    func didStopDiscovery(withError error: Error?) {
        if let error = error {
            print("Cast device discovery stopped with error: \(error.localizedDescription)")
        } else {
            print("Cast device discovery stopped")
        }
    }
} 

// MARK: - Custom Notification Handlers
extension CastingConnectionModelViewController {
    @objc func handleCastSessionStarted(_ notification: Notification) {
        print("🎬 Cast session started notification received")
        if let userInfo = notification.userInfo,
           let deviceID = userInfo["deviceID"] as? String,
           let deviceName = userInfo["deviceName"] as? String {
            print("✅ Successfully connected to \(deviceName)")
            connectedDeviceDetails[deviceID] = deviceName
            
            // If we have more devices to connect to, proceed with the next one
            continueMultiDeviceConnection()
        }
        
        // Update UI on the main thread
        DispatchQueue.main.async {
            self.deviceTableView.reloadData()
            self.updateCastButton()
        }
    }
    
    @objc func handleCastSessionFailed(_ notification: Notification) {
        print("❌ Cast session failed notification received")
        if let userInfo = notification.userInfo,
           let deviceName = userInfo["deviceName"] as? String,
           let error = userInfo["error"] as? Error {
            print("Failed to connect to \(deviceName): \(error.localizedDescription)")
            showStatus("Failed to connect to \(deviceName)")
        } else {
            print("Failed to connect to device with unknown error")
            showStatus("Connection failed")
        }
        
        // Continue with any remaining devices
        continueMultiDeviceConnection()
        
        // Update UI
        DispatchQueue.main.async {
            self.deviceTableView.reloadData()
        }
    }
    
    private func continueMultiDeviceConnection() {
        // Check if we have more devices to connect to
        connectionInProgress = false
        
        if !selectedDevicesToConnect.isEmpty {
            // Connect to the next device
            connectToNextDeviceInQueue()
        } else {
            // We're done connecting to all selected devices
            hideDeviceSelection()
            
            // Update cast button state
            updateCastButton()
            
            // Enable casting if connected to at least one device
            castActionButton.isEnabled = !connectedDeviceDetails.isEmpty
        }
    }
} 