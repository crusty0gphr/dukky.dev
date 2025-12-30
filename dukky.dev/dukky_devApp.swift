//
//  dukky_devApp.swift
//  dukky.dev
//
//  Main entry point for the Dukky desktop pet application.
//  This app displays a floating 3D duck that quacks randomly and responds to clicks.
//

import SwiftUI
import AppKit

// MARK: - App Entry Point

/// The main SwiftUI app structure.
/// Uses @NSApplicationDelegateAdaptor to bridge SwiftUI lifecycle with AppKit's NSApplicationDelegate.
/// This is necessary because we need AppKit's NSPanel for the floating transparent window.
@main
struct dukky_devApp: App {
    /// Bridges to AppKit's application delegate for window management
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Empty Settings scene - the app has no main window, only the floating panel
        // The actual UI is managed by FloatingDuckPanelController via the AppDelegate
        Settings {
            EmptyView()
        }
    }
}

// MARK: - App Delegate

/// Handles application lifecycle and manages the floating duck panel.
/// @MainActor ensures all UI operations happen on the main thread.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Controller that manages the floating duck panel window
    private var panelController: FloatingDuckPanelController?

    /// Menu bar status item (shows duck emoji in the top menu bar)
    private var statusItem: NSStatusItem?

    /// Called when the application finishes launching.
    /// Sets up the menu bar item and shows the floating duck panel.
    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBarItem()
        panelController = FloatingDuckPanelController()
        panelController?.showPanel()
    }

    /// Creates and configures the menu bar status item.
    /// The menu bar shows a duck emoji (🦆) and provides a quit option.
    /// This is the only way to quit the app since LSUIElement=YES hides it from the Dock.
    private func setupMenuBarItem() {
        // Create status item with variable length to fit the emoji
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            button.title = "🦆"  // Duck emoji as the menu bar icon
            button.font = NSFont.systemFont(ofSize: 16)  // Size: 16pt for visibility
        }

        // Create dropdown menu with quit option
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Quit Dukky", action: #selector(quitApp), keyEquivalent: "q"))
        statusItem?.menu = menu
    }

    /// Terminates the application when user selects "Quit Dukky" from menu bar
    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
