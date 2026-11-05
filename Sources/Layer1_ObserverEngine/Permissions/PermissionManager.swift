import Foundation
import ApplicationServices
import AVFoundation
import Speech
import CoreGraphics

public struct PermissionManager {
    /// Checks if Accessibility privileges are currently granted
    public static func isAccessibilityGranted() -> Bool {
        return AXIsProcessTrusted()
    }
    
    /// Prompts the macOS system prompt to grant Accessibility permissions if not already trusted
    @discardableResult
    public static func requestAccessibility(promptIfNeeded: Bool = true) -> Bool {
        if isAccessibilityGranted() {
            return true
        }
        
        if promptIfNeeded {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            return AXIsProcessTrustedWithOptions(options)
        }
        
        return false
    }
    
    /// Checks if Microphone access is authorized
    public static func isMicrophoneGranted() -> Bool {
        return AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
    }
    
    /// Checks if Speech Recognition is authorized
    public static func isSpeechRecognitionGranted() -> Bool {
        return SFSpeechRecognizer.authorizationStatus() == .authorized
    }
    
    /// Checks if Screen Recording is authorized (used for screen context and system audio capture)
    public static func isScreenRecordingGranted() -> Bool {
        return CGPreflightScreenCaptureAccess()
    }
    
    /// Requests Speech Recognition authorization
    public static func requestSpeechRecognition(completion: @escaping (Bool) -> Void) {
        let status = SFSpeechRecognizer.authorizationStatus()
        if status == .authorized {
            completion(true)
            return
        }
        SFSpeechRecognizer.requestAuthorization { newStatus in
            completion(newStatus == .authorized)
        }
    }
}

