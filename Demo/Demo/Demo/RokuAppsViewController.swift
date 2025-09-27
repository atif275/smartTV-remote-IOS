import UIKit

class RokuAppsViewController: UIViewController {
    
    // MARK: - UI Components
    private let collectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 16
        layout.minimumLineSpacing = 16
        layout.sectionInset = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        
        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.backgroundColor = .primaryBackground
        collectionView.register(RokuAppCell.self, forCellWithReuseIdentifier: "AppCell")
        return collectionView
    }()
    
    private let activityIndicator = UIActivityIndicatorView(style: .large)
    private let statusLabel = UILabel()
    
    // MARK: - Properties
    private var apps: [RokuApp] = []
    private let rokuPurple = UIColor.rokuPurple
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupCollectionView()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        // Check if a device is connected and load apps
        if RokuDeviceManager.shared.selectedDevice != nil && RokuDeviceManager.shared.isConnected {
            loadApps()
        } else {
            // No device connected, show message
            statusLabel.text = "No device connected. Please connect to a Roku device to view apps."
            
            // Show an alert
            let alert = UIAlertController(
                title: "No Device Connected",
                message: "Please connect to a Roku device to view apps.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "Connect", style: .default) { [weak self] _ in
                let discoveryVC = RokuDeviceDiscoveryViewController()
                self?.navigationController?.pushViewController(discoveryVC, animated: true)
            })
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
            present(alert, animated: true)
        }
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .primaryBackground
        title = "Apps"
        
        // Configure status label
        statusLabel.font = UIFont.systemFont(ofSize: 16)
        statusLabel.textColor = .secondaryText
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        
        // Configure activity indicator
        activityIndicator.hidesWhenStopped = true
        activityIndicator.color = rokuPurple
        
        // Add subviews
        [collectionView, activityIndicator, statusLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        
        // Set up constraints
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            
            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            
            statusLabel.topAnchor.constraint(equalTo: activityIndicator.bottomAnchor, constant: 16),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20)
        ])
    }
    
    private func setupCollectionView() {
        collectionView.delegate = self
        collectionView.dataSource = self
    }
    
    // MARK: - Data Loading
    private func loadApps() {
        guard let device = RokuDeviceManager.shared.selectedDevice else {
            statusLabel.text = "No device connected"
            return
        }
        
        activityIndicator.startAnimating()
        statusLabel.text = "Loading apps..."
        
        // Query the Roku device for installed apps
        let urlString = "http://\(device.ipAddress):8060/query/apps"
        guard let url = URL(string: urlString) else {
            statusLabel.text = "Invalid URL"
            activityIndicator.stopAnimating()
            return
        }
        
        let task = URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                self.activityIndicator.stopAnimating()
                
                if let error = error {
                    self.statusLabel.text = "Error loading apps: \(error.localizedDescription)"
                    return
                }
                
                guard let data = data,
                      let xmlString = String(data: data, encoding: .utf8) else {
                    self.statusLabel.text = "Invalid response from device"
                    return
                }
                
                // Parse the XML response to get app information
                self.parseAppsFromXML(xmlString)
            }
        }
        
        task.resume()
    }
    
    private func parseAppsFromXML(_ xmlString: String) {
        apps.removeAll()
        
        // Find all app elements in the XML
        let pattern = "<app id=\"(.*?)\" type=\"(.*?)\" version=\"(.*?)\">(.*?)</app>"
        let regex = try? NSRegularExpression(pattern: pattern)
        
        if let matches = regex?.matches(in: xmlString, range: NSRange(xmlString.startIndex..., in: xmlString)) {
            for match in matches {
                if let idRange = Range(match.range(at: 1), in: xmlString),
                   let typeRange = Range(match.range(at: 2), in: xmlString),
                   let versionRange = Range(match.range(at: 3), in: xmlString),
                   let nameRange = Range(match.range(at: 4), in: xmlString) {
                    
                    let app = RokuApp(
                        id: String(xmlString[idRange]),
                        name: String(xmlString[nameRange]),
                        type: String(xmlString[typeRange]),
                        version: String(xmlString[versionRange])
                    )
                    apps.append(app)
                }
            }
        }
        
        if apps.isEmpty {
            statusLabel.text = "No apps found"
        } else {
            statusLabel.text = "Found \(apps.count) apps"
            collectionView.reloadData()
        }
    }
    
    // MARK: - App Launching
    private func launchApp(_ app: RokuApp) {
        guard let device = RokuDeviceManager.shared.selectedDevice else { return }
        
        let urlString = "http://\(device.ipAddress):8060/launch/\(app.id)"
        guard let url = URL(string: urlString) else { return }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        
        let task = URLSession.shared.dataTask(with: request) { [weak self] _, response, error in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                if let error = error {
                    self.showAlert(title: "Error", message: "Failed to launch app: \(error.localizedDescription)")
                    return
                }
                
                if let httpResponse = response as? HTTPURLResponse {
                    if httpResponse.statusCode == 200 {
                        self.showAlert(title: "Success", message: "Launching \(app.name)...")
                    } else {
                        self.showAlert(title: "Error", message: "Failed to launch app. Status code: \(httpResponse.statusCode)")
                    }
                }
            }
        }
        
        task.resume()
    }
    
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - UICollectionViewDataSource
extension RokuAppsViewController: UICollectionViewDataSource {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return apps.count
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "AppCell", for: indexPath) as! RokuAppCell
        let app = apps[indexPath.item]
        cell.configure(with: app)
        return cell
    }
}

// MARK: - UICollectionViewDelegateFlowLayout
extension RokuAppsViewController: UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = (collectionView.bounds.width - 48) / 3 // 3 items per row with 16pt spacing
        return CGSize(width: width, height: width * 1.2)
    }
}

// MARK: - UICollectionViewDelegate
extension RokuAppsViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let app = apps[indexPath.item]
        launchApp(app)
    }
}

// MARK: - RokuApp Model
struct RokuApp {
    let id: String
    let name: String
    let type: String
    let version: String
}

// MARK: - RokuAppCell
class RokuAppCell: UICollectionViewCell {
    private let containerView = UIView()
    private let appIconView = UIImageView()
    private let appNameLabel = UILabel()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupCell()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupCell() {
        backgroundColor = .clear
        
        // Configure container view
        containerView.backgroundColor = .secondaryBackground
        containerView.layer.cornerRadius = 12
        containerView.layer.shadowColor = UIColor.black.cgColor
        containerView.layer.shadowOpacity = 0.1
        containerView.layer.shadowOffset = CGSize(width: 0, height: 2)
        containerView.layer.shadowRadius = 4
        
        // Configure icon view
        appIconView.image = UIImage(systemName: "app.fill")
        appIconView.contentMode = .scaleAspectFit
        appIconView.tintColor = UIColor.rokuPurple
        
        // Configure name label
        appNameLabel.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        appNameLabel.textColor = .primaryText
        appNameLabel.textAlignment = .center
        appNameLabel.numberOfLines = 2
        
        // Add subviews
        [containerView, appIconView, appNameLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        
        contentView.addSubview(containerView)
        containerView.addSubview(appIconView)
        containerView.addSubview(appNameLabel)
        
        // Set up constraints
        NSLayoutConstraint.activate([
            containerView.topAnchor.constraint(equalTo: contentView.topAnchor),
            containerView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            containerView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            containerView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            
            appIconView.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 16),
            appIconView.centerXAnchor.constraint(equalTo: containerView.centerXAnchor),
            appIconView.widthAnchor.constraint(equalToConstant: 40),
            appIconView.heightAnchor.constraint(equalToConstant: 40),
            
            appNameLabel.topAnchor.constraint(equalTo: appIconView.bottomAnchor, constant: 8),
            appNameLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 8),
            appNameLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -8),
            appNameLabel.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -16)
        ])
    }
    
    func configure(with app: RokuApp) {
        appNameLabel.text = app.name
    }
} 