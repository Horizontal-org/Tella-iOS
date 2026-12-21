//
//  MediaViewerPager.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import UIKit

/// One file per page, swiped sideways. In right-to-left languages the next file is on the left.
@MainActor
final class MediaViewerPager: NSObject {

    /// Called when another page takes most of the screen.
    var onCurrentFileChange: (() -> Void)?
    /// Called once the pages stop moving.
    var onSettle: (() -> Void)?
    /// Called on a single tap on the current page.
    var onTap: (() -> Void)?

    let collectionView: UICollectionView

    /// The space taken by the app bar and the screen edges.
    var contentInsets: UIEdgeInsets = .zero {
        didSet {
            guard contentInsets != oldValue else { return }
            // Apply to the visible pages too, as when rotating.
            for page in visiblePages {
                page.contentInsets = contentInsets
                page.layoutIfNeeded()
            }
        }
    }

    private var visiblePages: [MediaViewerPageCell] {
        collectionView.visibleCells.compactMap { $0 as? MediaViewerPageCell }
    }

    var currentPage: MediaViewerPageCell? {
        page(forFileID: viewModel.currentFile?.id)
    }

    /// True when the current page fills the screen.
    var isSettled: Bool {
        guard collectionView.bounds.width > 0 else { return false }
        return abs(collectionView.contentOffset.x - contentOffset(forFileAt: viewModel.currentIndex).x) < 1
    }

    /// True while the pages are dragged or still moving after.
    var isMoving: Bool {
        collectionView.isDragging || collectionView.isDecelerating
    }

    private typealias CardPage = MediaViewerHostingPageCell<MediaViewerFileCardView>

    private let layout: UICollectionViewFlowLayout
    private let viewModel: MediaViewerViewModel
    private let videoPlayer: MediaViewerVideoPlayer
    private let fileActions: MediaViewerFileActions
    /// The files the collection view last loaded, which can lag behind the view model's.
    private var files: [VaultFileDB]
    private let isRightToLeft = LanguageManager.shared.currentLanguage.isRTL
    /// True during relayout, which moves the pages without changing the current file.
    private var isLayingOutPages = false

    private let mediaPages: UICollectionView.CellRegistration<MediaViewerMediaPageCell, VaultFileDB>
    private let documentPages: UICollectionView.CellRegistration<MediaViewerDocumentPageCell, VaultFileDB>
    private let audioPages: UICollectionView.CellRegistration<MediaViewerHostingPageCell<MediaViewerAudioView>, VaultFileDB>
    private let cardPages: UICollectionView.CellRegistration<CardPage, VaultFileDB>

    init(viewModel: MediaViewerViewModel, videoPlayer: MediaViewerVideoPlayer, fileActions: MediaViewerFileActions) {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        layout.sectionInset = .zero
        self.layout = layout
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        self.viewModel = viewModel
        self.videoPlayer = videoPlayer
        self.fileActions = fileActions
        files = viewModel.files

        // Created once, up front, as UIKit requires.
        mediaPages = .init { page, _, file in
            page.show(file)
            // Until the photo is decoded.
            page.setLoading(file.tellaFileType == .image)
        }
        documentPages = .init { page, _, file in
            page.show(file, document: viewModel.cachedDocument(for: file))
        }
        audioPages = .init { page, _, file in
            page.show(file, in: MediaViewerAudioView(file: file, player: viewModel.audioPlayer) { [weak page] in
                page?.onSingleTap?()
            })
        }
        cardPages = .init { page, _, file in
            page.showCard(of: file, viewModel: viewModel, fileActions: fileActions)
        }
        super.init()

        collectionView.backgroundColor = .clear
        collectionView.isPagingEnabled = true
        collectionView.isPrefetchingEnabled = false
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.showsVerticalScrollIndicator = false
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.semanticContentAttribute = .forceLeftToRight
        collectionView.dataSource = self
        collectionView.delegate = self

        // Folder cards ignore taps, so this gesture handles them.
        let folderTapGesture = UITapGestureRecognizer(target: self, action: #selector(handleFolderTap))
        folderTapGesture.delegate = self
        collectionView.addGestureRecognizer(folderTapGesture)
    }

    func page(forFileID fileID: String?) -> MediaViewerPageCell? {
        guard let fileID else { return nil }
        return visiblePages.first { $0.file?.id == fileID }
    }

    /// Lays out the pages in `bounds`, keeping the current page when the size changes.
    func layOut(in bounds: CGRect) {
        let frame = bounds.insetBy(dx: -MediaViewerPageCell.pageGap / 2, dy: 0)
        guard collectionView.frame != frame else { return }

        // Move the page first, so it stays on screen and keeps its decrypted file.
        keepingCurrentPage {
            collectionView.frame = frame
            layout.itemSize = frame.size
            layout.invalidateLayout()
        }
    }

    /// Cross-fades to the new pages after a file is deleted.
    func reloadPages() {
        UIView.transition(with: collectionView, duration: 0.25, options: .transitionCrossDissolve) {
            self.keepingCurrentPage {
                self.files = self.viewModel.files
                self.collectionView.reloadData()
                self.collectionView.layoutIfNeeded()
            }
        }
    }

    /// Reloads a file's page with the kind of page that suits it now.
    func reloadPage(forFileID fileID: String) {
        guard let index = files.firstIndex(where: { $0.id == fileID }) else { return }
        UIView.performWithoutAnimation {
            collectionView.reloadItems(at: [IndexPath(item: pageIndex(forFileAt: index), section: 0)])
        }
    }

    /// Updates the names, sizes and saving state shown in the cards.
    func updateCards() {
        for case let page as CardPage in visiblePages {
            guard let file = page.file else { continue }
            page.showCard(of: file, viewModel: viewModel, fileActions: fileActions)
        }
    }

    /// Applies `changes`, then shows the current page again without changing the current file.
    private func keepingCurrentPage(_ changes: () -> Void) {
        isLayingOutPages = true
        changes()
        collectionView.contentOffset = contentOffset(forFileAt: viewModel.currentIndex)
        collectionView.layoutIfNeeded()
        isLayingOutPages = false
    }

    private func pageIndex(forFileAt index: Int) -> Int {
        isRightToLeft ? files.count - 1 - index : index
    }

    private func fileIndex(forPageAt page: Int) -> Int {
        isRightToLeft ? files.count - 1 - page : page
    }

    private func contentOffset(forFileAt index: Int) -> CGPoint {
        CGPoint(x: CGFloat(pageIndex(forFileAt: index)) * collectionView.bounds.width, y: 0)
    }

    @objc private func handleFolderTap() {
        onTap?()
    }
}

// MARK: - UICollectionViewDataSource

extension MediaViewerPager: UICollectionViewDataSource {

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        files.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let file = files[fileIndex(forPageAt: indexPath.item)]
        let page: MediaViewerPageCell
        if !viewModel.canOpen(file) {
            page = collectionView.dequeueConfiguredReusableCell(using: cardPages, for: indexPath, item: file)
        } else if file.isPDF {
            page = collectionView.dequeueConfiguredReusableCell(using: documentPages, for: indexPath, item: file)
        } else {
            switch file.tellaFileType {
            case .image, .video:
                page = collectionView.dequeueConfiguredReusableCell(using: mediaPages, for: indexPath, item: file)
            case .audio:
                page = collectionView.dequeueConfiguredReusableCell(using: audioPages, for: indexPath, item: file)
            default:
                // Folders, and files the viewer can't show.
                page = collectionView.dequeueConfiguredReusableCell(using: cardPages, for: indexPath, item: file)
            }
        }
        page.contentInsets = contentInsets
        page.onSingleTap = { [weak self, weak page] in
            guard let self, let page, self.currentPage === page else { return }
            self.onTap?()
        }
        return page
    }
}

// MARK: - UICollectionViewDelegate

extension MediaViewerPager: UICollectionViewDelegate {

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard !isLayingOutPages, collectionView.bounds.width > 0, !files.isEmpty else { return }
        let page = Int((collectionView.contentOffset.x / collectionView.bounds.width).rounded())
        let index = fileIndex(forPageAt: min(max(page, 0), files.count - 1))
        guard index != viewModel.currentIndex else { return }

        viewModel.setCurrentIndex(index)
        onCurrentFileChange?()
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate {
            onSettle?()
        }
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        onSettle?()
    }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        onSettle?()
    }

    func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        guard let page = cell as? MediaViewerPageCell else { return }
        page.contentInsets = contentInsets

        // Show the current video, or what is already loaded.
        guard let file = page.file else { return }
        if let page = page as? MediaViewerMediaPageCell {
            if file.tellaFileType == .video {
                videoPlayer.show(in: page, file: file)
            } else if !page.mediaView.hasFullImage, let image = viewModel.cachedImage(for: file) {
                page.showImage(image)
            }
        } else if let page = page as? MediaViewerDocumentPageCell, !page.hasDocument {
            page.show(file, document: viewModel.cachedDocument(for: file))
        }
    }

    func collectionView(_ collectionView: UICollectionView, didEndDisplaying cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        (cell as? MediaViewerPageCell)?.didLeaveScreen()
    }
}

// MARK: - UIGestureRecognizerDelegate

extension MediaViewerPager: UIGestureRecognizerDelegate {

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard isSettled, !collectionView.isDecelerating, let touchedView = touch.view else { return false }
        return (currentPage as? CardPage)?.isFolderCard(containing: touchedView) == true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRequireFailureOf otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        // The folder tap waits for the pages' pans to fail, so a swipe never counts as a tap.
        otherGestureRecognizer is UIPanGestureRecognizer && otherGestureRecognizer.view === collectionView
    }
}

private extension MediaViewerHostingPageCell where Content == MediaViewerFileCardView {

    /// Shows `file` in a card with its size and saving state; calling it again updates the card.
    func showCard(of file: VaultFileDB, viewModel: MediaViewerViewModel, fileActions: MediaViewerFileActions) {
        show(file, in: MediaViewerFileCardView(file: file,
                                               size: viewModel.size(of: file),
                                               isSaving: fileActions.isSaving(file),
                                               canBePreviewed: MediaViewerQuickLookViewModel.canPreview(file),
                                               onTap: { [weak self] in self?.onSingleTap?() },
                                               onPreview: { [weak fileActions] in fileActions?.preview(file) },
                                               onSave: { [weak fileActions] in fileActions?.saveUnsupported(file) }))
    }
}
