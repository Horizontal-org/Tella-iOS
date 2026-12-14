//
//  Copyright © 2021 HORIZONTAL. 
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//


import SwiftUI

struct RecentFileCell: View {
    
    let recentFile: VaultFileDB
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            ZStack{
                recentFile.gridImage
                    .frame(width: 75, height: 75)
                    .mediaViewerThumbnail(for: recentFile)
            }
        }
    }
}
