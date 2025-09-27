//
//  Colors.swift
//  Demo
//
//  Created by ATIF HANIF on 2025-02-13.
//

import UIKit

class ThemeManager {
    static let shared = ThemeManager()
    var isDarkMode: Bool = false {
        didSet {
            NotificationCenter.default.post(name: .themeChanged, object: nil)
        }
    }
}

extension Notification.Name {
    static let themeChanged = Notification.Name("themeChanged")
}

// This extension is deprecated and will be removed in a future update
// Please use the named colors from the asset catalog instead
extension UIColor {
    @available(*, deprecated, message: "Use PrimaryBackground color from asset catalog instead")
    static var customBackground: UIColor {
        return ThemeManager.shared.isDarkMode ? 
            UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1.0) : 
            .white
    }
    
    // The following properties have been commented out to avoid conflicts
    // with the color extensions in UIComponents.swift
    
    // static var customText: UIColor {
    //     return ThemeManager.shared.isDarkMode ? .white : .black
    // }
    
    // static var customButton: UIColor {
    //     return ThemeManager.shared.isDarkMode ? 
    //         UIColor(red: 0.2, green: 0.2, blue: 0.22, alpha: 1.0) : 
    //         UIColor(red: 0.95, green: 0.95, blue: 0.97, alpha: 1.0)
    // }
}
