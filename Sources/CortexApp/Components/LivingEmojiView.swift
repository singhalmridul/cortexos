import SwiftUI
import Layer3_UnderstandingEngine

// MARK: - Living Emoji Character State

public enum LivingMoodTheme: Equatable {
    case peakFlow
    case focused
    case frustrated
    case exhausted
    case overloaded
    case rabbitHole
    case meeting
    case calm
    
    public var title: String {
        switch self {
        case .peakFlow: return "Peak Flow"
        case .focused: return "Laser Focus"
        case .frustrated: return "Friction & Tension"
        case .exhausted: return "Cognitive Fatigue"
        case .overloaded: return "Cognitive Overload"
        case .rabbitHole: return "Rabbit Hole"
        case .meeting: return "In Meeting"
        case .calm: return "Balanced & Calm"
        }
    }
    
    public var baseGradient: [Color] {
        switch self {
        case .peakFlow:
            return [Color(red: 1.0, green: 0.85, blue: 0.35), Color(red: 1.0, green: 0.65, blue: 0.15)]
        case .focused:
            return [Color(red: 0.40, green: 0.85, blue: 0.95), Color(red: 0.20, green: 0.60, blue: 0.95)]
        case .frustrated:
            return [Color(red: 1.0, green: 0.45, blue: 0.35), Color(red: 0.95, green: 0.20, blue: 0.20)]
        case .exhausted:
            return [Color(red: 0.70, green: 0.72, blue: 0.92), Color(red: 0.50, green: 0.52, blue: 0.80)]
        case .overloaded:
            return [Color(red: 1.0, green: 0.60, blue: 0.25), Color(red: 0.95, green: 0.30, blue: 0.30)]
        case .rabbitHole:
            return [Color(red: 0.45, green: 0.90, blue: 0.75), Color(red: 0.25, green: 0.75, blue: 0.65)]
        case .meeting:
            return [Color(red: 0.55, green: 0.50, blue: 1.0), Color(red: 0.75, green: 0.35, blue: 0.95)]
        case .calm:
            return [Color(red: 0.98, green: 0.85, blue: 0.45), Color(red: 0.95, green: 0.72, blue: 0.30)]
        }
    }
    
    public var auraColor: Color {
        switch self {
        case .peakFlow: return .yellow
        case .focused: return .cyan
        case .frustrated: return .red
        case .exhausted: return .purple
        case .overloaded: return .orange
        case .rabbitHole: return .green
        case .meeting: return .blue
        case .calm: return .teal
        }
    }
}

// MARK: - Living Emoji View

public struct LivingEmojiView: View {
    public let mood: MoodAssessment
    public let focus: FocusAssessment
    public let health: HealthAssessment
    public let load: CognitiveLoadAssessment
    public let meeting: MeetingDynamicsAssessment
    public var size: CGFloat = 64
    public var showLabel: Bool = true
    
    @State private var isBlinking = false
    @State private var breathePhase: CGFloat = 0.0
    @State private var pupilOffset: CGFloat = 0.0
    @State private var steamOffset: CGFloat = 0.0
    @State private var zzzOffset: CGFloat = 0.0
    @State private var sparkleRotation: Double = 0.0
    @State private var speakingMouthScale: CGFloat = 1.0
    @State private var showingDetails = false
    @State private var isHovered = false
    
    public init(
        mood: MoodAssessment,
        focus: FocusAssessment,
        health: HealthAssessment,
        load: CognitiveLoadAssessment,
        meeting: MeetingDynamicsAssessment,
        size: CGFloat = 64,
        showLabel: Bool = true
    ) {
        self.mood = mood
        self.focus = focus
        self.health = health
        self.load = load
        self.meeting = meeting
        self.size = size
        self.showLabel = showLabel
    }
    
    private var theme: LivingMoodTheme {
        if meeting.isMeetingActive {
            return .meeting
        }
        if health.fatigueLevel == .exhausted || (health.isLateNightWork && health.continuousSessionMinutes > 60) {
            return .exhausted
        }
        if load.state == .saturated {
            return .overloaded
        }
        if mood.state == .frustrated {
            return .frustrated
        }
        if focus.state == .rabbitHole {
            return .rabbitHole
        }
        if focus.state == .deepFlow || mood.state == .flow {
            return .peakFlow
        }
        if focus.state == .fragmented {
            return .overloaded
        }
        if mood.state == .focused {
            return .focused
        }
        return .calm
    }
    
    private var subtitle: String {
        switch theme {
        case .peakFlow: return "Deep flow state"
        case .focused: return "Steady concentration"
        case .frustrated: return "Revision & friction spikes"
        case .exhausted: return "\(Int(health.continuousSessionMinutes))m session fatigue"
        case .overloaded: return "High mental load"
        case .rabbitHole: return focus.distractionTrigger ?? "Diverted path"
        case .meeting: return "\(Int(meeting.talkToListenRatio * 100))% speaking ratio"
        case .calm: return "Cadence balanced"
        }
    }
    
    public var body: some View {
        Button {
            showingDetails.toggle()
        } label: {
            HStack(spacing: size > 40 ? 14 : 8) {
                // Living Face Character
                ZStack {
                    // 1. Ambient Glow Aura
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    theme.auraColor.opacity(0.35),
                                    theme.auraColor.opacity(0.12),
                                    .clear
                                ],
                                center: .center,
                                startRadius: size * 0.2,
                                endRadius: size * 0.75
                            )
                        )
                        .frame(width: size * 1.5, height: size * 1.5)
                        .scaleEffect(1.0 + sin(breathePhase) * 0.08)
                    
                    // 2. Animated Floating Particles (Steam, Zzz, Sparkles, etc.)
                    floatingMoodFX
                    
                    // 3. Emoji Face Sphere
                    ZStack {
                        // Base glossy sphere
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: theme.baseGradient,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .shadow(color: theme.auraColor.opacity(0.35), radius: 6, x: 0, y: 3)
                        
                        // Top specular 3D light reflection
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [Color.white.opacity(0.65), Color.white.opacity(0.0)],
                                    center: UnitPoint(x: 0.32, y: 0.25),
                                    startRadius: 0,
                                    endRadius: size * 0.38
                                )
                            )
                        
                        // Bottom rim shadow for round depth
                        Circle()
                            .stroke(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.4), Color.black.opacity(0.25)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: max(1.0, size * 0.02)
                            )
                        
                        // 4. Facial Features (Eyes, Eyebrows, Mouth, Blushes)
                        faceFeatures
                    }
                    .frame(width: size, height: size)
                    .scaleEffect(isHovered ? 1.08 : (1.0 + sin(breathePhase) * 0.03))
                    .offset(y: -sin(breathePhase) * (size * 0.03))
                    
                    // 5. Small Companion Mood Badge
                    badgeIcon
                        .offset(x: size * 0.42, y: size * 0.42)
                }
                .frame(width: size * 1.4, height: size * 1.4)
                
                // Text Description
                if showLabel {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(theme.title)
                                .font(.system(size: min(15, size * 0.24), weight: .bold, design: .rounded))
                                .foregroundColor(.primary)
                            
                            // Live pulse dot
                            Circle()
                                .fill(theme.auraColor)
                                .frame(width: 6, height: 6)
                                .scaleEffect(1.0 + sin(breathePhase) * 0.3)
                        }
                        
                        Text(subtitle)
                            .font(.system(size: min(11, size * 0.18), weight: .medium))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                isHovered = hovering
            }
        }
        .onAppear {
            startLifeCycleAnimations()
        }
        .popover(isPresented: $showingDetails, arrowEdge: .bottom) {
            CognitiveDetailsPopover(
                theme: theme,
                mood: mood,
                focus: focus,
                health: health,
                load: load,
                meeting: meeting
            )
        }
    }
    
    // MARK: - Face Features
    
    @ViewBuilder
    private var faceFeatures: some View {
        let eyeSize = size * 0.18
        let eyeSpacing = size * 0.22
        
        VStack(spacing: size * 0.06) {
            // Eyebrows (for frustrated or curious)
            eyebrowsRow
                .frame(height: size * 0.08)
            
            // Eyes Row
            HStack(spacing: eyeSpacing) {
                singleEye(isLeft: true, eyeSize: eyeSize)
                singleEye(isLeft: false, eyeSize: eyeSize)
            }
            
            // Cheeks and Mouth Row
            ZStack {
                // Cheeks blush
                if theme == .peakFlow || theme == .calm {
                    HStack(spacing: eyeSpacing + eyeSize * 0.8) {
                        Circle()
                            .fill(Color.red.opacity(0.35))
                            .frame(width: size * 0.18, height: size * 0.10)
                        Circle()
                            .fill(Color.red.opacity(0.35))
                            .frame(width: size * 0.18, height: size * 0.10)
                    }
                }
                
                // Living Mouth
                livingMouth
            }
            .frame(height: size * 0.16)
        }
        .offset(y: size * 0.04)
    }
    
    // MARK: - Eyebrows
    
    @ViewBuilder
    private var eyebrowsRow: some View {
        let browWidth = size * 0.20
        let browHeight = max(2.0, size * 0.04)
        
        switch theme {
        case .frustrated:
            HStack(spacing: size * 0.12) {
                // Angled down inwards \
                Capsule()
                    .fill(Color.black.opacity(0.75))
                    .frame(width: browWidth, height: browHeight)
                    .rotationEffect(.degrees(22))
                // Angled down inwards /
                Capsule()
                    .fill(Color.black.opacity(0.75))
                    .frame(width: browWidth, height: browHeight)
                    .rotationEffect(.degrees(-22))
            }
        case .rabbitHole:
            HStack(spacing: size * 0.14) {
                // Raised curious eyebrow
                Capsule()
                    .fill(Color.black.opacity(0.7))
                    .frame(width: browWidth, height: browHeight)
                    .offset(y: -size * 0.04)
                    .rotationEffect(.degrees(-10))
                Capsule()
                    .fill(Color.black.opacity(0.7))
                    .frame(width: browWidth, height: browHeight)
                    .rotationEffect(.degrees(5))
            }
        case .overloaded:
            HStack(spacing: size * 0.12) {
                Capsule()
                    .fill(Color.black.opacity(0.75))
                    .frame(width: browWidth, height: browHeight)
                    .offset(y: -size * 0.02)
                Capsule()
                    .fill(Color.black.opacity(0.75))
                    .frame(width: browWidth, height: browHeight)
                    .offset(y: -size * 0.02)
            }
        default:
            EmptyView()
        }
    }
    
    // MARK: - Eyes
    
    @ViewBuilder
    private func singleEye(isLeft: Bool, eyeSize: CGFloat) -> some View {
        if isBlinking {
            // Closed blinking line
            Capsule()
                .fill(Color.black.opacity(0.85))
                .frame(width: eyeSize * 1.1, height: max(2.0, eyeSize * 0.22))
        } else {
            switch theme {
            case .peakFlow:
                // Happy curved crescent eyes ^ ^
                HappyCurvedEye()
                    .stroke(Color.black.opacity(0.85), style: StrokeStyle(lineWidth: max(2.5, eyeSize * 0.25), lineCap: .round))
                    .frame(width: eyeSize, height: eyeSize * 0.7)
                
            case .exhausted:
                // Sleepy half-closed droopy eye
                ZStack {
                    Circle()
                        .fill(Color.black.opacity(0.8))
                        .frame(width: eyeSize * 0.85, height: eyeSize * 0.85)
                    // Eyelid droop from top
                    Rectangle()
                        .fill(theme.baseGradient.first ?? .purple)
                        .frame(width: eyeSize, height: eyeSize * 0.55)
                        .offset(y: -eyeSize * 0.25)
                }
                .clipShape(Circle())
                
            case .overloaded:
                // Wide shocked eye with vibrating/dizzy pupil
                ZStack {
                    Circle()
                        .fill(Color.white)
                        .frame(width: eyeSize * 1.2, height: eyeSize * 1.2)
                        .overlay(Circle().stroke(Color.black.opacity(0.6), lineWidth: 1.5))
                    Circle()
                        .fill(Color.black)
                        .frame(width: eyeSize * 0.45, height: eyeSize * 0.45)
                        .offset(x: sin(breathePhase * 3.0) * (eyeSize * 0.15))
                }
                
            case .rabbitHole:
                // Wide curious eye looking left & right
                ZStack {
                    Circle()
                        .fill(Color.white)
                        .frame(width: eyeSize * 1.15, height: eyeSize * 1.15)
                        .overlay(Circle().stroke(Color.black.opacity(0.5), lineWidth: 1.5))
                    Circle()
                        .fill(Color.black)
                        .frame(width: eyeSize * 0.6, height: eyeSize * 0.6)
                        .offset(x: pupilOffset)
                    // Specular glint
                    Circle()
                        .fill(Color.white)
                        .frame(width: eyeSize * 0.22, height: eyeSize * 0.22)
                        .offset(x: pupilOffset - eyeSize * 0.15, y: -eyeSize * 0.15)
                }
                
            default:
                // Default calm/focused expressive eye
                ZStack {
                    Circle()
                        .fill(Color.black.opacity(0.85))
                        .frame(width: eyeSize, height: eyeSize * 1.1)
                    
                    // White shine dot
                    Circle()
                        .fill(Color.white)
                        .frame(width: eyeSize * 0.35, height: eyeSize * 0.35)
                        .offset(x: -eyeSize * 0.18, y: -eyeSize * 0.2)
                }
            }
        }
    }
    
    // MARK: - Mouth
    
    @ViewBuilder
    private var livingMouth: some View {
        let mouthWidth = size * 0.32
        
        switch theme {
        case .peakFlow:
            // Big open smile with tongue / gleam
            SmileShape()
                .fill(Color.black.opacity(0.85))
                .frame(width: mouthWidth, height: mouthWidth * 0.55)
            
        case .focused, .calm:
            // Gentle contented smile
            SmileCurve()
                .stroke(Color.black.opacity(0.85), style: StrokeStyle(lineWidth: max(2.5, size * 0.045), lineCap: .round))
                .frame(width: mouthWidth, height: mouthWidth * 0.35)
            
        case .frustrated:
            // Frown / gritted tense line
            FrownCurve()
                .stroke(Color.black.opacity(0.85), style: StrokeStyle(lineWidth: max(2.5, size * 0.045), lineCap: .round))
                .frame(width: mouthWidth, height: mouthWidth * 0.35)
            
        case .exhausted:
            // Yawning 'O' mouth
            Ellipse()
                .fill(Color.black.opacity(0.85))
                .frame(width: mouthWidth * 0.45, height: mouthWidth * 0.7)
            
        case .overloaded:
            // Wavy trembly mouth
            WavyLine()
                .stroke(Color.black.opacity(0.85), style: StrokeStyle(lineWidth: max(2.0, size * 0.04), lineCap: .round))
                .frame(width: mouthWidth, height: mouthWidth * 0.3)
            
        case .meeting:
            // Animated talking mouth that opens and closes
            Capsule()
                .fill(Color.black.opacity(0.85))
                .frame(width: mouthWidth * 0.6, height: max(3.0, mouthWidth * 0.4 * speakingMouthScale))
            
        case .rabbitHole:
            // Small curious open 'o'
            Circle()
                .stroke(Color.black.opacity(0.85), lineWidth: max(2.0, size * 0.04))
                .frame(width: mouthWidth * 0.4, height: mouthWidth * 0.4)
        }
    }
    
    // MARK: - Floating Mood Particles
    
    @ViewBuilder
    private var floatingMoodFX: some View {
        switch theme {
        case .peakFlow:
            // Floating sparkle stars
            ZStack {
                Text("✨")
                    .font(.system(size: size * 0.32))
                    .offset(x: size * 0.45, y: -size * 0.45 + sin(breathePhase) * 6)
                    .rotationEffect(.degrees(sparkleRotation))
                
                Text("✦")
                    .font(.system(size: size * 0.24, weight: .bold))
                    .foregroundColor(.yellow)
                    .offset(x: -size * 0.45, y: -size * 0.35 - cos(breathePhase) * 5)
            }
            
        case .frustrated:
            // Steam puffs venting
            ZStack {
                Text("💨")
                    .font(.system(size: size * 0.28))
                    .offset(x: -size * 0.55 - steamOffset * 4, y: -size * 0.35)
                    .opacity(0.8)
                Text("💨")
                    .font(.system(size: size * 0.28))
                    .offset(x: size * 0.55 + steamOffset * 4, y: -size * 0.35)
                    .opacity(0.8)
                    .scaleEffect(x: -1, y: 1)
            }
            
        case .exhausted:
            // Floating z Z Z drifting up
            ZStack {
                Text("z")
                    .font(.system(size: size * 0.20, weight: .bold, design: .rounded))
                    .foregroundColor(.indigo)
                    .offset(x: size * 0.38, y: -size * 0.25 - zzzOffset * 8)
                Text("Z")
                    .font(.system(size: size * 0.26, weight: .black, design: .rounded))
                    .foregroundColor(.purple)
                    .offset(x: size * 0.48, y: -size * 0.45 - zzzOffset * 14)
            }
            
        case .overloaded:
            // Electric spark / stress sweat drop
            ZStack {
                Text("⚡")
                    .font(.system(size: size * 0.28))
                    .offset(x: size * 0.4, y: -size * 0.48)
                Text("💦")
                    .font(.system(size: size * 0.28))
                    .offset(x: -size * 0.45, y: -size * 0.25)
            }
            
        case .meeting:
            // Soundwave broadcast ripple
            Circle()
                .stroke(Color.blue.opacity(0.5), lineWidth: 1.5)
                .frame(width: size * 1.25, height: size * 1.25)
                .scaleEffect(speakingMouthScale)
            
        default:
            EmptyView()
        }
    }
    
    // MARK: - Companion Badge Icon
    
    @ViewBuilder
    private var badgeIcon: some View {
        let badgeSize = size * 0.36
        
        ZStack {
            Circle()
                .fill(Color(nsColor: .windowBackgroundColor))
                .frame(width: badgeSize, height: badgeSize)
                .shadow(color: .black.opacity(0.2), radius: 2)
            
            Text(badgeEmoji)
                .font(.system(size: badgeSize * 0.65))
        }
    }
    
    private var badgeEmoji: String {
        switch theme {
        case .peakFlow: return "🧘"
        case .focused: return "🎯"
        case .frustrated: return "😤"
        case .exhausted: return "🥱"
        case .overloaded: return "🤯"
        case .rabbitHole: return "🐰"
        case .meeting: return "🎙️"
        case .calm: return "✨"
        }
    }
    
    // MARK: - Animation Loops
    
    private func startLifeCycleAnimations() {
        // 1. Natural Breathing loop
        withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
            breathePhase = .pi
        }
        
        // 2. Natural Blink Timer (blinks every 3.5 seconds)
        Timer.scheduledTimer(withTimeInterval: 3.5, repeats: true) { _ in
            withAnimation(.easeInOut(duration: 0.12)) {
                isBlinking = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                withAnimation(.easeInOut(duration: 0.12)) {
                    isBlinking = false
                }
            }
        }
        
        // 3. Eye Pupil wander loop (for curious / rabbit hole)
        withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
            pupilOffset = size * 0.08
        }
        
        // 4. Floating particles animation
        withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
            steamOffset = 1.0
            zzzOffset = 1.0
        }
        
        // 5. Sparkle rotation
        withAnimation(.linear(duration: 8.0).repeatForever(autoreverses: false)) {
            sparkleRotation = 360.0
        }
        
        // 6. Speaking mouth cadence
        withAnimation(.easeInOut(duration: 0.28).repeatForever(autoreverses: true)) {
            speakingMouthScale = 1.4
        }
    }
}

// MARK: - Custom Vector Shapes for Facial Anatomy

struct HappyCurvedEye: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.minY - rect.height * 0.4))
        return path
    }
}

struct SmileCurve: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

struct SmileShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.midX, y: rect.maxY * 1.5))
        path.closeSubpath()
        return path
    }
}

struct FrownCurve: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.minY))
        return path
    }
}

struct WavyLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: 0, y: h * 0.5))
        path.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.5), control1: CGPoint(x: w * 0.25, y: 0), control2: CGPoint(x: w * 0.25, y: h))
        path.addCurve(to: CGPoint(x: w, y: h * 0.5), control1: CGPoint(x: w * 0.75, y: 0), control2: CGPoint(x: w * 0.75, y: h))
        return path
    }
}

// MARK: - Cognitive Telemetry Detail Popover

struct CognitiveDetailsPopover: View {
    let theme: LivingMoodTheme
    let mood: MoodAssessment
    let focus: FocusAssessment
    let health: HealthAssessment
    let load: CognitiveLoadAssessment
    let meeting: MeetingDynamicsAssessment
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: theme.baseGradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 38, height: 38)
                    Circle()
                        .stroke(Color.white.opacity(0.3), lineWidth: 1)
                        .frame(width: 38, height: 38)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(theme.title)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                    Text(mood.state.rawValue.capitalized)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                }
                Spacer()
                
                Text("\(Int(mood.score * 100))%")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundColor(theme.auraColor)
            }
            
            // Mood Justification
            if !mood.summaryJustification.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("WHY THIS MOOD?")
                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                        .foregroundColor(.secondary)
                    Text(mood.summaryJustification)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.primary.opacity(0.9))
                        .lineSpacing(2)
                }
                .padding(10)
                .background(theme.auraColor.opacity(0.08))
                .cornerRadius(8)
            }
            
            Divider().opacity(0.2)
            
            // Telemetry Grid
            VStack(spacing: 7) {
                telemetryRow(icon: "brain.head.profile", title: "Focus Level", value: focus.state.rawValue.replacingOccurrences(of: "_", with: " ").capitalized, color: .cyan)
                telemetryRow(icon: "bolt.badge.clock", title: "Cadence", value: mood.contextThrashingRate > 5 ? "Thrashing" : "Smooth", color: mood.contextThrashingRate > 5 ? .orange : .green)
                telemetryRow(icon: "delete.left", title: "Typo Revisions", value: "\(String(format: "%.1f", mood.typoRevisionRate))/min", color: mood.typoRevisionRate > 6 ? .orange : .secondary)
                telemetryRow(icon: "clock.arrow.circlepath", title: "Continuous Session", value: "\(Int(health.continuousSessionMinutes))m", color: health.continuousSessionMinutes > 90 ? .yellow : .secondary)
                if meeting.isMeetingActive {
                    telemetryRow(icon: "mic.fill", title: "Meeting Speech", value: "\(Int(meeting.talkToListenRatio * 100))%", color: .blue)
                }
            }
            
            Divider().opacity(0.2)
            
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundColor(.yellow)
                    .font(.system(size: 12))
                Text(health.recommendation)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(width: 320)
    }
    
    private func telemetryRow(icon: String, title: String, value: String, color: Color) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(color)
                .frame(width: 14)
                .font(.system(size: 11))
            Text(title)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
        }
    }
}
