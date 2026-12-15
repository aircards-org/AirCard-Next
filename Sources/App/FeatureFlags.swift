import Foundation

enum FeatureFlags {
    static let springBoardRefresh = true
    static let logViewer = true
    static let iconTheme = false
    static let badges = false
    static let statusBar = false
    static let cameraOptions = false
    static let systemOptions = false
    static let callTone = false
    static let widgets = false

    private static let enabledTools: Set<String> = [
        "springBoardRefresh",
        "logViewer"
    ]

    static func isEnabled(_ tool: String) -> Bool {
        enabledTools.contains(tool)
    }
}
