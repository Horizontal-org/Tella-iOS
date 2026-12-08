//
//  Copyright © 2022 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import Foundation
import Combine
import SwiftUI
import AVFoundation

struct CameraStatusChipState: Equatable {
    let title: String
    let isOn: Bool
}

class CameraViewModel: ObservableObject {
    
    // MARK: - Context and bindings
    
    var mainAppModel: MainAppModel
    var sourceView: SourceView
    var resultFile: Binding<[VaultFileDB]?>?
    var showingCameraView: Binding<Bool>
    
    // MARK: - Capture state
    
    @Published var lastImageOrVideoVaultFile: VaultFileDB?
    @Published var cameraState: CameraState = .readyTakingImage
    @Published private(set) var isRecordingTransitioning = false
    @Published private(set) var isFlippingCamera = false
    @Published private(set) var usesVideoPreset = false
    @Published private(set) var isSwitchingMode = false
    @Published var formattedCurrentTime: String = "00:00:00"
    @Published var currentTime: TimeInterval = 0.0
    
    // MARK: - Capture options
    
    @Published var gridIsOn: Bool = false
    @Published var photoAspectRatio: CameraAspectRatio = .threeByFour
    @Published var videoResolution: CameraVideoResolution = .high
    @Published var supportedVideoResolutions: [CameraVideoResolution] = []
    @Published var flashMode: CameraFlashMode = .off
    @Published var isFlashAvailable = false
    @Published var currentZoomFactor: CGFloat = 1.0
    @Published var availableZoomLevels: [CameraZoomLevel] = []
    @Published var availableZoomRange: ClosedRange<CGFloat> = 1.0...1.0
    @Published var availableZoomLenses: [CameraZoomLens] = []
    
    // MARK: - Menu state
    
    @Published var showingMoreActions: Bool = false
    @Published var showingFlashOptions: Bool = false
    @Published var showingAspectOptions: Bool = false
    @Published var showingResolutionOptions: Bool = false
    
    // MARK: - Presentation state
    
    @Published var progressFile: ProgressFile = ProgressFile()
    @Published var shouldShowToast: Bool = false
    @Published var shouldShowPermission: Bool = false
    @Published var shouldPresentProgressView: Bool = false
    @Published var statusChip: CameraStatusChipState?
    var errorMessage: String = ""
    
    // MARK: - Computed properties
    
    var session: AVCaptureSession {
        service.captureSession
    }
    
    var shouldShowProgressView: Bool {
        resultFile != nil
    }
    
    var aspectRatioTitle: String {
        photoAspectRatio.title
    }
    
    /// Shows the selected resolution, or the next smaller supported one if needed and available.
    var recordedVideoResolution: CameraVideoResolution {
        videoResolution.recorded(supported: supportedVideoResolutions) ?? videoResolution
    }
    
    var videoResolutionTitle: String {
        recordedVideoResolution.title
    }
    
    var canShowResolutionOptions: Bool {
        cameraState == .readyRecordingVideo && !supportedVideoResolutions.isEmpty
    }
    
    // MARK: - Dependencies
    
    private let service: CameraService
    private let mediaImporter: CameraMediaImporter
    
    // MARK: - Private state
    
    private var cancellable: Set<AnyCancellable> = []
    private var timer = Timer()
    private var recordingStartedAt: Date?
    private var statusChipHideWorkItem: DispatchWorkItem?
    
    // MARK: - Initialization
    
    init(mainAppModel: MainAppModel,
         rootFile: VaultFileDB?,
         resultFile: Binding<[VaultFileDB]?>? = nil,
         sourceView: SourceView,
         showingCameraView: Binding<Bool> = .constant(false)) {
        
        self.mainAppModel = mainAppModel
        self.resultFile = resultFile
        self.sourceView = sourceView
        self.showingCameraView = showingCameraView
        self.service = CameraService(lockPublisher: mainAppModel.$shouldSaveCurrentData.eraseToAnyPublisher())
        self.mediaImporter = CameraMediaImporter(mainAppModel: mainAppModel,
                                                 rootFile: rootFile,
                                                 resultFile: resultFile,
                                                 sourceView: sourceView)
        
        updateLastItem()
        configureMediaImporter()
        listenToShouldReloadFiles()
        listenToCameraService()
    }
    
    // MARK: - Camera lifecycle
    
    func configure() {
        service.shouldPreserveMetadata = mainAppModel.settings.preserveMetadata
        service.resumeOrSetupCaptureSession()
    }
    
    func stopRunningCaptureSession() {
        invalidateTimerRunning()
        service.stopRunningCaptureSession()
    }
    
    func dismissCamera() {
        hideMenu()
        stopRunningCaptureSession()
        if sourceView == .tab {
            mainAppModel.selectedTab = .home
        } else {
            showingCameraView.wrappedValue = false
        }
    }
    
    /// Without the camera there is nothing to show, but photos still work without the microphone.
    func cancelPermissionRequest() {
        guard service.shouldShowPermission else { return }
        dismissCamera()
    }
    
    private func handleForcedClose() {
        dismissCamera()
    }
    
    // MARK: - Capture requests
    
    /// The suspended task holds the service and importer, so the photo is saved even if this
    /// model is released before the capture is delivered.
    func capturePhoto() {
        hideMenu()
        let service = service
        let importer = mediaImporter
        let aspectRatio = photoAspectRatio
        presentProgressViewIfNeeded()
        Task { @MainActor [weak self] in
            do {
                let capture = try await service.takePhoto(aspectRatio: aspectRatio)
                importer.save(capture)
            } catch CameraService.CaptureError.cameraUnavailable, is CancellationError {
                self?.shouldPresentProgressView = false
            } catch {
                self?.displayError()
            }
        }
    }
    
    /// The task holds the service until the recording ends,
    /// so a video also survives closing the camera mid-recording.
    func startRecordingVideo() {
        guard cameraState == .readyRecordingVideo, !isRecordingTransitioning else { return }
        hideMenu()
        let service = service
        let importer = mediaImporter
        Task { @MainActor [weak self] in
            do {
                let recording = try await service.recordVideo()
                self?.presentProgressViewIfNeeded()
                importer.save(videoAt: recording.url)
            } catch CameraService.CaptureError.cameraUnavailable, is CancellationError {
                // Nothing was recorded, or the recording was discarded for the lock.
            } catch {
                self?.displayError()
            }
        }
    }
    
    func stopRecordingVideo() {
        hideMenu()
        service.stopRecordingVideo()
    }
    
    // MARK: - Camera controls
    
    func selectCameraType(_ cameraType: CameraType) {
        guard !cameraState.isRecording, !isRecordingTransitioning,
              cameraState.cameraType != cameraType else { return }
        
        hideMenu()
        guard cameraType == .video else {
            switchCameraType(to: cameraType)
            return
        }
        // Video also needs the microphone; stay in photo mode until it is allowed.
        CameraPermissionHandler.check(for: .video) { [weak self] outcome in
            switch outcome {
            case .authorized:
                self?.switchCameraType(to: .video)
            case .showSettings:
                self?.shouldShowPermission = true
            case .close:
                break
            }
        }
    }
    
    private func switchCameraType(to cameraType: CameraType) {
        cameraState = CameraState(cameraType: cameraType)
        service.cameraType = cameraType
    }
    
    func toggleCameraPosition() {
        guard !isFlippingCamera, !cameraState.isRecording, !isRecordingTransitioning else { return }
        hideMenu()
        isFlippingCamera = true
        let service = service
        Task { @MainActor [weak self] in
            await service.toggleCameraPosition()
            self?.isFlippingCamera = false
        }
    }
    
    func focus(at point: CGPoint) {
        service.focus(at: point)
    }

    // MARK: - Zoom controls
    
    func startZoom() {
        hideMenu()
        service.startZoom()
    }
    
    func zoom(by pinchScale: CGFloat) {
        service.zoom(by: pinchScale)
    }
    
    func setZoom(to level: CameraZoomLevel) {
        hideMenu()
        service.setZoomFactor(to: level.factor)
    }
    
    func setZoomFactor(to factor: CGFloat) {
        service.setZoomFactor(to: factor)
    }
    
    // MARK: - More actions
    
    func toggleMoreActions() {
        withAnimation(.easeInOut(duration: CameraStyle.Animations.moreActions)) {
            showingFlashOptions = false
            showingAspectOptions = false
            showingResolutionOptions = false
            showingMoreActions.toggle()
        }
    }
    
    func hideMoreActions() {
        guard showingMoreActions else { return }
        withAnimation(.easeInOut(duration: CameraStyle.Animations.moreActions)) {
            showingMoreActions = false
        }
    }
    
    func hideMenu() {
        hideMoreActions()
        hideFlashOptions()
        hideAspectOptions()
        hideResolutionOptions()
    }
    
    func moreActionsAspectTapped() {
        showAspectOptions()
    }
    
    func moreActionsResolutionTapped() {
        showResolutionOptions()
    }
    
    func moreActionsSettingsTapped() {
        // TODO: camera settings
    }
    
    // MARK: - Flash options
    
    func selectFlashMode(_ mode: CameraFlashMode) {
        service.setFlashMode(mode)
    }
    
    func showFlashOptions() {
        guard isFlashAvailable else { return }
        withAnimation(.easeInOut(duration: CameraStyle.Animations.moreActions)) {
            showingMoreActions = false
            showingAspectOptions = false
            showingResolutionOptions = false
            showingFlashOptions = true
        }
    }
    
    func hideFlashOptions() {
        guard showingFlashOptions else { return }
        withAnimation(.easeInOut(duration: CameraStyle.Animations.moreActions)) {
            showingFlashOptions = false
        }
    }
    
    func goBackFromFlashOptions() {
        guard showingFlashOptions else { return }
        withAnimation(.easeInOut(duration: CameraStyle.Animations.moreActions)) {
            showingFlashOptions = false
            showingAspectOptions = false
            showingMoreActions = true
        }
    }
    
    // MARK: - Aspect ratio options
    
    func selectPhotoAspectRatio(_ ratio: CameraAspectRatio) {
        guard photoAspectRatio != ratio else { return }
        withAnimation(.easeInOut(duration: CameraStyle.Animations.aspectRatio)) {
            photoAspectRatio = ratio
        }
    }
    
    func showAspectOptions() {
        guard cameraState.cameraType == .image else { return }
        withAnimation(.easeInOut(duration: CameraStyle.Animations.moreActions)) {
            showingMoreActions = false
            showingFlashOptions = false
            showingAspectOptions = true
        }
    }
    
    func hideAspectOptions() {
        guard showingAspectOptions else { return }
        withAnimation(.easeInOut(duration: CameraStyle.Animations.moreActions)) {
            showingAspectOptions = false
        }
    }
    
    func goBackFromAspectOptions() {
        guard showingAspectOptions else { return }
        withAnimation(.easeInOut(duration: CameraStyle.Animations.moreActions)) {
            showingAspectOptions = false
            showingFlashOptions = false
            showingMoreActions = true
        }
    }
    
    // MARK: - Video resolution options
    
    func selectVideoResolution(_ resolution: CameraVideoResolution) {
        guard recordedVideoResolution != resolution else { return }
        videoResolution = resolution
        service.videoResolution = resolution
        presentStatusChip(title: String(format: LocalizableCamera.resolutionStatus.localized,
                                        resolution.title).uppercased(),
                          isOn: true)
    }
    
    func showResolutionOptions() {
        guard canShowResolutionOptions else { return }
        withAnimation(.easeInOut(duration: CameraStyle.Animations.moreActions)) {
            showingMoreActions = false
            showingFlashOptions = false
            showingResolutionOptions = true
        }
    }
    
    func hideResolutionOptions() {
        guard showingResolutionOptions else { return }
        withAnimation(.easeInOut(duration: CameraStyle.Animations.moreActions)) {
            showingResolutionOptions = false
        }
    }
    
    func goBackFromResolutionOptions() {
        guard showingResolutionOptions else { return }
        withAnimation(.easeInOut(duration: CameraStyle.Animations.moreActions)) {
            showingResolutionOptions = false
            showingMoreActions = true
        }
    }
    
    // MARK: - Grid and status feedback
    
    func toggleGrid() {
        hideMenu()
        gridIsOn.toggle()
        presentStatusChip(title: gridIsOn
                          ? LocalizableCamera.gridOn.localized
                          : LocalizableCamera.gridOff.localized,
                          isOn: gridIsOn)
    }
    
    private func presentStatusChip(title: String, isOn: Bool) {
        statusChipHideWorkItem?.cancel()
        
        let chip = CameraStatusChipState(title: title, isOn: isOn)
        
        withAnimation(.easeInOut(duration: CameraStyle.Animations.moreActions)) {
            statusChip = chip
        }
        
        let workItem = DispatchWorkItem { [weak self] in
            withAnimation(.easeInOut(duration: CameraStyle.Animations.moreActions)) {
                self?.statusChip = nil
            }
        }
        statusChipHideWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + CameraStyle.Animations.statusChip,
                                      execute: workItem)
    }
    
    // MARK: - Recording timer
    
    func initialiseTimerRunning() {
        invalidateTimerRunning()
        recordingStartedAt = Date()
        timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.timerRunning()
        }
        RunLoop.main.add(timer, forMode: .common)
    }
    
    func invalidateTimerRunning() {
        timer.invalidate()
        recordingStartedAt = nil
        currentTime = 0.0
        formattedCurrentTime = currentTime.formattedAsHHMMSS()
    }
    
    private func timerRunning() {
        guard let recordingStartedAt else { return }
        currentTime = Date().timeIntervalSince(recordingStartedAt)
        formattedCurrentTime = currentTime.formattedAsHHMMSS()
    }
    
    // MARK: - Subscriptions
    
    private func listenToCameraService() {
        // CameraService publishes recording transitions on the main queue.
        service.$recordingState
            .sink { [weak self] state in
                guard let self else { return }
                self.isRecordingTransitioning = state == .starting || state == .stopping
                switch state {
                case .recording:
                    withAnimation(.easeInOut(duration: CameraStyle.Animations.recording)) {
                        self.cameraState = .recordingVideo
                    }
                    self.initialiseTimerRunning()
                case .idle:
                    if self.cameraState.isRecording {
                        withAnimation(.easeInOut(duration: CameraStyle.Animations.recording)) {
                            self.cameraState = .readyRecordingVideo
                        }
                    }
                    self.invalidateTimerRunning()
                case .starting, .stopping:
                    break
                }
            }
            .store(in: &cancellable)
        
        service.captureFailed
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.displayError() }
            .store(in: &cancellable)
        
        service.$shouldShowPermission
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.shouldShowPermission = $0 }
            .store(in: &cancellable)
        
        service.cameraCloseRequested
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.handleForcedClose()
            }
            .store(in: &cancellable)
        
        service.$currentZoomFactor
            .sink { [weak self] in self?.currentZoomFactor = $0 }
            .store(in: &cancellable)
        
        service.$availableZoomLevels
            .sink { [weak self] in self?.availableZoomLevels = $0 }
            .store(in: &cancellable)
        
        service.$availableZoomRange
            .sink { [weak self] in self?.availableZoomRange = $0 }
            .store(in: &cancellable)
        
        service.$availableZoomLenses
            .sink { [weak self] in self?.availableZoomLenses = $0 }
            .store(in: &cancellable)
        
        service.$flashMode
            .sink { [weak self] in self?.flashMode = $0 }
            .store(in: &cancellable)
        
        service.$isFlashAvailable
            .sink { [weak self] isAvailable in
                self?.isFlashAvailable = isAvailable
                if !isAvailable {
                    self?.hideFlashOptions()
                }
            }
            .store(in: &cancellable)
        
        service.$supportedVideoResolutions
            .sink { [weak self] in self?.supportedVideoResolutions = $0 }
            .store(in: &cancellable)
        
        service.$usesVideoPreset
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.usesVideoPreset = $0 }
            .store(in: &cancellable)
        
        service.$isSwitchingMode
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.isSwitchingMode = $0 }
            .store(in: &cancellable)
    }
    
    private func listenToShouldReloadFiles() {
        mainAppModel.vaultFilesManager?.shouldReloadFiles.sink { [weak self] shouldReloadVaultFiles in
            if shouldReloadVaultFiles {
                self?.updateLastItem()
            }
        }.store(in: &cancellable)
    }
    
    // MARK: - Gallery updates
    
    private func updateLastItem() {
        DispatchQueue.main.async {
            self.lastImageOrVideoVaultFile = self.mainAppModel.vaultFilesManager?.getLatestPhotoVideoFile()
        }
    }
    
    // MARK: - Import progress
    
    private func configureMediaImporter() {
        mediaImporter.onProgress = { [weak self] importProgress in
            guard let self else { return }
            self.progressFile.progress = importProgress.progress.value
            self.progressFile.progressFile = importProgress.progressFile.value
            self.progressFile.isFinishing = importProgress.isFinishing.value
        }
        mediaImporter.onFilesAdded = { [weak self] vaultFiles in
            self?.lastImageOrVideoVaultFile = vaultFiles.first
        }
        mediaImporter.onFailure = { [weak self] _ in
            self?.displayError()
        }
    }
    
    private func presentProgressViewIfNeeded() {
        guard shouldShowProgressView else { return }
        if !shouldPresentProgressView {
            progressFile = ProgressFile()
        }
        shouldPresentProgressView = true
    }
    
    // MARK: - Error presentation
    
    private func displayError() {
        shouldPresentProgressView = false
        errorMessage = LocalizableCommon.commonError.localized
        shouldShowToast = true
    }
}

// MARK: - Preview support

extension CameraViewModel {
    static func stub(state: CameraState = .readyTakingImage) -> CameraViewModel {
        let viewModel = CameraViewModel(mainAppModel: MainAppModel.stub(),
                                        rootFile: VaultFileDB.stub(),
                                        sourceView: .addFile)
        viewModel.cameraState = state
        viewModel.currentZoomFactor = 1
        viewModel.availableZoomLevels = [CameraZoomLevel(factor: 0.5),
                                         CameraZoomLevel(factor: 1),
                                         CameraZoomLevel(factor: 2)]
        viewModel.availableZoomRange = 0.5...5.0
        viewModel.availableZoomLenses = [CameraZoomLens(factor: 0.5, focalLength: 13),
                                         CameraZoomLens(factor: 1, focalLength: 26)]
        viewModel.isFlashAvailable = true
        viewModel.supportedVideoResolutions = CameraVideoResolution.allCases
        viewModel.photoAspectRatio = .threeByFour
        return viewModel
    }
}
