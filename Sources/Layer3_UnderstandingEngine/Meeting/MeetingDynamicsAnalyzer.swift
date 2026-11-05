import Foundation
import CortexCore

public enum MeetingDynamicsAnalyzer {
    
    private static let mediaPlatforms = [
        "youtube", "youtu.be", "netflix", "spotify", "twitch", "vimeo", 
        "soundcloud", "hulu", "disney", "prime video", "apple music", 
        "podcasts", "iina", "vlc", "quicktime", "tv"
    ]
    
    private static let commitmentPatterns = [
        "i will", "i'll", "let me", "i can send", "i can check", "i can review",
        "action item", "follow up", "will share", "by tomorrow", "by eod", "we will", "let's sync"
    ]
    
    /// Strict verification of whether an action belongs to an actual meeting application or conference call.
    public static func isVerifiedMeeting(action: ObservedAction) -> (isMeeting: Bool, platform: String?) {
        let app = action.appName.lowercased()
        let win = action.windowTitle.lowercased()
        let title = (action.element.title ?? "").lowercased()
        let payload = (action.payload ?? "").lowercased()
        let full = "\(app) \(win) \(title) \(payload)"
        
        // 1. Explicitly reject any known passive media platform
        for media in mediaPlatforms {
            if full.contains(media) {
                return (false, nil)
            }
        }
        
        // 2. Standalone native meeting apps (exact match or native app bundle name)
        let isBrowser = app.contains("chrome") || app.contains("safari") || app.contains("arc") ||
                        app.contains("brave") || app.contains("edge") || app.contains("firefox")
        
        if !isBrowser {
            if app == "zoom.us" || app == "zoom" {
                return (true, action.appName)
            }
            if app.contains("teams") || app.contains("microsoft teams") {
                return (true, "Microsoft Teams")
            }
            if app.contains("webex") {
                return (true, "Webex")
            }
            if app == "facetime" {
                return (true, "FaceTime")
            }
        }
        
        // 3. Web-based meeting platforms (strict join URLs and call titles, never bare substrings)
        let webMeetingPatterns: [(pattern: String, name: String)] = [
            ("meet.google.com", "Google Meet"),
            ("zoom.us/j/", "Zoom"),
            ("zoom.us/wc/", "Zoom"),
            ("zoom.us/my/", "Zoom"),
            ("teams.microsoft.com", "Microsoft Teams"),
            ("teams.live.com", "Microsoft Teams"),
            ("webex.com/meet", "Webex"),
            ("whereby.com/", "Whereby"),
            ("app.chime.aws", "AWS Chime")
        ]
        
        for (pattern, name) in webMeetingPatterns {
            if win.contains(pattern) || payload.contains(pattern) {
                return (true, name)
            }
        }
        
        let callTitles: [(titlePattern: String, name: String)] = [
            ("google meet", "Google Meet"),
            ("zoom meeting", "Zoom"),
            ("microsoft teams meeting", "Microsoft Teams"),
            ("webex meeting", "Webex")
        ]
        for (tPattern, name) in callTitles {
            if win.contains(tPattern) {
                return (true, name)
            }
        }
        
        return (false, nil)
    }
    
    public static func analyze(actions: [ObservedAction]) -> MeetingDynamicsAssessment {
        var isMeetingActive = false
        var detectedPlatform: String? = nil
        var userWords = 0
        var systemWords = 0
        var commitments: [CommitmentItem] = []
        
        let now = Date()
        
        // 1. Determine if a real meeting is active RIGHT NOW
        // Requires verified meeting app or local microphone activity within the last 75 seconds
        for action in actions {
            let isRecent = now.timeIntervalSince(action.timestamp) <= 75.0
            
            let (isMeeting, platform) = isVerifiedMeeting(action: action)
            let isUserMic = (action.element.title ?? "").contains("Microphone") ||
                            (action.element.identifier ?? "").contains("Microphone")
            
            if isMeeting || isUserMic {
                if detectedPlatform == nil {
                    detectedPlatform = platform ?? action.appName
                }
                if isRecent {
                    isMeetingActive = true
                }
            }
        }
        
        // 2. Audio speech transcription & commitments analysis (strictly for verified active meetings)
        if isMeetingActive {
            for action in actions where action.element.role == "AudioSpeech" {
                let (isMeeting, _) = isVerifiedMeeting(action: action)
                let isUserMic = (action.element.title ?? "").contains("Microphone") ||
                                (action.element.identifier ?? "").contains("Microphone")
                
                // Audio must come from verified meeting or microphone
                guard isMeeting || isUserMic else { continue }
                
                let payload = action.payload ?? ""
                let lowerPayload = payload.lowercased()
                
                let wordCount = payload.split(separator: " ").count
                if isUserMic {
                    userWords += wordCount
                } else {
                    systemWords += wordCount
                }
                
                // Commitment / Promise extraction
                for pattern in commitmentPatterns {
                    if lowerPayload.contains(pattern) {
                        let isHighUrgency = lowerPayload.contains("urgent") ||
                                            lowerPayload.contains("asap") ||
                                            lowerPayload.contains("today") ||
                                            lowerPayload.contains("eod") ||
                                            lowerPayload.contains("blocking")
                        
                        let cleanText = payload.replacingOccurrences(of: "Spoken Speech: ", with: "")
                                               .replacingOccurrences(of: "\"", with: "")
                                               .trimmingCharacters(in: .whitespacesAndNewlines)
                        
                        let item = CommitmentItem(
                            speaker: isUserMic ? "You" : "Counterparty",
                            text: cleanText,
                            timestamp: action.timestamp,
                            isHighUrgency: isHighUrgency
                        )
                        commitments.append(item)
                        break
                    }
                }
            }
        }
        
        let totalWords = userWords + systemWords
        let talkRatio: Double
        if totalWords > 0 {
            talkRatio = Double(userWords) / Double(totalWords)
        } else {
            talkRatio = isMeetingActive ? 0.5 : 0.0
        }
        
        let tone: String
        if !isMeetingActive {
            tone = "No Meeting Active"
        } else if talkRatio > 0.70 {
            tone = "Presentation / Driving Meeting"
        } else if talkRatio < 0.25 {
            tone = "Passive Listening / Observer"
        } else {
            tone = "Collaborative Discussion"
        }
        
        return MeetingDynamicsAssessment(
            isMeetingActive: isMeetingActive,
            meetingPlatform: isMeetingActive ? detectedPlatform : nil,
            talkToListenRatio: talkRatio,
            meetingTone: tone,
            extractedCommitments: isMeetingActive ? commitments : []
        )
    }
}
