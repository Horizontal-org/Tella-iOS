//
//  ScrollableActionListBottomSheet.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import SwiftUI

/// A list of actions in a sheet that slides in from the bottom

struct ScrollableActionListBottomSheet: View {
    
    let items: [ListActionSheetItem]
    let headerTitle: String
    let action: (ListActionSheetItem) -> Void
    
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var isShown = false
    @State private var isClosing = false
    @State private var dragOffset: CGFloat = 0
    @State private var visibleRowsHeight: CGFloat = 0
    
    private let cornerRadius: CGFloat = 20
    /// Space above a full-height sheet, to tap there and close it.
    private let topMargin: CGFloat = 16
    private let closingDragDistance: CGFloat = 100
    private let closingDuration = 0.2
    
    private var isLandscape: Bool {
        verticalSizeClass == .compact
    }
    
    private var rowsHeight: CGFloat {
        ActionListRows.height(of: items)
    }
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottom) {
                if isShown {
                    Color.black.opacity(0.4)
                        .ignoresSafeArea()
                        .onTapGesture(perform: close)
                        .transition(.opacity)
                    
                    sheet
                        .frame(maxHeight: geometry.size.height - topMargin, alignment: .bottom)
                        .transition(.move(edge: .bottom))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .bottom)
        }
        .onAppear {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                isShown = true
            }
        }
    }
    
    private var sheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            ActionListHeader(title: headerTitle)
            
            if isLandscape {
                Divider()
                    .frame(height: 0.5)
                    .background(Color.white)
            }
            
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    ActionListRows(items: items, action: action)
                }
            }
            .frame(maxHeight: rowsHeight)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: ViewHeightKey.self, value: proxy.size.height)
                }
            )
            .onPreferenceChange(ViewHeightKey.self) { visibleRowsHeight = $0 }
            .scrollEnabled(rowsHeight > visibleRowsHeight + 1)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, isLandscape ? 20 : 40)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedCorner(radius: cornerRadius, corners: [.topLeft, .topRight])
                .fill(Styles.Colors.backgroundTab)
                .ignoresSafeArea(edges: .bottom)
        )
        .offset(y: dragOffset)
        .gesture(dragGesture)
    }
    
    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                dragOffset = max(0, value.translation.height)
            }
            .onEnded { value in
                if value.translation.height > closingDragDistance || value.predictedEndTranslation.height > 300 {
                    close()
                } else {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) {
                        dragOffset = 0
                    }
                }
            }
    }
    
    private func close() {
        guard !isClosing else { return }
        isClosing = true
        withAnimation(.easeOut(duration: closingDuration)) {
            isShown = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + closingDuration) {
            dismiss()
        }
    }
}

extension View {
    
    func showScrollableActionListBottomSheet(items: [ListActionSheetItem],
                                             headerTitle: String,
                                             action: @escaping (ListActionSheetItem) -> Void) {
        present(style: .overFullScreen, transitionStyle: .crossDissolve) {
            ScrollableActionListBottomSheet(items: items, headerTitle: headerTitle, action: action)
        }
    }
}
