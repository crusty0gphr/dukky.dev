//
//  DuckSceneDriver.swift
//  dukky.dev
//
//  Manages the 3D SceneKit scene containing the duck model.
//  Handles model loading, materials, lighting, camera, and animations.
//

import SceneKit
import Foundation

// MARK: - Duck Scene Driver

/// Manages the 3D SceneKit scene for rendering the duck.
///
/// Responsibilities:
/// - Loading and positioning the USDZ duck model
/// - Setting up PBR (Physically Based Rendering) materials
/// - Configuring three-point lighting (key, fill, ambient)
/// - Setting up an orthographic camera
/// - Running continuous swing animation
/// - Triggering squeeze animation on quack
///
/// Node Hierarchy:
/// ```
/// scene.rootNode
/// ├── duckRootNode (receives swing rotation)
/// │   └── duckVisualNode (receives squeeze scale + base yaw)
/// │       └── [USDZ model nodes]
/// ├── keyLightNode
/// ├── fillLightNode
/// ├── ambientLightNode
/// └── cameraNode
/// ```
@MainActor
final class DuckSceneDriver {

    // MARK: - Scene Properties

    /// The SceneKit scene containing all nodes
    let scene: SCNScene

    /// Parent node for the duck - receives swing rotation animation
    /// Separated from visual node so swing doesn't interfere with squeeze
    private let duckRootNode: SCNNode

    /// Node containing the actual duck model - receives squeeze animation and base orientation
    private let duckVisualNode: SCNNode

    // MARK: - Animation Parameters

    /// Amplitude of the swing animation in radians
    /// Value: 0.10 rad ≈ 5.7° rotation left/right
    private let swingAmplitude: CGFloat = 0.10

    /// Duration of one complete swing cycle (left → right → left) in seconds
    /// Value: 6.0 seconds for a gentle, relaxed swing
    private let swingPeriod: TimeInterval = 6.0

    /// Base Y-axis rotation to orient the duck facing the camera
    /// Value: π radians (180°) - rotates duck to face forward
    private let baseYawRadians: CGFloat = .pi

    // MARK: - Size Parameters

    /// Target size for the duck model after normalization
    /// The duck's largest dimension will be scaled to this value
    /// Value: 1.4 scene units
    private let targetDuckSize: CGFloat = 1.4

    /// Stores the normalized scale for use in squeeze animation
    /// This ensures squeeze animation multiplies the correct base scale
    private var baseScale: SCNVector3 = SCNVector3(1, 1, 1)

    // MARK: - Initialization

    /// Creates the scene and sets up all components
    init() {
        // Create scene with transparent background
        scene = SCNScene()
        scene.background.contents = NSColor.clear

        // Create node hierarchy:
        // duckRootNode (swing) → duckVisualNode (squeeze + yaw) → model
        duckRootNode = SCNNode()
        duckRootNode.name = "duckRoot"
        scene.rootNode.addChildNode(duckRootNode)

        duckVisualNode = SCNNode()
        duckVisualNode.name = "duckVisual"
        duckRootNode.addChildNode(duckVisualNode)

        // Setup all scene components
        loadDuckModel()
        setupMaterials()
        setupLighting()
        setupCamera()
        startSwingAnimation()
    }

    // MARK: - Model Loading

    /// Loads the duck USDZ model from the app bundle.
    ///
    /// Steps:
    /// 1. Locate the USDZ file in the bundle
    /// 2. Load it as an SCNScene
    /// 3. Clone all child nodes into duckVisualNode
    /// 4. Normalize the scale to fit target size
    /// 5. Apply base rotation to face camera
    private func loadDuckModel() {
        guard let url = Bundle.main.url(forResource: "dukky.dev", withExtension: "usdz") else {
            print("Error: Could not find dukky.dev.usdz in bundle")
            return
        }

        do {
            // Load USDZ with consistency checking
            let duckScene = try SCNScene(url: url, options: [.checkConsistency: true])

            // Clone all nodes from the loaded scene into our visual node
            for child in duckScene.rootNode.childNodes {
                duckVisualNode.addChildNode(child.clone())
            }

            // Scale and center the model
            normalizeScale()

            // Rotate to face forward (toward camera)
            duckVisualNode.eulerAngles.y = baseYawRadians

        } catch {
            print("Error loading USDZ: \(error)")
        }
    }

    // MARK: - Scale Normalization

    /// Scales and centers the duck model to fit the target size.
    ///
    /// Process:
    /// 1. Get the model's bounding box (min and max corners)
    /// 2. Calculate dimensions in each axis
    /// 3. Find the largest dimension
    /// 4. Calculate scale factor: targetSize / largestDimension
    /// 5. Apply uniform scale to maintain proportions
    /// 6. Center the model at origin
    private func normalizeScale() {
        // Get bounding box corners
        let (minVec, maxVec) = duckVisualNode.boundingBox

        // Calculate dimensions
        let sizeX = maxVec.x - minVec.x
        let sizeY = maxVec.y - minVec.y
        let sizeZ = maxVec.z - minVec.z

        // Find largest dimension to scale uniformly
        let maxDimension = max(sizeX, max(sizeY, sizeZ))
        guard maxDimension > 0 else { return }

        // Calculate uniform scale factor
        // Formula: scaleFactor = targetSize / currentSize
        let scaleFactor = targetDuckSize / maxDimension

        // Store base scale for squeeze animation
        baseScale = SCNVector3(scaleFactor, scaleFactor, scaleFactor)
        duckVisualNode.scale = baseScale

        // Center the model at origin
        // Formula: offset = -center × scale
        // Center = (min + max) / 2 for each axis
        let centerX = (minVec.x + maxVec.x) / 2 * scaleFactor
        let centerY = (minVec.y + maxVec.y) / 2 * scaleFactor
        let centerZ = (minVec.z + maxVec.z) / 2 * scaleFactor
        duckVisualNode.position = SCNVector3(-centerX, -centerY, -centerZ)
    }

    // MARK: - Materials Setup

    /// Configures PBR materials for a smooth, glossy rubber look.
    ///
    /// For each geometry in the model:
    /// - Uses physically based lighting model
    /// - Metalness: 0.0 (non-metallic, like plastic/rubber)
    /// - Roughness: 0.25 (fairly smooth, glossy surface)
    /// - Subdivision: 2 levels (smooths polygon edges)
    private func setupMaterials() {
        duckVisualNode.enumerateChildNodes { node, _ in
            guard let geometry = node.geometry else { return }

            // Subdivide geometry to smooth out visible polygons
            // Level 2 = each triangle subdivided into 16 triangles
            geometry.subdivisionLevel = 2

            for material in geometry.materials {
                // PBR lighting for realistic appearance
                material.lightingModel = .physicallyBased

                // Non-metallic surface (like rubber or plastic)
                material.metalness.contents = 0.0

                // Smooth surface with some glossiness
                // Lower value = smoother/shinier
                material.roughness.contents = 0.25
            }
        }
    }

    // MARK: - Lighting Setup

    /// Sets up three-point lighting for the scene.
    ///
    /// Lighting configuration:
    /// - **Key Light**: Main directional light from upper-left, casts shadows
    /// - **Fill Light**: Secondary light from opposite side, softer
    /// - **Ambient Light**: Overall base illumination
    private func setupLighting() {
        // MARK: Key Light (Main Light)
        // Primary light source - creates main shadows and highlights
        let keyLight = SCNLight()
        keyLight.type = .directional
        keyLight.intensity = 1200  // Bright main light

        // Shadow configuration
        keyLight.castsShadow = true
        keyLight.shadowMode = .deferred       // Deferred shadow rendering
        keyLight.shadowSampleCount = 16       // Shadow quality (higher = smoother)
        keyLight.shadowRadius = 12.0          // Shadow blur radius
        keyLight.shadowColor = NSColor.black.withAlphaComponent(0.4)  // 40% opacity

        let keyLightNode = SCNNode()
        keyLightNode.light = keyLight
        // Angle: 60° down (π/3), 30° from left (π/6)
        keyLightNode.eulerAngles = SCNVector3(-CGFloat.pi / 3, CGFloat.pi / 6, 0)
        scene.rootNode.addChildNode(keyLightNode)

        // MARK: Fill Light
        // Secondary light to soften shadows on opposite side
        let fillLight = SCNLight()
        fillLight.type = .directional
        fillLight.intensity = 400  // Dimmer than key light
        fillLight.castsShadow = false  // No additional shadows

        let fillLightNode = SCNNode()
        fillLightNode.light = fillLight
        // Angle: 30° down (π/6), 45° from right (-π/4)
        fillLightNode.eulerAngles = SCNVector3(-CGFloat.pi / 6, -CGFloat.pi / 4, 0)
        scene.rootNode.addChildNode(fillLightNode)

        // MARK: Ambient Light
        // Overall base illumination to prevent pure black shadows
        let ambientLight = SCNLight()
        ambientLight.type = .ambient
        ambientLight.intensity = 300
        ambientLight.color = NSColor.white

        let ambientNode = SCNNode()
        ambientNode.light = ambientLight
        scene.rootNode.addChildNode(ambientNode)
    }

    // MARK: - Camera Setup

    /// Sets up an orthographic camera for a flat, isometric-like view.
    ///
    /// Camera configuration:
    /// - Orthographic projection (no perspective distortion)
    /// - Scale: 1.3 (controls zoom level - smaller = more zoomed in)
    /// - Position: Offset to create 3/4 view angle
    /// - Constrained to always look at the duck
    private func setupCamera() {
        let camera = SCNCamera()

        // Orthographic projection - no perspective (parallel lines stay parallel)
        camera.usesOrthographicProjection = true

        // Orthographic scale controls how much of the scene is visible
        // Smaller value = more zoomed in
        camera.orthographicScale = 1.3

        let cameraNode = SCNNode()
        cameraNode.camera = camera

        // Camera position creates a 3/4 view (slightly from side and above)
        // Position: X=1.2 (right), Y=1.5 (up), Z=3.5 (toward viewer)
        cameraNode.position = SCNVector3(1.2, 1.5, 4.5)

        // Constraint: Always look at the duck's root node
        let lookAtConstraint = SCNLookAtConstraint(target: duckRootNode)
        lookAtConstraint.isGimbalLockEnabled = true  // Prevents camera roll
        cameraNode.constraints = [lookAtConstraint]

        scene.rootNode.addChildNode(cameraNode)
    }

    // MARK: - Swing Animation

    /// Starts the continuous left/right swing animation.
    ///
    /// Animation details:
    /// - Applied to duckRootNode (not visual node) to avoid conflicts with squeeze
    /// - Rotates ±0.10 radians (~5.7°) on Y-axis
    /// - Full cycle: 6 seconds (3s left, 3s right)
    /// - Uses ease-in-out timing for natural feel
    /// - Runs forever
    private func startSwingAnimation() {
        // Rotate to left position
        let swingLeft = SCNAction.rotateTo(
            x: 0,
            y: -swingAmplitude,  // Negative = rotate left
            z: 0,
            duration: swingPeriod / 2,  // Half period for one direction
            usesShortestUnitArc: true
        )
        swingLeft.timingMode = .easeInEaseOut  // Smooth acceleration/deceleration

        // Rotate to right position
        let swingRight = SCNAction.rotateTo(
            x: 0,
            y: swingAmplitude,   // Positive = rotate right
            z: 0,
            duration: swingPeriod / 2,
            usesShortestUnitArc: true
        )
        swingRight.timingMode = .easeInEaseOut

        // Create repeating sequence: left → right → left → ...
        let swingSequence = SCNAction.sequence([swingLeft, swingRight])
        let repeatSwing = SCNAction.repeatForever(swingSequence)

        // Run on root node (separate from visual node to avoid squeeze conflicts)
        duckRootNode.runAction(repeatSwing, forKey: "swing")
    }

    // MARK: - Squeeze Animation

    /// Triggers the squeeze (squash and stretch) animation.
    ///
    /// Animation creates a "rubber" squish effect:
    /// 1. **Squash phase** (0.1s): Compress vertically, expand horizontally
    ///    - X scale: 1.0 → 1.08 (8% wider)
    ///    - Y scale: 1.0 → 0.92 (8% shorter)
    ///    - Z scale: 1.0 → 1.08 (8% deeper)
    /// 2. **Restore phase** (0.15s): Return to normal size
    ///
    /// Uses smooth ease-in-out interpolation formula:
    /// `eased = t² × (3 - 2t)` (Hermite smoothstep)
    func squeeze() {
        // Cancel any existing squeeze animation
        duckVisualNode.removeAction(forKey: "squeeze")

        // Squash multipliers (relative to base scale)
        let squashMultX: CGFloat = 1.08   // 8% wider
        let squashMultY: CGFloat = 0.92   // 8% shorter
        let squashMultZ: CGFloat = 1.08   // 8% deeper

        // Capture base scale for use in animation closures
        let base = baseScale

        // MARK: Squash Phase
        // Duration: 0.1 seconds - quick squash
        let squash = SCNAction.customAction(duration: 0.1) { node, elapsed in
            // Calculate progress (0 to 1)
            let t = elapsed / 0.1

            // Smooth interpolation using Hermite smoothstep: t² × (3 - 2t)
            // This creates ease-in-out effect
            let eased = t * t * (3 - 2 * t)

            // Interpolate from base scale to squashed scale
            // Formula: currentScale = base × (1 + (multiplier - 1) × eased)
            node.scale = SCNVector3(
                base.x * (1.0 + (squashMultX - 1.0) * eased),
                base.y * (1.0 + (squashMultY - 1.0) * eased),
                base.z * (1.0 + (squashMultZ - 1.0) * eased)
            )
        }

        // MARK: Restore Phase
        // Duration: 0.15 seconds - slightly slower return for bounce feel
        let restore = SCNAction.customAction(duration: 0.15) { node, elapsed in
            let t = elapsed / 0.15
            let eased = t * t * (3 - 2 * t)

            // Interpolate from squashed scale back to base scale
            // Formula: currentScale = base × (squashMult + (1 - squashMult) × eased)
            node.scale = SCNVector3(
                base.x * (squashMultX + (1.0 - squashMultX) * eased),
                base.y * (squashMultY + (1.0 - squashMultY) * eased),
                base.z * (squashMultZ + (1.0 - squashMultZ) * eased)
            )
        }

        // Run squash → restore sequence on visual node
        let squeezeSequence = SCNAction.sequence([squash, restore])
        duckVisualNode.runAction(squeezeSequence, forKey: "squeeze")
    }
}
