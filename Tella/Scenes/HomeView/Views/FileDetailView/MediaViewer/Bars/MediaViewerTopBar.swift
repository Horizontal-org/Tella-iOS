//
//  MediaViewerTopBar.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import SwiftUI

/// The viewer's app bar. The file name cross-fades when swiping.
struct MediaViewerTopBar: View {

    @ObservedObject var viewModel: MediaViewerViewModel

    let backAction: () -> Void
    /// Edits the current file, from the edit button or the menu.
    let editAction: () -> Void
    /// Saves the current file to the device, from the menu.
    let saveAction: () -> Void
    let didDeleteFile: () -> Void

    var body: some View {
        NavigationHeaderView(title: viewModel.currentFile?.name ?? "",
                             backButtonAction: backAction,
                             middleButtonType: canEdit ? .editFile : .none,
                             middleButtonAction: editAction,
                             isMiddleButtonEnabled: isEditEnabled,
                             rightButtonType: .custom,
                             rightButtonView: moreFileActionButton,
                             animatesTitleChange: true)
        .environment(\.layoutDirection, LanguageManager.shared.currentLanguage.layoutDirection)
    }

    private var canEdit: Bool {
        viewModel.canEdit(viewModel.currentFile)
    }

    /// A video can be edited once it is decrypted.
    private var isEditEnabled: Bool {
        viewModel.currentFile?.tellaFileType != .video || viewModel.isVideoReady
    }

    private var moreFileActionButton: AnyView {
        AnyView(MoreFileActionButton(fileListViewModel: viewModel.fileListViewModel,
                                     file: viewModel.currentFile,
                                     moreButtonType: .mediaViewer,
                                     didDeleteFile: didDeleteFile,
                                     editFile: canEdit ? editAction : nil,
                                     saveFile: saveAction))
    }
}
