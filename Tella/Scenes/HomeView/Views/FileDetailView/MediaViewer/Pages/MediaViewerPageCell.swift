//
//  MediaViewerPageCell.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import SwiftUI
import UIKit

/// The base class of the viewer's pages, one file each.
class MediaViewerPageCell: UICollectionViewCell {

    /// The gap between pages, half on each side.
    static let pageGap: CGFloat = 20

    /// The page's content, which the opening and closing animations move and scale.
    let pageView = UIView()

    var file: VaultFileDB?

    /// Called on a single tap that isn't part of a double tap.
    var onSingleTap: (() -> Void)?

    /// The space taken by the app bar and the screen edges.
    var contentInsets: UIEdgeInsets = .zero {
        didSet {
            guard contentInsets != oldValue else { return }
            setNeedsLayout()
        }
    }

    /// The page inside `contentInsets`, for PDFs, audio and cards. Photos and videos fill the page.
    var insetFrame: CGRect {
        pageView.bounds.inset(by: contentInsets)
    }

    /// When zoomed in, pinches and swipes move the page instead of closing the viewer.
    var isZoomedIn: Bool {
        false
    }

    /// When scrolled down, swiping down scrolls up instead of closing the viewer.
    var isAtTop: Bool {
        true
    }

    /// Catches the taps around the content.
    private let tapView = UIView()
    /// Shows while the file is decrypted.
    private let activityIndicator = UIActivityIndicatorView(style: .large)

    override init(frame: CGRect) {
        super.init(frame: frame)
        activityIndicator.color = .white
        activityIndicator.hidesWhenStopped = true
        tapView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleSingleTap)))

        contentView.addSubview(pageView)
        pageView.addSubview(tapView)
        pageView.addSubview(activityIndicator)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        // Not `frame`, which is undefined while `pageView` is transformed.
        let size = CGSize(width: max(contentView.bounds.width - Self.pageGap, 0),
                          height: contentView.bounds.height)
        pageView.bounds = CGRect(origin: .zero, size: size)
        pageView.center = CGPoint(x: contentView.bounds.midX, y: contentView.bounds.midY)
        tapView.frame = pageView.bounds
        activityIndicator.center = CGPoint(x: size.width / 2, y: size.height / 2)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        file = nil
        // Undo the opening or closing animation.
        pageView.transform = .identity
        pageView.alpha = 1
        pageView.mask = nil
        setLoading(false)
    }

    /// Adds the content view, above the tap view and below the loading indicator.
    func addContentView(_ view: UIView) {
        pageView.insertSubview(view, belowSubview: activityIndicator)
    }

    func setLoading(_ isLoading: Bool) {
        if isLoading {
            activityIndicator.startAnimating()
        } else {
            activityIndicator.stopAnimating()
        }
    }

    /// Ends the current zoom pinch, so the pinch closes the viewer instead.
    func cancelZooming() {}

    /// True when `gesture` scrolls the page.
    func isScrollGesture(_ gesture: UIGestureRecognizer) -> Bool {
        false
    }

    /// Called when the page leaves the screen, to reset the zoom and release the decrypted file.
    func didLeaveScreen() {}

    @objc private func handleSingleTap() {
        onSingleTap?()
    }
}

/// A page with a SwiftUI view: the audio player or a card.
final class MediaViewerHostingPageCell<Content: View>: MediaViewerPageCell {

    private let hostingController = UIHostingController<Content?>(rootView: nil)

    override init(frame: CGRect) {
        super.init(frame: frame)
        hostingController.view.backgroundColor = .clear
        addContentView(hostingController.view)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        hostingController.view.frame = insetFrame
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        hostingController.rootView = nil
    }

    /// Shows `file` in `content`; calling it again updates the page.
    func show(_ file: VaultFileDB, in content: Content) {
        self.file = file
        hostingController.rootView = content
    }

    /// True when `view` is in a folder's card, where a tap toggles the bars.
    func isFolderCard(containing view: UIView) -> Bool {
        file?.type == .directory && view.isDescendant(of: hostingController.view)
    }
}
