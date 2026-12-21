//
//  MediaViewerThumbnails.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import Combine
import SwiftUI
import UIKit

/// Where a file's thumbnail is on screen.
struct MediaViewerThumbnail {
    /// In window coordinates.
    let frame: CGRect
    let cornerRadius: CGFloat
}

/// Tracks the thumbnails on screen, for the viewer to open from and close into.
final class MediaViewerThumbnailRegistry: ObservableObject {

    static let shared = MediaViewerThumbnailRegistry()

    /// The file whose thumbnail is hidden during the viewer's animation.
    @Published private(set) var hiddenFileID: String?

    /// Asks the lists that show a file to scroll its thumbnail into view.
    let revealRequests = PassthroughSubject<String, Never>()

    private struct WeakAnchor {
        weak var view: MediaViewerThumbnailAnchorView?
    }

    private var anchors: [String: [WeakAnchor]] = [:]

    private init() {}

    func register(_ view: MediaViewerThumbnailAnchorView, for fileID: String) {
        var fileAnchors = anchors[fileID, default: []].filter { $0.view != nil && $0.view !== view }
        fileAnchors.append(WeakAnchor(view: view))
        anchors[fileID] = fileAnchors
    }

    func unregister(_ view: MediaViewerThumbnailAnchorView, for fileID: String) {
        let fileAnchors = anchors[fileID, default: []].filter { $0.view != nil && $0.view !== view }
        anchors[fileID] = fileAnchors.isEmpty ? nil : fileAnchors
    }

    /// A file's thumbnail on screen, the most recently shown first.
    func thumbnail(for fileID: String?) -> MediaViewerThumbnail? {
        guard let fileID else { return nil }
        for anchor in anchors[fileID, default: []].reversed() {
            guard let view = anchor.view, let frame = view.visibleFrameInWindow else { continue }
            return MediaViewerThumbnail(frame: frame, cornerRadius: view.cornerRadius)
        }
        return nil
    }

    func setHiddenFileID(_ fileID: String?) {
        guard hiddenFileID != fileID else { return }
        hiddenFileID = fileID
    }

    func reveal(fileID: String) {
        revealRequests.send(fileID)
    }
}

/// An empty view placed behind a thumbnail to find it on screen.
final class MediaViewerThumbnailAnchorView: UIView {

    var fileID: String? {
        didSet {
            guard fileID != oldValue else { return }
            if let oldValue {
                MediaViewerThumbnailRegistry.shared.unregister(self, for: oldValue)
            }
            registerIfInWindow()
        }
    }

    var cornerRadius: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            if let fileID {
                MediaViewerThumbnailRegistry.shared.unregister(self, for: fileID)
            }
        } else {
            registerIfInWindow()
        }
    }

    private func registerIfInWindow() {
        guard window != nil, let fileID else { return }
        MediaViewerThumbnailRegistry.shared.register(self, for: fileID)
    }

    /// The thumbnail's frame in its window, or nil when it isn't visible.
    var visibleFrameInWindow: CGRect? {
        guard let window, bounds.width > 0, bounds.height > 0 else { return nil }

        let frame = convert(bounds, to: window)
        var visibleFrame = frame.intersection(window.bounds)
        var ancestor = superview
        while let view = ancestor, view !== window {
            if view.isHidden || view.alpha < 0.01 {
                return nil
            }
            if view.clipsToBounds {
                visibleFrame = visibleFrame.intersection(view.convert(view.bounds, to: window))
            }
            ancestor = view.superview
        }

        // Don't close into a mostly hidden thumbnail.
        guard !visibleFrame.isNull,
              visibleFrame.width * visibleFrame.height >= frame.width * frame.height * 0.3 else {
            return nil
        }
        return frame
    }
}

private struct MediaViewerThumbnailAnchor: UIViewRepresentable {

    let fileID: String?
    let cornerRadius: CGFloat

    func makeUIView(context: Context) -> MediaViewerThumbnailAnchorView {
        MediaViewerThumbnailAnchorView()
    }

    func updateUIView(_ view: MediaViewerThumbnailAnchorView, context: Context) {
        view.cornerRadius = cornerRadius
        view.fileID = fileID
    }
}

private struct MediaViewerThumbnailModifier: ViewModifier {

    let fileID: String?
    let cornerRadius: CGFloat

    @ObservedObject private var registry = MediaViewerThumbnailRegistry.shared

    func body(content: Content) -> some View {
        content
            .background(MediaViewerThumbnailAnchor(fileID: fileID, cornerRadius: cornerRadius))
            .opacity(fileID != nil && registry.hiddenFileID == fileID ? 0 : 1)
    }
}

extension View {

    /// Marks this view as the thumbnail of `file`, for the viewer to open from and close into.
    func mediaViewerThumbnail(for file: VaultFileDB, cornerRadius: CGFloat = 0) -> some View {
        modifier(MediaViewerThumbnailModifier(fileID: file.id, cornerRadius: cornerRadius))
    }
}
