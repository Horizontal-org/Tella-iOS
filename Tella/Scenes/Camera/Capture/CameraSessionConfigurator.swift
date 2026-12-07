//
//  CameraSessionConfigurator.swift
//  Tella
//
//  Created by Dhekra Rouatbi on 12/10/2026.
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//


import AVFoundation

enum CameraSessionConfigurator {
    
    private static let cameraDeviceTypes: [AVCaptureDevice.DeviceType] = [
        .builtInTripleCamera,
        .builtInDualWideCamera,
        .builtInDualCamera,
        .builtInWideAngleCamera
    ]
    
    @discardableResult
    static func addCameraInput(position: AVCaptureDevice.Position, to session: AVCaptureSession) -> Bool {
        guard let input = makeCameraInput(position: position),
              session.canAddInput(input) else { return false }
        
        session.addInput(input)
        return true
    }
    
    static func addAudioInput(to session: AVCaptureSession) {
        guard !hasAudioInput(in: session),
              let device = AVCaptureDevice.default(for: .audio) else { return }
        
        do {
            let input = try AVCaptureDeviceInput(device: device)
            guard session.canAddInput(input) else { return }
            session.addInput(input)
        } catch {
            debugLog("Unable to add the microphone: \(error.localizedDescription)")
        }
    }
    
    static func removeAudioInput(from session: AVCaptureSession) {
        for input in session.inputs {
            guard let deviceInput = input as? AVCaptureDeviceInput,
                  deviceInput.device.hasMediaType(.audio) else { continue }
            session.removeInput(deviceInput)
        }
    }
    
    static func hasAudioInput(in session: AVCaptureSession) -> Bool {
        session.inputs
            .compactMap { $0 as? AVCaptureDeviceInput }
            .contains { $0.device.hasMediaType(.audio) }
    }
    
    static func applyPreset(for type: CameraType,
                            resolution: CameraVideoResolution,
                            to session: AVCaptureSession) {
        let preset: AVCaptureSession.Preset
        if type == .video {
            let supported = supportedVideoResolutions(in: session)
            preset = resolution.recorded(supported: supported)?.preset ?? .high
        } else {
            preset = .photo
        }
        guard session.canSetSessionPreset(preset) else { return }
        session.sessionPreset = preset
    }

    static func supportedVideoResolutions(in session: AVCaptureSession) -> [CameraVideoResolution] {
        guard let device = videoDevice(in: session) else { return [] }
        return CameraVideoResolution.allCases.filter {
            device.supportsSessionPreset($0.preset) && session.canSetSessionPreset($0.preset)
        }
    }
    
    /// Prepares the other camera before locking the session, then swaps the input in one
    /// configuration commit so the preview is not held frozen while the device is looked up.
    @discardableResult
    static func toggleCamera(in session: AVCaptureSession,
                             type: CameraType,
                             resolution: CameraVideoResolution) -> Bool {
        guard let currentInput = videoInput(in: session) else { return false }
        let newPosition: AVCaptureDevice.Position = currentInput.device.position == .back ? .front : .back
        guard let newInput = makeCameraInput(position: newPosition) else { return false }
        
        session.beginConfiguration()
        defer {
            applyPreset(for: type, resolution: resolution, to: session)
            session.commitConfiguration()
        }
        session.removeInput(currentInput)
        // Without a camera this falls back to a preset that every camera supports. Otherwise
        // a camera that cannot record at the current resolution would be rejected.
        applyPreset(for: type, resolution: resolution, to: session)
        
        if session.canAddInput(newInput) {
            session.addInput(newInput)
            return true
        } else if session.canAddInput(currentInput) {
            session.addInput(currentInput)
        }
        return false
    }
    
    static func videoDevice(in session: AVCaptureSession) -> AVCaptureDevice? {
        videoInput(in: session)?.device
    }
    
    static func removeAllInputsAndOutputs(from session: AVCaptureSession) {
        for input in session.inputs {
            session.removeInput(input)
        }
        
        for output in session.outputs {
            session.removeOutput(output)
        }
    }
    
    private static func videoInput(in session: AVCaptureSession) -> AVCaptureDeviceInput? {
        session.inputs
            .compactMap { $0 as? AVCaptureDeviceInput }
            .first { $0.device.hasMediaType(.video) }
    }
    
    private static func makeCameraInput(position: AVCaptureDevice.Position) -> AVCaptureDeviceInput? {
        for deviceType in cameraDeviceTypes {
            guard let device = AVCaptureDevice.default(deviceType, for: .video, position: position) else { continue }
            do {
                return try AVCaptureDeviceInput(device: device)
            } catch {
                debugLog("Unable to create the camera input: \(error.localizedDescription)")
            }
        }
        return nil
    }
}

private extension CameraVideoResolution {
    
    var preset: AVCaptureSession.Preset {
        switch self {
        case .highest:
            return .hd4K3840x2160
        case .high:
            return .hd1920x1080
        case .medium:
            return .hd1280x720
        case .low:
            return .vga640x480
        }
    }
}
