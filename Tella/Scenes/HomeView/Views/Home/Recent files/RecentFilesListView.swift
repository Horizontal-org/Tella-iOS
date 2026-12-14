//
//  Copyright © 2021 HORIZONTAL. 
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//


import SwiftUI

struct RecentFilesListView: View {
    
    var mainAppModel: MainAppModel
    @State private var moreRecentFilesLoaded = false
    var recentFiles : Binding<[VaultFileDB]>
    
    private var number : Int {
        if moreRecentFilesLoaded {
            return recentFiles.wrappedValue.count
        } else {
            return recentFiles.wrappedValue.count <= 3 ? recentFiles.wrappedValue.count :  3
        }
    }
    
    var body: some View {
        
        if recentFiles.wrappedValue.count > 0 {
            VStack(alignment: .leading, spacing: 16) {
                Text(LocalizableHome.recentFilesSubhead.localized)
                    .font(.custom(Styles.Fonts.semiBoldFontName, size: 14))
                    .foregroundColor(.white)
                
                recentFilesView
            }
            .padding(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 0))
        }
    }
    
    var recentFilesView: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                
                    // The 3 first or all items
                    ForEach(0..<number, id: \.self) { i in
                        let recentFile = recentFiles[i].wrappedValue
                        RecentFileCell(recentFile: recentFile) {
                            showFile(recentFile)
                        }
                    }
                    
                    // More button
                    if !moreRecentFilesLoaded && recentFiles.wrappedValue.count >  3 {
                        Button {
                            moreRecentFilesLoaded = true
                        } label: {
                            LoadMoreCell(fileNumber: recentFiles.wrappedValue.count - 3)
                        }
                    }
                }.padding(.trailing, 17)
                
            }
            .frame(height: 75)
            .onReceive(MediaViewerThumbnailRegistry.shared.revealRequests) { fileID in
                // Scroll to the viewer's file, so it can close into it.
                if let index = displayedFiles.firstIndex(where: { $0.id == fileID }) {
                    proxy.scrollTo(index)
                }
            }
        }
    }
    
    private var displayedFiles: [VaultFileDB] {
        Array(recentFiles.wrappedValue.prefix(number))
    }
            
    /// Opens the file in the viewer, which swipes through the recent files shown.
    private func showFile(_ file: VaultFileDB) {
        MediaViewerViewController.present(files: displayedFiles,
                                          currentFile: file,
                                          fileListViewModel: FileListViewModel(mainAppModel: mainAppModel,
                                                                               selectedFile: file))
    }
}

struct ReventFilesListView_Previews: PreviewProvider {
    static var previews: some View {
        RecentFilesListView(mainAppModel: MainAppModel.stub(),
                            recentFiles: .constant([VaultFileDB.stub()]))
            .background(Styles.Colors.backgroundMain)
    }
}
