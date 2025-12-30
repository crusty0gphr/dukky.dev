//
//  MouseCaptureView.swift
//  dukky.dev
//
//  Transparent overlay view that captures mouse events for dragging and clicking.
//  Distinguishes between clicks (trigger quack) and drags (move window).
//

import AppKit

// MARK: - Mouse Capture View

/// A transparent NSView overlay that handles mouse interactions.
///
/// This view sits on top of the SceneKit view and intercepts all mouse events.
/// It distinguishes between:
/// - **Click**: Mouse moved less than threshold (6pt) → triggers onClick callback
/// - **Drag**: Mouse moved more than threshold → moves the window
///
/// The view tracks total mouse movement to make this distinction.
final class MouseCaptureView: NSView {

    // MARK: - Properties

    /// Callback invoked when a click (not drag) is detected
    private let onClick: () -> Void

    /// Mouse position when mouseDown occurred (in screen coordinates)
    private var initialMouseLocation: NSPoint?

    /// Window origin when mouseDown occurred
    private var initialWindowOrigin: NSPoint?

    /// Maximum distance the mouse has moved from initial position (in points)
    /// Used to distinguish clicks from drags
    private var totalMovement: CGFloat = 0

    // MARK: - Thresholds

    /// Movement threshold to distinguish click vs drag (in points)
    /// If mouse moves less than this distance, it's considered a click
    /// Value: 6pt - allows for slight hand tremor without triggering drag
    private let clickThreshold: CGFloat = 6

    // MARK: - Initialization

    /// Creates a mouse capture view with a click callback
    /// - Parameters:
    ///   - frame: The view's frame rectangle
    ///   - onClick: Callback invoked when user clicks (not drags)
    init(frame: NSRect, onClick: @escaping () -> Void) {
        self.onClick = onClick
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Mouse Event Handling

    /// Called when mouse button is pressed down.
    /// Records the initial mouse position and window origin for drag calculation.
    override func mouseDown(with event: NSEvent) {
        // Record starting positions for drag calculation
        initialMouseLocation = NSEvent.mouseLocation  // Screen coordinates
        initialWindowOrigin = window?.frame.origin
        totalMovement = 0  // Reset movement tracker
    }

    /// Called continuously while mouse is being dragged.
    /// Calculates delta from initial position and moves the window accordingly.
    override func mouseDragged(with event: NSEvent) {
        guard let window = window,
              let initialMouse = initialMouseLocation,
              let initialOrigin = initialWindowOrigin else { return }

        // Get current mouse position in screen coordinates
        let currentMouse = NSEvent.mouseLocation

        // Calculate how far mouse has moved from initial position
        let deltaX = currentMouse.x - initialMouse.x
        let deltaY = currentMouse.y - initialMouse.y

        // Track maximum movement distance using Pythagorean theorem:
        // distance = √(deltaX² + deltaY²)
        // We use max() to keep the largest movement seen during this drag
        totalMovement = max(totalMovement, sqrt(deltaX * deltaX + deltaY * deltaY))

        // Calculate new window position:
        // newOrigin = initialOrigin + delta
        let newOrigin = NSPoint(
            x: initialOrigin.x + deltaX,
            y: initialOrigin.y + deltaY
        )

        // Move the window to follow the mouse
        window.setFrameOrigin(newOrigin)
    }

    /// Called when mouse button is released.
    /// Determines if this was a click or drag based on total movement.
    override func mouseUp(with event: NSEvent) {
        if totalMovement < clickThreshold {
            // Movement was small enough to be considered a click
            // (allows for slight hand tremor)
            onClick()
        } else {
            // This was a drag - save the new position
            savePanelPosition()
        }

        // Reset tracking state for next interaction
        initialMouseLocation = nil
        initialWindowOrigin = nil
        totalMovement = 0
    }

    // MARK: - Position Persistence

    /// Saves the current window position to UserDefaults.
    ///
    /// Position is stored as ratios (0.0 to 1.0) relative to screen size.
    /// This allows the position to be restored correctly even if screen resolution changes.
    ///
    /// Formula: ratio = (position - frameMin) / frameSize
    private func savePanelPosition() {
        guard let screen = NSScreen.main else { return }
        guard let window = window else { return }

        let visibleFrame = screen.visibleFrame  // Screen area excluding menu bar and Dock
        let origin = window.frame.origin

        // Convert absolute position to ratio (0.0 to 1.0)
        let xRatio = (origin.x - visibleFrame.minX) / visibleFrame.width
        let yRatio = (origin.y - visibleFrame.minY) / visibleFrame.height

        // Save to UserDefaults (same keys used by FloatingDuckPanelController)
        UserDefaults.standard.set(xRatio, forKey: "dukky.position.xRatio")
        UserDefaults.standard.set(yRatio, forKey: "dukky.position.yRatio")
    }

    // MARK: - First Responder

    /// Allows this view to become first responder (receive keyboard events)
    override var acceptsFirstResponder: Bool { true }

    /// Accepts first mouse click without requiring the window to be key
    /// This is important for a floating panel that doesn't activate on click
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
