//
//  MediaViewerMediaPageCell.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import UIKit

/// A zoomable page for a photo or video. It shows the stored thumbnail until the file is
/// decrypted, which happens only on the settled page.
final class MediaViewerMediaPageCell: MediaViewerPageCell {

    /// Draws the photo or video, or its thumbnail meanwhile.
    let mediaView: MediaViewerMediaView

    /// The photo or video's frame, in `pageView` coordinates.
    var mediaFrame: CGRect {
        mediaView.convert(mediaView.bounds, to: pageView)
    }

    override var isZoomedIn: Bool {
        zoomView.isZoomedIn
    }

    private let zoomView: ZoomableMediaView

    override init(frame: CGRect) {
        let mediaView = MediaViewerMediaView()
        self.mediaView = mediaView
        zoomView = ZoomableMediaView(mediaView: mediaView)
        super.init(frame: frame)

        zoomView.onSingleTap = { [weak self] in self?.onSingleTap?() }
        // Zoomed in, the media stops at its own edges.
        mediaView.onMediaSizeChange = { [weak self] size in self?.zoomView.mediaSize = size }
        addContentView(zoomView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        zoomView.frame = pageView.bounds
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        zoomView.resetZoom(animated: false)
        mediaView.reset()
    }

    /// Shows the stored thumbnail of `file` until its photo or video is ready.
    func show(_ file: VaultFileDB) {
        self.file = file
        let thumbnail = file.thumbnailImage
        let placeholder = thumbnail.size.width > 0 && thumbnail.size.height > 0 ? thumbnail : nil
        mediaView.showPlaceholder(placeholder, mediaSize: placeholder?.size ?? file.mediaSize)
    }

    /// Shows the photo once it is decoded.
    func showImage(_ image: UIImage) {
        mediaView.showImage(image)
        setLoading(false)
    }

    override func cancelZooming() {
        zoomView.cancelZooming()
        zoomView.resetZoom(animated: false)
    }

    override func didLeaveScreen() {
        zoomView.resetZoom(animated: false)
        // Release the shared video player and the decrypted photo.
        mediaView.attachPlayer(nil)
        if let file, mediaView.hasFullImage {
            show(file)
        }
    }
}
