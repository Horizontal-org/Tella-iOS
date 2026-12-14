//
//  Copyright © 2022 HORIZONTAL. 
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//


import SwiftUI

struct CustomVideoControlsView: View {
    
    /// The controls' height, including the space below them.
    static let height: CGFloat = 115
    /// The height of the background drawn behind the controls, which the buttons overflow.
    static let backgroundHeight: CGFloat = 95

    @ObservedObject var playerVM: PlayerViewModel
    
    var body: some View {
        VStack  {
            
            VStack {
                HStack {
                    // Keeps the layout of the old previous-video button. Swiping changes the video.
                    Image(.videoSkipPrevious)
                        .hidden()
                
                    Spacer()

                    Button(action: {
                        playerVM.rewind()
                    }, label: {
                        Image(playerVM.isAtStart ? .videoRewindBackOff : .videoRewindBackOn)
                    }).disabled(playerVM.isAtStart)

                    Spacer()

                    if playerVM.isPlaying == false {
                        Button(action: {
                            playerVM.playVideo()
                        }, label: {
                            Image(.videoPlay)
                        })
                    } else {
                        Button(action: {
                            playerVM.player.pause()
                        }, label: {
                            Image(.videoPause)
                        })
                    }
                    
                    Spacer()
                        
                    Button(action: {
                        playerVM.fastForward()
                    }, label: {
                        Image(playerVM.isAtEnd ? .videoFastForwardOff : .videoFastForwardOn)
                    }).disabled(playerVM.isAtEnd)
                        
                    Spacer()
                        
                    // Keeps the layout of the old next-video button.
                    Image(.videoSkipNext)
                        .hidden()
                }
                        
                HStack {
                    Text(playerVM.formattedCurrentPosition)
                        .font(.custom(Styles.Fonts.regularFontName, size: 11))
                        .foregroundColor(.white)
                    Spacer()
                        .frame(width: 12)
                    
                    Slider(value: $playerVM.currentPosition, in: 0...(playerVM.videoDuration ?? 0), onEditingChanged: { isEditing in
                        playerVM.isSeekInProgress = true
                        playerVM.shouldSeekVideo = isEditing
                    }).accentColor(Styles.Colors.yellow)

                    Spacer()
                        .frame(width: 12)

                    Text(playerVM.formattedVideoDuration)
                        .font(.custom(Styles.Fonts.regularFontName, size: 11))
                        .foregroundColor(.white)

                }.disabled(!playerVM.videoIsReady)
                
            }
            .padding(EdgeInsets(top: 32, leading: 28, bottom: 35, trailing: 28))
            .frame(height: Self.backgroundHeight)
            Spacer()

        }.frame(height: Self.height)
        .edgesIgnoringSafeArea(.all)
    }
}

struct CustomVideoControlsView_Previews: PreviewProvider {
    static var previews: some View {
        CustomVideoControlsView(playerVM: PlayerViewModel(mainAppModel: MainAppModel.stub()))
    }
}
