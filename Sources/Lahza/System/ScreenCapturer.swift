import AppKit
@preconcurrency import ScreenCaptureKit

enum ScreenCaptureError: LocalizedError {
    case displayNotFound
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .displayNotFound: "Couldn't find the display to capture."
        case .encodingFailed: "Couldn't encode the screenshot."
        }
    }
}

@MainActor
enum ScreenCapturer {
    /// The longest edge of a captured image, in pixels. Larger regions are scaled down,
    /// which keeps uploads small without hurting legibility.
    private static let maximumEdge: CGFloat = 2000

    /// Captures a region of the screen as PNG data. Lahza's own windows are left out.
    /// - Parameter rect: The region in AppKit screen coordinates (origin at the bottom left).
    static func capturePNG(of rect: CGRect) async throws -> Data {
        guard
            let screen = NSScreen.screens.first(where: { $0.frame.intersects(rect) }),
            let displayID = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
        else { throw ScreenCaptureError.displayNotFound }

        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
            throw ScreenCaptureError.displayNotFound
        }
        let ownApplications = content.applications.filter { $0.processID == getpid() }
        let filter = SCContentFilter(display: display, excludingApplications: ownApplications, exceptingWindows: [])

        let region = rect.intersection(screen.frame)
        let scale = min(screen.backingScaleFactor, maximumEdge / max(region.width, region.height))

        let configuration = SCStreamConfiguration()
        // ScreenCaptureKit measures from the display's top-left corner.
        configuration.sourceRect = CGRect(
            x: region.minX - screen.frame.minX,
            y: screen.frame.maxY - region.maxY,
            width: region.width,
            height: region.height
        )
        configuration.width = Int(region.width * scale)
        configuration.height = Int(region.height * scale)
        configuration.showsCursor = false

        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
        guard let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw ScreenCaptureError.encodingFailed
        }
        return data
    }
}
