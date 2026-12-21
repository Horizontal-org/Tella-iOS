//
//  MediaViewerCloseGesture.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import UIKit

/// Swiping down or pinching in shrinks the page. Released far, fast or small enough, the viewer
/// closes; otherwise the page goes back.
@MainActor
final class MediaViewerCloseGesture: NSObject {

    /// Closing progress from 0 to 1, to fade the rest of the viewer.
    var onProgress: ((CGFloat) -> Void)?
    /// Closes the viewer from where the gesture left the page.
    var onFinish: ((MediaViewerPageCell, MediaViewerTransition.ClosingFallback) -> Void)?

    /// True while the user swipes or pinches to close.
    var isActive: Bool {
        interaction != nil
    }

    /// False while the viewer opens and closes.
    var isEnabled = true {
        didSet {
            panGesture.isEnabled = isEnabled
            pinchGesture.isEnabled = isEnabled
        }
    }

    private struct Interaction {
        enum Kind {
            case swipe
            case pinch
        }

        let kind: Kind
        let page: MediaViewerPageCell
        /// Where the gesture started, in the viewer's coordinates.
        let startLocation: CGPoint
    }

    private let pager: MediaViewerPager
    /// The viewer's view, where the gestures are measured.
    private let coordinateView: UIView
    private lazy var panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
    private lazy var pinchGesture = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
    private var interaction: Interaction?
    private var pinchStartedAtDefaultZoom = false

    init(pager: MediaViewerPager, coordinateView: UIView) {
        self.pager = pager
        self.coordinateView = coordinateView
        super.init()

        panGesture.delegate = self
        panGesture.maximumNumberOfTouches = 1
        pager.collectionView.addGestureRecognizer(panGesture)

        pinchGesture.delegate = self
        pager.collectionView.addGestureRecognizer(pinchGesture)
    }

    /// Puts the page back, as on rotation.
    func cancel(animated: Bool) {
        guard let interaction else { return }
        self.interaction = nil

        let restore = {
            interaction.page.pageView.transform = .identity
            self.onProgress?(0)
        }
        guard animated else {
            restore()
            pager.collectionView.isScrollEnabled = true
            return
        }
        UIView.animate(withDuration: 0.3,
                       delay: 0,
                       usingSpringWithDamping: 0.9,
                       initialSpringVelocity: 0,
                       options: [.beginFromCurrentState, .allowUserInteraction],
                       animations: restore) { _ in
            // Unless another gesture began or the viewer started closing meanwhile.
            if self.interaction == nil, self.isEnabled {
                self.pager.collectionView.isScrollEnabled = true
            }
        }
    }

    /// Swiping down shrinks the page; releasing far or fast enough closes.
    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        switch gesture.state {
        case .began:
            begin(.swipe, at: gesture.location(in: coordinateView))

        case .changed:
            guard interaction?.kind == .swipe else { return }
            let translation = gesture.translation(in: coordinateView)
            let progress = min(max(translation.y / (coordinateView.bounds.height / 2), 0), 1)
            update(translation: translation, scale: 1 - progress * 0.4, progress: progress)

        case .ended:
            guard interaction?.kind == .swipe else { return }
            let translation = gesture.translation(in: coordinateView)
            let velocity = gesture.velocity(in: coordinateView)
            if velocity.y > 800 || (translation.y > 100 && velocity.y > -100) {
                finish(fallback: .slideDown)
            } else {
                cancel(animated: true)
            }

        case .cancelled, .failed:
            if interaction?.kind == .swipe {
                cancel(animated: true)
            }

        default:
            break
        }
    }

    /// Pinching in at the default zoom shrinks the page; releasing small enough closes.
    @objc private func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        switch gesture.state {
        case .began:
            pinchStartedAtDefaultZoom = pager.currentPage?.isZoomedIn == false

        case .changed:
            if interaction == nil {
                guard pinchStartedAtDefaultZoom,
                      gesture.scale < 0.95,
                      gesture.numberOfTouches >= 2,
                      let page = pager.currentPage,
                      !page.isZoomedIn else {
                    return
                }
                // Stop the page's zoom: the pinch now closes.
                page.cancelZooming()
                begin(.pinch, at: gesture.location(in: coordinateView))
            }
            guard let interaction, interaction.kind == .pinch else { return }

            let scale = min(max(gesture.scale, 0.2), 1)
            let location = gesture.location(in: coordinateView)
            let translation = CGPoint(x: location.x - interaction.startLocation.x,
                                      y: location.y - interaction.startLocation.y)
            let progress = min(max((1 - scale) / 0.5, 0), 1)
            update(translation: translation, scale: scale, progress: progress)

        case .ended:
            guard interaction?.kind == .pinch else { return }
            if gesture.scale < 0.85 || gesture.velocity < -0.5 {
                finish(fallback: .fade)
            } else {
                cancel(animated: true)
            }

        case .cancelled, .failed:
            if interaction?.kind == .pinch {
                cancel(animated: true)
            }

        default:
            break
        }
    }

    private func begin(_ kind: Interaction.Kind, at location: CGPoint) {
        guard interaction == nil, let page = pager.currentPage else { return }
        interaction = Interaction(kind: kind, page: page, startLocation: location)
        pager.collectionView.isScrollEnabled = false
    }

    private func update(translation: CGPoint, scale: CGFloat, progress: CGFloat) {
        guard let interaction else { return }
        let pageView = interaction.page.pageView
        let pageCenter = interaction.page.contentView.convert(pageView.center, to: coordinateView)
        let anchor = interaction.startLocation

        // Scale around the gesture's start, keeping the file under the fingers.
        let offset = CGPoint(x: (anchor.x - pageCenter.x) * (1 - scale) + translation.x,
                             y: (anchor.y - pageCenter.y) * (1 - scale) + translation.y)
        pageView.transform = CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: offset.x, ty: offset.y)
        onProgress?(progress)
    }

    private func finish(fallback: MediaViewerTransition.ClosingFallback) {
        guard let interaction else { return }
        self.interaction = nil
        onFinish?(interaction.page, fallback)
    }
}

// MARK: - UIGestureRecognizerDelegate

extension MediaViewerCloseGesture: UIGestureRecognizerDelegate {

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        // A zoomed-in page pans and zooms instead of closing.
        guard interaction == nil,
              pager.isSettled,
              let page = pager.currentPage,
              !page.isZoomedIn else {
            return false
        }
        guard gestureRecognizer === panGesture else { return true }
        // A PDF scrolls back to its top first.
        guard page.isAtTop else { return false }
        let velocity = panGesture.velocity(in: coordinateView)
        return velocity.y > 0 && velocity.y > abs(velocity.x)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        // The closing pinch runs alongside the page's zoom pinch.
        gestureRecognizer === pinchGesture && otherGestureRecognizer is UIPinchGestureRecognizer
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        // The PDF scrolls once the swipe is known not to close the viewer.
        gestureRecognizer === panGesture && pager.currentPage?.isScrollGesture(otherGestureRecognizer) == true
    }
}
