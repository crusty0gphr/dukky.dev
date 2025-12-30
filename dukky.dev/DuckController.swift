//
//  DuckController.swift
//  dukky.dev
//
//  Central controller that coordinates the duck's behavior.
//  Manages the 3D scene, audio playback, and quack scheduling.
//

import Foundation
import SceneKit
import Observation

// MARK: - Duck Controller

/// Central controller for the duck's behavior.
///
/// Coordinates three main components:
/// - **DuckSceneDriver**: Manages 3D rendering, animations (swing, squeeze)
/// - **AudioPlayer**: Plays the quack sound effect
/// - **QuackScheduler**: Schedules random quacks at intervals
///
/// @Observable enables SwiftUI to react to state changes.
/// @MainActor ensures all operations happen on the main thread.
@MainActor
@Observable
final class DuckController {

    // MARK: - Properties

    /// Manages the 3D SceneKit scene, duck model, and animations
    let sceneDriver: DuckSceneDriver

    /// Schedules random quacks at configurable intervals
    private let quackScheduler: QuackScheduler

    /// Plays the quack sound effect
    private let audioPlayer: AudioPlayer

    // MARK: - Initialization

    /// Creates a new duck controller with all its components.
    ///
    /// Configures the quack scheduler with:
    /// - Minimum interval: 25 seconds
    /// - Maximum interval: 120 seconds (2 minutes)
    /// - Hard minimum: 10 seconds (never quacks more frequently than this)
    init() {
        self.sceneDriver = DuckSceneDriver()
        self.audioPlayer = AudioPlayer()
        self.quackScheduler = QuackScheduler(
            minInterval: 25,      // Minimum 25 seconds between random quacks
            maxInterval: 120,     // Maximum 120 seconds (2 minutes) between quacks
            hardMinimum: 10       // Never quack more than once per 10 seconds
        )
    }

    // MARK: - Quack Scheduling

    /// Starts the random quack scheduler.
    ///
    /// Once started, the duck will quack at random intervals between
    /// minInterval and maxInterval seconds. Each quack also triggers
    /// the squeeze animation.
    func startQuackScheduler() {
        quackScheduler.start { [weak self] in
            self?.quackWithSqueeze()
        }
    }

    // MARK: - Click Handling

    /// Handles user clicking on the duck.
    ///
    /// When clicked:
    /// 1. Immediately plays quack sound and squeeze animation
    /// 2. Resets the random quack timer (next random quack starts counting from now)
    func handleClick() {
        quackWithSqueeze()
        quackScheduler.resetSchedule()  // Reset timer so next quack is delayed
    }

    // MARK: - Quack Action

    /// Performs a quack with accompanying squeeze animation.
    ///
    /// This is the combined action triggered by both:
    /// - User clicks
    /// - Random quack timer
    private func quackWithSqueeze() {
        sceneDriver.squeeze()   // Visual feedback: squash and stretch animation
        audioPlayer.play()      // Audio feedback: quack sound
    }
}
