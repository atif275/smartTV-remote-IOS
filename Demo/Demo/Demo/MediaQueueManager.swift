import Foundation
import GoogleCast
import UIKit
import AVFoundation
import GCDWebServer

protocol MediaQueueManagerDelegate: AnyObject {
    func queueDidUpdate(itemCount: Int)
    func currentItemDidChange(index: Int, total: Int)
    func slideshowStateDidChange(isPlaying: Bool)
    func castingDidSucceed()
    func castingDidFail(error: String)
}

class MediaQueueManager: NSObject {
    static let shared = MediaQueueManager()
    
    // MARK: - Properties
    weak var delegate: MediaQueueManagerDelegate?
    var castSession: GCKSession? {
        didSet {
            if castSession == nil {
                stopSlideshow()
            }
        }
    }
    
    private var queue: [MediaItem] = []
    private var currentIndex: Int = 0
    private var slideshowTimer: Timer?
    private let slideshowInterval: TimeInterval = 5.0
    private(set) var isPlaying: Bool = false
    private let webServer = GCDWebServer()
    
    override init() {
        super.init()
        setupWebServer()
    }
    
    deinit {
        stopWebServer()
    }
    
    private func setupWebServer() {
        webServer.addGETHandler(forBasePath: "/",
                              directoryPath: NSTemporaryDirectory(),
                              indexFilename: nil,
                              cacheAge: 3600,
                              allowRangeRequests: true)
    }
    
    private func startWebServer() throws {
        if !webServer.isRunning {
            try webServer.start(options: [
                GCDWebServerOption_Port: 8080,
                GCDWebServerOption_BindToLocalhost: false
            ])
        }
    }
    
    private func stopWebServer() {
        if webServer.isRunning {
            webServer.stop()
        }
    }
    
    // MARK: - Media Queue Management
    func addToQueue(image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.8) else { return }
        
        // Create temporary URL for the image
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
        try? data.write(to: tempURL)
        
        let item = MediaItem(type: .photo,
                           url: tempURL,
                           metadata: createMetadata(title: "Photo \(queue.count + 1)"),
                           duration: slideshowInterval)
        
        queue.append(item)
        delegate?.queueDidUpdate(itemCount: queue.count)
    }
    
    func addToQueue(videoURL: URL) {
        let asset = AVAsset(url: videoURL)
        let duration = CMTimeGetSeconds(asset.duration)
        
        let item = MediaItem(type: .video,
                           url: videoURL,
                           metadata: createMetadata(title: "Video \(queue.count + 1)"),
                           duration: duration)
        
        queue.append(item)
        delegate?.queueDidUpdate(itemCount: queue.count)
    }
    
    func clearQueue() {
        stopSlideshow()
        queue.removeAll()
        currentIndex = 0
        delegate?.queueDidUpdate(itemCount: 0)
    }
    
    // MARK: - Playback Control
    func playFromIndex(_ index: Int) {
        guard index >= 0, index < queue.count else { return }
        currentIndex = index
        castCurrentItem()
    }
    
    func next() {
        let nextIndex = (currentIndex + 1) % queue.count
        playFromIndex(nextIndex)
    }
    
    func previous() {
        let previousIndex = currentIndex == 0 ? queue.count - 1 : currentIndex - 1
        playFromIndex(previousIndex)
    }
    
    // MARK: - Slideshow Control
    func startSlideshow() {
        guard !queue.isEmpty else { return }
        
        isPlaying = true
        delegate?.slideshowStateDidChange(isPlaying: true)
        
        // Start with current item if not already playing
        if slideshowTimer == nil {
            castCurrentItem()
        }
        
        // Schedule next items
        slideshowTimer = Timer.scheduledTimer(withTimeInterval: queue[currentIndex].duration, repeats: false) { [weak self] _ in
            self?.next()
        }
    }
    
    func stopSlideshow() {
        slideshowTimer?.invalidate()
        slideshowTimer = nil
        isPlaying = false
        delegate?.slideshowStateDidChange(isPlaying: false)
    }
    
    // MARK: - Private Methods
    private func castCurrentItem() {
        guard currentIndex < queue.count,
              let castSession = castSession else {
            return
        }
        
        let item = queue[currentIndex]
        
        do {
            // Start the web server if not running
            try startWebServer()
            
            // Get the local IP address
            guard let localIP = getLocalIPAddress() else {
                delegate?.castingDidFail(error: "Could not determine local IP address")
                return
            }
            
            // Create the media URL
            let urlString = "http://\(localIP):8080/\(item.url.lastPathComponent)"
            guard let mediaURL = URL(string: urlString) else {
                delegate?.castingDidFail(error: "Invalid media URL")
                return
            }
            
            // Create media information with explicit content type
            let mediaInfoBuilder = GCKMediaInformationBuilder(contentURL: mediaURL)
            
            // Explicitly set stream type and content type for proper handling
            if item.type == .photo {
                mediaInfoBuilder.streamType = .none
                mediaInfoBuilder.contentType = "image/jpeg"
            } else {
                mediaInfoBuilder.streamType = .buffered
                mediaInfoBuilder.contentType = "video/mp4"
            }
            
            mediaInfoBuilder.metadata = item.metadata
            mediaInfoBuilder.streamDuration = item.duration
            
            let mediaInformation = mediaInfoBuilder.build()
            
            // Load media with explicit options to ensure it's handled correctly
            let mediaLoadOptions = GCKMediaLoadOptions()
            mediaLoadOptions.autoplay = true
            
            // Load media with options
            let request = castSession.remoteMediaClient?.loadMedia(mediaInformation, with: mediaLoadOptions)
            request?.delegate = self
            
            delegate?.currentItemDidChange(index: currentIndex, total: queue.count)
            
            // If slideshow is playing, schedule next item
            if isPlaying {
                slideshowTimer?.invalidate()
                slideshowTimer = Timer.scheduledTimer(withTimeInterval: item.duration, repeats: false) { [weak self] _ in
                    self?.next()
                }
            }
        } catch {
            delegate?.castingDidFail(error: "Failed to start media server: \(error.localizedDescription)")
        }
    }
    
    // Helper function to get local IP address
    private func getLocalIPAddress() -> String? {
        var address: String?
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        
        guard getifaddrs(&ifaddr) == 0 else {
            return nil
        }
        defer { freeifaddrs(ifaddr) }
        
        var ptr = ifaddr
        while ptr != nil {
            defer { ptr = ptr?.pointee.ifa_next }
            
            let interface = ptr?.pointee
            let addrFamily = interface?.ifa_addr.pointee.sa_family
            
            if addrFamily == UInt8(AF_INET) {
                let name = String(cString: (interface?.ifa_name)!)
                if name == "en0" || name == "en1" {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    getnameinfo(interface?.ifa_addr,
                              socklen_t((interface?.ifa_addr.pointee.sa_len)!),
                              &hostname,
                              socklen_t(hostname.count),
                              nil,
                              0,
                              NI_NUMERICHOST)
                    address = String(cString: hostname)
                }
            }
        }
        return address
    }
    
    private func createMetadata(title: String) -> GCKMediaMetadata {
        let metadata = GCKMediaMetadata()
        metadata.setString(title, forKey: kGCKMetadataKeyTitle)
        return metadata
    }
}

// MARK: - Media Types
extension MediaQueueManager {
    enum MediaType {
        case photo
        case video
    }
    
    struct MediaItem {
        let type: MediaType
        let url: URL
        let metadata: GCKMediaMetadata
        let duration: TimeInterval
    }
}

// MARK: - GCKRequestDelegate
extension MediaQueueManager: GCKRequestDelegate {
    func requestDidComplete(_ request: GCKRequest) {
        delegate?.castingDidSucceed()
    }
    
    func request(_ request: GCKRequest, didFailWithError error: GCKError) {
        delegate?.castingDidFail(error: error.localizedDescription)
        
        // If slideshow is playing and casting fails, try next item
        if isPlaying {
            next()
        }
    }
} 