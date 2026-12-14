//
//  Copyright © 2021 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//


import SwiftUI

struct FileListView: View {

    @StateObject var fileListViewModel : FileListViewModel
    @Environment(\.presentationMode) var presentationMode: Binding<PresentationMode>
    
    var title : String = ""
    
    init(mainAppModel: MainAppModel,
         rootFile: VaultFileDB? = nil ,
         filterType: FilterType ,
         title : String = "",
         fileListType : FileListType = .fileList,
         resultFile: Binding<[VaultFileDB]?>? = nil) {
        
        _fileListViewModel = StateObject(wrappedValue: FileListViewModel(mainAppModel: mainAppModel,
                                                                         filterType:filterType,
                                                                         rootFile: rootFile,
                                                                         fileListType : fileListType,
                                                                         resultFile: resultFile))
        self.title = title
    }
    
    var body: some View {
        
        ContainerViewWithHeader {
            
            VStack {
                navigationBarView
                SelectingFilesHeaderView(fileListViewModel: fileListViewModel)
            }
        } content: {
            contentView
        }
        .onReceive(fileListViewModel.$showFileDetails) { value in
            if value {
                openSelectedFile()
            }
        }
        .onReceive(fileListViewModel.toastMessage) { message in
            Toast.displayToast(message: message)
        }
    }
    
    var contentView: some View {
        
        ZStack(alignment: .top) {
            
            VStack {
                
                if (fileListViewModel.vaultFiles.isEmpty) && fileListViewModel.rootFile == nil  {
                    EmptyFileView(message: LocalizableVault.emptyAllFilesExpl1.localized.addTwolines
                                  + LocalizableVault.emptyAllFilesExpl2.localized)
                    
                } else {
                    if fileListViewModel.folderPathArray.count > 0 {
                        FolderListView(fileListViewModel: fileListViewModel)
                    }
                    if fileListViewModel.vaultFiles.isEmpty {
                        EmptyFileView(message: LocalizableVault.emptyFolderExpl.localized)
                        
                    } else {
                        ManageFileView(fileListViewModel: fileListViewModel)
                        FileItemsView(fileListViewModel: fileListViewModel, files: fileListViewModel.vaultFiles)
                    }
                }
            }
            
            if !fileListViewModel.shouldHideAddFileButton {
                AddFileView(fileListViewModel: fileListViewModel)
            }
            
            FileActionMenu(fileListViewModel: fileListViewModel)
        }
    }
    
    /// Opens files in the viewer, which swipes through the list's files and folders.
    private func openSelectedFile() {
        guard let file = fileListViewModel.selectedFiles.first else { return }
        MediaViewerViewController.present(currentFile: file, fileListViewModel: fileListViewModel)
    }
    
    @ViewBuilder
    var navigationBarView: some View {
        
        if !fileListViewModel.shouldHideNavigationBar {
            
            NavigationHeaderView(title: title,
                                 backButtonAction: {backButtonAction()},
                                 rightButtonType: fileListViewModel.shouldShowSelectButton ? .validate : .none,
                                 rightButtonAction: { attachFiles()})
        }
    }
    
    private func backButtonAction() {
        
        switch fileListViewModel.fileListType {
        case .nearbySharing:
            popToRoot()
        default:
            self.presentationMode.wrappedValue.dismiss()
        }
    }
    
    func attachFiles() {
        fileListViewModel.attachFiles()
        presentationMode.wrappedValue.dismiss()
    }
}

struct FileListView_Previews: PreviewProvider {
    static var previews: some View {
        ZStack(alignment: .top) {
            Styles.Colors.backgroundMain.edgesIgnoringSafeArea(.all)
            FileListView(mainAppModel: MainAppModel.stub(),
                         rootFile: VaultFileDB.stub(),
                         filterType: .all)
        }
        .background(Styles.Colors.backgroundMain)
    }
}
