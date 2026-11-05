import Foundation
import CoreGraphics
import CoreAudio
import AppKit

public protocol AccessoryObserverDelegate: AnyObject, Sendable {
    func didDetectAccessoryChange(event: String, details: String)
}

public final class AccessoryObserver: @unchecked Sendable {
    public static let shared = AccessoryObserver()
    public weak var delegate: AccessoryObserverDelegate?
    
    private var isObserving = false
    
    private init() {}
    
    deinit {
        stop()
    }
    
    public func start() {
        guard !isObserving else { return }
        isObserving = true
        
        // 1. Observe Display / External Monitor Reconfigurations
        CGDisplayRegisterReconfigurationCallback({ displayID, flags, userInfo in
            guard let userInfo = userInfo else { return }
            let observer = Unmanaged<AccessoryObserver>.fromOpaque(userInfo).takeUnretainedValue()
            observer.handleDisplayChange(displayID: displayID, flags: flags)
        }, Unmanaged.passUnretained(self).toOpaque())
        
        // 2. Observe Audio Output/Input Device Changes
        registerAudioDeviceListener()
        
        // 3. Observe Workspace Hardware & Device Notifications
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(
            forName: NSWorkspace.didMountNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let path = note.userInfo?["NSDevicePath"] as? String ?? "External Volume"
            self?.delegate?.didDetectAccessoryChange(event: "DEVICE_MOUNTED", details: "Mounted storage volume at: \(path)")
        }
        
        nc.addObserver(
            forName: NSWorkspace.didUnmountNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let path = note.userInfo?["NSDevicePath"] as? String ?? "External Volume"
            self?.delegate?.didDetectAccessoryChange(event: "DEVICE_UNMOUNTED", details: "Unmounted volume: \(path)")
        }
        
        print("🔌 [AccessoryObserver] Monitoring external displays, audio devices, and mounted hardware.")
    }
    
    public func stop() {
        guard isObserving else { return }
        isObserving = false
        CGDisplayRemoveReconfigurationCallback({ _, _, _ in }, nil)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
    
    private func handleDisplayChange(displayID: CGDirectDisplayID, flags: CGDisplayChangeSummaryFlags) {
        var description = "Display ID \(displayID): "
        if flags.contains(.addFlag) {
            description += "External Display Connected"
        } else if flags.contains(.removeFlag) {
            description += "Display Disconnected"
        } else if flags.contains(.movedFlag) {
            description += "Display Layout Reconfigured"
        } else {
            return
        }
        
        delegate?.didDetectAccessoryChange(event: "DISPLAY_CHANGE", details: description)
    }
    
    private func registerAudioDeviceListener() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main
        ) { [weak self] _, _ in
            self?.delegate?.didDetectAccessoryChange(
                event: "AUDIO_DEVICE_CHANGED",
                details: "Default audio input/output device switched (e.g. AirPods or external speakers)"
            )
        }
    }
}
