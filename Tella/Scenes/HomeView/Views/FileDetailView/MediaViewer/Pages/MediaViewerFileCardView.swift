//
//  MediaViewerFileCardView.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import SwiftUI

/// The card for a folder, or for a file the viewer can't open. Opens the file in Quick Look when it
/// can show it, or else saves it to the device.

struct MediaViewerFileCardView: View {
    
    let file: VaultFileDB
    let size: Int?
    /// True while the file is being decrypted for saving.
    let isSaving: Bool
    /// True when Quick Look can show the file.
    let canBePreviewed: Bool
    let onTap: () -> Void
    let onPreview: () -> Void
    let onSave: () -> Void
    
    /// As wide in landscape as in portrait.
    private static let maxWidth = min(UIScreen.screenSize.width, UIScreen.screenSize.height) - 32
    
    private var canBeSaved: Bool {
        file.type != .directory
    }
    
    var body: some View {
        VStack(spacing: 24) {
            card
            
            if canBeSaved && !canBePreviewed {
                CustomText(LocalizableVault.unsupportedFileExpl.localized,
                           style: .body1Style,
                           alignment: .center,
                           color: Color.white.opacity(0.87))
            }
        }
        .frame(maxWidth: Self.maxWidth)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .if(canBeSaved) { view in
            view.onTapGesture(perform: onTap)
        }
        .environment(\.layoutDirection, LanguageManager.shared.currentLanguage.layoutDirection)
        .ignoresSafeArea()
    }
    
    private var card: some View {
        HStack(spacing: 0) {
            RoundedRectangle(cornerRadius: .tinyCornerRadius)
                .fill(Color.white.opacity(0.2))
                .frame(width: 35, height: 35)
                .overlay(
                    Image(uiImage: file.iconImage)
                )
            
            VStack(alignment: .leading, spacing: 2) {
                CustomText(canBeSaved ? file.nameWithExtension : file.name, style: .subheading1Style)
                    .lineLimit(1)
                // Keeps the extension in view.
                    .truncationMode(.middle)
                
                CustomText(size?.getFormattedFileSize() ?? " ", style: .body3Style, color: Color.white.opacity(0.8))
            }
            .padding(.leading, .small)
            
            Spacer(minLength: 0)
            
            if canBeSaved {
                actionButton
            }
        }
        .padding(.horizontal, .smallMedium)
        .frame(height: 60)
        .background(
            RoundedRectangle(cornerRadius: .smallCornerRadius)
                .fill(Color.white.opacity(0.08))
        )
    }
    
    private var actionButton: some View {
        ZStack {
            if isSaving {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
            } else if canBePreviewed {
                iconButton(.viewIcon,
                           label: LocalizableResources.resourcesDownloadViewSheetSelect.localized,
                           action: onPreview)
            } else {
                iconButton(.saveIcon,
                           label: LocalizableVault.moreActionsSaveSheetSelect.localized,
                           action: onSave)
            }
        }
        .frame(width: 48, height: 48)
    }
    
    private func iconButton(_ icon: ImageResource, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(icon)
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }
}
