//
//  MediaViewerQuickLookViewModel.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import Foundation
import QuickLook
import UniformTypeIdentifiers

/// Decrypts the file Quick Look shows.
final class MediaViewerQuickLookViewModel: ObservableObject {
    
    /// The decrypted copy Quick Look reads, deleted once the screen closes.
    @Published private(set) var fileURL: URL?
    
    let file: VaultFileDB
    private let vaultManager: VaultManagerInterface
    
    init(file: VaultFileDB, vaultManager: VaultManagerInterface) {
        self.file = file
        self.vaultManager = vaultManager
    }
    
    deinit {
        if let fileURL {
            vaultManager.deleteFilesInBackground([fileURL])
        }
    }
    
    /// Decrypts the file in the background. `fileURL` stays nil if it fails.
    @MainActor
    func loadFile() async {
        guard fileURL == nil else { return }
        fileURL = await vaultManager.loadVaultFileToURLAsync(file: file, withSubFolder: true, subFolderName: nil)
    }
}

// MARK: - Supported files

@MainActor
extension MediaViewerQuickLookViewModel {
    
    /// True when Quick Look can show what's in `file`.
    static func canPreview(_ file: VaultFileDB) -> Bool {
        guard file.type == .file, let type = file.mimeType.flatMap({ UTType(mimeType: $0) }) else { return false }
        // The viewer opens these itself: they only get a card when they're damaged or unsupported.
        guard ![.image, .video, .audio].contains(file.tellaFileType) else { return false }
        // Quick Look accepts archives, but only shows their icon and size.
        guard !type.conforms(to: .archive) else { return false }
        
        return quickLookSupports(file.fileExtension)
    }
    
    /// Asks Quick Look with an empty file, as it refuses files that don't exist. Nothing is decrypted.
    private static func quickLookSupports(_ fileExtension: String) -> Bool {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(fileExtension)
        guard FileManager.default.createFile(atPath: url.path, contents: nil) else { return false }
        defer { try? FileManager.default.removeItem(at: url) }
        return QLPreviewController.canPreview(url as NSURL)
    }
}
