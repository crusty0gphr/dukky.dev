//
//  QuackScheduler.swift
//  dukky.dev
//
//  Schedules random quacks at configurable intervals using Swift concurrency.
//  Supports cancellation, rescheduling, and interval constraints.
//

import Foundation

// MARK: - Quack Scheduler

/// Schedules random quacks at intervals between a minimum and maximum time.
///
/// Features:
/// - Random intervals between minInterval and maxInterval seconds
/// - Hard minimum prevents quacking too frequently
/// - Cancellable - can stop scheduled quacks
/// - Resettable - can restart the timer (e.g., when user clicks)
///
/// Uses Swift's modern concurrency (async/await, Task) instead of Timer for:
/// - Better cancellation support
/// - Cleaner code without selector-based callbacks
/// - Integration with Swift's structured concurrency
///
/// Example configuration:
/// ```
/// QuackScheduler(
///     minInterval: 25,     // At least 25 seconds between quacks
///     maxInterval: 120,    // At most 120 seconds between quacks
///     hardMinimum: 10      // Never quack more than once per 10 seconds
/// )
/// ```
@MainActor
final class QuackScheduler {

    // MARK: - Configuration

    /// Minimum seconds between random quacks (after hardMinimum check)
    /// Actual minimum used is max(hardMinimum, minInterval)
    private let minInterval: TimeInterval

    /// Maximum seconds between random quacks
    /// Each quack delay is randomly chosen in range [minInterval, maxInterval]
    private let maxInterval: TimeInterval

    /// Absolute minimum interval - enforced regardless of minInterval setting
    /// Prevents the duck from quacking too rapidly even if configured otherwise
    private let hardMinimum: TimeInterval

    // MARK: - State

    /// The currently scheduled Task (if any)
    /// Stored so we can cancel it when rescheduling or stopping
    private var scheduledTask: Task<Void, Never>?

    /// Callback invoked when it's time to quack
    /// Set by start() method
    private var onQuack: (() -> Void)?

    // MARK: - Initialization

    /// Creates a quack scheduler with the specified interval constraints.
    ///
    /// - Parameters:
    ///   - minInterval: Minimum seconds between quacks (clamped to hardMinimum)
    ///   - maxInterval: Maximum seconds between quacks (clamped to minInterval)
    ///   - hardMinimum: Absolute minimum interval (enforced regardless of other settings)
    ///
    /// The actual intervals used are:
    /// - effectiveMin = max(hardMinimum, minInterval)
    /// - effectiveMax = max(effectiveMin, maxInterval)
    ///
    /// This ensures maxInterval ≥ minInterval ≥ hardMinimum
    init(minInterval: TimeInterval, maxInterval: TimeInterval, hardMinimum: TimeInterval) {
        // Ensure minInterval is at least hardMinimum
        self.minInterval = max(hardMinimum, minInterval)

        // Ensure maxInterval is at least minInterval
        self.maxInterval = max(self.minInterval, maxInterval)

        self.hardMinimum = hardMinimum
    }

    // MARK: - Starting and Stopping

    /// Starts the scheduler with the given callback.
    ///
    /// The callback will be invoked at random intervals between
    /// minInterval and maxInterval seconds.
    ///
    /// - Parameter onQuack: Callback to invoke when it's time to quack
    func start(onQuack: @escaping () -> Void) {
        self.onQuack = onQuack
        scheduleNext()
    }

    /// Stops the scheduler and cancels any pending quack.
    ///
    /// Call this when the duck is being removed or the app is terminating.
    func stop() {
        scheduledTask?.cancel()
        scheduledTask = nil
    }

    // MARK: - Rescheduling

    /// Resets the schedule, starting a new random countdown.
    ///
    /// Use this when the user clicks the duck - it cancels the current
    /// scheduled quack and starts a fresh timer. This prevents the duck
    /// from quacking immediately after a user-triggered quack.
    func resetSchedule() {
        scheduleNext()
    }

    // MARK: - Internal Scheduling

    /// Schedules the next quack after a random delay.
    ///
    /// Process:
    /// 1. Cancel any existing scheduled task
    /// 2. Pick a random delay in [minInterval, maxInterval]
    /// 3. Create a new Task that sleeps for the delay
    /// 4. When delay expires, call onQuack and schedule the next one
    ///
    /// The Task is stored in scheduledTask so it can be cancelled
    /// if resetSchedule() or stop() is called.
    private func scheduleNext() {
        // Cancel any existing scheduled quack
        scheduledTask?.cancel()

        // Pick random delay between min and max intervals
        // TimeInterval.random(in:) provides uniform distribution
        let delay = TimeInterval.random(in: minInterval...maxInterval)

        // Create a new task that will execute after the delay
        // Task<Void, Never> means it returns nothing and never throws
        scheduledTask = Task { [weak self] in
            do {
                // Sleep for the random delay
                // Task.sleep is cancellable - throws CancellationError if cancelled
                try await Task.sleep(for: .seconds(delay))

                // Double-check we weren't cancelled during sleep
                guard !Task.isCancelled else { return }

                // Time to quack! Invoke the callback
                self?.onQuack?()

                // Schedule the next quack (creates recurring behavior)
                self?.scheduleNext()
            } catch {
                // Task was cancelled (CancellationError) - do nothing
                // This is expected when resetSchedule() or stop() is called
            }
        }
    }
}
