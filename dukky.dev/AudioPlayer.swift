//
//  AudioPlayer.swift
//  dukky.dev
//
//  Simple audio player for playing the quack sound effect.
//  Uses AVFoundation's AVAudioPlayer for efficient audio playback.
//

import AVFoundation

// MARK: - Audio Player

/// Handles playback of the quack sound effect.
///
/// This class:
/// - Loads the quack.mp3 file from the app bundle on initialization
/// - Pre-buffers the audio for instant playback (no delay when triggered)
/// - Supports rapid re-triggering by resetting playhead position
///
/// AVAudioPlayer is used because:
/// - Simple API for one-shot sound effects
/// - Supports common formats (MP3, WAV, AAC)
/// - Low latency when pre-buffered with prepareToPlay()
final class AudioPlayer {

    // MARK: - Properties

    /// The underlying AVAudioPlayer instance
    /// Optional because loading might fail if file is missing or corrupted
    private var player: AVAudioPlayer?

    // MARK: - Initialization

    /// Creates an audio player and loads the quack sound.
    ///
    /// The sound is loaded immediately and pre-buffered for instant playback.
    init() {
        loadSound()
    }

    // MARK: - Sound Loading

    /// Loads the quack.mp3 file from the app bundle.
    ///
    /// Steps:
    /// 1. Locate quack.mp3 in the main bundle
    /// 2. Create AVAudioPlayer with the file URL
    /// 3. Call prepareToPlay() to pre-buffer audio data
    ///
    /// prepareToPlay() is important because:
    /// - Pre-loads audio data into memory
    /// - Acquires audio hardware resources
    /// - Reduces latency on first play() call
    private func loadSound() {
        // Look for quack.mp3 in the app bundle
        guard let url = Bundle.main.url(forResource: "quack", withExtension: "mp3") else {
            print("Error: Could not find quack.mp3 in bundle")
            return
        }

        do {
            // Create player with the audio file
            player = try AVAudioPlayer(contentsOf: url)

            // Pre-buffer audio for instant playback
            // This minimizes latency when play() is called
            player?.prepareToPlay()
        } catch {
            print("Error loading audio: \(error)")
        }
    }

    // MARK: - Playback

    /// Plays the quack sound effect.
    ///
    /// If the sound is already playing, this method:
    /// 1. Resets the playhead to the beginning (currentTime = 0)
    /// 2. Starts playback from the beginning
    ///
    /// This allows rapid re-triggering - clicking the duck multiple times
    /// in quick succession will restart the sound each time.
    func play() {
        // Reset playhead to beginning (allows re-triggering while playing)
        player?.currentTime = 0

        // Start or restart playback
        player?.play()
    }
}
