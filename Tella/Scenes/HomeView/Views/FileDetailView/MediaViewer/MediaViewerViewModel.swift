//
//  MediaViewerViewModel.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import Combine
import PDFKit
import UIKit

/// The viewer's files, the current file, and the loaded photos and PDFs.
final class MediaViewerViewModel: ObservableObject {

    @Published private(set) var files: [VaultFileDB]
    @Published private(set) var currentIndex: Int
    /// True once the current video is decrypted and can be edited (copied from the player).
    @Published private(set) var isVideoReady = false

    let fileListViewModel: FileListViewModel
    let playerViewModel: PlayerViewModel
    let audioPlayer: MediaViewerAudioPlayer

    /// Sends the photo of a file once it is decoded.
    let decodedImages = PassthroughSubject<(fileID: String, image: UIImage), Never>()
    /// Sends the PDF of a file once it is open.
    let openedDocuments = PassthroughSubject<(fileID: String, document: PDFDocument), Never>()
    /// Sends a file that can't be opened (damaged, locked or unsupported), to show as a card.
    let fileCannotOpen = PassthroughSubject<String, Never>()
    /// Sends when a file is renamed or a folder's size is known.
    let fileDetailsDidChange = PassthroughSubject<Void, Never>()

    var currentFile: VaultFileDB? {
        files.indices.contains(currentIndex) ? files[currentIndex] : nil
    }

    /// True when swiping goes through the list's files, not the recent files.
    private let showsListFiles: Bool
    /// The settled file's photo or PDF. Only that file is decrypted; nothing is preloaded.
    private var images: [String: UIImage] = [:]
    private var documents: [String: PDFDocument] = [:]
    /// The files that cannot be opened.
    private var unopenableFileIDs: Set<String> = []
    private var loadingFileIDs: Set<String> = []
    /// The file to load: the one the pages settled on. Also read from the loading queue.
    private let wantedFileIDs = Locked<Set<String>>([])
    /// The file the pages last settled on.
    private var settledFileID: String?
    private let readingQueue = DispatchQueue(label: "org.hzontal.tella.mediaViewer.files", qos: .userInitiated)

    /// Folder sizes, worked out here since folders don't store one.
    private var folderSizes: [String: Int] = [:]
    private var loadingFolderSizeIDs: Set<String> = []
    /// Changes when the vault's files change, to drop outdated folder sizes.
    private var folderSizesVersion = 0
    private var cancellables: Set<AnyCancellable> = []

    /// Shows `files`, or the list's files and folders when nil.
    init(files: [VaultFileDB]?, currentFile: VaultFileDB, fileListViewModel: FileListViewModel) {
        showsListFiles = files == nil
        let shownFiles = files ?? fileListViewModel.vaultFiles
        let files = shownFiles.contains { $0.id == currentFile.id } ? shownFiles : [currentFile]
        self.files = files
        self.currentIndex = files.firstIndex { $0.id == currentFile.id } ?? 0
        self.fileListViewModel = fileListViewModel
        self.playerViewModel = PlayerViewModel(mainAppModel: fileListViewModel.mainAppModel)
        self.audioPlayer = MediaViewerAudioPlayer(vaultManager: fileListViewModel.mainAppModel.vaultManager)

        playerViewModel.$videoIsReady
            .removeDuplicates()
            .assign(to: &$isVideoReady)

        playerViewModel.videoCannotPlay
            .merge(with: audioPlayer.fileCannotPlay)
            .sink { [weak self] fileID in
                self?.fileCannotBeOpened(id: fileID)
            }
            .store(in: &cancellables)

        // A rename changes the file in place: refresh its name.
        fileListViewModel.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
                self?.fileDetailsDidChange.send()
            }
            .store(in: &cancellables)

        // Files added, moved or deleted change the size of folders.
        fileListViewModel.mainAppModel.vaultFilesManager?.shouldReloadFiles
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.reloadFolderSizes()
            }
            .store(in: &cancellables)

        currentFileDidSettle()
    }

    func setCurrentIndex(_ index: Int) {
        guard files.indices.contains(index), index != currentIndex else { return }
        currentIndex = index
        // Loaded once the pages settle on it.
        updateWantedFile()
    }

    /// Called once the pages settle on the current file.
    func currentFileDidSettle() {
        settledFileID = currentFile?.id
        loadCurrentFile()
    }

    /// False once the file failed to open.
    func canOpen(_ file: VaultFileDB) -> Bool {
        file.id.map { !unopenableFileIDs.contains($0) } ?? false
    }

    /// Photos, videos and audio files can be edited if they open.
    func canEdit(_ file: VaultFileDB?) -> Bool {
        guard let file else { return false }
        return file.isEditable && canOpen(file)
    }

    /// True once the list no longer shows the current file, as after a move to another folder.
    var currentFileLeftList: Bool {
        showsListFiles && !fileListViewModel.vaultFiles.contains { $0.id == currentFile?.id }
    }

    /// Removes a deleted or moved file, then goes to the next one, or else the previous one.
    /// Returns false when no file is left.
    func removeFile(id: String?) -> Bool {
        if let index = files.firstIndex(where: { $0.id == id }) {
            files.remove(at: index)
            if index < currentIndex || currentIndex >= files.count {
                currentIndex = max(currentIndex - 1, 0)
            }
        }
        return !files.isEmpty
    }

    // MARK: - Sizes

    /// The size of a file, or of everything in a folder. Nil while a folder's size is worked out.
    func size(of file: VaultFileDB) -> Int? {
        guard file.type == .directory else { return file.size }
        guard let id = file.id else { return nil }
        if let size = folderSizes[id] {
            return size
        }
        loadSize(ofFolder: file, id: id)
        return nil
    }

    /// Adds up the sizes of a folder's files in the background.
    private func loadSize(ofFolder folder: VaultFileDB, id: String) {
        guard !loadingFolderSizeIDs.contains(id),
              let vaultFilesManager = fileListViewModel.mainAppModel.vaultFilesManager else {
            return
        }
        loadingFolderSizeIDs.insert(id)
        let version = folderSizesVersion
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let size = vaultFilesManager.getVaultFile(vaultFilesFolders: [folder]).reduce(0) { $0 + $1.size }
            DispatchQueue.main.async {
                guard let self, version == self.folderSizesVersion else { return }
                self.loadingFolderSizeIDs.remove(id)
                self.folderSizes[id] = size
                self.fileDetailsDidChange.send()
            }
        }
    }

    /// Works out the folder sizes again, showing the old ones meanwhile.
    private func reloadFolderSizes() {
        let ids = loadingFolderSizeIDs.union(folderSizes.keys)
        folderSizesVersion += 1
        loadingFolderSizeIDs = []
        for folder in files {
            guard let id = folder.id, ids.contains(id) else { continue }
            loadSize(ofFolder: folder, id: id)
        }
    }

    // MARK: - Photos and PDFs

    func cachedImage(for file: VaultFileDB) -> UIImage? {
        file.id.flatMap { images[$0] }
    }

    func cachedDocument(for file: VaultFileDB) -> PDFDocument? {
        file.id.flatMap { documents[$0] }
    }

    /// Wants only the settled file, so files swiped past are never read.
    private func updateWantedFile() {
        var wantedIDs: Set<String> = []
        if let id = currentFile?.id, id == settledFileID {
            wantedIDs.insert(id)
        }
        wantedFileIDs.withValue { $0 = wantedIDs }
    }

    /// Loads the settled file's photo or PDF, and drops the others.
    private func loadCurrentFile() {
        updateWantedFile()
        images = images.filter { $0.key == settledFileID }
        documents = documents.filter { $0.key == settledFileID }

        guard let file = currentFile, let id = file.id, canOpen(file), !loadingFileIDs.contains(id) else { return }
        if file.tellaFileType == .image, images[id] == nil {
            decodeImage(of: file, id: id)
        } else if file.isPDF, documents[id] == nil {
            openDocument(of: file, id: id)
        }
    }

    private func decodeImage(of file: VaultFileDB, id: String) {
        read(file, id: id, with: Self.decodedImage(from:)) { viewModel, image, isStillWanted in
            guard let image else {
                viewModel.fileCannotBeOpened(id: id)
                return
            }
            if isStillWanted {
                viewModel.images[id] = image
            }
            viewModel.decodedImages.send((fileID: id, image: image))
        }
    }

    /// Opens a PDF in memory, without writing it to disk.
    private func openDocument(of file: VaultFileDB, id: String) {
        read(file, id: id, with: Self.readableDocument(from:)) { viewModel, document, isStillWanted in
            guard let document else {
                viewModel.fileCannotBeOpened(id: id)
                return
            }
            if isStillWanted {
                viewModel.documents[id] = document
            }
            viewModel.openedDocuments.send((fileID: id, document: document))
        }
    }

    /// Shows the file in a card, without the edit button.
    private func fileCannotBeOpened(id: String) {
        guard unopenableFileIDs.insert(id).inserted else { return }
        objectWillChange.send()
        fileCannotOpen.send(id)
    }

    @available(iOS 17.0, *)
    private static let highDynamicRangeImageReader: UIImageReader = {
        var configuration = UIImageReader.Configuration()
        configuration.prefersHighDynamicRange = true
        configuration.preparesImagesForDisplay = true
        return UIImageReader(configuration: configuration)
    }()

    /// Decodes a photo for display, in HDR when the photo and the device support it.
    private static func decodedImage(from data: Data?) -> UIImage? {
        guard let data else { return nil }
        if #available(iOS 17.0, *), let image = highDynamicRangeImageReader.image(data: data) {
            return image
        }
        guard let image = UIImage(data: data) else { return nil }
        return image.preparingForDisplay() ?? image
    }

    /// Nil for a PDF that needs a password: the viewer doesn't ask for one.
    private static func readableDocument(from data: Data?) -> PDFDocument? {
        guard let data, let document = PDFDocument(data: data), !document.isLocked else { return nil }
        return document
    }

    /// Decrypts and reads `file` in the background, then calls `completion` on the main thread
    /// with the result and whether the file is still wanted. Files swiped past are skipped.
    private func read<Content>(_ file: VaultFileDB,
                               id: String,
                               with reader: @escaping (Data?) -> Content?,
                               completion: @escaping (MediaViewerViewModel, Content?, Bool) -> Void) {
        loadingFileIDs.insert(id)
        let vaultManager = fileListViewModel.mainAppModel.vaultManager
        let wantedFileIDs = wantedFileIDs
        readingQueue.async { [weak self] in
            let isWanted = wantedFileIDs.withValue { $0.contains(id) }
            let content = isWanted ? reader(vaultManager.loadFileData(file: file)) : nil

            DispatchQueue.main.async {
                guard let self else { return }
                self.loadingFileIDs.remove(id)
                guard isWanted else { return }
                completion(self, content, wantedFileIDs.withValue { $0.contains(id) })
            }
        }
    }
}
