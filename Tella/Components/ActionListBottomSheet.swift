//
//  Copyright © 2021 HORIZONTAL. 
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//


import SwiftUI

struct ActionListBottomSheet: View {
    
    let items: [ListActionSheetItem]
    var headerTitle : String
    var action: ((ListActionSheetItem) -> Void)
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ActionListHeader(title: headerTitle)
            ActionListRows(items: items, action: action)
        }
    }
}

/// The title of an action list.
struct ActionListHeader: View {

    let title: String

    var body: some View {
        CustomText(title, style: .heading2Style)
            .padding(.bottom, 10)
    }
}

/// The rows of an action list, with dividers between groups.
struct ActionListRows: View {

    let items: [ListActionSheetItem]
    var action: ((ListActionSheetItem) -> Void)

    private static let dividerHeight: CGFloat = 0.5
    private static let dividerVerticalPadding: CGFloat = 7

    /// The height of the rows, to check whether they fit on screen.
    static func height(of items: [ListActionSheetItem]) -> CGFloat {
        items.reduce(0) { height, item in
            switch item.viewType {
            case .item:
                return height + (item.isActive ? ListActionSheetRow.height : 0)
            case .divider:
                return height + dividerHeight + dividerVerticalPadding * 2
            }
        }
    }

    var body: some View {
        ForEach(items, id: \.content) { item in

            switch item.viewType {
            case .item:
                if item.isActive {
                    ListActionSheetRow(item: item, action: {action(item)})
                }
            case .divider:
                Divider()
                    .frame(height: Self.dividerHeight)
                    .background(Color.white)
                    .padding(EdgeInsets(top: Self.dividerVerticalPadding, leading: -10 , bottom: Self.dividerVerticalPadding, trailing: -10))
            }
        }
    }
}


struct ListActionSheetRow: View {

    static let height: CGFloat = 50

    var item: ListActionSheetItem
    var action: (() -> Void)
    
    var body: some View {
        Button(action: {
            item.action()
            action()
        }, label: {
            HStack(spacing: 0){
                Image(item.imageName)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 24, height: 24, alignment: .center)
                Text(item.content)
                    .frame(alignment: .leading)
                    .padding(.horizontal, 16)
                    .foregroundColor(.white)
                    .font(.custom(Styles.Fonts.regularFontName, size: 14))
                
                Spacer()
            }
            .padding(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
        }).frame(height: Self.height, alignment: .center)
            .padding(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
    }
}

struct FileActionsBottomSheet_Previews: PreviewProvider {
    static var previews: some View {
        ActionListBottomSheet(items: [ListActionSheetItem(imageName: "camera-icon",
                                                          content: "Take photo/video",
                                                          action: {}, type: FileActionType.save)],
                              headerTitle: "Test",
                              action: {_ in})
        .background(Styles.Colors.backgroundMain)
    }
}


enum ActionSheetItemType {
    case item
    case divider
}
