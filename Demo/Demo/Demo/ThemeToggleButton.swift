import UIKit

class ThemeToggleButton: UIButton {
    private let lightImage = UIImage(systemName: "sun.max.fill")
    private let darkImage = UIImage(systemName: "moon.fill")
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupButton()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupButton() {
        layer.cornerRadius = 20
        backgroundColor = UIColor(named: "ButtonColor") ?? .systemGray5
        tintColor = UIColor(named: "TextColor") ?? .label
        setImage(ThemeManager.shared.isDarkMode ? darkImage : lightImage, for: .normal)
        
        addTarget(self, action: #selector(animateToggle), for: .touchUpInside)
        
        // Add notification observer for theme changes
        NotificationCenter.default.addObserver(self, selector: #selector(updateTheme), name: .themeChanged, object: nil)
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    @objc private func animateToggle() {
        // Toggle the theme
        ThemeManager.shared.isDarkMode = !ThemeManager.shared.isDarkMode
        
        UIView.animate(withDuration: 0.3) {
            self.transform = CGAffineTransform(rotationAngle: .pi)
            self.setImage(ThemeManager.shared.isDarkMode ? self.darkImage : self.lightImage, for: .normal)
        } completion: { _ in
            self.transform = .identity
        }
    }
    
    @objc private func updateTheme() {
        // Update button appearance when theme changes
        backgroundColor = UIColor(named: "ButtonColor") ?? .systemGray5
        tintColor = UIColor(named: "TextColor") ?? .label
        setImage(ThemeManager.shared.isDarkMode ? darkImage : lightImage, for: .normal)
    }
} 