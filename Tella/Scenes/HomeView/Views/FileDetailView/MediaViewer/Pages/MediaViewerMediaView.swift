//
//  MediaViewerMediaView.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import AVFoundation
import UIKit

/// Draws a photo, or a video over its thumbnail. `ZoomableMediaView` gives it the media's shape.
final class MediaViewerMediaView: UIView {

    private(set) var hasFullImage = false

    /// Called when the media's size is known or changes.
    var onMediaSizeChange: ((CGSize?) -> Void)?

    private var mediaSize: CGSize? {
        didSet {
            guard mediaSize != oldValue else { return }
            onMediaSizeChange?(mediaSize)
        }
    }

    private let imageView = UIImageView()
    private let playerView = VideoPlayerView()
    private var readyForDisplayObservation: NSKeyValueObservation?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear

        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        if #available(iOS 17.0, *) {
            imageView.preferredImageDynamicRange = .high
        }
        playerView.backgroundColor = .clear
        playerView.isHidden = true

        addSubview(imageView)
        addSubview(playerView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageView.frame = bounds
        playerView.frame = bounds
    }

    func showPlaceholder(_ image: UIImage?, mediaSize: CGSize?) {
        hasFullImage = false
        imageView.image = image
        imageView.isHidden = false
        self.mediaSize = mediaSize
    }

    func showImage(_ image: UIImage) {
        hasFullImage = true
        imageView.image = image
        imageView.isHidden = false
        mediaSize = image.size
    }

    func attachPlayer(_ player: AVPlayer?) {
        readyForDisplayObservation = nil
        if playerView.player !== player {
            playerView.player = player
        }
        playerView.isHidden = player == nil

        guard player != nil else {
            imageView.isHidden = false
            return
        }

        readyForDisplayObservation = playerView.playerLayer.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.updateForPlayerLayer()
            }
        }
    }

    func reset() {
        attachPlayer(nil)
        imageView.image = nil
        hasFullImage = false
        mediaSize = nil
    }

    /// Hides the thumbnail at the video's first frame, and takes the video's size.
    private func updateForPlayerLayer() {
        guard playerView.player != nil else { return }
        let isReadyForDisplay = playerView.playerLayer.isReadyForDisplay
        imageView.isHidden = isReadyForDisplay

        if isReadyForDisplay,
           let size = playerView.player?.currentItem?.presentationSize,
           size.width > 0, size.height > 0 {
            mediaSize = size
        }
    }
}
