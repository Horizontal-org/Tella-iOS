//  Tella
//
//  Copyright © 2022 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//


import SwiftUI
import AVFoundation

struct CameraPreview: UIViewRepresentable {
    
    let session: AVCaptureSession
    var isFlipping: Bool = false
    var onTap: ((_ location: CGPoint, _ devicePoint: CGPoint?) -> Void)? = nil
    
    final class VideoPreviewView: UIView {
        
        override class var layerClass: AnyClass {
            AVCaptureVideoPreviewLayer.self
        }
        
        private var previewLayer: AVCaptureVideoPreviewLayer {
            layer as! AVCaptureVideoPreviewLayer
        }
        
        var onTap: ((_ location: CGPoint, _ devicePoint: CGPoint?) -> Void)?
        
        private let tapGesture = UITapGestureRecognizer()
        
        override init(frame: CGRect) {
            super.init(frame: frame)
            
            backgroundColor = Styles.uiColor.backgroundGrey1
            clipsToBounds = true
            previewLayer.videoGravity = .resizeAspectFill
            
            tapGesture.addTarget(self, action: #selector(handleTap))
            tapGesture.cancelsTouchesInView = false
            addGestureRecognizer(tapGesture)
        }
        
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }
        
        func configurePreview(session: AVCaptureSession) {
            if previewLayer.session !== session {
                previewLayer.session = session
            }
            updatePreviewConnection()
        }
        
        func playFlipTransition() {
            let clips = clipsToBounds
            clipsToBounds = false
            UIView.transition(with: self,
                              duration: CameraStyle.Animations.cameraFlip,
                              options: [.transitionFlipFromLeft, .allowAnimatedContent]) {
            } completion: { _ in
                self.clipsToBounds = clips
            }
        }
        
        func updateGestureAvailability() {
            let isEnabled = isUserInteractionEnabled && onTap != nil
            guard tapGesture.isEnabled != isEnabled else { return }
            tapGesture.isEnabled = isEnabled
        }
        
        func dismantlePreview() {
            onTap = nil
            isUserInteractionEnabled = false
            updateGestureAvailability()
        }
        
        override func layoutSubviews() {
            super.layoutSubviews()
            
            updatePreviewConnection()
        }
        
        private func updatePreviewConnection() {
            guard let connection = previewLayer.connection else { return }
            if connection.isVideoOrientationSupported, connection.videoOrientation != .portrait {
                connection.videoOrientation = .portrait
            }
            // Keep automatic mirroring so the front camera stays mirrored after a flip.
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = true
            }
        }
        
        @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let onTap else { return }

            let location = gesture.location(in: self)
            let devicePoint = previewLayer.isPreviewing
            ? previewLayer.captureDevicePointConverted(fromLayerPoint: location)
            : nil
            onTap(location, devicePoint)
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }
    
    func makeUIView(context: Context) -> VideoPreviewView {
        let view = VideoPreviewView()
        context.coordinator.isFlipping = isFlipping
        updatePreview(view, isEnabled: context.environment.isEnabled)
        return view
    }
    
    func updateUIView(_ uiView: VideoPreviewView, context: Context) {
        updatePreview(uiView, isEnabled: context.environment.isEnabled)
        if isFlipping, !context.coordinator.isFlipping {
            uiView.playFlipTransition()
        }
        context.coordinator.isFlipping = isFlipping
    }
    
    final class Coordinator {
        var isFlipping = false
    }
    
    static func dismantleUIView(_ uiView: VideoPreviewView, coordinator: Coordinator) {
        uiView.dismantlePreview()
    }
    
    private func updatePreview(_ view: VideoPreviewView, isEnabled: Bool) {
        view.isUserInteractionEnabled = isEnabled && !isFlipping
        view.configurePreview(session: session)
        view.onTap = onTap
        view.updateGestureAvailability()
    }
}

struct CameraPreview_Previews: PreviewProvider {
    static var previews: some View {
        CameraPreview(session: AVCaptureSession())
            .frame(width: 300, height: 300 / CameraAspectRatio.threeByFour.widthOverHeight)
            .previewLayout(.sizeThatFits)
    }
}
