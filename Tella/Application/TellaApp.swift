//
//  TellaApp.swift
//  Tella
//
//
//  Copyright © 2021 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import SwiftUI

@main
struct TellaApp: App {
    
    enum LockAppType {
        case enterInBackground
        case finishBackgroundTasks
    }
    
    @StateObject private var appViewState = AppViewState()
    @Environment(\.scenePhase) var scenePhase
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup {
            ContentView(appViewState: appViewState)
                .onReceive(NotificationCenter.default.publisher(for: UIScreen.capturedDidChangeNotification)) { _ in
                    appViewState.homeViewModel.shouldShowRecordingSecurityScreen = UIScreen.main.isCaptured
                }
                .onReceive(NotificationCenter.default.publisher(for: .backgroundUploadsDidFinish)) { _ in
                    if UIApplication.shared.applicationState == .background {
                        self.saveData(lockAppType: .finishBackgroundTasks)
                    }
                }.onReceive(appDelegate.$appWillTerminate) { willTerminate in
                    if willTerminate {
                        clearTmpDirectory()
                    }
                }
            
        }.onChange(of: scenePhase) { phase in
            switch phase {
            case .background:
                appViewState.homeViewModel.saveLockTimeoutStartDate()
                self.saveData(lockAppType: .enterInBackground)
            case .active:
                self.resetApp()
            case .inactive:
                appViewState.homeViewModel.shouldShowSecurityScreen = true
            default:
                break
            }
        }
    }
    
    /// Closes presented overlays before the app locks, so they cannot stay on top of the
    /// unlock screen. Onboarding modals are kept: there is no vault to protect yet.
    /// Only call this when the app really locks.
    private func dismissPresentedViewsBeforeLock() {
        guard appViewState.currentView != .LOCK else { return }
        // Dismiss from the first presenter to close every screen above, like the viewer and its sheets.
        var viewController = UIApplication.getTopViewController()
        var firstPresenter: UIViewController?
        while let presenter = viewController?.presentingViewController {
            firstPresenter = presenter
            viewController = presenter
        }
        firstPresenter?.dismiss(animated: false)
    }
    
    func saveData(lockAppType: LockAppType) {
        
        appViewState.homeViewModel.appEnterInBackground = true

        guard appViewState.homeViewModel.shouldResetApp() else { return }
        
        // Cancel foreground uploads and mark background entry; must run even when waiting for background uploads.
        appViewState.homeViewModel.uploadService.cancelTasksIfNeeded()
        
        let hasFileOnBackground = appViewState.homeViewModel.uploadService.hasFilesToUploadOnBackground
        guard !hasFileOnBackground else { return }
        
        guard UIApplication.shared.applicationState == .background else {
            return
        }
        appViewState.homeViewModel.shouldSaveCurrentData = true
        appViewState.homeViewModel.vaultManager.clearTmpDirectory()
        dismissPresentedViewsBeforeLock()
        appViewState.lockAfterBackground()
        appViewState.homeViewModel.shouldSaveCurrentData = false
    }
    
    func resetApp() {
        appViewState.homeViewModel.shouldSaveCurrentData = false
        
        let hasFileOnBackground = appViewState.homeViewModel.uploadService.hasFilesToUploadOnBackground
        let appEnterInBackground = appViewState.homeViewModel.appEnterInBackground
        let shouldResetApp = appViewState.homeViewModel.shouldResetApp()
        
        if shouldResetApp && appEnterInBackground && !hasFileOnBackground {
            let model = appViewState.homeViewModel
            // Cancel retained camera work before the lock's temporary-file cleanup.
            model.shouldSaveCurrentData = true
            dismissPresentedViewsBeforeLock()
            DispatchQueue.main.async {
                appViewState.resetApp()
                model.shouldSaveCurrentData = false
            }
            model.vaultManager.clearTmpDirectory()
            model.uploadService.reset()
        }
        
        appViewState.homeViewModel.appEnterInBackground = false
        appViewState.homeViewModel.shouldShowSecurityScreen = false
    }
    
    func clearTmpDirectory() {
        appViewState.homeViewModel.vaultManager.clearTmpDirectory()
    }
}
