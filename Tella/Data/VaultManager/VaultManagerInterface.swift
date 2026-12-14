//
//  Copyright © 2023 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//


import Foundation
import Combine

protocol VaultManagerInterface {
    
    var shouldCancelImportAndEncryption : CurrentValueSubject<Bool,Never> { get set }
    var onSuccessLock : PassthroughSubject<Void,Never> { get set }
    func rootIsExist() -> Bool
    
    var isUnlocked: Bool { get }
    func keysInitialized() -> Bool
    func login(password:String?) -> AnyPublisher<Bool,Never>
    func initKeys(_ type: PasswordTypeEnum, password:String)
    func updateKeys(_ type: PasswordTypeEnum, newPassword:String, oldPassword:String) throws
    func getPasswordType() -> PasswordTypeEnum
    func initialize() throws
    func lock()
    func withVaultDerivedSQLCipherKey<T>(_ body: (String) throws -> T) throws -> T
    
    func getFilesToMergeToDatabase() -> [VaultFileDetailsToMerge]
    func loadFileData(file vaultFile: VaultFileDB) -> Data?
    func loadVaultFileToURL(file vaultFile: VaultFileDB, withSubFolder : Bool) -> URL?
    func loadVaultFileToURL(file vaultFile: VaultFileDB) -> URL?
    func loadFileToURL(fileName: String, fileExtension: String, identifier: String) -> URL?
    func loadVaultFilesToURL(files vaultFiles: [VaultFileDB]) -> [URL]
    func extract(from inputFileURL: URL, offsetSize: Int) throws -> URL
    func loadVaultFileToURLOld(file vaultFile: VaultFileDB) -> URL?
    func loadFileDataOld(fileName: String?) -> Data?
    func getDescriptionFileUrl(content:String,fileName:String) -> URL?
    func loadVaultFileToURLAsync(file: ReportVaultFile, withSubFolder: Bool, subFolderName: String?) async -> URL?
    func loadVaultFileToURLAsync(file: VaultFileDB, withSubFolder: Bool, subFolderName: String?) async -> URL?
    
    func loadVaultFileToURLAsync(file: ReportVaultFile) async -> URL?
    func loadVaultFileToURLAsync(file: VaultFileDB) async -> URL?
    
    func save(_ filePath: URL, vaultFileId: String?) -> Bool?
    
    func saveDataToTempFile(data: Data?, pathExtension: String?) -> URL?
    func saveDataToTempFile(data: Data?, fileName: String?) -> URL?
    func saveDataToTempFile(data: Data?, fileName: String?, pathExtension: String?) -> URL?
    
    func createTempFileURL(pathExtension: String) -> URL
    func createTempFileURL(fileName: String?) -> URL
    func createTempFileURL(fileName: String?, pathExtension: String?, withSubFolder:Bool, subFolderName: String?) -> URL
    func fileExists(at path: String) -> Bool
    func isReadableFile(at filePath: String) -> Bool
    
    func deleteAllVaultFilesFromDevice()
    func deleteVaultFile(filesIds: [String])
    func deleteFiles(files: [URL])
    func deleteTmpFiles(files: [URL])
    func deleteTmpFilesWithParents(files: [URL])
    func isInsideTemporaryDirectory(_ url: URL) -> Bool
    func clearTmpDirectory()
    func deleteContainerDirectory()
    func deleteRootFile()
}

extension VaultManagerInterface {
    /// Securely deletes decrypted temporary copies and their empty folders, in the background.
    func deleteFilesInBackground(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        DispatchQueue.global(qos: .utility).async {
            self.deleteTmpFilesWithParents(files: urls)
        }
    }
}
