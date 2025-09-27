import UIKit
import Photos
import PhotosUI

class RokuGalleryCastViewController: UIViewController {
    
    // MARK: - Properties
    private var selectedImages: [UIImage] = []
    private let maxImageCount = 10
    private var isCurrentlyCasting = false
    
    // MARK: - UI Components
    private lazy var titleLabel: UILabel = {
        let label = UILabel()
        label.text = "Gallery Casting"
        label.font = UIFont.systemFont(ofSize: 22, weight: .bold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var selectPhotosButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Select Photos", for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        button.backgroundColor = UIColor.rokuPurple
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
        layout.minimumInteritemSpacing = 10
        layout.minimumLineSpacing = 10
        
        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.backgroundColor = .systemBackground
        collectionView.delegate = self
        collectionView.dataSource = self
        collectionView.allowsMultipleSelection = false
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.register(ImageCollectionViewCell.self, forCellWithReuseIdentifier: "ImageCell")
        return collectionView
    }()
    
    private lazy var emptyStateLabel: UILabel = {
        let label = UILabel()
        label.text = "Select up to 10 photos to cast"
        label.font = UIFont.systemFont(ofSize: 16, weight: .regular)
        label.textColor = .systemGray
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        label.isHidden = false
        return label
    }()
    
    private lazy var statusView: UIView = {
        let view = UIView()
        view.backgroundColor = .secondarySystemBackground
        view.layer.cornerRadius = 8
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private lazy var statusLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.systemFont(ofSize: 14)
        label.textColor = .secondaryLabel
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
        RokuGalleryCastManager.shared.delegate = self
        
        // Check photo library authorization status
        checkPhotoLibraryPermission()
    }
    
    // MARK: - UI Setup
    private func setupUI() {
        view.backgroundColor = .systemBackground
        
        // Add subviews
        view.addSubview(titleLabel)
        view.addSubview(selectPhotosButton)
        view.addSubview(collectionView)
        view.addSubview(emptyStateLabel)
        view.addSubview(castButton)
        view.addSubview(statusView)
        
        statusView.addSubview(statusLabel)
        statusView.addSubview(activityIndicator)
        
        // Setup constraints
        NSLayoutConstraint.activate([
            // Title label
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            // Select photos button
            selectPhotosButton.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 20),
            selectPhotosButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            selectPhotosButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            selectPhotosButton.heightAnchor.constraint(equalToConstant: 50),
            
            // Collection view
            collectionView.topAnchor.constraint(equalTo: selectPhotosButton.bottomAnchor, constant: 20),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            collectionView.bottomAnchor.constraint(equalTo: castButton.topAnchor, constant: -20),
            
            // Empty state label
            emptyStateLabel.centerXAnchor.constraint(equalTo: collectionView.centerXAnchor),
            emptyStateLabel.centerYAnchor.constraint(equalTo: collectionView.centerYAnchor),
            
            // Cast button
            castButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            castButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            castButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            castButton.heightAnchor.constraint(equalToConstant: 50),
            
            // Status view
            statusView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            statusView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            statusView.bottomAnchor.constraint(equalTo: castButton.topAnchor, constant: -10),
            statusView.heightAnchor.constraint(greaterThanOrEqualToConstant: 40),
            
            // Status label
            statusLabel.topAnchor.constraint(equalTo: statusView.topAnchor, constant: 8),
            statusLabel.leadingAnchor.constraint(equalTo: statusView.leadingAnchor, constant: 16),
            statusLabel.trailingAnchor.constraint(equalTo: activityIndicator.leadingAnchor, constant: -8),
            statusLabel.bottomAnchor.constraint(equalTo: statusView.bottomAnchor, constant: -8),
            
            // Activity indicator
            activityIndicator.centerYAnchor.constraint(equalTo: statusView.centerYAnchor),
            activityIndicator.trailingAnchor.constraint(equalTo: statusView.trailingAnchor, constant: -16),
            activityIndicator.widthAnchor.constraint(equalToConstant: 20),
            activityIndicator.heightAnchor.constraint(equalToConstant: 20)
        ])
    }
    
    // MARK: - Actions
    @objc private func selectPhotosButtonTapped() {
        presentPhotosPicker()
    }
    
    @objc private func castButtonTapped() {
        guard !isCurrentlyCasting else { return }
        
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
            RokuGalleryCastManager.shared.castImage(selectedImage)
        }
    }
    
    // MARK: - Photo Library
    private func checkPhotoLibraryPermission() {
        let status = PHPhotoLibrary.authorizationStatus()
        switch status {
        case .authorized, .limited:
            // We have permission
            break
        case .notDetermined:
            // We need to ask for permission
            PHPhotoLibrary.requestAuthorization { [weak self] _ in
                DispatchQueue.main.async {
                    self?.checkPhotoLibraryPermission()
                }
            }
        case .denied, .restricted:
            // We don't have permission
            let alert = UIAlertController(
                title: "Photo Library Access",
                message: "This app needs access to your photo library to select photos for casting. Please enable access in Settings.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
            alert.addAction(UIAlertAction(title: "Settings", style: .default) { _ in
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            })
            present(alert, animated: true)
        @unknown default:
            break
        }
    }
    
    private func presentPhotosPicker() {
        var configuration = PHPickerConfiguration()
        configuration.selectionLimit = maxImageCount
        configuration.filter = .images
        
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        present(picker, animated: true)
    }
    
    // MARK: - Helper Methods
    private func updateUI() {
        emptyStateLabel.isHidden = !selectedImages.isEmpty
        
        if !isCurrentlyCasting {
            castButton.isEnabled = collectionView.indexPathsForSelectedItems?.first != nil
            castButton.backgroundColor = castButton.isEnabled ? UIColor.rokuPurple : UIColor.systemGray4
        }
    }
    
    private func resetCastingStatus() {
        isCurrentlyCasting = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            self?.statusView.isHidden = true
            self?.activityIndicator.stopAnimating()
            self?.updateUI()
        }
    }
}

// MARK: - UICollectionViewDataSource
extension RokuGalleryCastViewController: UICollectionViewDataSource {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return selectedImages.count
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "ImageCell", for: indexPath) as? ImageCollectionViewCell else {
            return UICollectionViewCell()
        }
        
        cell.configure(with: selectedImages[indexPath.item])
        return cell
    }
}

// MARK: - UICollectionViewDelegate
extension RokuGalleryCastViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        updateUI()
    }
    
    func collectionView(_ collectionView: UICollectionView, didDeselectItemAt indexPath: IndexPath) {
        updateUI()
    }
}

// MARK: - UICollectionViewDelegateFlowLayout
extension RokuGalleryCastViewController: UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = (collectionView.bounds.width - 20) / 3
        return CGSize(width: width, height: width)
    }
}

// MARK: - PHPickerViewControllerDelegate
extension RokuGalleryCastViewController: PHPickerViewControllerDelegate {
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

// MARK: - RokuGalleryCastManagerDelegate
extension RokuGalleryCastViewController: RokuGalleryCastManagerDelegate {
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
                self?.resetCastingStatus()
            }
        }
    }
}

// MARK: - Custom Cell
class ImageCollectionViewCell: UICollectionViewCell {
    private let imageView: UIImageView = {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 8
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()
    
    override var isSelected: Bool {
        didSet {
            updateSelectedState()
        }
    }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupCell()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupCell()
    }
    
    private func setupCell() {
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
        updateSelectedState()
    }
    
    private func updateSelectedState() {
        contentView.layer.borderWidth = isSelected ? 3 : 0
        contentView.layer.borderColor = isSelected ? UIColor.rokuPurple.cgColor : nil
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        imageView.image = nil
        isSelected = false
    }
} 