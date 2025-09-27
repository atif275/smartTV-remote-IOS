import Foundation

struct RokuDevice: Identifiable, Equatable {
    let id = UUID()
    let ipAddress: String
    let port: Int
    var name: String = "Roku Device"
    var model: String = "Unknown"
    var serialNumber: String = ""
    
    var baseURL: URL? {
        return URL(string: "http://\(ipAddress):\(port)")
    }
    
    static func == (lhs: RokuDevice, rhs: RokuDevice) -> Bool {
        return lhs.ipAddress == rhs.ipAddress
    }
} 