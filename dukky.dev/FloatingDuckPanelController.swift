//
//  FloatingDuckPanelController.swift
//  dukky.dev
//
//  Manages the floating transparent NSPanel that contains the 3D duck.
//  Handles window creation, positioning, persistence, and screen change events.
//

import AppKit
import SwiftUI

// MARK: - Floating Panel Controller

/// Controls the floating transparent panel that displays the duck.
/// Responsible for:
/// - Creating and configuring the borderless NSPanel
/// - Positioning the panel (default: top-right corner)
/// - Persisting and restoring position across app launches
/// - Handling screen resolution/configuration changes
@MainActor
final class FloatingDuckPanelController {

    // MARK: - Properties

    /// The floating panel window (nil until showPanel() is called)
    private var panel: NSPanel?

    /// Controller for the duck's 3D scene, animations, and quack scheduling
    private var duckController: DuckController?

    /// Observer for screen configuration changes (resolution, display added/removed)
    private var screenObserver: Any?

    // MARK: - Dimensions

    /// Size of the panel window in points (width × height)
    /// The panel is square: 280pt × 280pt
    private let panelSize: CGFloat = 280

    /// Padding from screen edges when positioning at default location (top-right)
    /// Value: 16pt from the right and top edges
    private let edgePadding: CGFloat = 16

    // MARK: - Position Persistence Keys

    /// UserDefaults key for storing the X position as a ratio (0.0 to 1.0)
    /// Stored as ratio to handle resolution changes gracefully
    private let positionXKey = "dukky.position.xRatio"

    /// UserDefaults key for storing the Y position as a ratio (0.0 to 1.0)
    private let positionYKey = "dukky.position.yRatio"

    // MARK: - Initialization

    init() {
        setupScreenChangeObserver()
    }

    deinit {
        // Clean up notification observer to prevent memory leaks
        if let observer = screenObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    // MARK: - Panel Creation

    /// Creates and displays the floating duck panel.
    /// This method:
    /// 1. Creates a borderless, transparent NSPanel
    /// 2. Configures it to float above all windows and appear on all Spaces
    /// 3. Sets up the duck view hierarchy (SwiftUI host + mouse capture overlay)
    /// 4. Restores saved position or defaults to top-right corner
    func showPanel() {
        // Prevent creating multiple panels
        guard panel == nil else { return }

        // Create the panel with specified dimensions
        // NSPanel is a subclass of NSWindow designed for auxiliary windows
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: panelSize, height: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],  // No title bar, doesn't steal focus
            backing: .buffered,  // Double-buffered for smooth rendering
            defer: false  // Create window immediately
        )

        // MARK: Panel Appearance Configuration

        panel.isOpaque = false              // Allow transparency
        panel.backgroundColor = .clear       // Fully transparent background
        panel.hasShadow = false             // No window shadow (duck has its own)
        panel.level = .screenSaver          // Float above all other windows
        panel.collectionBehavior = [
            .canJoinAllSpaces,              // Visible on all virtual desktops (Spaces)
            .fullScreenAuxiliary,           // Visible over fullscreen apps
            .ignoresCycle                   // Skip in Cmd+Tab window cycling
        ]
        panel.ignoresMouseEvents = false    // Accept mouse clicks and drags
        panel.isMovableByWindowBackground = false  // We handle dragging ourselves
        panel.hidesOnDeactivate = false     // Stay visible when app loses focus

        // MARK: View Hierarchy Setup

        // Create the duck controller (manages 3D scene and quack scheduling)
        let controller = DuckController()
        self.duckController = controller

        // Mouse capture view: transparent overlay that handles drag and click events
        // Placed on top of the SwiftUI view to intercept all mouse events
        let mouseCaptureView = MouseCaptureView(
            frame: NSRect(x: 0, y: 0, width: panelSize, height: panelSize),
            onClick: { [weak controller] in
                controller?.handleClick()  // Trigger squeeze + quack on click
            }
        )

        // SwiftUI host view: contains the 3D SceneKit view
        let duckHostView = DuckHostView(controller: controller)
        let hostingView = NSHostingView(rootView: duckHostView)
        hostingView.frame = NSRect(x: 0, y: 0, width: panelSize, height: panelSize)

        // Container view holds both the SceneKit view and mouse capture overlay
        // Order matters: hostingView first (bottom), mouseCaptureView second (top)
        let containerView = NSView(frame: NSRect(x: 0, y: 0, width: panelSize, height: panelSize))
        containerView.addSubview(hostingView)
        containerView.addSubview(mouseCaptureView)

        // Enable auto-resizing for both subviews
        hostingView.autoresizingMask = [.width, .height]
        mouseCaptureView.autoresizingMask = [.width, .height]

        panel.contentView = containerView

        // Position the panel (restore saved position or use default)
        restoreOrDefaultPosition(panel)

        // Show the panel and bring it to front
        panel.orderFrontRegardless()
        self.panel = panel

        // Start the random quack timer
        controller.startQuackScheduler()
    }

    // MARK: - Position Management

    /// Restores the panel position from UserDefaults, or positions at top-right corner.
    ///
    /// Position is stored as ratios (0.0 to 1.0) relative to screen's visible frame.
    /// This allows the position to adapt to different screen resolutions.
    ///
    /// - Parameter panel: The panel to position
    private func restoreOrDefaultPosition(_ panel: NSPanel) {
        guard let screen = NSScreen.main else { return }
        let visibleFrame = screen.visibleFrame  // Excludes menu bar and Dock

        // Check if we have a saved position
        if let xRatio = UserDefaults.standard.object(forKey: positionXKey) as? CGFloat,
           let yRatio = UserDefaults.standard.object(forKey: positionYKey) as? CGFloat {
            // Calculate absolute position from saved ratios
            // Formula: absolutePos = frameMin + (ratio × frameSize)
            let x = visibleFrame.minX + xRatio * visibleFrame.width
            let y = visibleFrame.minY + yRatio * visibleFrame.height
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        } else {
            // Default position: top-right corner with padding
            // X: right edge - panel width - padding
            // Y: top edge - panel height - padding
            let x = visibleFrame.maxX - panelSize - edgePadding
            let y = visibleFrame.maxY - panelSize - edgePadding
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }
    }

    /// Saves the current panel position to UserDefaults.
    ///
    /// Position is stored as ratios (0.0 to 1.0) for resolution independence.
    /// Formula: ratio = (position - frameMin) / frameSize
    func savePosition() {
        guard let panel = panel, let screen = NSScreen.main else { return }
        let visibleFrame = screen.visibleFrame
        let origin = panel.frame.origin

        // Convert absolute position to ratios (0.0 to 1.0)
        let xRatio = (origin.x - visibleFrame.minX) / visibleFrame.width
        let yRatio = (origin.y - visibleFrame.minY) / visibleFrame.height

        UserDefaults.standard.set(xRatio, forKey: positionXKey)
        UserDefaults.standard.set(yRatio, forKey: positionYKey)
    }

    /// Ensures the panel stays within the visible screen bounds.
    ///
    /// Called when screen configuration changes (resolution change, display disconnected, etc.)
    /// Clamps the panel position so it doesn't end up off-screen.
    private func clampToMainScreen() {
        guard let panel = panel, let screen = NSScreen.main else { return }
        let visibleFrame = screen.visibleFrame
        var origin = panel.frame.origin

        // Clamp X: must be between left edge and (right edge - panel width)
        origin.x = max(visibleFrame.minX, min(origin.x, visibleFrame.maxX - panelSize))
        // Clamp Y: must be between bottom edge and (top edge - panel height)
        origin.y = max(visibleFrame.minY, min(origin.y, visibleFrame.maxY - panelSize))

        panel.setFrameOrigin(origin)
        savePosition()
    }

    // MARK: - Screen Change Handling

    /// Sets up observer for screen configuration changes.
    ///
    /// When the screen resolution changes or displays are added/removed,
    /// we need to ensure the panel doesn't end up off-screen.
    private func setupScreenChangeObserver() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            // Dispatch to MainActor to safely access UI
            Task { @MainActor [weak self] in
                self?.clampToMainScreen()
            }
        }
    }
}
