//
//  MediaViewerTransition.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import UIKit

@MainActor
final class MediaViewerTransition {

    enum ClosingFallback {
        case slideDown
        case fade
    }

    private struct Geometry {
        /// Moves and scales the page so its media covers the thumbnail.
        let transform: CGAffineTransform
        let scale: CGFloat
        /// The part of the page that fits the thumbnail, in page coordinates.
        let thumbnailCrop: CGRect
        /// The part of the page showing the media, in page coordinates.
        let contentCrop: CGRect
    }

    private let openingThumbnail: MediaViewerThumbnail?
    private var openingContentCrop: CGRect?

    init(openingThumbnail: MediaViewerThumbnail?) {
        self.openingThumbnail = openingThumbnail
    }

    /// Places the current page over its thumbnail before the first frame; without one, it fades in.
    func prepareOpening(in collectionView: UICollectionView,
                        page: @autoclosure () -> MediaViewerPageCell?,
                        coordinateView: UIView) {
        collectionView.layoutIfNeeded()
        let page = page()
        page?.layoutIfNeeded()

        guard let openingThumbnail,
              let page = page as? MediaViewerMediaPageCell,
              let geometry = geometry(for: page, thumbnail: openingThumbnail, in: coordinateView) else {
            collectionView.alpha = 0
            return
        }
        page.pageView.transform = geometry.transform
        page.crop(to: geometry.thumbnailCrop, cornerRadius: openingThumbnail.cornerRadius / geometry.scale)
        openingContentCrop = geometry.contentCrop
    }

    func animateOpening(in collectionView: UICollectionView,
                        page: MediaViewerPageCell?,
                        setVisibility: @escaping () -> Void,
                        completion: @escaping () -> Void) {
        let contentCrop = openingContentCrop
        openingContentCrop = nil

        UIView.animate(withDuration: 0.3,
                       delay: 0,
                       usingSpringWithDamping: 1,
                       initialSpringVelocity: 0,
                       options: []) {
            if let page, let contentCrop {
                page.pageView.transform = .identity
                page.crop(to: contentCrop, cornerRadius: 0)
            }
            collectionView.alpha = 1
            setVisibility()
        } completion: { _ in
            page?.removeCrop()
            MediaViewerThumbnailRegistry.shared.setHiddenFileID(nil)
            completion()
        }
    }

    /// Shrinks the media into its thumbnail if it's still on screen.
    func close(from page: MediaViewerPageCell?,
               in coordinateView: UIView,
               fallback: ClosingFallback,
               usesThumbnail: Bool = true,
               setVisibility: @escaping () -> Void,
               completion: @escaping () -> Void) {
        guard usesThumbnail, let mediaPage = page as? MediaViewerMediaPageCell,
              let thumbnail = MediaViewerThumbnailRegistry.shared.thumbnail(for: mediaPage.file?.id),
              let geometry = geometry(for: mediaPage, thumbnail: thumbnail, in: coordinateView) else {
            closeWithoutThumbnail(from: page,
                                  distance: coordinateView.bounds.height,
                                  fallback: fallback,
                                  setVisibility: setVisibility,
                                  completion: completion)
            return
        }

        MediaViewerThumbnailRegistry.shared.setHiddenFileID(mediaPage.file?.id)
        mediaPage.crop(to: geometry.contentCrop, cornerRadius: 0)

        UIView.animate(withDuration: 0.35,
                       delay: 0,
                       usingSpringWithDamping: 1,
                       initialSpringVelocity: 0,
                       options: [.beginFromCurrentState]) {
            mediaPage.pageView.transform = geometry.transform
            mediaPage.crop(to: geometry.thumbnailCrop, cornerRadius: thumbnail.cornerRadius / geometry.scale)
            setVisibility()
        } completion: { _ in
            MediaViewerThumbnailRegistry.shared.setHiddenFileID(nil)
            // Show the thumbnail again before the viewer goes.
            DispatchQueue.main.async { completion() }
        }
    }

    private func closeWithoutThumbnail(from page: MediaViewerPageCell?,
                                       distance: CGFloat,
                                       fallback: ClosingFallback,
                                       setVisibility: @escaping () -> Void,
                                       completion: @escaping () -> Void) {
        UIView.animate(withDuration: 0.25,
                       delay: 0,
                       options: [.beginFromCurrentState, .curveEaseIn]) {
            if let pageView = page?.pageView {
                switch fallback {
                case .slideDown:
                    pageView.transform = pageView.transform
                        .concatenating(CGAffineTransform(translationX: 0, y: distance))
                case .fade:
                    pageView.transform = pageView.transform.scaledBy(x: 0.9, y: 0.9)
                    pageView.alpha = 0
                }
            }
            setVisibility()
        } completion: { _ in
            completion()
        }
    }

    /// The transform and crop that fit the media into its thumbnail.
    private func geometry(for page: MediaViewerMediaPageCell, thumbnail: MediaViewerThumbnail, in coordinateView: UIView) -> Geometry? {
        let pageView = page.pageView
        let mediaFrame = page.mediaFrame
        let thumbnailFrame = coordinateView.convert(thumbnail.frame, from: nil)
        guard mediaFrame.width > 0, mediaFrame.height > 0,
              thumbnailFrame.width > 0, thumbnailFrame.height > 0 else {
            return nil
        }

        // The page's untransformed center, in the viewer.
        let pageCenter = page.contentView.convert(pageView.center, to: coordinateView)
        let pageOrigin = CGPoint(x: pageCenter.x - pageView.bounds.width / 2,
                                 y: pageCenter.y - pageView.bounds.height / 2)
        let content = mediaFrame.offsetBy(dx: pageOrigin.x, dy: pageOrigin.y)

        let scale = max(thumbnailFrame.width / content.width, thumbnailFrame.height / content.height)
        let translation = CGPoint(x: thumbnailFrame.midX - pageCenter.x - scale * (content.midX - pageCenter.x),
                                  y: thumbnailFrame.midY - pageCenter.y - scale * (content.midY - pageCenter.y))
        let transform = CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: translation.x, ty: translation.y)

        let cropSize = CGSize(width: thumbnailFrame.width / scale, height: thumbnailFrame.height / scale)
        let thumbnailCrop = CGRect(x: mediaFrame.midX - cropSize.width / 2,
                                   y: mediaFrame.midY - cropSize.height / 2,
                                   width: cropSize.width,
                                   height: cropSize.height)
        let contentCrop = mediaFrame.intersection(pageView.bounds)

        return Geometry(transform: transform,
                        scale: scale,
                        thumbnailCrop: thumbnailCrop,
                        contentCrop: contentCrop.isNull ? pageView.bounds : contentCrop)
    }
}

private extension MediaViewerPageCell {

    /// Shows only `rect` of the page, in `pageView` coordinates.
    func crop(to rect: CGRect, cornerRadius: CGFloat) {
        if pageView.mask == nil {
            let cropView = UIView()
            cropView.backgroundColor = .black
            pageView.mask = cropView
        }
        pageView.mask?.frame = rect
        pageView.mask?.layer.cornerRadius = cornerRadius
    }

    func removeCrop() {
        pageView.mask = nil
    }
}
