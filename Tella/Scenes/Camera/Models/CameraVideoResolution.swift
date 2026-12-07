//
//  CameraVideoResolution.swift
//  Tella
//
//  Created by Dhekra Rouatbi on 3/12/2026.
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import Foundation

/// The video quality options, from the largest recording to the smallest.
enum CameraVideoResolution: CaseIterable {
    case highest
    case high
    case medium
    case low
    
    // MARK: - Display properties
    
    var title: String {
        switch self {
        case .highest:
            return LocalizableCamera.resolutionHighest.localized
        case .high:
            return LocalizableCamera.resolutionHigh.localized
        case .medium:
            return LocalizableCamera.resolutionMedium.localized
        case .low:
            return LocalizableCamera.resolutionLow.localized
        }
    }
    
    var sizeTitle: String {
        switch self {
        case .highest:
            return "4K"
        case .high:
            return "1080p"
        case .medium:
            return "720p"
        case .low:
            return "480p"
        }
    }
    
    /// The 480p option uses a 3:4 portrait viewfinder to match the 640 × 480 VGA preset.
    var aspectRatio: CameraAspectRatio {
        self == .low ? .threeByFour : .nineBySixteen
    }
    
    // MARK: - Camera support
    
    /// Returns the highest supported resolution at or below this option, or `nil` if none is available.
    func recorded(supported: [CameraVideoResolution]) -> CameraVideoResolution? {
        Self.allCases.drop { $0 != self }.first(where: supported.contains)
    }
}
