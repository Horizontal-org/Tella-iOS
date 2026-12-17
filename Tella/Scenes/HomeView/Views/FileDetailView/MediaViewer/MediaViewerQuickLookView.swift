//
//  MediaViewerQuickLookView.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import QuickLook
import SwiftUI

/// Shows a file in Quick Look on its own screen. Inside the gallery, Quick Look would block the
/// swipe between files. The app bar is Tella's, as Quick Look's own can share the file.
struct MediaViewerQuickLookView: View {
    
    @StateObject private var viewModel: MediaViewerQuickLookViewModel
    @Environment(\.dismiss) private var dismiss
    
    init(file: VaultFileDB, vaultManager: VaultManagerInterface) {
        _viewModel = StateObject(wrappedValue: MediaViewerQuickLookViewModel(file: file, vaultManager: vaultManager))
    }
    
    var body: some View {
        VStack(spacing: 0) {
            NavigationHeaderView(title: viewModel.file.name, backButtonAction: { dismiss() })
            
            if let fileURL = viewModel.fileURL {
                QuickLookView(fileURL: fileURL)
                    .ignoresSafeArea(edges: [.horizontal, .bottom])
            } else {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .containerStyle()
        .environment(\.layoutDirection, LanguageManager.shared.currentLanguage.layoutDirection)
        .task {
            await viewModel.loadFile()
            // Not cancelled: the screen is still open.
            guard viewModel.fileURL == nil, !Task.isCancelled else { return }
            dismiss()
            Toast.displayToast(message: LocalizableCommon.commonError.localized)
        }
    }
}

/// Quick Look, without its own bar.
private struct QuickLookView: UIViewControllerRepresentable {
    
    let fileURL: URL
    
    func makeCoordinator() -> Coordinator {
        Coordinator(fileURL: fileURL)
    }
    
    func makeUIViewController(context: Context) -> QLPreviewController {
        let previewController = QLPreviewController()
        previewController.dataSource = context.coordinator
        return previewController
    }
    
    func updateUIViewController(_ previewController: QLPreviewController, context: Context) {}
    
    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        
        private let fileURL: URL
        
        init(fileURL: URL) {
            self.fileURL = fileURL
        }
        
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
            1
        }
        
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            fileURL as NSURL
        }
    }
}
