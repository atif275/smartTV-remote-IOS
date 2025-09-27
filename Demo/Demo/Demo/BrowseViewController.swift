import UIKit
import WebKit

class BrowseViewController: UIViewController {
    
    // MARK: - UI Components
    private lazy var urlTextField: UITextField = {
        let textField = UITextField()
        textField.placeholder = "Enter a URL (e.g., https://www.google.com)"
        textField.borderStyle = .roundedRect
        textField.clearButtonMode = .whileEditing
        textField.keyboardType = .URL
        textField.returnKeyType = .go
        textField.autocapitalizationType = .none
        textField.autocorrectionType = .no
        textField.delegate = self
        textField.translatesAutoresizingMaskIntoConstraints = false
        return textField
    }()
    
    private lazy var goButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Go", for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(goButtonTapped), for: .touchUpInside)
        return button
    }()
    
    private lazy var popularSitesLabel: UILabel = {
        let label = UILabel()
        label.text = "Popular Sites"
        label.font = UIFont.systemFont(ofSize: 18, weight: .medium)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var sitesStackView: UIStackView = {
        let stackView = UIStackView()
        stackView.axis = .vertical
        stackView.spacing = 10
        stackView.distribution = .fillEqually
        stackView.translatesAutoresizingMaskIntoConstraints = false
        return stackView
    }()
    
    // MARK: - Popular Sites
    private let popularSites = [
        ("Google", "https://www.google.com"),
        ("YouTube", "https://www.youtube.com"),
        ("Netflix", "https://www.netflix.com"),
        ("Disney+", "https://www.disneyplus.com"),
        ("Hulu", "https://www.hulu.com")
    ]
    
    // MARK: - Lifecycle Methods
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        urlTextField.becomeFirstResponder()
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        title = "Browse & Cast"
        view.backgroundColor = .systemBackground
        
        // Add UI components
        view.addSubview(urlTextField)
        view.addSubview(goButton)
        view.addSubview(popularSitesLabel)
        view.addSubview(sitesStackView)
        
        // Setup constraints
        NSLayoutConstraint.activate([
            urlTextField.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            urlTextField.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            urlTextField.trailingAnchor.constraint(equalTo: goButton.leadingAnchor, constant: -10),
            
            goButton.centerYAnchor.constraint(equalTo: urlTextField.centerYAnchor),
            goButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            goButton.widthAnchor.constraint(equalToConstant: 50),
            
            popularSitesLabel.topAnchor.constraint(equalTo: urlTextField.bottomAnchor, constant: 30),
            popularSitesLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            popularSitesLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            sitesStackView.topAnchor.constraint(equalTo: popularSitesLabel.bottomAnchor, constant: 15),
            sitesStackView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            sitesStackView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20)
        ])
        
        // Add popular sites buttons
        setupPopularSites()
    }
    
    private func setupPopularSites() {
        for (siteName, _) in popularSites {
            let siteButton = UIButton(type: .system)
            siteButton.setTitle(siteName, for: .normal)
            siteButton.contentHorizontalAlignment = .left
            siteButton.tag = popularSites.firstIndex(where: { $0.0 == siteName }) ?? 0
            siteButton.titleLabel?.font = UIFont.systemFont(ofSize: 16)
            siteButton.addTarget(self, action: #selector(popularSiteTapped(_:)), for: .touchUpInside)
            
            sitesStackView.addArrangedSubview(siteButton)
        }
    }
    
    // MARK: - Navigation
    private func navigateToURL(_ urlString: String) {
        var finalURLString = urlString
        
        // Add https:// if needed
        if !urlString.lowercased().hasPrefix("http://") && !urlString.lowercased().hasPrefix("https://") {
            finalURLString = "https://" + urlString
        }
        
        guard let url = URL(string: finalURLString) else {
            let alert = UIAlertController(
                title: "Invalid URL",
                message: "Please enter a valid URL",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        // Navigate to the browser with the URL
        let browserVC = WebBrowserViewController(url: url, title: url.host ?? "Browse")
        navigationController?.pushViewController(browserVC, animated: true)
    }
    
    // MARK: - Button Actions
    @objc private func goButtonTapped() {
        guard let urlText = urlTextField.text, !urlText.isEmpty else { return }
        navigateToURL(urlText)
    }
    
    @objc private func popularSiteTapped(_ sender: UIButton) {
        let index = sender.tag
        guard index < popularSites.count else { return }
        
        let (_, urlString) = popularSites[index]
        navigateToURL(urlString)
    }
}

// MARK: - UITextFieldDelegate
extension BrowseViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        goButtonTapped()
        return true
    }
} 