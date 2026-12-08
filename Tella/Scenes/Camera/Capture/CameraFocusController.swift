//
//  CameraFocusController.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import AVFoundation
import Combine

final class CameraFocusController {
    
    // MARK: - Stored properties
    
    var onSubjectAreaChange: ((AVCaptureDevice) -> Void)?
    
    private static let defaultPoint = CGPoint(x: 0.5, y: 0.5)
    
    private let queue: DispatchQueue
    private var subjectAreaObservation: (id: UUID, cancellable: AnyCancellable)?
    
    // MARK: - Initialization
    
    init(queue: DispatchQueue) {
        self.queue = queue
    }
}

extension CameraFocusController {
    
    // MARK: - Focus and exposure
    
    func focus(on device: AVCaptureDevice, at point: CGPoint) {
        guard point.x.isFinite, point.y.isFinite else { return }
        let point = CGPoint(x: min(max(point.x, 0), 1), y: min(max(point.y, 0), 1))
        configure(device, at: point, continuously: false)
    }
    
    func resetFocus(on device: AVCaptureDevice?) {
        subjectAreaObservation = nil
        guard let device else { return }
        configure(device, at: Self.defaultPoint, continuously: true)
    }
}

private extension CameraFocusController {
    
    // MARK: - Device configuration
    
    func configure(_ device: AVCaptureDevice, at point: CGPoint, continuously: Bool) {
        let focusMode: AVCaptureDevice.FocusMode = continuously || !device.isFocusModeSupported(.autoFocus)
        ? .continuousAutoFocus : .autoFocus
        let canFocus = device.isFocusPointOfInterestSupported && device.isFocusModeSupported(focusMode)
        let canExpose = device.isExposurePointOfInterestSupported
        && device.isExposureModeSupported(.continuousAutoExposure)
        guard canFocus || canExpose else { return }
        
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            subjectAreaObservation = nil
            device.isSubjectAreaChangeMonitoringEnabled = false
            if canFocus {
                device.focusPointOfInterest = point
                device.focusMode = focusMode
            }
            if canExpose {
                device.exposurePointOfInterest = point
                device.exposureMode = .continuousAutoExposure
            }
            if !continuously {
                observeSubjectAreaChanges(on: device)
                device.isSubjectAreaChangeMonitoringEnabled = true
            }
        } catch {
            debugLog("Unable to configure camera focus and exposure: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Scene changes
    
    func observeSubjectAreaChanges(on device: AVCaptureDevice) {
        let id = UUID()
        let cancellable = NotificationCenter.default
            .publisher(for: AVCaptureDevice.subjectAreaDidChangeNotification, object: device)
            .sink { [weak self] _ in
                self?.queue.async { [weak self] in
                    // Ignore a change reported before the latest tap.
                    guard let self, self.subjectAreaObservation?.id == id,
                          device.isSubjectAreaChangeMonitoringEnabled else { return }
                    self.onSubjectAreaChange?(device)
                }
            }
        subjectAreaObservation = (id, cancellable)
    }
}
