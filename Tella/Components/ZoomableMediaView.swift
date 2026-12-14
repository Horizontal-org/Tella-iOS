//
//  ZoomableMediaView.swift
//  Tella
//
//  Created by Dhekra Rouatbi on 3/9/2026.
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import UIKit

final class ZoomableMediaView: UIScrollView, UIScrollViewDelegate, UIGestureRecognizerDelegate {

    let mediaView: UIView

    /// Called on a single tap that isn't part of a double tap.
    var onSingleTap: (() -> Void)? {
        didSet {
            singleTapGesture.isEnabled = onSingleTap != nil
        }
    }

    /// The media's size, which shapes `mediaView` so zooming stops at its edges. Nil fills the view.
    var mediaSize: CGSize? {
        didSet {
            // Keep the zoom when the photo replaces a thumbnail of almost the same shape.
            let size = fittingMediaSize
            let currentSize = mediaView.bounds.size
            guard abs(size.width - currentSize.width) >= 1 || abs(size.height - currentSize.height) >= 1 else { return }
            layOutMedia()
        }
    }

    var isZoomedIn: Bool {
        zoomScale > minimumZoomScale + 0.01
    }

    /// The size of `mediaView` at the default zoom: the media fitted in this view.
    private var fittingMediaSize: CGSize {
        guard let mediaSize, mediaSize.width > 0, mediaSize.height > 0 else { return bounds.size }
        let scale = min(bounds.width / mediaSize.width, bounds.height / mediaSize.height)
        return CGSize(width: mediaSize.width * scale, height: mediaSize.height * scale)
    }

    private var viewportSize = CGSize.zero

    private lazy var doubleTapGesture = UITapGestureRecognizer(
        target: self,
        action: #selector(handleDoubleTap(_:))
    )

    private lazy var singleTapGesture = UITapGestureRecognizer(
        target: self,
        action: #selector(handleSingleTap)
    )

    init(mediaView: UIView) {
        self.mediaView = mediaView
        super.init(frame: .zero)

        delegate = self
        minimumZoomScale = 1
        maximumZoomScale = 5
        bouncesZoom = true
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        backgroundColor = .clear

        doubleTapGesture.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTapGesture)
        singleTapGesture.require(toFail: doubleTapGesture)
        singleTapGesture.delegate = self
        singleTapGesture.isEnabled = false
        addGestureRecognizer(singleTapGesture)
        addSubview(mediaView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Also called while zooming and scrolling, which must keep the layout.
        guard bounds.size != viewportSize else { return }
        layOutMedia()
    }

    func viewForZooming(in _: UIScrollView) -> UIView? {
        mediaView
    }

    func scrollViewDidZoom(_: UIScrollView) {
        centerMedia()
    }

    /// Fits `mediaView` in this view at the default zoom, and centers it.
    private func layOutMedia() {
        viewportSize = bounds.size
        resetZoom(animated: false)
        let size = fittingMediaSize
        mediaView.frame = CGRect(origin: .zero, size: size)
        contentSize = size
        centerMedia()
        contentOffset = CGPoint(x: -contentInset.left, y: -contentInset.top)
    }

    /// Centers the media while it's smaller than the view.
    private func centerMedia() {
        let horizontalInset = max(0, (bounds.width - contentSize.width) / 2)
        let verticalInset = max(0, (bounds.height - contentSize.height) / 2)
        contentInset = UIEdgeInsets(
            top: verticalInset,
            left: horizontalInset,
            bottom: verticalInset,
            right: horizontalInset
        )
    }

    func resetZoom(animated: Bool) {
        setZoomScale(minimumZoomScale, animated: animated)
    }

    /// Ends the current pinch, so the zoom bounces back to a valid scale.
    func cancelZooming() {
        pinchGestureRecognizer?.isEnabled = false
        pinchGestureRecognizer?.isEnabled = true
    }

    @objc private func handleSingleTap() {
        onSingleTap?()
    }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if zoomScale > minimumZoomScale {
            resetZoom(animated: true)
            return
        }

        let targetScale: CGFloat = 2.5
        let point = gesture.location(in: mediaView)
        let targetSize = CGSize(
            width: bounds.width / targetScale,
            height: bounds.height / targetScale
        )
        let targetRect = CGRect(
            x: point.x - targetSize.width / 2,
            y: point.y - targetSize.height / 2,
            width: targetSize.width,
            height: targetSize.height
        )

        zoom(to: targetRect, animated: true)
    }

    // MARK: - UIGestureRecognizerDelegate

    /// Lets a swipe or pinch that starts as the single tap fires run with it, not be cancelled.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        gestureRecognizer === singleTapGesture
    }
}
