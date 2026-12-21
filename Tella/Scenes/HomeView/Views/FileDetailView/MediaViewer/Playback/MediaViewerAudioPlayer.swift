//
//  MediaViewerAudioPlayer.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import AVFoundation
import Combine
import Foundation

/// Plays the audio file of the current page, decrypted in memory.
final class MediaViewerAudioPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {

    /// The loaded file, or the one being decrypted.
    @Published private(set) var fileID: String?
    /// True once the file is decrypted, ready to play.
    @Published private(set) var isReady = false
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0

    /// Sends a file that can't be played, such as one in an unsupported format.
    let fileCannotPlay = PassthroughSubject<String, Never>()

    private let vaultManager: VaultManagerInterface
    private var player: AVAudioPlayer?
    /// Updates the elapsed time during playback.
    private var timer: Timer?
    /// Changes with each file, to drop a file decrypted after the user left it.
    private var loadID = UUID()

    init(vaultManager: VaultManagerInterface) {
        self.vaultManager = vaultManager
    }

    deinit {
        timer?.invalidate()
    }

    /// Decrypts `file` if it's audio and not loaded yet, releasing the previous file.
    func load(_ file: VaultFileDB?) {
        guard let file, file.tellaFileType == .audio, let id = file.id else {
            stop()
            return
        }
        guard id != fileID else { return }
        stop()
        fileID = id
        let loadID = loadID
        let vaultManager = vaultManager
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let data = vaultManager.loadFileData(file: file)
            DispatchQueue.main.async {
                guard let self, self.loadID == loadID else { return }
                guard let data, let player = try? AVAudioPlayer(data: data) else {
                    self.stop()
                    self.fileCannotPlay.send(id)
                    return
                }
                player.delegate = self
                self.player = player
                self.duration = player.duration
                self.isReady = true
            }
        }
    }

    func togglePlayback() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    /// Plays in the background: starting the audio session can block the main thread.
    private func play() {
        guard let player else { return }
        isPlaying = true
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let isStarted = player.play()
            DispatchQueue.main.async {
                guard let self, self.player === player, self.isPlaying else {
                    // Paused or closed meanwhile.
                    player.pause()
                    return
                }
                if isStarted {
                    self.startTimer()
                } else {
                    self.isPlaying = false
                }
            }
        }
    }

    func pause() {
        guard let player else { return }
        player.pause()
        isPlaying = false
        stopTimer()
        currentTime = player.currentTime
    }

    /// Goes forward by `interval`, or back when it is negative.
    func skip(by interval: TimeInterval) {
        guard let player else { return }
        player.currentTime = min(max(player.currentTime + interval, 0), player.duration)
        currentTime = player.currentTime
    }

    /// Stops the audio and releases the decrypted file.
    func stop() {
        guard fileID != nil else { return }
        loadID = UUID()
        stopTimer()
        player?.stop()
        player = nil
        fileID = nil
        isReady = false
        isPlaying = false
        currentTime = 0
        duration = 0
    }

    private func startTimer() {
        stopTimer()
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.updateTime()
        }
        // Keep updating while swiping.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func updateTime() {
        guard let player else { return }
        currentTime = player.currentTime
        // A call or another app may have stopped the audio.
        if !player.isPlaying {
            isPlaying = false
            stopTimer()
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard player === self.player else { return }
        // Plays from the start next time.
        player.currentTime = 0
        isPlaying = false
        stopTimer()
        currentTime = 0
    }
}
