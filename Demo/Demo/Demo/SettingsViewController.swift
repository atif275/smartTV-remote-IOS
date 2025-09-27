import UIKit

class SettingsViewController: UIViewController, UITableViewDelegate, UITableViewDataSource {
    // MARK: - Properties
    private let tableView = UITableView(frame: .zero, style: .grouped)
    private let themeToggleButton = ThemeToggleButton()
    
    // MARK: - Settings Data
    private enum SettingSection: Int, CaseIterable {
        case connection
        case appearance
        case device
        case about
        
        var title: String {
            switch self {
            case .connection: return "Connection"
            case .appearance: return "Appearance"
            case .device: return "Device"
            case .about: return "About"
            }
        }
    }
    
    private enum DeviceSetting: Int, CaseIterable {
        case switchDevice
        
        var title: String {
            switch self {
            case .switchDevice: return "Switch Device"
            }
        }
        
        var detail: String {
            switch self {
            case .switchDevice: return "Go back to device selection"
            }
        }
    }
    
    private enum AppearanceItem: Int, CaseIterable {
        case theme
        case buttonStyle
        case hapticFeedback
        
        var title: String {
            switch self {
            case .theme: return "Theme"
            case .buttonStyle: return "Button Style"
            case .hapticFeedback: return "Haptic Feedback"
            }
        }
    }
    
    private enum ConnectionItem: Int, CaseIterable {
        case autoConnect
        case timeout
        case clearPairing
        
        var title: String {
            switch self {
            case .autoConnect: return "Auto Connect"
            case .timeout: return "Connection Timeout"
            case .clearPairing: return "Clear Pairing Data"
            }
        }
    }
    
    private enum AboutItem: Int, CaseIterable {
        case version
        case help
        case feedback
        
        var title: String {
            switch self {
            case .version: return "App Version"
            case .help: return "Help & Support"
            case .feedback: return "Send Feedback"
            }
        }
    }
    
    // MARK: - Settings State
    private var isAutoConnectEnabled = true
    private var discoveryTimeout = 30
    private var selectedTheme = "System"
    private var selectedButtonStyle = "Default"
    private var isHapticFeedbackEnabled = true
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupTableView()
        
        // Set up navigation bar
        title = "Settings"
        navigationController?.navigationBar.prefersLargeTitles = true
        
        // Add theme toggle to navigation bar
        let themeBarButton = UIBarButtonItem(customView: themeToggleButton)
        navigationItem.rightBarButtonItem = themeBarButton
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .primaryBackground
        
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)
        
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }
    
    private func setupTableView() {
        tableView.delegate = self
        tableView.dataSource = self
        tableView.backgroundColor = .clear
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "SettingsCell")
        tableView.register(SwitchTableViewCell.self, forCellReuseIdentifier: "SwitchCell")
    }
    
    // MARK: - Action Methods
    private func clearPairingData() {
        let alert = UIAlertController(
            title: "Clear Pairing Data",
            message: "Are you sure you want to remove all paired devices? You will need to pair with your Android TV again.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Clear", style: .destructive) { [weak self] _ in
            // Implement clearing pairing data
            self?.showToast(message: "Pairing data cleared successfully")
        })
        
        present(alert, animated: true)
    }
    
    private func showThemeOptions() {
        let alert = UIAlertController(
            title: "Select Theme",
            message: nil,
            preferredStyle: .actionSheet
        )
        
        alert.addAction(UIAlertAction(title: "Light", style: .default) { [weak self] _ in
            self?.selectedTheme = "Light"
            self?.tableView.reloadData()
        })
        
        alert.addAction(UIAlertAction(title: "Dark", style: .default) { [weak self] _ in
            self?.selectedTheme = "Dark"
            self?.tableView.reloadData()
        })
        
        alert.addAction(UIAlertAction(title: "System", style: .default) { [weak self] _ in
            self?.selectedTheme = "System"
            self?.tableView.reloadData()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        present(alert, animated: true)
    }
    
    private func showButtonStyleOptions() {
        let alert = UIAlertController(
            title: "Select Button Style",
            message: nil,
            preferredStyle: .actionSheet
        )
        
        alert.addAction(UIAlertAction(title: "Default", style: .default) { [weak self] _ in
            self?.selectedButtonStyle = "Default"
            self?.tableView.reloadData()
        })
        
        alert.addAction(UIAlertAction(title: "Rounded", style: .default) { [weak self] _ in
            self?.selectedButtonStyle = "Rounded"
            self?.tableView.reloadData()
        })
        
        alert.addAction(UIAlertAction(title: "Pill", style: .default) { [weak self] _ in
            self?.selectedButtonStyle = "Pill"
            self?.tableView.reloadData()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        present(alert, animated: true)
    }
    
    private func showDiscoveryTimeoutOptions() {
        let alert = UIAlertController(
            title: "Discovery Timeout",
            message: "Select how long to wait for device discovery (in seconds)",
            preferredStyle: .actionSheet
        )
        
        [10, 20, 30, 45, 60].forEach { seconds in
            alert.addAction(UIAlertAction(title: "\(seconds) seconds", style: .default) { [weak self] _ in
                self?.discoveryTimeout = seconds
                self?.tableView.reloadData()
            })
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        present(alert, animated: true)
    }
    
    private func showHelpAndSupport() {
        let alert = UIAlertController(
            title: "Help & Support",
            message: "For documentation and support, please visit our website or contact our support team.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Visit Website", style: .default))
        alert.addAction(UIAlertAction(title: "Contact Support", style: .default))
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        present(alert, animated: true)
    }
    
    private func showFeedbackOptions() {
        let alert = UIAlertController(
            title: "Send Feedback",
            message: "How would you like to provide feedback?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Report Issue", style: .default))
        alert.addAction(UIAlertAction(title: "Suggest Feature", style: .default))
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        present(alert, animated: true)
    }
    
    private func showToast(message: String) {
        let toastLabel = UILabel()
        toastLabel.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        toastLabel.textColor = .white
        toastLabel.textAlignment = .center
        toastLabel.font = UIFont.systemFont(ofSize: 14)
        toastLabel.text = message
        toastLabel.alpha = 0
        toastLabel.layer.cornerRadius = 10
        toastLabel.clipsToBounds = true
        toastLabel.translatesAutoresizingMaskIntoConstraints = false
        
        view.addSubview(toastLabel)
        
        NSLayoutConstraint.activate([
            toastLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toastLabel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            toastLabel.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -40),
            toastLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 40)
        ])
        
        UIView.animate(withDuration: 0.3, animations: {
            toastLabel.alpha = 1
        }, completion: { _ in
            UIView.animate(withDuration: 0.3, delay: 2, options: .curveEaseOut, animations: {
                toastLabel.alpha = 0
            }, completion: { _ in
                toastLabel.removeFromSuperview()
            })
        })
    }
    
    // MARK: - UITableViewDataSource
    func numberOfSections(in tableView: UITableView) -> Int {
        return SettingSection.allCases.count
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard let settingsSection = SettingSection(rawValue: section) else { return 0 }
        
        switch settingsSection {
        case .appearance: return AppearanceItem.allCases.count
        case .connection: return ConnectionItem.allCases.count
        case .device: return DeviceSetting.allCases.count
        case .about: return AboutItem.allCases.count
        }
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let section = SettingSection(rawValue: indexPath.section) else {
            return UITableViewCell()
        }
        
        switch section {
        case .appearance:
            guard let item = AppearanceItem(rawValue: indexPath.row) else {
                return UITableViewCell()
            }
            
            switch item {
            case .theme:
                let cell = tableView.dequeueReusableCell(withIdentifier: "SettingsCell", for: indexPath)
                cell.textLabel?.text = item.title
                cell.accessoryType = .disclosureIndicator
                cell.detailTextLabel?.text = selectedTheme
                return cell
            case .buttonStyle:
                let cell = tableView.dequeueReusableCell(withIdentifier: "SettingsCell", for: indexPath)
                cell.textLabel?.text = item.title
                cell.accessoryType = .disclosureIndicator
                cell.detailTextLabel?.text = selectedButtonStyle
                return cell
            case .hapticFeedback:
                let cell = tableView.dequeueReusableCell(withIdentifier: "SwitchCell", for: indexPath) as! SwitchTableViewCell
                cell.configure(with: item.title, isOn: isHapticFeedbackEnabled) { [weak self] isOn in
                    self?.isHapticFeedbackEnabled = isOn
                }
                return cell
            }
            
        case .connection:
            guard let item = ConnectionItem(rawValue: indexPath.row) else {
                return UITableViewCell()
            }
            
            switch item {
            case .autoConnect:
                let cell = tableView.dequeueReusableCell(withIdentifier: "SwitchCell", for: indexPath) as! SwitchTableViewCell
                cell.configure(with: item.title, isOn: isAutoConnectEnabled) { [weak self] isOn in
                    self?.isAutoConnectEnabled = isOn
                }
                return cell
                
            case .timeout:
                let cell = tableView.dequeueReusableCell(withIdentifier: "SettingsCell", for: indexPath)
                cell.textLabel?.text = item.title
                cell.detailTextLabel?.text = "\(discoveryTimeout) seconds"
                cell.accessoryType = .disclosureIndicator
                return cell
            case .clearPairing:
                let cell = tableView.dequeueReusableCell(withIdentifier: "SettingsCell", for: indexPath)
                cell.textLabel?.text = item.title
                cell.accessoryType = .disclosureIndicator
                return cell
            }
            
        case .device:
            guard let item = DeviceSetting(rawValue: indexPath.row) else {
                return UITableViewCell()
            }
            
            let cell = tableView.dequeueReusableCell(withIdentifier: "SettingsCell", for: indexPath)
            cell.textLabel?.text = item.title
            cell.textLabel?.textColor = .systemBlue
            cell.accessoryType = .disclosureIndicator
            return cell
            
        case .about:
            guard let item = AboutItem(rawValue: indexPath.row) else {
                return UITableViewCell()
            }
            
            let cell = tableView.dequeueReusableCell(withIdentifier: "SettingsCell", for: indexPath)
            cell.textLabel?.text = item.title
            
            switch item {
            case .version:
                cell.detailTextLabel?.text = "1.0.0"
                cell.selectionStyle = .none
                cell.accessoryType = .none
                
            case .help:
                cell.accessoryType = .disclosureIndicator
            case .feedback:
                cell.accessoryType = .disclosureIndicator
            }
            
            return cell
        }
        
        return UITableViewCell()
    }
    
    // MARK: - UITableViewDelegate
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard let settingsSection = SettingSection(rawValue: section) else { return nil }
        return settingsSection.title
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        guard let section = SettingSection(rawValue: indexPath.section) else { return }
        
        switch section {
        case .device:
            guard let setting = DeviceSetting(rawValue: indexPath.row) else { return }
            
            switch setting {
            case .switchDevice:
                showSwitchDeviceOptions()
            }
            
        case .appearance:
            guard let setting = AppearanceItem(rawValue: indexPath.row) else { return }
            
            switch setting {
            case .theme:
                showThemeOptions()
            case .buttonStyle:
                showButtonStyleOptions()
            case .hapticFeedback:
                // Handled by switch cell
                break
            }
            
        case .connection:
            guard let setting = ConnectionItem(rawValue: indexPath.row) else { return }
            
            switch setting {
            case .autoConnect:
                // Handled by switch cell
                break
            case .timeout:
                showDiscoveryTimeoutOptions()
            case .clearPairing:
                clearPairingData()
            }
            
        case .about:
            guard let setting = AboutItem(rawValue: indexPath.row) else { return }
            
            switch setting {
            case .version:
                // No action for version
                break
            case .help:
                showHelpAndSupport()
            case .feedback:
                showFeedbackOptions()
            }
        }
    }
    
    // MARK: - Switch Device
    private func showSwitchDeviceOptions() {
        let alertController = UIAlertController(
            title: "Switch Device",
            message: "Do you want to go back to device selection?",
            preferredStyle: .alert
        )
        
        alertController.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        alertController.addAction(UIAlertAction(title: "Switch Device", style: .default) { [weak self] _ in
            self?.goToDeviceSelection()
        })
        
        present(alertController, animated: true)
    }
    
    private func goToDeviceSelection() {
        // Dismiss the current tab bar controller to go back to device selection
        dismiss(animated: true)
    }
}

// MARK: - Switch Table View Cell
class SwitchTableViewCell: UITableViewCell {
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let switchControl = UISwitch()
    private var switchAction: ((Bool) -> Void)?
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    private func setupUI() {
        selectionStyle = .none
        
        titleLabel.font = UIFont.systemFont(ofSize: 16)
        titleLabel.textColor = .primaryText
        
        detailLabel.font = UIFont.systemFont(ofSize: 14)
        detailLabel.textColor = .secondaryText
        detailLabel.numberOfLines = 0
        
        switchControl.addTarget(self, action: #selector(switchValueChanged), for: .valueChanged)
        
        [titleLabel, detailLabel, switchControl].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview($0)
        }
        
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: switchControl.leadingAnchor, constant: -8),
            
            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            detailLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            detailLabel.trailingAnchor.constraint(equalTo: switchControl.leadingAnchor, constant: -8),
            detailLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
            
            switchControl.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            switchControl.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16)
        ])
    }
    
    func configure(with title: String, isOn: Bool, action: @escaping (Bool) -> Void) {
        titleLabel.text = title
        switchControl.isOn = isOn
        switchAction = action
    }
    
    @objc private func switchValueChanged() {
        switchAction?(switchControl.isOn)
    }
} 