import UIKit

class HelpViewController: UIViewController {
    
    // MARK: - UI Components
    private let scrollView = UIScrollView()
    private let contentView = UIView()
    
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.text = "Help & Support"
        label.font = UIFont.systemFont(ofSize: 24, weight: .bold)
        label.textAlignment = .center
        label.textColor = .customText
        return label
    }()
    
    private let helpSectionsStackView = UIStackView()
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupConstraints()
        setupHelpSections()
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .primaryBackground
        title = "Help"
        
        // Configure scroll view
        scrollView.showsVerticalScrollIndicator = true
        scrollView.showsHorizontalScrollIndicator = false
        
        // Configure stack view
        helpSectionsStackView.axis = .vertical
        helpSectionsStackView.spacing = 20
        helpSectionsStackView.alignment = .fill
        helpSectionsStackView.distribution = .fill
        
        // Add subviews
        [scrollView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        
        scrollView.addSubview(contentView)
        contentView.translatesAutoresizingMaskIntoConstraints = false
        
        [titleLabel, helpSectionsStackView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview($0)
        }
    }
    
    private func setupConstraints() {
        NSLayoutConstraint.activate([
            // Scroll view
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            // Content view
            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
            
            // Title label
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 24),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            
            // Help sections stack view
            helpSectionsStackView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 24),
            helpSectionsStackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            helpSectionsStackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            helpSectionsStackView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -24)
        ])
    }
    
    private func setupHelpSections() {
        // Add help sections
        addHelpSection(
            title: "Connecting to Android TV",
            content: "1. Make sure your Android TV and iOS device are on the same WiFi network.\n2. Enter the IP address of your Android TV in the connection screen.\n3. If prompted, enter the pairing code shown on your TV."
        )
        
        addHelpSection(
            title: "Remote Control Features",
            content: "• Use the directional pad to navigate through menus.\n• The center OK button selects the highlighted item.\n• Volume and media controls work with most Android TV apps.\n• Use the back button to return to the previous screen.\n• The home button takes you to the Android TV home screen."
        )
        
        addHelpSection(
            title: "Troubleshooting Connection Issues",
            content: "• Verify both devices are on the same WiFi network.\n• Restart your Android TV and try connecting again.\n• Check if your Android TV has the latest system updates.\n• Make sure remote control functionality is enabled in your TV settings.\n• Try entering the IP address manually if automatic discovery doesn't work."
        )
        
        addHelpSection(
            title: "Contact Support",
            content: "If you're experiencing issues with the app, please contact our support team at:\n\nsupport@androidtvremote.com\n\nPlease include details about your device model and the issue you're experiencing."
        )
    }
    
    private func addHelpSection(title: String, content: String) {
        let sectionView = UIView()
        sectionView.backgroundColor = .secondaryBackground
        sectionView.layer.cornerRadius = 12
        
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = UIFont.systemFont(ofSize: 18, weight: .semibold)
        titleLabel.textColor = .customText
        titleLabel.numberOfLines = 0
        
        let contentLabel = UILabel()
        contentLabel.text = content
        contentLabel.font = UIFont.systemFont(ofSize: 16, weight: .regular)
        contentLabel.textColor = .secondaryText
        contentLabel.numberOfLines = 0
        
        [titleLabel, contentLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            sectionView.addSubview($0)
        }
        
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: sectionView.topAnchor, constant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: sectionView.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: sectionView.trailingAnchor, constant: -16),
            
            contentLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            contentLabel.leadingAnchor.constraint(equalTo: sectionView.leadingAnchor, constant: 16),
            contentLabel.trailingAnchor.constraint(equalTo: sectionView.trailingAnchor, constant: -16),
            contentLabel.bottomAnchor.constraint(equalTo: sectionView.bottomAnchor, constant: -16)
        ])
        
        helpSectionsStackView.addArrangedSubview(sectionView)
    }
} 