import UIKit

class MainTabBarController: UITabBarController {
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupTabBar()
        setupViewControllers()
    }
    
    private func setupTabBar() {
        tabBar.tintColor = .accentColor
        tabBar.backgroundColor = .secondaryBackground
        tabBar.isTranslucent = false
    }
    
    private func setupViewControllers() {
        // Remote Control Tab
        let remoteVC = RemoteViewController()
        let remoteNav = UINavigationController(rootViewController: remoteVC)
        remoteNav.tabBarItem = UITabBarItem(title: "Remote", image: UIImage(systemName: "tv"), tag: 0)
        
        // Settings Tab
        let settingsVC = SettingsViewController()
        let settingsNav = UINavigationController(rootViewController: settingsVC)
        settingsNav.tabBarItem = UITabBarItem(title: "Settings", image: UIImage(systemName: "gear"), tag: 1)
        
        // Help Tab
        let helpVC = HelpViewController()
        let helpNav = UINavigationController(rootViewController: helpVC)
        helpNav.tabBarItem = UITabBarItem(title: "Help", image: UIImage(systemName: "questionmark.circle"), tag: 2)
        
        // Set view controllers
        viewControllers = [remoteNav, settingsNav, helpNav]
    }
} 