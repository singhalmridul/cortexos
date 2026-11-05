import SwiftUI
import AppKit

// MARK: - Cortex Brand Assets Loader

public enum CortexBrandAssets {
    
    private static func findAsset(named names: [String]) -> String? {
        let currentDir = FileManager.default.currentDirectoryPath
        let bundlePath = Bundle.main.bundlePath
        
        var searchDirectories = [
            bundlePath + "/Contents/Resources",
            bundlePath + "/Contents/Resources/Resources",
            currentDir + "/Sources/CortexApp/Resources",
            currentDir + "/Cortex-OS-Logo-Kit",
            currentDir + "/Cortex-OS-Logo-Kit/png",
            "/Users/singhalmridul/Workspace/Second Brain/Sources/CortexApp/Resources",
            "/Users/singhalmridul/Workspace/Second Brain/Cortex-OS-Logo-Kit",
            "/Users/singhalmridul/Workspace/Second Brain/Cortex-OS-Logo-Kit/png"
        ]
        if let modulePath = Bundle.module.resourcePath {
            searchDirectories.insert(modulePath, at: 0)
            searchDirectories.insert(modulePath + "/Resources", at: 1)
        }
        
        for name in names {
            for dir in searchDirectories {
                let fullPath = "\(dir)/\(name)"
                if FileManager.default.fileExists(atPath: fullPath) {
                    return fullPath
                }
            }
        }
        return nil
    }
    
    public static var appIconPath: String? {
        findAsset(named: [
            "AppIcon.icns",
            "AppIcon-macOS-light-1024.png",
            "AppIcon-macOS-1024.png",
            "AppIcon-macOS-512.png",
            "AppIcon-macOS-256.png"
        ])
    }
    
    public static var appIconImage: NSImage? = {
        if let path = appIconPath, let img = NSImage(contentsOfFile: path) {
            return img
        }
        return nil
    }()
    
    public static var appIconSmallImage: NSImage? = {
        if let path = findAsset(named: ["AppIcon-macOS-128.png", "AppIcon-macOS-64.png", "AppIcon-macOS-32.png"]),
           let img = NSImage(contentsOfFile: path) {
            return img
        }
        return appIconImage
    }()
    
    public static var monochromeMarkImage: NSImage? = {
        if let path = findAsset(named: ["Cortex-mark-slate.svg", "Cortex-mark-black.svg", "Cortex-mark-1024.png"]),
           let img = NSImage(contentsOfFile: path) {
            img.isTemplate = true
            return img
        }
        return nil
    }()
    
    public static var logoMarkImage: NSImage? = {
        if let path = findAsset(named: ["Cortex-mark-slate.svg", "Cortex-mark-black.svg", "Cortex-mark-1024.png", "Cortex-mark-white-1024.png"]),
           let img = NSImage(contentsOfFile: path) {
            return img
        }
        return nil
    }()
    
    public static var menuBarIconImage: NSImage? = {
        if let path = findAsset(named: ["MenuBar-template.svg", "AppIcon-macOS-32.png"]),
           let img = NSImage(contentsOfFile: path) {
            img.size = NSSize(width: 18, height: 18)
            img.isTemplate = true
            return img
        }
        return nil
    }()
}

// MARK: - Cortex Gyrus Vector Mark

public struct CortexGyrusPath: Shape {
    public func path(in rect: CGRect) -> Path {
        var path = Path()
        let scaleX = rect.width / 200.0
        let scaleY = rect.height / 200.0
        
        func pt(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: rect.minX + x * scaleX, y: rect.minY + y * scaleY)
        }
        
        // Exact mathematical Bézier path from Cortex-mark-black.svg
        path.move(to: pt(140.29, 58.28))
        path.addLine(to: pt(155.57, 42.45))
        path.addQuadCurve(to: pt(127.56, 22.77), control: pt(150.0, 20.0))
        path.addLine(to: pt(116.13, 54.79))
        path.addQuadCurve(to: pt(95.38, 44.19), control: pt(105.0, 48.0))
        path.addLine(to: pt(93.49, 21.27))
        path.addQuadCurve(to: pt(59.65, 27.47), control: pt(72.0, 15.0))
        path.addLine(to: pt(78.61, 61.55))
        path.addQuadCurve(to: pt(58.22, 69.04), control: pt(67.0, 68.0))
        path.addLine(to: pt(35.73, 52.36))
        path.addQuadCurve(to: pt(19.85, 82.70), control: pt(20.0, 65.0))
        path.addLine(to: pt(53.08, 89.87))
        path.addQuadCurve(to: pt(53.08, 110.13), control: pt(56.0, 100.0))
        path.addLine(to: pt(19.85, 117.30))
        path.addQuadCurve(to: pt(35.73, 147.64), control: pt(20.0, 135.0))
        path.addLine(to: pt(58.22, 130.96))
        path.addQuadCurve(to: pt(78.61, 138.45), control: pt(67.0, 132.0))
        path.addLine(to: pt(59.65, 172.53))
        path.addQuadCurve(to: pt(93.49, 178.73), control: pt(72.0, 185.0))
        path.addLine(to: pt(95.38, 155.81))
        path.addQuadCurve(to: pt(116.13, 145.21), control: pt(105.0, 152.0))
        path.addLine(to: pt(127.56, 177.23))
        path.addQuadCurve(to: pt(155.57, 157.55), control: pt(150.0, 180.0))
        path.addLine(to: pt(140.29, 141.72))
        
        return path
    }
}

// MARK: - Dedicated In-App Monochrome Gyrus Mark View (Strictly matching WF 01 · Now)

public struct CortexGyrusMarkView: View {
    public var size: CGFloat
    public var color: Color
    public var lineWidth: CGFloat?
    
    public init(size: CGFloat = 24, color: Color = CortexTheme.textPrimary, lineWidth: CGFloat? = nil) {
        self.size = size
        self.color = color
        self.lineWidth = lineWidth
    }
    
    public var body: some View {
        Group {
            if let img = CortexBrandAssets.monochromeMarkImage {
                Image(nsImage: img)
                    .resizable()
                    .renderingMode(.template)
                    .foregroundColor(color)
                    .aspectRatio(contentMode: .fit)
            } else {
                CortexGyrusPath()
                    .stroke(
                        color,
                        style: StrokeStyle(
                            lineWidth: lineWidth ?? max(1.8, size * 0.08),
                            lineCap: .round,
                            lineJoin: .round
                        )
                    )
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Reusable Cortex Logo View (Monochrome Vector as per Wireframes)

public struct CortexLogoView: View {
    public var size: CGFloat
    public var color: Color
    
    public init(size: CGFloat = 24, color: Color = CortexTheme.textPrimary, showGlow: Bool = false) {
        self.size = size
        self.color = color
    }
    
    public var body: some View {
        CortexGyrusMarkView(size: size, color: color)
    }
}

