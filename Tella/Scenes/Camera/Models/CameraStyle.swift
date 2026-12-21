//
//  CameraStyle.swift
//  Tella
//
//  Created by Dhekra Rouatbi on 11/9/2026.
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//


import SwiftUI

struct CameraStyle {
    
    struct Animations {
        
        
        /// How far the photo shutter shrinks before springing back.
        static let shutterDipScale: CGFloat = 0.78
        
        /// Photo shutter: shrink, then return to rest.
        static let shutterDip: TimeInterval = 0.1
        
        /// New capture growing out of the gallery button.
        static let galleryTransition: TimeInterval = 0.2
        
        /// Sliding the VIDEO / PHOTO , and fading when recording starts.
        static let modeChange: TimeInterval = 0.25
        
        /// Cropping the viewfinder between photo aspect ratios, matching the system Camera app.
        static let aspectRatio: TimeInterval = 0.35
        
        /// Covering the front/back input swap, matching the system Camera app.
        static let cameraFlip: TimeInterval = 0.4
        
        static let recording: TimeInterval = 0.2
        
        static let moreActions: TimeInterval = 0.2
        
        /// Focus square: shrink into place on tap, and fade away.
        static let focus: TimeInterval = 0.2
        
        /// How large the focus square starts before shrinking into place.
        static let focusStartScale: CGFloat = 1.2
        
        /// The focus square stays on screen, then fades.
        static let focusIndicator: TimeInterval = 1
        
        /// GRID ON / GRID OFF chips stay on screen, then fade.
        static let statusChip: TimeInterval = 2
    }
}
