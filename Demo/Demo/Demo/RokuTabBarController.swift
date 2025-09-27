import UIKit

class RokuTabBarController: UITabBarController {
    
    // MARK: - Properties
    private let rokuPurple = UIColor.rokuPurple
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupTabs()
        setupAppearance()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        // Check if a device is connected
        checkDeviceConnection()
    }
    
    // MARK: - Setup Methods
    private func setupTabs() {
        let remoteVC = RokuRemoteViewController()
        let appsVC = RokuAppsViewController()
        let settingsVC = RokuSettingsViewController()
        
        remoteVC.tabBarItem = UITabBarItem(
            title: "Remote",
            image: UIImage(systemName: "tv"),
            selectedImage: UIImage(systemName: "tv.fill")
        )
        
        appsVC.tabBarItem = UITabBarItem(
            title: "Apps",
            image: UIImage(systemName: "square.grid.2x2"),
            selectedImage: UIImage(systemName: "square.grid.2x2.fill")
        )
        
        settingsVC.tabBarItem = UITabBarItem(
            title: "Settings",
            image: UIImage(systemName: "gear"),
            selectedImage: UIImage(systemName: "gear")
        )
        
        let remoteNav = UINavigationController(rootViewController: remoteVC)
        let appsNav = UINavigationController(rootViewController: appsVC)
        let settingsNav = UINavigationController(rootViewController: settingsVC)
        
        viewControllers = [remoteNav, appsNav, settingsNav]
    }
    
    private func setupAppearance() {
        // Configure tab bar appearance
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = .secondaryBackground
        
        // Configure selected and unselected item colors
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = [.foregroundColor: rokuPurple]
        appearance.stackedLayoutAppearance.selected.iconColor = rokuPurple
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = [.foregroundColor: UIColor.secondaryText]
        appearance.stackedLayoutAppearance.normal.iconColor = UIColor.secondaryText
        
        // Apply appearance
        tabBar.standardAppearance = appearance
        if #available(iOS 15.0, *) {
            tabBar.scrollEdgeAppearance = appearance
        }
        
        // Configure navigation bar appearance
        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithOpaqueBackground()
        navAppearance.backgroundColor = .secondaryBackground
        navAppearance.titleTextAttributes = [.foregroundColor: UIColor.primaryText]
        navAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.primaryText]
        
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
        UINavigationBar.appearance().tintColor = rokuPurple
    }
    
    // MARK: - Device Connection
    private func checkDeviceConnection() {
        // Check if a device is selected and connected
        if RokuDeviceManager.shared.selectedDevice == nil || !RokuDeviceManager.shared.isConnected {
            // No device connected, navigate to discovery page
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                let discoveryVC = RokuDeviceDiscoveryViewController()
                let navController = UINavigationController(rootViewController: discoveryVC)
                navController.modalPresentationStyle = .fullScreen
                self.present(navController, animated: true)
            }
        }
    }
} 