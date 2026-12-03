//
//  CameraFocusIndicatorView.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import SwiftUI

struct CameraFocusIndicatorView: View {
    
    @State private var scale = CameraStyle.Animations.focusStartScale
    
    var body: some View {
        CameraFocusReticle()
            .stroke(Styles.Colors.yellowWhite, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            .frame(width: 76, height: 76)
            .scaleEffect(scale)
            .onAppear {
                withAnimation(.easeOut(duration: CameraStyle.Animations.focus)) {
                    scale = 1
                }
            }
    }
}

private struct CameraFocusReticle: Shape {
    func path(in rect: CGRect) -> Path {
        let left = rect.minX
        let right = rect.maxX
        let top = rect.minY
        let bottom = rect.maxY
        let corner: CGFloat = 20
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let cross: CGFloat = 5
        
        var path = Path()
        path.addLines([CGPoint(x: left, y: top + corner),
                       CGPoint(x: left, y: top),
                       CGPoint(x: left + corner, y: top)])
        path.addLines([CGPoint(x: right - corner, y: top),
                       CGPoint(x: right, y: top),
                       CGPoint(x: right, y: top + corner)])
        path.addLines([CGPoint(x: right, y: bottom - corner),
                       CGPoint(x: right, y: bottom),
                       CGPoint(x: right - corner, y: bottom)])
        path.addLines([CGPoint(x: left + corner, y: bottom),
                       CGPoint(x: left, y: bottom),
                       CGPoint(x: left, y: bottom - corner)])
        path.addLines([CGPoint(x: center.x - cross, y: center.y), CGPoint(x: center.x + cross, y: center.y)])
        path.addLines([CGPoint(x: center.x, y: center.y - cross), CGPoint(x: center.x, y: center.y + cross)])
        return path
    }
}

struct CameraFocusIndicatorView_Previews: PreviewProvider {
    static var previews: some View {
        CameraFocusIndicatorView()
            .padding()
            .background(Styles.Colors.backgroundGrey1)
    }
}
