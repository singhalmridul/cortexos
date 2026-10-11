import SwiftUI
import AppKit

public final class FloatingHUDWindow: @unchecked Sendable {
    public static let shared = FloatingHUDWindow()
    
    private var panel: NSPanel?
    private var localKeyMonitor: Any?
    private var globalKeyMonitor: Any?
    
    private init() {
        setupPanel()
        setupGlobalHotKey()
    }
    
    private func setupPanel() {
        let hudView = FloatingHUDView()
        let hostingController = NSHostingController(rootView: hudView)
        
        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 420),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        
        p.contentViewController = hostingController
        p.isOpaque = false
        p.backgroundColor = .clear
        p.level = .floating
        p.isMovableByWindowBackground = true
        p.hasShadow = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        
        self.panel = p
        
        // Listen to Escape key to dismiss
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // ESC key
                if self?.panel?.isVisible == true {
                    self?.hide()
                    return nil
                }
            }
            return event
        }
    }
    
    private func setupGlobalHotKey() {
        // Global monitor for ⌘ + Shift + Space (keyCode 49 = space, modifier = command + shift)
        NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if flags == [.command, .shift] && event.keyCode == 49 {
                DispatchQueue.main.async {
                    self?.toggle()
                }
            }
        }
        
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if flags == [.command, .shift] && event.keyCode == 49 {
                self?.toggle()
                return nil
            }
            return event
        }
    }
    
    public func toggle() {
        guard let p = panel else { return }
        if p.isVisible {
            hide()
        } else {
            show()
        }
    }
    
    public func show() {
        guard let p = panel else { return }
        p.center()
        p.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    public func hide() {
        panel?.orderOut(nil)
    }
}
