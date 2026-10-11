import Foundation

public protocol DownloadsObserverDelegate: AnyObject, Sendable {
    func didDetectFileDownload(fileName: String, path: String)
}

public final class DownloadsObserver: @unchecked Sendable {
    public static let shared = DownloadsObserver()
    public weak var delegate: DownloadsObserverDelegate?
    
    private var isObserving = false
    private var previousFiles: Set<String> = []
    private var timer: Timer?
    
    private let downloadsURL: URL = {
        FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first!
    }()
    
    private init() {}
    
    public func start() {
        guard !isObserving else { return }
        isObserving = true
        
        // Populate initial file set
        if let current = try? FileManager.default.contentsOfDirectory(atPath: downloadsURL.path) {
            previousFiles = Set(current)
        }
        
        // Poll downloads folder every 2 seconds for new incoming files
        timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.checkDownloads()
        }
        
        print("📥 [DownloadsObserver] Monitoring ~/Downloads for newly created and downloaded files.")
    }
    
    public func stop() {
        isObserving = false
        timer?.invalidate()
        timer = nil
    }
    
    private func checkDownloads() {
        guard let currentList = try? FileManager.default.contentsOfDirectory(atPath: downloadsURL.path) else { return }
        let currentSet = Set(currentList)
        
        let newFiles = currentSet.subtracting(previousFiles)
        previousFiles = currentSet
        
        for file in newFiles {
            // Ignore hidden and partial download files (.crdownload, .download, .tmp)
            if file.hasPrefix(".") || file.hasSuffix(".crdownload") || file.hasSuffix(".download") || file.hasSuffix(".tmp") {
                continue
            }
            
            let fullPath = downloadsURL.appendingPathComponent(file).path
            delegate?.didDetectFileDownload(fileName: file, path: fullPath)
        }
    }
}
