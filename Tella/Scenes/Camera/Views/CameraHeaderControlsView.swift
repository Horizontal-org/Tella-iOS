//
//  CameraHeaderControlsView.swift
//  Tella
//
//  Created by Dhekra Rouatbi on 9/10/2026.
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import SwiftUI

struct CameraHeaderControlsView: View {
    
    let isRecording: Bool
    let flashMode: CameraFlashMode
    let isFlashAvailable: Bool
    let gridIsOn: Bool
    let showsResolution: Bool
    let resolutionTitle: String
    var rotation = CameraControlRotation()
    let onClose: () -> Void
    let onResolutionOptions: () -> Void
    let onFlashOptions: () -> Void
    let onToggleGrid: () -> Void
    
    var body: some View {
        HStack(spacing: 0) {
            closeButton
            Spacer(minLength: 0)
            resolutionButton
            flashButton
            gridButton
        }
    }
    
    @ViewBuilder
    private var closeButton: some View {
        if !isRecording {
            Button(action: onClose) {
                Image(.close)
                    .padding(.normal)
            }
            .rotate(rotation)
        }
    }
    
    @ViewBuilder
    private var resolutionButton: some View {
        if showsResolution {
            Button(action: onResolutionOptions) {
                Image(.cameraResolutionNavbar)
                    .padding(.normal)
            }
            .rotate(rotation)
            .accessibilityLabel(LocalizableCommon.commonResolution.localized)
            .accessibilityValue(resolutionTitle)
        }
    }
    
    private var flashButton: some View {
        Button(action: onFlashOptions) {
            CameraFlashIcon(mode: flashMode,
                            isHighlighted: flashMode != .off)
            .padding(.normal)
        }
        .disabled(!isFlashAvailable)
        .opacity(isFlashAvailable ? 1 : 0.4)
        .rotate(rotation)
        .accessibilityLabel(LocalizableCamera.moreActionFlash.localized)
        .accessibilityValue(flashMode.title)
    }
    
    private var gridButton: some View {
        Button(action: onToggleGrid) {
            CameraGridIcon(isOn: gridIsOn)
                .padding(.normal)
        }
        .rotate(rotation)
        .accessibilityLabel(gridIsOn
                            ? LocalizableCamera.hideGrid.localized
                            : LocalizableCamera.showGrid.localized)
    }
}

struct CameraHeaderControlsView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            preview(isRecording: false).previewDisplayName("Idle")
            preview(isRecording: true).previewDisplayName("Recording")
        }
        .background(Styles.Colors.backgroundGrey1)
        .previewLayout(.sizeThatFits)
    }
    
    private static func preview(isRecording: Bool) -> CameraHeaderControlsView {
        CameraHeaderControlsView(isRecording: isRecording,
                                 flashMode: .off,
                                 isFlashAvailable: true,
                                 gridIsOn: false,
                                 showsResolution: !isRecording,
                                 resolutionTitle: CameraVideoResolution.high.title,
                                 onClose: {},
                                 onResolutionOptions: {},
                                 onFlashOptions: {},
                                 onToggleGrid: {})
    }
}
