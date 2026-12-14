//
//  MediaViewerViewController.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import Combine
import UIKit

/// Shows files full screen, one per page: swipe between files, tap to hide the bars, pinch to
/// zoom, and swipe down or pinch in to close. Photos and videos open from their thumbnail.
final class MediaViewerViewController: UIViewController {

    private enum State {
        case opening
        case open
        case closing
    }

    private let viewModel: MediaViewerViewModel
    private let transition: MediaViewerTransition
    private let backgroundView = UIView()
    private var hasLaidOutPages = false
    private var hasAppeared = false
    private var cancellables: Set<AnyCancellable> = []

    /// Gestures and rotation wait while the viewer opens or closes.
    private var state = State.opening {
        didSet {
            guard state != oldValue else { return }
            closeGesture.isEnabled = state == .open
            // Rotate to the device's orientation once open.
            InterfaceOrientationManager.shared.updateInterfaceOrientation()
        }
    }

    private lazy var bars = MediaViewerBarsViewController(
        topBar: MediaViewerTopBar(viewModel: viewModel,
                                  backAction: { [weak self] in self?.close() },
                                  editAction: { [weak self] in self?.editCurrentFile() },
                                  saveAction: { [weak self] in self?.saveCurrentFile() },
                                  didDeleteFile: { [weak self] in self?.currentFileWasRemoved() }),
        playerViewModel: viewModel.playerViewModel
    )

    private lazy var pager: MediaViewerPager = {
        let pager = MediaViewerPager(viewModel: viewModel, videoPlayer: videoPlayer, fileActions: fileActions)
        pager.onCurrentFileChange = { [weak self] in self?.currentFileDidChange() }
        pager.onSettle = { [weak self] in self?.pageDidSettle() }
        pager.onTap = { [weak self] in self?.toggleBars() }
        return pager
    }()

    private lazy var closeGesture: MediaViewerCloseGesture = {
        let gesture = MediaViewerCloseGesture(pager: pager, coordinateView: view)
        gesture.onProgress = { [weak self] progress in
            guard let self else { return }
            self.backgroundView.alpha = 1 - progress
            self.bars.videoControlsVisibility = max(0, 1 - progress * 3)
        }
        gesture.onFinish = { [weak self] page, fallback in
            self?.close(from: page, fallback: fallback)
        }
        return gesture
    }()

    private lazy var videoPlayer = MediaViewerVideoPlayer(playerViewModel: viewModel.playerViewModel) { [weak self] fileID in
        self?.pager.page(forFileID: fileID) as? MediaViewerMediaPageCell
    }

    private lazy var fileActions: MediaViewerFileActions = {
        let actions = MediaViewerFileActions(presenter: self,
                                              fileListViewModel: viewModel.fileListViewModel,
                                              videoPlayer: videoPlayer,
                                              canPresent: { [weak self] in
            guard let self else { return false }
            return self.state == .open && !self.closeGesture.isActive
        })
        actions.onExportStateChange = { [weak self] in self?.pager.updateCards() }
        return actions
    }()

    /// True when the current file is a video that can play.
    private var isShowingVideo: Bool {
        guard let file = viewModel.currentFile else { return false }
        return file.tellaFileType == .video && viewModel.canOpen(file)
    }

    // MARK: - Presenting

    /// Opens `currentFile` from its thumbnail, to swipe through `files`, or the list's when nil.
    static func present(files: [VaultFileDB]? = nil, currentFile: VaultFileDB, fileListViewModel: FileListViewModel) {
        guard let presenter = UIApplication.getTopViewController(),
              !(presenter.navigationController is MediaViewerNavigationController) else {
            return
        }

        // Other files and folders fade in instead.
        let thumbnail = currentFile.isMedia ? MediaViewerThumbnailRegistry.shared.thumbnail(for: currentFile.id) : nil
        let viewController = MediaViewerViewController(files: files,
                                                       currentFile: currentFile,
                                                       fileListViewModel: fileListViewModel,
                                                       openingThumbnail: thumbnail)
        let navigationController = MediaViewerNavigationController(rootViewController: viewController)
        navigationController.modalPresentationStyle = .overFullScreen
        navigationController.modalPresentationCapturesStatusBarAppearance = true
        navigationController.setNavigationBarHidden(true, animated: false)

        if thumbnail != nil {
            // Hide the thumbnail while the photo grows out of it.
            MediaViewerThumbnailRegistry.shared.setHiddenFileID(currentFile.id)
        }
        presenter.present(navigationController, animated: false)
    }

    private init(files: [VaultFileDB]?,
                 currentFile: VaultFileDB,
                 fileListViewModel: FileListViewModel,
                 openingThumbnail: MediaViewerThumbnail?) {
        viewModel = MediaViewerViewModel(files: files, currentFile: currentFile, fileListViewModel: fileListViewModel)
        transition = MediaViewerTransition(openingThumbnail: openingThumbnail)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - View lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        backgroundView.frame = view.bounds
        backgroundView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        backgroundView.backgroundColor = Styles.uiColor.backgroundMain
        view.addSubview(backgroundView)
        view.addSubview(pager.collectionView)
        addBars()
        // Until the viewer has opened.
        closeGesture.isEnabled = false
        bindViewModel()

        // Shown by the opening animation.
        backgroundView.alpha = 0
        bars.visibility = 0
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Keep cards, PDFs and audio clear of the app bar and the screen edges.
        let safeArea = view.safeAreaInsets
        pager.contentInsets = UIEdgeInsets(top: safeArea.top + NavigationHeaderView.height,
                                           left: safeArea.left,
                                           bottom: safeArea.bottom,
                                           right: safeArea.right)
        pager.layOut(in: view.bounds)

        if !hasLaidOutPages {
            hasLaidOutPages = true
            transition.prepareOpening(in: pager.collectionView, page: pager.currentPage, coordinateView: view)
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard hasAppeared else {
            hasAppeared = true
            animateOpening()
            return
        }
        if viewModel.currentFileLeftList {
            // Moved to another folder.
            currentFileWasRemoved()
        } else {
            // Resume the video if the editor stopped it.
            playCurrentFile()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Covered by File information, an editor or another screen.
        videoPlayer.pause()
        viewModel.audioPlayer.pause()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        closeGesture.cancel(animated: false)
        super.viewWillTransition(to: size, with: coordinator)
        // Rotating the list behind can move the thumbnail out of view.
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in
            self?.revealCurrentThumbnail()
        }
    }

    override var prefersStatusBarHidden: Bool {
        bars.areHidden
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        .lightContent
    }

    override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation {
        .fade
    }

    override var prefersHomeIndicatorAutoHidden: Bool {
        bars.areHidden
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        // Don't rotate during the opening or closing animation.
        guard state != .open, let orientation = viewIfLoaded?.window?.windowScene?.interfaceOrientation else {
            return .allButUpsideDown
        }
        return orientation.mask
    }

    override var shouldAutorotate: Bool {
        state == .open
    }

    // MARK: - Bars

    private func addBars() {
        addChild(bars)
        bars.view.frame = view.bounds
        bars.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(bars.view)
        bars.didMove(toParent: self)
        bars.showsVideoControls = isShowingVideo
    }

    /// Shows or hides the bars and the status bar.
    private func toggleBars() {
        guard state == .open, !closeGesture.isActive, pager.isSettled, !pager.isMoving else { return }
        let isHidden = !bars.areHidden

        UIView.animate(withDuration: 0.25) {
            self.backgroundView.backgroundColor = isHidden ? .black : Styles.uiColor.backgroundMain
            self.bars.areHidden = isHidden
            self.navigationController?.setNeedsStatusBarAppearanceUpdate()
        }
        navigationController?.setNeedsUpdateOfHomeIndicatorAutoHidden()
    }

    // MARK: - Current file

    /// Updates the pages as photos and PDFs load, or as files fail to open.
    private func bindViewModel() {
        viewModel.decodedImages
            .sink { [weak self] decoded in
                let page = self?.pager.page(forFileID: decoded.fileID) as? MediaViewerMediaPageCell
                page?.showImage(decoded.image)
            }
            .store(in: &cancellables)

        viewModel.openedDocuments
            .sink { [weak self] opened in
                let page = self?.pager.page(forFileID: opened.fileID) as? MediaViewerDocumentPageCell
                page?.didOpen(opened.document)
            }
            .store(in: &cancellables)

        viewModel.fileCannotOpen
            .sink { [weak self] fileID in
                self?.reloadPage(forFileID: fileID)
                self?.updateVideoControls()
            }
            .store(in: &cancellables)

        // A rename or a new folder size. A rename can also reorder the list.
        viewModel.fileDetailsDidChange
            .sink { [weak self] in
                self?.pager.updateCards()
                self?.revealCurrentThumbnail()
            }
            .store(in: &cancellables)
    }

    /// Called when another page takes most of the screen.
    private func currentFileDidChange() {
        updateVideoControls()
        revealCurrentThumbnail()
    }

    /// Called once the pages stop moving.
    private func pageDidSettle() {
        guard state == .open else { return }
        playCurrentFile()
        viewModel.currentFileDidSettle()
    }

    /// Plays the current video or loads the current audio, and stops the previous file.
    private func playCurrentFile() {
        let file = viewModel.currentFile.flatMap { viewModel.canOpen($0) ? $0 : nil }
        videoPlayer.play(file)
        viewModel.audioPlayer.load(file)
    }

    private func updateVideoControls() {
        UIView.animate(withDuration: 0.2) {
            self.bars.showsVideoControls = self.isShowingVideo
        }
    }

    /// Scrolls the current file's thumbnail into view, to close into it.
    private func revealCurrentThumbnail() {
        if let fileID = viewModel.currentFile?.id {
            MediaViewerThumbnailRegistry.shared.reveal(fileID: fileID)
        }
    }

    /// Reloads a file's page, e.g. as a card once it fails to open.
    private func reloadPage(forFileID fileID: String) {
        // The opening animation uses the page: reload it once open.
        guard state == .open else { return }
        if pager.currentPage?.file?.id == fileID {
            // The close gesture's page is about to be replaced.
            closeGesture.cancel(animated: false)
        }
        pager.reloadPage(forFileID: fileID)
    }

    // MARK: - File actions

    private func editCurrentFile() {
        guard let file = viewModel.currentFile else { return }
        fileActions.edit(file)
    }

    private func saveCurrentFile() {
        guard let file = viewModel.currentFile else { return }
        fileActions.save(file)
    }

    /// Shows the next file once this one is deleted or moved, or closes when none is left.
    private func currentFileWasRemoved() {
        guard let file = viewModel.currentFile else { return }
        let page = pager.currentPage
        // Playback stops once the pages settle on the next file, or the viewer closes.
        guard viewModel.removeFile(id: file.id) else {
            close(from: page, fallback: .fade, usesThumbnail: false)
            return
        }

        pager.reloadPages()
        currentFileDidChange()
        pageDidSettle()
    }

    // MARK: - Opening and closing

    private func animateOpening() {
        playCurrentFile()
        transition.animateOpening(in: pager.collectionView, page: pager.currentPage, setVisibility: {
            self.backgroundView.alpha = 1
            self.bars.visibility = 1
        }, completion: {
            self.state = .open
            if let file = self.viewModel.currentFile, let fileID = file.id, !self.viewModel.canOpen(file) {
                // The file failed to open during the opening animation.
                self.reloadPage(forFileID: fileID)
            }
            self.pageDidSettle()
        })
    }

    private func close() {
        guard state == .open, !closeGesture.isActive else { return }
        guard let page = pager.currentPage else {
            dismissViewer()
            return
        }
        close(from: page, fallback: .fade)
    }

    private func close(from page: MediaViewerPageCell?,
                       fallback: MediaViewerTransition.ClosingFallback,
                       usesThumbnail: Bool = true) {
        state = .closing
        pager.collectionView.isScrollEnabled = false
        videoPlayer.pause()
        viewModel.audioPlayer.pause()

        transition.close(from: page, in: view, fallback: fallback, usesThumbnail: usesThumbnail, setVisibility: {
            self.backgroundView.alpha = 0
            self.bars.visibility = 0
        }, completion: {
            self.dismissViewer()
        })
    }

    private func dismissViewer() {
        videoPlayer.stop()
        viewModel.audioPlayer.stop()
        MediaViewerThumbnailRegistry.shared.setHiddenFileID(nil)
        navigationController?.presentingViewController?.dismiss(animated: false)
    }
}
