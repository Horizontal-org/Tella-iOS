//
//  MediaViewerFileCardView.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import SwiftUI

/// How the media viewer shows a folder, or a file that Tella cannot open

struct MediaViewerFileCardView: View {
    
    let file: VaultFileDB
    let size: Int?
    /// True while the file is decrypted, before choosing where to save it.
    let isSaving: Bool
    let onTap: () -> Void
    let onSave: () -> Void
    
    /// As wide in landscape as in portrait.
    private static let maxWidth = min(UIScreen.screenSize.width, UIScreen.screenSize.height) - 32
    
    private var canBeSaved: Bool {
        file.type != .directory
    }
    
    var body: some View {
        VStack(spacing: 24) {
            card
            
            if canBeSaved {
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
        .onTapGesture(perform: onTap)
        .environment(\.layoutDirection, LanguageManager.shared.currentLanguage.layoutDirection)
        .ignoresSafeArea()
    }
    
    private var card: some View {
        HStack(spacing: 0) {
            RoundedRectangle(cornerRadius: .tinyCornerRadius)
                .fill(Color.white.opacity(0.2))
                .frame(width: 35, height: 35)
                .overlay(
                    file.listImage
                        .frame(width: .tinyIconSize, height: 35)
                        .cornerRadius(5)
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
                saveButton
            }
        }
        .padding(.horizontal, .smallMedium)
        .frame(height: 60)
        .background(
            RoundedRectangle(cornerRadius: .smallCornerRadius)
                .fill(Color.white.opacity(0.08))
        )
    }
    
    private var saveButton: some View {
        ZStack {
            if isSaving {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
            } else {
                Button(action: onSave) {
                    Image(.saveIcon)
                        .frame(width: 48, height: 48)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(LocalizableVault.moreActionsSaveSheetSelect.localized)
            }
        }
        .frame(width: 48, height: 48)
    }
}
