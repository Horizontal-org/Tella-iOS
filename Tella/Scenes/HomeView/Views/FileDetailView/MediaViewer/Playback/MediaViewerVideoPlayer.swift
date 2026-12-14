//
//  MediaViewerVideoPlayer.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import Combine
import Foundation

/// Shows the current video in its page. `PlayerViewModel` decrypts and plays it.
@MainActor
final class MediaViewerVideoPlayer {

    private let playerViewModel: PlayerViewModel
    /// Finds a file's page while it's on screen.
    private let page: (String) -> MediaViewerMediaPageCell?
    private var readiness: AnyCancellable?

    init(playerViewModel: PlayerViewModel, page: @escaping (String) -> MediaViewerMediaPageCell?) {
        self.playerViewModel = playerViewModel
        self.page = page
        readiness = playerViewModel.$videoIsReady
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self, let fileID = self.playerViewModel.currentFile?.id else { return }
                self.page(fileID)?.setLoading(!self.playerViewModel.videoIsReady)
            }
    }

    deinit {
        // Delete the decrypted copy, as when the app locks.
        Task { @MainActor [playerViewModel] in playerViewModel.stop() }
    }

    /// Plays `file` if it's a video, and stops the previous one.
    func play(_ file: VaultFileDB?) {
        guard let file, file.tellaFileType == .video, let fileID = file.id else {
            stop()
            return
        }
        guard !plays(file) else { return }
        stop()
        playerViewModel.play(file)
        if let page = page(fileID) {
            show(in: page, file: file)
        }
    }

    /// Shows the video in `page` if it's the one playing, or else the thumbnail.
    func show(in page: MediaViewerMediaPageCell, file: VaultFileDB) {
        let plays = plays(file)
        page.mediaView.attachPlayer(plays ? playerViewModel.player : nil)
        page.setLoading(plays && !playerViewModel.videoIsReady)
    }

    /// Pauses, or stops a video still decrypting, so it doesn't start unseen.
    func pause() {
        guard playerViewModel.videoIsReady else {
            stop()
            return
        }
        playerViewModel.player.pause()
    }

    /// Stops the video and deletes its decrypted copy.
    func stop() {
        guard let fileID = playerViewModel.currentFile?.id else { return }
        if let page = page(fileID) {
            page.mediaView.attachPlayer(nil)
            page.setLoading(false)
        }
        playerViewModel.stop()
    }

    /// The playing video's decrypted copy, to edit or save `file` without decrypting it again.
    func decryptedCopy(of file: VaultFileDB) -> URL? {
        guard plays(file), playerViewModel.videoIsReady else { return nil }
        return playerViewModel.currentVideoURL
    }

    private func plays(_ file: VaultFileDB) -> Bool {
        file.id != nil && file.id == playerViewModel.currentFile?.id
    }
}
