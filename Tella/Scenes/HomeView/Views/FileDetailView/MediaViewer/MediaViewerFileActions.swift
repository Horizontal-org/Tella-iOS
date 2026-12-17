//
//  MediaViewerFileActions.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import Combine
import SwiftUI
import UIKit

/// The viewer's file actions: edit, preview, move to another folder, and save to the device.
@MainActor
final class MediaViewerFileActions: NSObject {

    var onExportStateChange: (() -> Void)?
    /// The file being decrypted for saving.
    private var savingFileID: String? {
        didSet { onExportStateChange?() }
    }

    private weak var presenter: UIViewController?
    private let fileListViewModel: FileListViewModel
    private let videoPlayer: MediaViewerVideoPlayer
    private let vaultManager: VaultManagerInterface
    private let canPresent: () -> Bool
    private weak var confirmationController: UIViewController?
    private weak var exportPicker: UIDocumentPickerViewController?
    private weak var moveFilesController: UIViewController?
    /// The list's folder before the move screen, which also navigates the list.
    private var listFolder: (file: VaultFileDB?, path: [VaultFileDB])?
    private var exportTask: Task<Void, Never>?
    private var exportedFileURL: URL?
    private var cancellables: Set<AnyCancellable> = []

    init(presenter: UIViewController,
         fileListViewModel: FileListViewModel,
         videoPlayer: MediaViewerVideoPlayer,
         canPresent: @escaping () -> Bool) {
        self.presenter = presenter
        self.fileListViewModel = fileListViewModel
        self.videoPlayer = videoPlayer
        vaultManager = fileListViewModel.mainAppModel.vaultManager
        self.canPresent = canPresent
        super.init()
        bindMoveFilesView()
    }

    deinit {
        exportTask?.cancel()
        if let exportedFileURL {
            vaultManager.deleteFilesInBackground([exportedFileURL])
        }
    }

    func edit(_ file: VaultFileDB) {
        guard let presenter = availablePresenter else { return }
        fileListViewModel.updateSingleSelection(for: file)

        switch file.tellaFileType {
        case .image:
            let model = EditImageViewModel(fileListViewModel: fileListViewModel)
            presentEditor(EditImageView(viewModel: model), from: presenter)
        case .video:
            // Reuses the player's decrypted copy when there is one.
            let model = EditVideoViewModel(file: file,
                                           fileURL: videoPlayer.decryptedCopy(of: file),
                                           rootFile: fileListViewModel.rootFile,
                                           mainAppModel: fileListViewModel.mainAppModel,
                                           editMedia: EditVideoParameters())
            presentEditor(EditVideoView(viewModel: model), from: presenter)
        case .audio:
            let model = EditAudioViewModel(file: file,
                                           rootFile: fileListViewModel.rootFile,
                                           mainAppModel: fileListViewModel.mainAppModel,
                                           editMedia: EditAudioParameters())
            presentEditor(EditAudioView(viewModel: model), from: presenter)
        default:
            break
        }
    }

    func preview(_ file: VaultFileDB) {
        guard let presenter = availablePresenter else { return }
        let controller = UIHostingController(rootView: MediaViewerQuickLookView(file: file, vaultManager: vaultManager))
        // Over the viewer, which keeps landscape allowed.
        controller.modalPresentationStyle = .overFullScreen
        presenter.present(controller, animated: true)
    }

    func save(_ file: VaultFileDB) {
        showSaveConfirmation(for: file,
                             title: LocalizableVault.saveToDeviceSheetTitle.localized,
                             message: LocalizableVault.saveToDeviceSheetExpl.localized)
    }

    /// True while `file` is being decrypted for saving.
    func isSaving(_ file: VaultFileDB) -> Bool {
        file.id != nil && file.id == savingFileID
    }

    func saveUnsupported(_ file: VaultFileDB) {
        let message = LocalizableVault.saveUnsupportedFileSheetExpl1.localized.addline
            + LocalizableVault.saveUnsupportedFileSheetExpl2.localized.addline
            + LocalizableVault.saveUnsupportedFileSheetExpl3.localized
        showSaveConfirmation(for: file,
                             title: String(format: LocalizableVault.saveUnsupportedFileSheetTitle.localized, file.name),
                             message: message)
    }

    /// Shows "Move to another folder" over the viewer.
    private func bindMoveFilesView() {
        fileListViewModel.$showingMoveFileView
            .removeDuplicates()
            // The Move button closes the screen, then moves the file: wait for the move.
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isShowing in
                if isShowing {
                    self?.showMoveFilesView()
                } else {
                    self?.hideMoveFilesView()
                }
            }
            .store(in: &cancellables)
    }

    private func showMoveFilesView() {
        guard moveFilesController == nil, let presenter else { return }
        listFolder = (fileListViewModel.rootFile, fileListViewModel.folderPathArray)
        let controller = UIHostingController(rootView: MoveFilesView(title: fileListViewModel.fileActionsTitle,
                                                                     fileListViewModel: fileListViewModel))
        controller.modalPresentationStyle = .fullScreen
        controller.modalTransitionStyle = .crossDissolve
        presenter.present(controller, animated: true)
        moveFilesController = controller
    }

    /// Closes the move screen and takes the list back to its folder.
    private func hideMoveFilesView() {
        if let listFolder {
            self.listFolder = nil
            fileListViewModel.folderPathArray = listFolder.path
            fileListViewModel.rootFile = listFolder.file
        }
        moveFilesController?.dismiss(animated: true)
        moveFilesController = nil
    }

    private var availablePresenter: UIViewController? {
        guard canPresent(), let presenter, presenter.viewIfLoaded?.window != nil,
              !presenter.isBeingDismissed, presenter.presentedViewController == nil else { return nil }
        if let navigationController = presenter.navigationController {
            guard !navigationController.isBeingDismissed,
                  navigationController.topViewController === presenter else { return nil }
        }
        return presenter
    }

    private func presentEditor<Editor: View>(_ editor: Editor, from presenter: UIViewController) {
        let controller = UIHostingController(rootView: editor)
        controller.modalPresentationStyle = .fullScreen
        controller.view.backgroundColor = .clear
        controller.view.isOpaque = false
        presenter.present(controller, animated: true)
    }

    private func showSaveConfirmation(for file: VaultFileDB, title: String, message: String) {
        guard savingFileID == nil, let presenter = availablePresenter else { return }

        let sheet = ConfirmBottomSheet(titleText: title,
                                       msgText: message,
                                       cancelText: LocalizableVault.saveToDeviceCancelSheetAction.localized,
                                       actionText: LocalizableVault.saveToDeviceSaveSheetAction.localized,
                                       shouldHideSheet: false,
                                       didConfirmAction: { [weak self] in
            self?.dismissConfirmation { [weak self] in self?.export(file) }
        }, didCancelAction: { [weak self] in
            self?.dismissConfirmation()
        })
        let content = DragView(isPresented: .constant(true),
                               presentationType: .present,
                               backgroundColor: Styles.Colors.backgroundTab) { sheet }
        let controller = UIHostingController(rootView: content)
        controller.modalPresentationStyle = .overCurrentContext
        controller.modalTransitionStyle = .crossDissolve
        controller.view.backgroundColor = .clear
        controller.view.isOpaque = false
        confirmationController = controller
        presenter.present(controller, animated: true)
    }

    private func dismissConfirmation(completion: (() -> Void)? = nil) {
        guard let confirmationController, !confirmationController.isBeingDismissed else { return }
        self.confirmationController = nil
        confirmationController.dismiss(animated: false, completion: completion)
    }

    private func export(_ file: VaultFileDB) {
        guard savingFileID == nil, let fileID = file.id, let presenter = availablePresenter else { return }
        if let videoURL = videoPlayer.decryptedCopy(of: file) {
            videoPlayer.pause()
            // The video player still owns this copy.
            presentExportPicker(for: videoURL, ownsCopy: false, from: presenter)
            return
        }

        savingFileID = fileID
        let vaultManager = vaultManager
        exportTask = Task { @MainActor [weak self] in
            let url = await vaultManager.loadVaultFileToURLAsync(file: file, withSubFolder: true, subFolderName: nil)
            guard let self, !Task.isCancelled else {
                if let url { vaultManager.deleteFilesInBackground([url]) }
                return
            }

            self.exportTask = nil
            self.savingFileID = nil
            guard let url else { return }
            guard let presenter = self.availablePresenter else {
                vaultManager.deleteFilesInBackground([url])
                return
            }
            self.presentExportPicker(for: url, ownsCopy: true, from: presenter)
        }
    }

    private func presentExportPicker(for url: URL, ownsCopy: Bool, from presenter: UIViewController) {
        exportedFileURL = ownsCopy ? url : nil
        let picker = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
        exportPicker = picker
        picker.delegate = self
        presenter.present(picker, animated: true)
        picker.presentationController?.delegate = self
    }

    private func finishExport(from picker: UIDocumentPickerViewController) {
        guard exportPicker === picker else { return }
        exportPicker = nil
        if let exportedFileURL {
            self.exportedFileURL = nil
            vaultManager.deleteFilesInBackground([exportedFileURL])
        }
    }
}

extension MediaViewerFileActions: UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        finishExport(from: controller)
        Toast.displayToast(message: LocalizableVault.saveToDeviceFileSavedToast.localized)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        finishExport(from: controller)
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        guard let picker = presentationController.presentedViewController as? UIDocumentPickerViewController else { return }
        finishExport(from: picker)
    }
}
