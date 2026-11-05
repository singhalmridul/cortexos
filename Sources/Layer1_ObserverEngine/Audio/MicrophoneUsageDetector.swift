import Foundation
import CoreAudio
import AppKit

/// Detects when the macOS microphone is actively in use by any third-party or user application
/// (e.g., Google Meet, Zoom, Teams, FaceTime, Voice Memos, QuickTime, Slack Huddle, Discord),
/// while strictly ignoring macOS internal background daemons (Siri Hey Siri, replayd, control center)
/// and Cortex's own process.
public final class MicrophoneUsageDetector: @unchecked Sendable {
    public static let shared = MicrophoneUsageDetector()
    
    private let lock = NSLock()
    private var isListening = false
    private var isExplicitlyActive = false
    private var lastReportedState = false
    private var pollTimer: Timer?
    
    public var onUsageStateChanged: ((Bool) -> Void)?
    
    // macOS internal background services that always run on input (e.g. Siri Hey Siri listener)
    private let ignoredBundlePrefixes: [String] = [
        "com.apple.CoreSpeech",
        "com.apple.replayd",
        "com.apple.assistantd",
        "com.apple.siriknowledged",
        "com.apple.controlcenter",
        "com.apple.universalaccessd",
        "com.apple.cmio.ContinuityCaptureAgent",
        "systemsoundserverd",
        "com.apple.accessibility.heard",
        "com.apple.audiomxd",
        "com.apple.mediaremoted",
        "com.cortex.observer"
    ]
    
    private init() {}
    
    public func start() {
        lock.lock()
        guard !isListening else {
            lock.unlock()
            return
        }
        isListening = true
        lock.unlock()
        
        // 1. Register CoreAudio process list listener
        registerCoreAudioListeners()
        
        // 2. Poll active audio processes periodically (every 1.5s for fast reactivity)
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.pollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
                self?.evaluateMicrophoneState()
            }
        }
        
        // Initial state evaluation
        evaluateMicrophoneState()
    }
    
    public func stop() {
        lock.lock()
        defer { lock.unlock() }
        isListening = false
        pollTimer?.invalidate()
        pollTimer = nil
    }
    
    public func setExplicitlyActive(_ active: Bool) {
        lock.lock()
        isExplicitlyActive = active
        lock.unlock()
        evaluateMicrophoneState()
    }
    
    public var isMicrophoneInUse: Bool {
        lock.lock()
        defer { lock.unlock() }
        if isExplicitlyActive { return true }
        return checkUserProcessesUsingMic()
    }
    
    // MARK: - CoreAudio Process-Level Inspection
    
    private func registerCoreAudioListeners() {
        var procListAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &procListAddress,
            DispatchQueue.main
        ) { [weak self] _, _ in
            self?.evaluateMicrophoneState()
        }
    }
    
    /// Queries the HAL process list to see if any real user app or meeting software is running input IO.
    private func checkUserProcessesUsingMic() -> Bool {
        var size: UInt32 = 0
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var status = AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size)
        guard status == noErr, size > 0 else { return false }
        
        let count = Int(size) / MemoryLayout<AudioObjectID>.size
        var processIDs = [AudioObjectID](repeating: 0, count: count)
        status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &processIDs)
        guard status == noErr else { return false }
        
        let myPID = getpid()
        
        for procID in processIDs {
            // Check PID
            var pid: pid_t = 0
            var pidSize = UInt32(MemoryLayout<pid_t>.size)
            var pidAddr = AudioObjectPropertyAddress(
                mSelector: kAudioProcessPropertyPID,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            guard AudioObjectGetPropertyData(procID, &pidAddr, 0, nil, &pidSize, &pid) == noErr else { continue }
            if pid == myPID { continue } // Skip self
            
            // Check isRunningInput
            var isInput: UInt32 = 0
            var inSize = UInt32(MemoryLayout<UInt32>.size)
            var inAddr = AudioObjectPropertyAddress(
                mSelector: kAudioProcessPropertyIsRunningInput,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            guard AudioObjectGetPropertyData(procID, &inAddr, 0, nil, &inSize, &isInput) == noErr else { continue }
            guard isInput == 1 else { continue }
            
            // Get Bundle ID
            var bundleIDCF: CFString? = nil
            var bundleSize = UInt32(MemoryLayout<CFString?>.size)
            var bundleAddr = AudioObjectPropertyAddress(
                mSelector: kAudioProcessPropertyBundleID,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            _ = withUnsafeMutablePointer(to: &bundleIDCF) { ptr in
                AudioObjectGetPropertyData(procID, &bundleAddr, 0, nil, &bundleSize, ptr)
            }
            let bid = (bundleIDCF as String?) ?? ""
            
            // Check if ignored background system service
            let isIgnored = ignoredBundlePrefixes.contains { prefix in
                bid.hasPrefix(prefix) || bid == prefix
            }
            if isIgnored { continue }
            
            // A non-ignored user process has an active microphone input stream!
            return true
        }
        
        return false
    }
    
    // MARK: - State Evaluation & Dispatch
    
    private func evaluateMicrophoneState() {
        let active = isMicrophoneInUse
        
        lock.lock()
        let changed = (active != lastReportedState)
        lastReportedState = active
        lock.unlock()
        
        if changed {
            print("🎙️ [MicrophoneUsageDetector] Mic state changed -> \(active ? "IN USE (active recording/meeting)" : "IDLE (no apps recording)")")
            onUsageStateChanged?(active)
        }
    }
}
