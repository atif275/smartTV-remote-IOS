import UIKit

class LinkCastViewController: UIViewController {
    
    // MARK: - Properties
    private let categories = [
        "YouTube", 
        "Browse & Cast", 
        "Screen Mirror", 
        "Photos & Videos", 
        "Music", 
        "Live Camera",
        "Link Input & Cast",
        "Group Casting",
        "Shared Queue"
    ]
    
    // MARK: - UI Components
    private lazy var titleLabel: UILabel = {
        let label = UILabel()
        label.text = "Link Cast"
        label.font = UIFont.systemFont(ofSize: 24, weight: .bold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var subtitleLabel: UILabel = {
        let label = UILabel()
        label.text = "Select a content type to cast"
        label.font = UIFont.systemFont(ofSize: 16)
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private lazy var gridContainerView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    // MARK: - Lifecycle Methods
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }
    
    // MARK: - Setup Methods
    private func setupUI() {
        view.backgroundColor = .systemBackground
        
        // Add subviews
        view.addSubview(titleLabel)
        view.addSubview(subtitleLabel)
        view.addSubview(gridContainerView)
        
        // Setup constraints for labels
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 10),
            subtitleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            subtitleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            
            gridContainerView.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 30),
            gridContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            gridContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            gridContainerView.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20)
        ])
        
        // Setup grid
        setupCategoryGrid()
    }
    
    private func setupCategoryGrid() {
        // Calculate dimensions
        let screenWidth = UIScreen.main.bounds.width
        let containerWidth = screenWidth - 40  // 20pt padding on each side
        let columns = 2
        let padding: CGFloat = 15
        let availableWidth = containerWidth - (CGFloat(columns - 1) * padding)
        let itemWidth = availableWidth / CGFloat(columns)
        let itemHeight: CGFloat = 120
        
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        
        // Create boxes
        for (index, category) in categories.enumerated() {
            let boxView = createCategoryBox(title: category, iconName: getIconName(for: category))
            
            // Calculate position
            let column = index % columns
            let row = index / columns
            
            currentX = CGFloat(column) * (itemWidth + padding)
            currentY = CGFloat(row) * (itemHeight + padding)
            
            boxView.frame = CGRect(x: currentX, y: currentY, width: itemWidth, height: itemHeight)
            gridContainerView.addSubview(boxView)
        }
        
        // Set container height based on content
        let rows = Int(ceil(Double(categories.count) / Double(columns)))
        let containerHeight = CGFloat(rows) * itemHeight + CGFloat(rows - 1) * padding
        
        NSLayoutConstraint.activate([
            gridContainerView.heightAnchor.constraint(equalToConstant: containerHeight)
        ])
    }
    
    private func createCategoryBox(title: String, iconName: String) -> UIView {
        let boxView = UIView()
        boxView.backgroundColor = .secondarySystemBackground
        boxView.layer.cornerRadius = 12
        
        // Add shadow
        boxView.layer.shadowColor = UIColor.black.cgColor
        boxView.layer.shadowOffset = CGSize(width: 0, height: 2)
        boxView.layer.shadowRadius = 4
        boxView.layer.shadowOpacity = 0.1
        
        // Create icon image view
        let iconImageView = UIImageView()
        iconImageView.image = UIImage(systemName: iconName)
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.tintColor = .systemBlue
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        
        // Create title label
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        
        // Add subviews
        boxView.addSubview(iconImageView)
        boxView.addSubview(titleLabel)
        
        // Setup constraints
        NSLayoutConstraint.activate([
            iconImageView.centerXAnchor.constraint(equalTo: boxView.centerXAnchor),
            iconImageView.topAnchor.constraint(equalTo: boxView.topAnchor, constant: 20),
            iconImageView.widthAnchor.constraint(equalToConstant: 40),
            iconImageView.heightAnchor.constraint(equalToConstant: 40),
            
            titleLabel.centerXAnchor.constraint(equalTo: boxView.centerXAnchor),
            titleLabel.topAnchor.constraint(equalTo: iconImageView.bottomAnchor, constant: 10),
            titleLabel.leadingAnchor.constraint(equalTo: boxView.leadingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(equalTo: boxView.trailingAnchor, constant: -8)
        ])
        
        // Add tap gesture
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(categoryBoxTapped(_:)))
        boxView.addGestureRecognizer(tapGesture)
        boxView.isUserInteractionEnabled = true
        boxView.tag = categories.firstIndex(of: title) ?? 0
        
        return boxView
    }
    
    private func getIconName(for category: String) -> String {
        switch category {
        case "YouTube":
            return "play.rectangle.fill"
        case "Browse & Cast":
            return "safari.fill"
        case "Screen Mirror":
            return "rectangle.on.rectangle.fill"
        case "Photos & Videos":
            return "photo.fill"
        case "Music":
            return "music.note"
        case "Live Camera":
            return "camera.fill"
        case "Link Input & Cast":
            return "link.circle.fill"
        case "Group Casting":
            return "person.3.fill"
        case "Shared Queue":
            return "list.bullet.clipboard.fill"
        default:
            return "questionmark.circle.fill"
        }
    }
    
    @objc private func categoryBoxTapped(_ sender: UITapGestureRecognizer) {
        guard let tag = sender.view?.tag, tag < categories.count else { return }
        
        let category = categories[tag]
        
        // Handle browser-based categories
        if category == "YouTube" {
            if let url = URL(string: "https://www.youtube.com") {
                let browserVC = WebBrowserViewController(url: url, title: "YouTube")
                navigationController?.pushViewController(browserVC, animated: true)
            }
            return
        } else if category == "Browse & Cast" {
            let browserVC = BrowseViewController()
            navigationController?.pushViewController(browserVC, animated: true)
            return
        } else if category == "Link Input & Cast" {
            let linkInputVC = LinkInputViewController()
            navigationController?.pushViewController(linkInputVC, animated: true)
            return
        } else if category == "Group Casting" {
            let groupCastingVC = GroupCastingViewController()
            navigationController?.pushViewController(groupCastingVC, animated: true)
            return
        } else if category == "Shared Queue" {
            let sharedQueueVC = CastingConnectionModelViewController()
            // Use the shared instance
            sharedQueueVC.setSharedQueueViewController(SharedQueueViewController.shared)
            navigationController?.pushViewController(sharedQueueVC, animated: true)
            return
        }
        
        // Show "Coming Soon" alert for other categories
        let alert = UIAlertController(
            title: category,
            message: "This feature will be implemented in a future version.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
} 