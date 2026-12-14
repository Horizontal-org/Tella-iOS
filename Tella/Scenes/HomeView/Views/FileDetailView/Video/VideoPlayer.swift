//
//  Copyright © 2022 HORIZONTAL. 
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//


import SwiftUI
import AVFoundation

/// The video in the editors. Zooming it doesn't change the saved copy.
struct CustomVideoPlayer: UIViewRepresentable {
    
    var player: AVPlayer
    
    func makeUIView(context _: Context) -> ZoomableMediaView {
        let mediaView = MediaViewerMediaView()
        let zoomView = ZoomableMediaView(mediaView: mediaView)
        // Zoomed in, the video stops at its own edges.
        mediaView.onMediaSizeChange = { [weak zoomView] size in zoomView?.mediaSize = size }
        mediaView.attachPlayer(player)
        return zoomView
    }
    
    func updateUIView(_: ZoomableMediaView, context _: Context) {}
}
