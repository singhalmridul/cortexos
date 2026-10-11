import Foundation
import AppKit

public protocol SystemPresenceDelegate: AnyObject, Sendable {
    func didDetectPresenceChange(event: String, details: String)
}

public final class SystemPresenceObserver: @unchecked Sendable {
    public static let shared = SystemPresenceObserver()
    public weak var delegate: SystemPresenceDelegate?
    
    private var isObserving = false
    
    private init() {}
    
    public func start() {
        guard !isObserving else { return }
        isObserving = true
        
        let wsCenter = NSWorkspace.shared.notificationCenter
        let distCenter = DistributedNotificationCenter.default()
        
        // 1. Sleep & Wake
        wsCenter.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.delegate?.didDetectPresenceChange(event: "SYSTEM_SLEEP", details: "Mac went to sleep / lid closed")
        }
        
        wsCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.delegate?.didDetectPresenceChange(event: "SYSTEM_WAKE", details: "Mac woke from sleep")
        }
        
        // 2. Screen Lock & Unlock (User presence / absence)
        distCenter.addObserver(
            forName: NSNotification.Name("com.apple.screenIsLocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.delegate?.didDetectPresenceChange(event: "SCREEN_LOCKED", details: "User locked screen / stepped away")
        }
        
        distCenter.addObserver(
            forName: NSNotification.Name("com.apple.screenIsUnlocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.delegate?.didDetectPresenceChange(event: "SCREEN_UNLOCKED", details: "User unlocked screen / resumed work")
        }
        
        print("🛌 [SystemPresenceObserver] Monitoring sleep, wake, and screen lock/unlock cycles.")
    }
    
    public func stop() {
        isObserving = false
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        DistributedNotificationCenter.default().removeObserver(self)
    }
}
