//
//  MediaViewerBarsViewController.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import SwiftUI
import UIKit

/// The app bar, and the video controls for videos. They stay in place while swiping.
final class MediaViewerBarsViewController: UIViewController {

    /// Hides the bars to see the file full screen.
    var areHidden = false {
        didSet { updateBars() }
    }

    /// Fades the bars in as the viewer opens, and out as it closes.
    var visibility: CGFloat = 1 {
        didSet { updateBars() }
    }

    /// True while the current file is a video.
    var showsVideoControls = false {
        didSet { updateBars() }
    }

    /// Fades the video controls while the page is being closed.
    var videoControlsVisibility: CGFloat = 1 {
        didSet { updateBars() }
    }

    private let topBarController: UIViewController
    private let videoControlsController: UIViewController
    private let topBarBackgroundView = UIView()
    private let videoControlsBackgroundView = UIView()

    init(topBar: MediaViewerTopBar, playerViewModel: PlayerViewModel) {
        topBarController = UIHostingController(rootView: topBar)
        // Inset the controls from the top of their background, which runs under the home indicator.
        let videoControls = CustomVideoControlsView(playerVM: playerViewModel)
            .padding(.top, CustomVideoControlsView.height - CustomVideoControlsView.backgroundHeight)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .environment(\.layoutDirection, LanguageManager.shared.currentLanguage.layoutDirection)
        videoControlsController = UIHostingController(rootView: videoControls)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = PassthroughView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setUpTopBar()
        setUpVideoControls()
        updateBars()
    }

    private func setUpTopBar() {
        topBarBackgroundView.backgroundColor = Styles.uiColor.backgroundMain
        let topBar = addBar(topBarController, background: topBarBackgroundView)
        NSLayoutConstraint.activate([
            topBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            topBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            topBar.heightAnchor.constraint(equalToConstant: NavigationHeaderView.height),

            // Also behind the status bar.
            topBarBackgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            topBarBackgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topBarBackgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            topBarBackgroundView.bottomAnchor.constraint(equalTo: topBar.bottomAnchor)
        ])
    }

    private func setUpVideoControls() {
        videoControlsBackgroundView.backgroundColor = UIColor.black.withAlphaComponent(0.8)
        let controls = addBar(videoControlsController, background: videoControlsBackgroundView)
        // The controls stay in the safe area; their background goes edge to edge.
        NSLayoutConstraint.activate([
            controls.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                                          constant: -CustomVideoControlsView.height),
            controls.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            controls.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            controls.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            videoControlsBackgroundView.topAnchor.constraint(equalTo: controls.topAnchor),
            videoControlsBackgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            videoControlsBackgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            videoControlsBackgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    /// Adds a bar over its background, and returns the bar's view to lay it out.
    private func addBar(_ controller: UIViewController, background: UIView) -> UIView {
        background.isUserInteractionEnabled = false
        background.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(background)

        addChild(controller)
        controller.view.backgroundColor = .clear
        controller.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(controller.view)
        controller.didMove(toParent: self)
        return controller.view
    }

    private func updateBars() {
        guard isViewLoaded else { return }

        let topBarAlpha = areHidden ? 0 : visibility
        topBarBackgroundView.alpha = topBarAlpha
        topBarController.view.alpha = topBarAlpha
        topBarController.view.isUserInteractionEnabled = !areHidden

        let showsVideoControls = showsVideoControls && !areHidden
        let videoControlsAlpha = showsVideoControls ? visibility * videoControlsVisibility : 0
        videoControlsBackgroundView.alpha = videoControlsAlpha
        videoControlsController.view.alpha = videoControlsAlpha
        videoControlsController.view.isUserInteractionEnabled = showsVideoControls
    }
}

/// Passes touches outside the bars through to the pages.
private final class PassthroughView: UIView {

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let view = super.hitTest(point, with: event)
        return view === self ? nil : view
    }
}
