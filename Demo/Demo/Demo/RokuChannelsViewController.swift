import UIKit

class RokuChannelsViewController: UIViewController {
    
    // MARK: - UI Components
    private let comingSoonView = UIView()
    
    private let comingSoonImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.image = UIImage(systemName: "square.grid.2x2")
        imageView.contentMode = .scaleAspectFit
        imageView.tintColor = .systemPurple
        return imageView
    }()
    
    private let comingSoonLabel: UILabel = {
        let label = UILabel()
        label.text = "Roku Channels Coming Soon"
        label.font = UIFont.systemFont(ofSize: 24, weight: .bold)
        label.textAlignment = .center
        label.textColor = .customText
        return label
    }()
    
    private let descriptionLabel: UILabel = {
        let label = UILabel()
        label.text = "We're working on bringing you access to all your favorite Roku channels. Check back soon!"
        label.font = UIFont.systemFont(ofSize: 16, weight: .regular)
        label.textAlignment = .center
        label.textColor = .secondaryText
        label.numberOfLines = 0
        return label
    }()
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupConstraints()
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .primaryBackground
        title = "Roku Channels"
        
        // Add coming soon view
        comingSoonView.backgroundColor = .secondaryBackground
        comingSoonView.layer.cornerRadius = 16
        comingSoonView.layer.shadowColor = UIColor.black.cgColor
        comingSoonView.layer.shadowOffset = CGSize(width: 0, height: 2)
        comingSoonView.layer.shadowRadius = 6
        comingSoonView.layer.shadowOpacity = 0.1
        
        comingSoonView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(comingSoonView)
        
        [comingSoonImageView, comingSoonLabel, descriptionLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            comingSoonView.addSubview($0)
        }
    }
    
    private func setupConstraints() {
        NSLayoutConstraint.activate([
            // Coming soon view
            comingSoonView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            comingSoonView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            comingSoonView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            comingSoonView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            
            // Coming soon image view
            comingSoonImageView.topAnchor.constraint(equalTo: comingSoonView.topAnchor, constant: 32),
            comingSoonImageView.centerXAnchor.constraint(equalTo: comingSoonView.centerXAnchor),
            comingSoonImageView.widthAnchor.constraint(equalToConstant: 100),
            comingSoonImageView.heightAnchor.constraint(equalToConstant: 100),
            
            // Coming soon label
            comingSoonLabel.topAnchor.constraint(equalTo: comingSoonImageView.bottomAnchor, constant: 24),
            comingSoonLabel.leadingAnchor.constraint(equalTo: comingSoonView.leadingAnchor, constant: 16),
            comingSoonLabel.trailingAnchor.constraint(equalTo: comingSoonView.trailingAnchor, constant: -16),
            
            // Description label
            descriptionLabel.topAnchor.constraint(equalTo: comingSoonLabel.bottomAnchor, constant: 16),
            descriptionLabel.leadingAnchor.constraint(equalTo: comingSoonView.leadingAnchor, constant: 16),
            descriptionLabel.trailingAnchor.constraint(equalTo: comingSoonView.trailingAnchor, constant: -16),
            descriptionLabel.bottomAnchor.constraint(equalTo: comingSoonView.bottomAnchor, constant: -32)
        ])
    }
} 