//
//  InterfaceOrientationManager.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import UIKit

/// The app's orientations: portrait, plus landscape while a screen like the viewer allows it.
final class InterfaceOrientationManager {

    static let shared = InterfaceOrientationManager()

    private var allowsLandscape = false

    /// iPad supports every orientation.
    var supportedOrientations: UIInterfaceOrientationMask {
        if UIDevice.current.userInterfaceIdiom == .pad {
            return .all
        }
        return allowsLandscape ? .allButUpsideDown : .portrait
    }

    private init() {}

    /// Allows landscape, or returns to portrait.
    func setAllowsLandscape(_ allowsLandscape: Bool) {
        guard allowsLandscape != self.allowsLandscape else { return }
        self.allowsLandscape = allowsLandscape
        updateInterfaceOrientation()
    }

    /// Rotates to an orientation the app and the top screen now support.
    func updateInterfaceOrientation() {
        guard #available(iOS 16.0, *) else {
            if supportedOrientations == .portrait {
                UIDevice.current.setValue(UIInterfaceOrientation.portrait.rawValue, forKey: "orientation")
            }
            UIViewController.attemptRotationToDeviceOrientation()
            return
        }

        // The root screen and the screens presented over it.
        var topViewController = UIApplication.shared.rootViewController
        while let viewController = topViewController {
            viewController.setNeedsUpdateOfSupportedInterfaceOrientations()
            guard let presentedViewController = viewController.presentedViewController else { break }
            topViewController = presentedViewController
        }

        // iOS only rotates by itself out of an unsupported orientation, so ask it to. iPad always rotates.
        guard UIDevice.current.userInterfaceIdiom != .pad,
              let topViewController,
              let windowScene = UIApplication.shared.keyWindow?.windowScene else { return }
        let orientations = supportedOrientations.intersection(topViewController.supportedInterfaceOrientations)
        guard !orientations.isEmpty, orientations != windowScene.interfaceOrientation.mask else { return }
        windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: orientations)) { error in
            debugLog("Rotation failed: \(error.localizedDescription)")
        }
    }
}

extension UIInterfaceOrientation {

    /// The mask for this orientation.
    var mask: UIInterfaceOrientationMask {
        switch self {
        case .landscapeLeft:
            return .landscapeLeft
        case .landscapeRight:
            return .landscapeRight
        case .portraitUpsideDown:
            return .portraitUpsideDown
        default:
            return .portrait
        }
    }
}
