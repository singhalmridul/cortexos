import Foundation
import CoreGraphics

public enum EventType: String, Codable, Sendable {
    case mouseClick = "mouse_click"
    case mouseDoubleClick = "mouse_double_click"
    case mouseRightClick = "mouse_right_click"
    case mouseMiddleClick = "mouse_middle_click"
    case mouseDrag = "mouse_drag"
    case mouseScroll = "mouse_scroll"
    case textInput = "text_input"
    case keyShortcut = "key_shortcut"
    case appSwitched = "app_switched"
    case windowFocused = "window_focused"
    case screenContext = "screen_context"
    case accessoryChanged = "accessory_changed"
    case clipboardCopy = "clipboard_copy"
    case systemPresence = "system_presence"
    case fileDownloaded = "file_downloaded"
    case audioTranscribed = "audio_transcribed"
    case onScreenText = "on_screen_text"
}

public struct UIElementMetadata: Codable, Sendable {
    public let role: String
    public let subrole: String?
    public let title: String?
    public let value: String?
    public let identifier: String?
    public let coordinates: CGPoint
    public let isSecure: Bool
    
    public init(
        role: String = "Unknown",
        subrole: String? = nil,
        title: String? = nil,
        value: String? = nil,
        identifier: String? = nil,
        coordinates: CGPoint = .zero,
        isSecure: Bool = false
    ) {
        self.role = role
        self.subrole = subrole
        self.title = title
        self.value = value
        self.identifier = identifier
        self.coordinates = coordinates
        self.isSecure = isSecure
    }
}

public struct ObservedAction: Codable, Sendable, Identifiable {
    public let id: UUID
    public let timestamp: Date
    public let eventType: EventType
    public let appName: String
    public let windowTitle: String
    public let element: UIElementMetadata
    public let payload: String?
    public let visualAssetPath: String?
    public let isRedacted: Bool
    public let contextDescription: String?
    public let outcomeDescription: String?
    public let dwellDuration: TimeInterval?
    public let revisionCount: Int?
    public let frictionFlag: String?
    
    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        eventType: EventType,
        appName: String,
        windowTitle: String,
        element: UIElementMetadata,
        payload: String? = nil,
        visualAssetPath: String? = nil,
        isRedacted: Bool = false,
        contextDescription: String? = nil,
        outcomeDescription: String? = nil,
        dwellDuration: TimeInterval? = nil,
        revisionCount: Int? = nil,
        frictionFlag: String? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.eventType = eventType
        self.appName = appName
        self.windowTitle = windowTitle
        self.element = element
        self.payload = payload
        self.visualAssetPath = visualAssetPath
        self.isRedacted = isRedacted
        self.contextDescription = contextDescription
        self.outcomeDescription = outcomeDescription
        self.dwellDuration = dwellDuration
        self.revisionCount = revisionCount
        self.frictionFlag = frictionFlag
    }
}

public struct ActionEpisode: Codable, Sendable {
    public let id: String
    public let deviceId: String
    public let startTime: Date
    public var endTime: Date
    public let appName: String
    public let windowTitle: String
    public var actions: [ObservedAction]
    public var previousEpisodeId: String?
    public var nextEpisodeId: String?
    
    public init(
        id: String = "ep_\(Int(Date().timeIntervalSince1970))",
        deviceId: String = Host.current().localizedName ?? "macbook",
        startTime: Date = Date(),
        endTime: Date = Date(),
        appName: String,
        windowTitle: String,
        actions: [ObservedAction] = [],
        previousEpisodeId: String? = nil,
        nextEpisodeId: String? = nil
    ) {
        self.id = id
        self.deviceId = deviceId
        self.startTime = startTime
        self.endTime = endTime
        self.appName = appName
        self.windowTitle = windowTitle
        self.actions = actions
        self.previousEpisodeId = previousEpisodeId
        self.nextEpisodeId = nextEpisodeId
    }
}

extension ObservedAction {
    public var applicationName: String { appName }
}
