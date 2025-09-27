import UIKit

class RokuSettingsViewController: UIViewController {
    
    // MARK: - UI Components
    private let tableView: UITableView = {
        let tableView = UITableView(frame: .zero, style: .insetGrouped)
        tableView.backgroundColor = .primaryBackground
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Cell")
        return tableView
    }()
    
    private let deviceInfoView = UIView()
    private let deviceNameLabel = UILabel()
    private let deviceModelLabel = UILabel()
    private let deviceIPLabel = UILabel()
    private let connectionStatusView = UIView()
    
    // MARK: - Properties
    private let rokuPurple = UIColor.rokuPurple
    
    private enum Section: Int, CaseIterable {
        case deviceInfo
        case deviceControl
        case appSettings
    }
    
    private enum DeviceControlRow: Int, CaseIterable {
        case restart
        case powerOff
    }
    
    private enum AppSettingsRow: Int, CaseIterable {
        case switchDevice
        case switchToAndroidTV
    }
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupTableView()
        updateDeviceInfo()
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .primaryBackground
        title = "Settings"
        
        // Configure device info view
        deviceInfoView.backgroundColor = .secondaryBackground
        deviceInfoView.layer.cornerRadius = 12
        
        deviceNameLabel.font = UIFont.boldSystemFont(ofSize: 18)
        deviceNameLabel.textColor = .primaryText
        
        deviceModelLabel.font = UIFont.systemFont(ofSize: 14)
        deviceModelLabel.textColor = .secondaryText
        
        deviceIPLabel.font = UIFont.systemFont(ofSize: 14)
        deviceIPLabel.textColor = .secondaryText
        
        connectionStatusView.layer.cornerRadius = 6
        
        [deviceNameLabel, deviceModelLabel, deviceIPLabel, connectionStatusView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            deviceInfoView.addSubview($0)
        }
        
        // Add subviews
        [tableView, deviceInfoView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        
        // Set up constraints
        NSLayoutConstraint.activate([
            deviceInfoView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            deviceInfoView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            deviceInfoView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            connectionStatusView.topAnchor.constraint(equalTo: deviceInfoView.topAnchor, constant: 16),
            connectionStatusView.trailingAnchor.constraint(equalTo: deviceInfoView.trailingAnchor, constant: -16),
            connectionStatusView.widthAnchor.constraint(equalToConstant: 12),
            connectionStatusView.heightAnchor.constraint(equalToConstant: 12),
            
            deviceNameLabel.topAnchor.constraint(equalTo: deviceInfoView.topAnchor, constant: 16),
            deviceNameLabel.leadingAnchor.constraint(equalTo: deviceInfoView.leadingAnchor, constant: 16),
            deviceNameLabel.trailingAnchor.constraint(equalTo: connectionStatusView.leadingAnchor, constant: -16),
            
            deviceModelLabel.topAnchor.constraint(equalTo: deviceNameLabel.bottomAnchor, constant: 8),
            deviceModelLabel.leadingAnchor.constraint(equalTo: deviceInfoView.leadingAnchor, constant: 16),
            deviceModelLabel.trailingAnchor.constraint(equalTo: deviceInfoView.trailingAnchor, constant: -16),
            
            deviceIPLabel.topAnchor.constraint(equalTo: deviceModelLabel.bottomAnchor, constant: 4),
            deviceIPLabel.leadingAnchor.constraint(equalTo: deviceInfoView.leadingAnchor, constant: 16),
            deviceIPLabel.trailingAnchor.constraint(equalTo: deviceInfoView.trailingAnchor, constant: -16),
            deviceIPLabel.bottomAnchor.constraint(equalTo: deviceInfoView.bottomAnchor, constant: -16),
            
            tableView.topAnchor.constraint(equalTo: deviceInfoView.bottomAnchor, constant: 20),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
    }
    
    private func setupTableView() {
        tableView.delegate = self
        tableView.dataSource = self
    }
    
    private func updateDeviceInfo() {
        if let device = RokuDeviceManager.shared.selectedDevice {
            deviceNameLabel.text = device.name
            deviceModelLabel.text = device.model
            deviceIPLabel.text = device.ipAddress
            connectionStatusView.backgroundColor = RokuDeviceManager.shared.isConnected ? .systemGreen : .systemRed
        }
    }
    
    // MARK: - Device Control Methods
    private func restartDevice() {
        guard let device = RokuDeviceManager.shared.selectedDevice else { return }
        
        let urlString = "http://\(device.ipAddress):8060/system/restart"
        guard let url = URL(string: urlString) else { return }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        
        let task = URLSession.shared.dataTask(with: request) { [weak self] _, response, error in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                if let error = error {
                    self.showAlert(title: "Error", message: "Failed to restart device: \(error.localizedDescription)")
                    return
                }
                
                if let httpResponse = response as? HTTPURLResponse {
                    if httpResponse.statusCode == 200 {
                        self.showAlert(title: "Success", message: "Device is restarting...")
                    } else {
                        self.showAlert(title: "Error", message: "Failed to restart device. Status code: \(httpResponse.statusCode)")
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

// MARK: - UITableViewDataSource
extension RokuSettingsViewController: UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int {
        return Section.allCases.count
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .deviceInfo:
            return 0 // Device info is shown in the custom view above
        case .deviceControl:
            return DeviceControlRow.allCases.count
        case .appSettings:
            return AppSettingsRow.allCases.count
        case .none:
            return 0
        }
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Cell", for: indexPath)
        cell.backgroundColor = .secondaryBackground
        cell.textLabel?.textColor = .primaryText
        
        switch Section(rawValue: indexPath.section) {
        case .deviceControl:
            switch DeviceControlRow(rawValue: indexPath.row) {
            case .restart:
                cell.textLabel?.text = "Restart Device"
                cell.imageView?.image = UIImage(systemName: "arrow.clockwise")
                cell.imageView?.tintColor = rokuPurple
            case .powerOff:
                cell.textLabel?.text = "Power Off"
                cell.imageView?.image = UIImage(systemName: "power")
                cell.imageView?.tintColor = .systemRed
            case .none:
                break
            }
            
        case .appSettings:
            switch AppSettingsRow(rawValue: indexPath.row) {
            case .switchDevice:
                cell.textLabel?.text = "Switch Roku Device"
                cell.imageView?.image = UIImage(systemName: "arrow.triangle.2.circlepath")
                cell.imageView?.tintColor = rokuPurple
            case .switchToAndroidTV:
                cell.textLabel?.text = "Switch to Android TV"
                cell.imageView?.image = UIImage(systemName: "tv")
                cell.imageView?.tintColor = UIColor.androidGreen
            case .none:
                break
            }
            
        default:
            break
        }
        
        return cell
    }
}

// MARK: - UITableViewDelegate
extension RokuSettingsViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        switch Section(rawValue: indexPath.section) {
        case .deviceControl:
            switch DeviceControlRow(rawValue: indexPath.row) {
            case .restart:
                let alert = UIAlertController(
                    title: "Restart Device",
                    message: "Are you sure you want to restart your Roku device?",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
                alert.addAction(UIAlertAction(title: "Restart", style: .destructive) { [weak self] _ in
                    self?.restartDevice()
                })
                present(alert, animated: true)
                
            case .powerOff:
                let alert = UIAlertController(
                    title: "Power Off",
                    message: "Are you sure you want to power off your Roku device?",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
                alert.addAction(UIAlertAction(title: "Power Off", style: .destructive) { [weak self] _ in
                    RokuDeviceManager.shared.sendKeyPress(.powerOff)
                })
                present(alert, animated: true)
                
            case .none:
                break
            }
            
        case .appSettings:
            switch AppSettingsRow(rawValue: indexPath.row) {
            case .switchDevice:
                let discoveryVC = RokuDeviceDiscoveryViewController()
                navigationController?.pushViewController(discoveryVC, animated: true)
            case .switchToAndroidTV:
                // Switch to Android TV
                let deviceSelectionVC = DeviceSelectionViewController()
                deviceSelectionVC.modalPresentationStyle = .fullScreen
                present(deviceSelectionVC, animated: true) {
                    // This will dismiss the entire Roku tab bar controller
                    if let presentingVC = self.presentingViewController {
                        presentingVC.dismiss(animated: false, completion: nil)
                    }
                }
            case .none:
                break
            }
            
        default:
            break
        }
    }
} 