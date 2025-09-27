import UIKit
import Photos
import PhotosUI

class AndroidTVGalleryCastViewController: UIViewController {
    
    // MARK: - Properties
    private var selectedImages: [UIImage] = []
    private let maxImageCount = 10
    private var isCurrentlyCasting = false
    
    // MARK: - UI Components
    private lazy var titleLabel: UILabel = {
        let label = UILabel()
        label.text = "Cast to Android TV"
        label.font = UIFont.systemFont(ofSize: 22, weight: .bold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var deviceInfoView: UIView = {
        let view = UIView()
        view.backgroundColor = .systemGray6
        view.layer.cornerRadius = 8
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private lazy var deviceInfoLabel: UILabel = {
        let label = UILabel()
        label.text = "No device selected"
        label.font = UIFont.systemFont(ofSize: 14)
        label.textColor = .secondaryLabel
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var discoverDevicesButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "antenna.radiowaves.left.and.right"), for: .normal)
        button.tintColor = .systemBlue
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(discoverDevicesButtonTapped), for: .touchUpInside)
        return button
    }()
    
    private lazy var selectPhotosButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Select Photos", for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        button.backgroundColor = UIColor.systemBlue
        button.setTitleColor(.white, for: .normal)
        button.layer.cornerRadius = 10
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(selectPhotosButtonTapped), for: .touchUpInside)
        return button
    }()
    
    private lazy var castButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Cast Selected Photo", for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        button.backgroundColor = UIColor.systemGray4
        button.setTitleColor(.white, for: .normal)
        button.layer.cornerRadius = 10
        button.translatesAutoresizingMaskIntoConstraints = false
        button.isEnabled = false
        button.addTarget(self, action: #selector(castButtonTapped), for: .touchUpInside)
        return button
    }()
    
    private lazy var collectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .vertical
        layout.minimumLineSpacing = 10
        layout.minimumInteritemSpacing = 10
        
        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.backgroundColor = .systemBackground
        collectionView.allowsMultipleSelection = false
        collectionView.delegate = self
        collectionView.dataSource = self
        collectionView.register(PhotoCell.self, forCellWithReuseIdentifier: "PhotoCell")
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        return collectionView
    }()
    
    private lazy var emptyStateLabel: UILabel = {
        let label = UILabel()
        label.text = "No photos selected. Tap 'Select Photos' to begin."
        label.font = UIFont.systemFont(ofSize: 16)
        label.textColor = .systemGray
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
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
        label.font = UIFont.systemFont(ofSize: 14)
        label.textColor = .white
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var activityIndicator: UIActivityIndicatorView = {
        let indicator = UIActivityIndicatorView(style: .medium)
        indicator.hidesWhenStopped = true
        indicator.translatesAutoresizingMaskIntoConstraints = false
        return indicator
    }()
    
    // MARK: - Lifecycle Methods
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        
        // Set up cast manager delegate
        AndroidTVCastManager.shared.delegate = self
        
        // Check photo library authorization status
        checkPhotoLibraryPermission()
        
        // Connect to Mi Box automatically
        connectToMiBox()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        // Check if we're already connected, if not, try to connect
        if AndroidTVCastManager.shared.selectedDevice == nil {
            connectToMiBox()
        } else {
            updateDeviceInfo()
        }
    }
    
    // MARK: - UI Setup
    private func setupUI() {
        view.backgroundColor = .systemBackground
        
        // Add subviews
        view.addSubview(titleLabel)
        view.addSubview(deviceInfoView)
        deviceInfoView.addSubview(deviceInfoLabel)
        deviceInfoView.addSubview(discoverDevicesButton)
        view.addSubview(selectPhotosButton)
        view.addSubview(collectionView)
        view.addSubview(emptyStateLabel)
        view.addSubview(castButton)
        view.addSubview(statusView)
        
        statusView.addSubview(statusLabel)
        statusView.addSubview(activityIndicator)
        
        // Setup constraints
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            deviceInfoView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 10),
            deviceInfoView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            deviceInfoView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            deviceInfoView.heightAnchor.constraint(equalToConstant: 44),
            
            deviceInfoLabel.leadingAnchor.constraint(equalTo: deviceInfoView.leadingAnchor, constant: 16),
            deviceInfoLabel.centerYAnchor.constraint(equalTo: deviceInfoView.centerYAnchor),
            deviceInfoLabel.trailingAnchor.constraint(equalTo: discoverDevicesButton.leadingAnchor, constant: -8),
            
            discoverDevicesButton.centerYAnchor.constraint(equalTo: deviceInfoView.centerYAnchor),
            discoverDevicesButton.trailingAnchor.constraint(equalTo: deviceInfoView.trailingAnchor, constant: -16),
            discoverDevicesButton.widthAnchor.constraint(equalToConstant: 44),
            discoverDevicesButton.heightAnchor.constraint(equalToConstant: 44),
            
            selectPhotosButton.topAnchor.constraint(equalTo: deviceInfoView.bottomAnchor, constant: 20),
            selectPhotosButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            selectPhotosButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            selectPhotosButton.heightAnchor.constraint(equalToConstant: 50),
            
            collectionView.topAnchor.constraint(equalTo: selectPhotosButton.bottomAnchor, constant: 20),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            collectionView.bottomAnchor.constraint(equalTo: castButton.topAnchor, constant: -20),
            
            emptyStateLabel.centerXAnchor.constraint(equalTo: collectionView.centerXAnchor),
            emptyStateLabel.centerYAnchor.constraint(equalTo: collectionView.centerYAnchor),
            emptyStateLabel.leadingAnchor.constraint(equalTo: collectionView.leadingAnchor, constant: 20),
            emptyStateLabel.trailingAnchor.constraint(equalTo: collectionView.trailingAnchor, constant: -20),
            
            castButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            castButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            castButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            castButton.heightAnchor.constraint(equalToConstant: 50),
            
            statusView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            statusView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            statusView.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.8),
            statusView.heightAnchor.constraint(greaterThanOrEqualToConstant: 100),
            
            statusLabel.topAnchor.constraint(equalTo: statusView.topAnchor, constant: 20),
            statusLabel.leadingAnchor.constraint(equalTo: statusView.leadingAnchor, constant: 20),
            statusLabel.trailingAnchor.constraint(equalTo: statusView.trailingAnchor, constant: -20),
            
            activityIndicator.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 10),
            activityIndicator.centerXAnchor.constraint(equalTo: statusView.centerXAnchor),
            activityIndicator.bottomAnchor.constraint(equalTo: statusView.bottomAnchor, constant: -20)
        ])
    }
    
    // MARK: - Actions
    @objc private func selectPhotosButtonTapped() {
        presentPhotosPicker()
    }
    
    @objc private func castButtonTapped() {
        guard !isCurrentlyCasting else { return }
        
        // If no device is selected, try to connect to Mi Box
        if AndroidTVCastManager.shared.selectedDevice == nil {
            connectToMiBox()
            // Short delay to allow connection
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                self?.performCast()
            }
            return
        }
        
        performCast()
    }
    
    @objc private func discoverDevicesButtonTapped() {
        // Start device discovery
        AndroidTVCastManager.shared.startDeviceDiscovery()
        
        // Show loading state
        deviceInfoLabel.text = "Searching for devices..."
        discoverDevicesButton.isEnabled = false
        
        // Create and show device selection alert after a short delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            self?.showDeviceSelectionAlert()
        }
    }
    
    private func showDeviceSelectionAlert() {
        let devices = AndroidTVCastManager.shared.discoveredDevices
        
        let alert = UIAlertController(
            title: "Available Devices",
            message: devices.isEmpty ? "No devices found" : "Select a device to cast to",
            preferredStyle: .actionSheet
        )
        
        // Add actions for each device
        for device in devices {
            alert.addAction(UIAlertAction(title: "\(device.name) (\(device.ipAddress))", style: .default) { [weak self] _ in
                self?.selectDevice(device)
            })
        }
        
        // Add cancel action
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { [weak self] _ in
            self?.discoverDevicesButton.isEnabled = true
        })
        
        // For iPad support
        if let popoverController = alert.popoverPresentationController {
            popoverController.sourceView = deviceInfoView
            popoverController.sourceRect = deviceInfoView.bounds
        }
        
        present(alert, animated: true)
    }
    
    private func selectDevice(_ device: CastDevice) {
        // Update the cast manager
        AndroidTVCastManager.shared.setConnectedTV(ipAddress: device.ipAddress)
        
        // Update UI
        deviceInfoLabel.text = "\(device.name) at \(device.ipAddress)"
        discoverDevicesButton.isEnabled = true
        updateUI()
    }
    
    // MARK: - Device Info
    private func updateDeviceInfo() {
        if let device = AndroidTVCastManager.shared.selectedDevice {
            deviceInfoLabel.text = "\(device.name) at \(device.ipAddress)"
            // If the device is the Mi Box, update the button title to indicate connection status
            castButton.setTitle("Cast Selected Photo to \(device.name)", for: .normal)
        } else {
            deviceInfoLabel.text = "No device selected"
            castButton.setTitle("Cast Selected Photo", for: .normal)
        }
        discoverDevicesButton.isEnabled = true
    }
    
    // MARK: - Photo Library
    private func checkPhotoLibraryPermission() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        
        switch status {
        case .authorized, .limited:
            // Permission already granted
            break
        case .notDetermined:
            // Request permission
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] status in
                DispatchQueue.main.async {
                    if status == .authorized || status == .limited {
                        // Permission granted
                    } else {
                        // Permission denied
                        self?.showPermissionDeniedAlert()
                    }
                }
            }
        case .denied, .restricted:
            showPermissionDeniedAlert()
        @unknown default:
            break
        }
    }
    
    private func showPermissionDeniedAlert() {
        let alert = UIAlertController(
            title: "Photo Access Required",
            message: "To cast photos to your Android TV, the app needs access to your photos. Please enable it in Settings.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Settings", style: .default) { _ in
            if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(settingsURL)
            }
        })
        present(alert, animated: true)
    }
    
    private func presentPhotosPicker() {
        var configuration = PHPickerConfiguration(photoLibrary: .shared())
        configuration.selectionLimit = maxImageCount
        configuration.filter = .images
        
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        present(picker, animated: true)
    }
    
    private func updateUI() {
        emptyStateLabel.isHidden = !selectedImages.isEmpty
        castButton.isEnabled = !selectedImages.isEmpty && collectionView.indexPathsForSelectedItems?.first != nil
        castButton.backgroundColor = castButton.isEnabled ? UIColor.systemBlue : UIColor.systemGray4
    }
    
    private func resetCastingStatus() {
        isCurrentlyCasting = false
        castButton.isEnabled = !selectedImages.isEmpty && collectionView.indexPathsForSelectedItems?.first != nil
        castButton.backgroundColor = castButton.isEnabled ? UIColor.systemBlue : UIColor.systemGray4
        statusView.isHidden = true
        activityIndicator.stopAnimating()
    }
    
    // MARK: - Mi Box Connection
    private func connectToMiBox() {
        // Set loading state
        deviceInfoLabel.text = "Connecting to Mi Box..."
        discoverDevicesButton.isEnabled = false
        
        // Try direct connection to Mi Box IP - use the correct IP address
        let miBoxIP = "192.168.0.119"  // Your Mi Box's actual IP
        AndroidTVCastManager.shared.setConnectedTV(ipAddress: miBoxIP)
        
        // Update UI after a short delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.updateDeviceInfo()
            self?.discoverDevicesButton.isEnabled = true
        }
    }
    
    private func performCast() {
        if let selectedIndexPath = collectionView.indexPathsForSelectedItems?.first {
            // Get the selected image
            let selectedImage = selectedImages[selectedIndexPath.item]
            
            // Update UI to show casting is in progress
            isCurrentlyCasting = true
            castButton.isEnabled = false
            castButton.backgroundColor = UIColor.systemGray4
            statusView.isHidden = false
            statusLabel.text = "Preparing to cast image..."
            activityIndicator.startAnimating()
            
            // Cast the image
            AndroidTVCastManager.shared.castImage(selectedImage)
        }
    }
}

// MARK: - UICollectionViewDelegate & DataSource
extension AndroidTVGalleryCastViewController: UICollectionViewDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return selectedImages.count
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "PhotoCell", for: indexPath) as? PhotoCell else {
            return UICollectionViewCell()
        }
        
        cell.configure(with: selectedImages[indexPath.item])
        return cell
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = (collectionView.bounds.width - 20) / 3
        return CGSize(width: width, height: width)
    }
    
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        updateUI()
    }
    
    func collectionView(_ collectionView: UICollectionView, didDeselectItemAt indexPath: IndexPath) {
        updateUI()
    }
}

// MARK: - PHPickerViewControllerDelegate
extension AndroidTVGalleryCastViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        
        guard !results.isEmpty else { return }
        
        // Clear previous selections
        selectedImages.removeAll()
        
        // Process new selections
        let dispatchGroup = DispatchGroup()
        
        for result in results {
            dispatchGroup.enter()
            result.itemProvider.loadObject(ofClass: UIImage.self) { [weak self] object, error in
                defer { dispatchGroup.leave() }
                
                if let image = object as? UIImage {
                    DispatchQueue.main.async {
                        self?.selectedImages.append(image)
                    }
                }
            }
        }
        
        dispatchGroup.notify(queue: .main) { [weak self] in
            self?.collectionView.reloadData()
            self?.updateUI()
        }
    }
}

// MARK: - AndroidTVCastManagerDelegate
extension AndroidTVGalleryCastViewController: AndroidTVCastManagerDelegate {
    func castManagerDidStart() {
        DispatchQueue.main.async { [weak self] in
            self?.statusLabel.text = "Starting local server..."
        }
    }
    
    func castManagerDidStop() {
        DispatchQueue.main.async { [weak self] in
            self?.resetCastingStatus()
        }
    }
    
    func castManager(didEncounterError error: Error) {
        DispatchQueue.main.async { [weak self] in
            self?.statusLabel.text = "Error: \(error.localizedDescription)"
            self?.resetCastingStatus()
            
            let alert = UIAlertController(
                title: "Casting Error",
                message: error.localizedDescription,
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            self?.present(alert, animated: true)
        }
    }
    
    func castManager(didUpdateStatus status: String) {
        DispatchQueue.main.async { [weak self] in
            self?.statusLabel.text = status
            
            // If we got a success message, reset after a delay
            if status.contains("successfully") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    self?.resetCastingStatus()
                }
            }
        }
    }
}

// MARK: - Custom Cell
class PhotoCell: UICollectionViewCell {
    private let imageView: UIImageView = {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 6
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()
    
    override var isSelected: Bool {
        didSet {
            layer.borderWidth = isSelected ? 3 : 0
            layer.borderColor = isSelected ? UIColor.systemBlue.cgColor : nil
        }
    }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        contentView.addSubview(imageView)
        
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])
    }
    
    func configure(with image: UIImage) {
        imageView.image = image
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        imageView.image = nil
        isSelected = false
    }
} 