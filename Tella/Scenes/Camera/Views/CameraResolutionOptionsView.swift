//
//  CameraResolutionOptionsView.swift
//  Tella
//
//  Created by Dhekra Rouatbi on 3/12/2026.
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import SwiftUI

struct CameraResolutionOptionsView: View {
    
    @ObservedObject var viewModel: CameraViewModel
    var rotation = CameraControlRotation()
    
    private static let columns = Array(repeating: GridItem(.flexible(), spacing: .small), count: 2)
    
    var body: some View {
        CameraOptionsCard(title: LocalizableCommon.commonResolution.localized,
                          rotation: CameraControlRotation(deviceOrientation: .portrait),
                          onBack: viewModel.goBackFromResolutionOptions) {
            VStack(spacing: .medium) {
                CustomText(LocalizableCamera.resolutionExpl.localized,
                           style: .body2Style,
                           alignment: .center)
                
                LazyVGrid(columns: Self.columns, spacing: .medium) {
                    ForEach(viewModel.supportedVideoResolutions, id: \.self) { resolution in
                        optionButton(resolution)
                    }
                }
            }
        }
        .rotate(rotation)
    }
    
    private func optionButton(_ resolution: CameraVideoResolution) -> some View {
        let isSelected = resolution == viewModel.recordedVideoResolution
        let color = isSelected ? Styles.Colors.yellowBrighter : .white
        
        return Button {
            viewModel.selectVideoResolution(resolution)
        } label: {
            VStack(spacing: .tiny) {
                CustomText(resolution.title,
                           style: .cameraTabStyle,
                           alignment: .center,
                           color: color)
                CustomText(resolution.sizeTitle,
                           style: .cameraTabStyle,
                           alignment: .center,
                           color: color)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct CameraResolutionOptionsView_Previews: PreviewProvider {
    static var previews: some View {
        CameraResolutionOptionsView(viewModel: CameraViewModel.stub(state: .readyRecordingVideo))
            .padding()
            .background(Color.gray)
    }
}
