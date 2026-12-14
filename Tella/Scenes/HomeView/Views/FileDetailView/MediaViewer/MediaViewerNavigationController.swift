//
//  MediaViewerNavigationController.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import UIKit

/// Hosts the viewer, so File information can be pushed, and allows landscape.
final class MediaViewerNavigationController: UINavigationController {

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
    }

    override var childForStatusBarHidden: UIViewController? {
        topViewController
    }

    override var childForStatusBarStyle: UIViewController? {
        topViewController
    }

    override var childForHomeIndicatorAutoHidden: UIViewController? {
        topViewController
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        topViewController?.supportedInterfaceOrientations ?? .allButUpsideDown
    }

    override var shouldAutorotate: Bool {
        topViewController?.shouldAutorotate ?? true
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Also when a screen over the viewer closes. The viewer rotates only once open.
        InterfaceOrientationManager.shared.setAllowsLandscape(true)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Screens over the viewer, like the editors, are portrait only.
        if !isBeingDismissed {
            InterfaceOrientationManager.shared.setAllowsLandscape(false)
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed {
            InterfaceOrientationManager.shared.setAllowsLandscape(false)
        }
    }
}
