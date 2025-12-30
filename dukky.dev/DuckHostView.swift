//
//  DuckHostView.swift
//  dukky.dev
//
//  SwiftUI views that host the SceneKit 3D rendering.
//  Bridges between SwiftUI and SceneKit using NSViewRepresentable.
//

import SwiftUI
import SceneKit

// MARK: - Duck Host View

/// Main SwiftUI view that displays the duck.
///
/// This view wraps the SceneKit view and sizes it to match the panel.
/// The controller is passed in to access the 3D scene.
struct DuckHostView: View {
    /// Controller providing access to the duck's 3D scene
    var controller: DuckController

    var body: some View {
        // Embed the SceneKit view with fixed dimensions
        // Size: 280pt × 280pt (matches panel size)
        DuckSceneView(scene: controller.sceneDriver.scene)
            .frame(width: 280, height: 280)
    }
}

// MARK: - SceneKit View Wrapper

/// Bridges SceneKit's SCNView to SwiftUI using NSViewRepresentable.
///
/// NSViewRepresentable allows embedding AppKit views (like SCNView) in SwiftUI.
/// This view renders the 3D duck scene with proper configuration for
/// transparent background and smooth animation.
struct DuckSceneView: NSViewRepresentable {

    /// The SceneKit scene to render (contains duck, lights, camera)
    let scene: SCNScene

    /// Creates and configures the SCNView.
    ///
    /// Configuration:
    /// - Transparent background (for floating window effect)
    /// - 4× multisampling antialiasing (smooth edges)
    /// - Manual lighting (we set up our own lights)
    /// - No camera control (fixed camera position)
    /// - 60 FPS animation
    ///
    /// - Parameter context: The representable context
    /// - Returns: Configured SCNView
    func makeNSView(context: Context) -> SCNView {
        let scnView = SCNView()

        // Assign our scene
        scnView.scene = scene

        // Transparent background - essential for floating panel
        scnView.backgroundColor = .clear

        // Antialiasing: 4× multisampling smooths jagged edges
        // Higher values (8X, 16X) use more GPU but look smoother
        scnView.antialiasingMode = .multisampling4X

        // Disable default lighting - we use custom three-point lighting
        scnView.autoenablesDefaultLighting = false

        // Disable camera control - user shouldn't be able to rotate/zoom
        scnView.allowsCameraControl = false

        // Enable continuous rendering for animations
        scnView.isPlaying = true

        // Target frame rate: 60 FPS for smooth animations
        scnView.preferredFramesPerSecond = 60

        return scnView
    }

    /// Called when SwiftUI state changes.
    /// Currently no updates needed since scene is static.
    func updateNSView(_ nsView: SCNView, context: Context) {
        // No dynamic updates needed
    }
}
