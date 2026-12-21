//
//  MediaViewerDocumentPageCell.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import PDFKit
import UIKit

/// A page that shows a PDF at page width. Swiping down from its top closes the viewer.
final class MediaViewerDocumentPageCell: MediaViewerPageCell, UIGestureRecognizerDelegate {

    /// True once the PDF shows.
    var hasDocument: Bool {
        document != nil
    }

    /// True when zoomed in past the page width.
    override var isZoomedIn: Bool {
        document != nil && pdfView.scaleFactor > pdfView.scaleFactorForSizeToFit * 1.01
    }

    /// True at the top of the PDF at page width, where swiping down closes. Also while loading.
    override var isAtTop: Bool {
        guard document != nil else { return true }
        guard let scrollView, !isZoomedIn else { return false }
        return scrollView.contentOffset.y <= 1 - scrollView.adjustedContentInset.top
    }

    private var document: PDFDocument? {
        get { pdfView.document }
        set {
            guard newValue !== pdfView.document else { return }
            pdfView.document = newValue
            resetZoom()
        }
    }

    /// PDFKit's scroll view inside the PDF view.
    private var scrollView: UIScrollView? {
        pdfView.subviews.lazy.compactMap { $0 as? UIScrollView }.first
    }

    private let pdfView = PDFView()
    private lazy var singleTapGesture = UITapGestureRecognizer(target: self, action: #selector(handleDocumentTap))
    /// Makes single taps wait, so a double tap doesn't toggle the bars twice.
    private let doubleTapGesture = UITapGestureRecognizer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        pdfView.backgroundColor = .clear
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.autoScales = true
        addContentView(pdfView)

        doubleTapGesture.numberOfTapsRequired = 2
        singleTapGesture.require(toFail: doubleTapGesture)
        for gesture in [doubleTapGesture, singleTapGesture] {
            // The PDF still gets the taps, for links and text selection.
            gesture.cancelsTouchesInView = false
            gesture.delegate = self
            pdfView.addGestureRecognizer(gesture)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let frame = insetFrame
        guard pdfView.frame != frame else { return }
        let sizeChanged = pdfView.frame.size != frame.size
        pdfView.frame = frame
        // Like photos, reset the zoom on rotation.
        if sizeChanged {
            resetZoom()
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        document = nil
    }

    /// Shows the PDF if it's open already, or else the loading indicator.
    func show(_ file: VaultFileDB, document: PDFDocument?) {
        self.file = file
        self.document = document
        setLoading(document == nil)
    }

    /// Shows the PDF once it is open.
    func didOpen(_ document: PDFDocument) {
        self.document = document
        setLoading(false)
    }

    /// Ends the current pinch, so the PDF goes back to page width.
    override func cancelZooming() {
        guard let pinchGesture = scrollView?.pinchGestureRecognizer, pinchGesture.isEnabled else { return }
        pinchGesture.isEnabled = false
        pinchGesture.isEnabled = true
    }

    override func isScrollGesture(_ gesture: UIGestureRecognizer) -> Bool {
        gesture === scrollView?.panGestureRecognizer
    }

    override func didLeaveScreen() {
        // Release the decrypted PDF; it reopens at page width.
        document = nil
    }

    /// Fits the PDF to the page width.
    private func resetZoom() {
        // Zoom from page width up to 5x, like photos.
        let fittingScale = pdfView.scaleFactorForSizeToFit
        if document != nil, fittingScale > 0 {
            pdfView.minScaleFactor = fittingScale
            pdfView.maxScaleFactor = fittingScale * 5
            pdfView.scaleFactor = fittingScale
        }
        // Zooming turns this off.
        pdfView.autoScales = true
    }

    /// True when `point`, in the PDF view, is on a link.
    private func isLink(at point: CGPoint) -> Bool {
        guard let page = pdfView.page(for: point, nearest: false),
              let annotation = page.annotation(at: pdfView.convert(point, to: page)) else {
            return false
        }
        return annotation.url != nil || annotation.action != nil || annotation.destination != nil
    }

    @objc private func handleDocumentTap() {
        onSingleTap?()
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === singleTapGesture else {
            return super.gestureRecognizerShouldBegin(gestureRecognizer)
        }
        // A tap on a link only follows it.
        return !isLink(at: gestureRecognizer.location(in: pdfView))
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        // Don't block the PDF's own gestures.
        true
    }
}
