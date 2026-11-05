import Foundation
import CoreGraphics
import ApplicationServices
import AppKit

public protocol EventTapDelegate: AnyObject, Sendable {
    func didCaptureMouseEvent(type: CGEventType, location: CGPoint)
    func didCaptureScrollEvent(deltaY: Int, location: CGPoint)
    func didCaptureKeyEvent(characters: String, keyCode: Int64, location: CGPoint)
}

public final class EventTapService: @unchecked Sendable {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    public weak var delegate: EventTapDelegate?
    
    public init() {}
    
    deinit {
        stop()
    }
    
    public func start() -> Bool {
        let mask = (1 << CGEventType.leftMouseDown.rawValue) |
                   (1 << CGEventType.rightMouseDown.rawValue) |
                   (1 << CGEventType.otherMouseDown.rawValue) |
                   (1 << CGEventType.leftMouseDragged.rawValue) |
                   (1 << CGEventType.scrollWheel.rawValue) |
                   (1 << CGEventType.keyDown.rawValue)
        
        let selfPointer = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: CGEventMask(mask),
            callback: { (proxy, type, event, refcon) -> Unmanaged<CGEvent>? in
                guard let refcon = refcon else {
                    return Unmanaged.passUnretained(event)
                }
                let service = Unmanaged<EventTapService>.fromOpaque(refcon).takeUnretainedValue()
                service.handleEvent(type: type, event: event)
                return Unmanaged.passUnretained(event)
            },
            userInfo: selfPointer
        ) else {
            return false
        }
        
        self.eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        self.runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        
        return true
    }
    
    public func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let source = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
            }
            self.eventTap = nil
            self.runLoopSource = nil
        }
    }
    
    private func handleEvent(type: CGEventType, event: CGEvent) {
        // Handle timeout
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return
        }
        
        let location = event.location
        
        switch type {
        case .leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseDragged:
            delegate?.didCaptureMouseEvent(type: type, location: location)
            
        case .scrollWheel:
            let deltaY = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
            delegate?.didCaptureScrollEvent(deltaY: Int(deltaY), location: location)
            
        case .keyDown:
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            var characters = ""
            if let nsEvent = NSEvent(cgEvent: event), let chars = nsEvent.characters {
                characters = chars
            }
            delegate?.didCaptureKeyEvent(characters: characters, keyCode: keyCode, location: location)
            
        default:
            break
        }
    }
}
