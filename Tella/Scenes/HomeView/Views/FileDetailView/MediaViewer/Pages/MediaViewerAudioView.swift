//
//  MediaViewerAudioView.swift
//  Tella
//
//  Copyright © 2026 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//

import SwiftUI

/// The audio page: elapsed time, duration, play button and 15-second skip buttons.
struct MediaViewerAudioView: View {

    private static let skipInterval: TimeInterval = 15

    let file: VaultFileDB
    @ObservedObject var player: MediaViewerAudioPlayer
    /// Shows or hides the app bar.
    let onTap: () -> Void

    /// True when this is the current page, whose file the player has.
    private var hasFile: Bool {
        player.fileID != nil && player.fileID == file.id
    }

    /// True once the audio is decrypted, ready to play.
    private var isReady: Bool {
        hasFile && player.isReady
    }

    var body: some View {
        // Time near the top, buttons near the bottom, with less space around them in landscape.
        VStack(spacing: 0) {
            Spacer(minLength: 16)
                .frame(maxHeight: 70)
            time
            Spacer(minLength: 24)
            controls
            Spacer(minLength: 16)
                .frame(maxHeight: 108)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .environment(\.layoutDirection, LanguageManager.shared.currentLanguage.layoutDirection)
        .ignoresSafeArea()
    }

    private var time: some View {
        VStack(spacing: 0) {
            Text((isReady ? player.currentTime : 0).formattedAsHHMMSS())
                .font(.custom(Styles.Fonts.lightFontName, size: 50))
                .foregroundStyle(.white)
            CustomText((isReady ? player.duration : file.duration ?? 0).formattedAsHHMMSS(), style: .body1Style)
        }
    }

    private var controls: some View {
        HStack(spacing: 34) {
            skipButton(by: -Self.skipInterval, image: isReady ? .micRewindBackOn : .micRewindBack)
            playButton
            skipButton(by: Self.skipInterval, image: isReady ? .micFastForwardOn : .micFastForward)
        }
        .frame(height: 75)
    }

    @ViewBuilder
    private var playButton: some View {
        if hasFile && !player.isReady {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                .frame(width: 75, height: 75)
        } else {
            Button(action: player.togglePlayback) {
                Image(isReady && player.isPlaying ? .micPauseAudio : .micPlayAudio)
                    .frame(width: 75, height: 75)
            }
            .disabled(!isReady)
        }
    }

    private func skipButton(by interval: TimeInterval, image: ImageResource) -> some View {
        Button {
            player.skip(by: interval)
        } label: {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Image(image)
                    .frame(width: 40, height: 40)
                CustomText(String(format: LocalizableVault.fileAudioUpdateSecondTime.localized,
                                  String(format: "%+.0f", interval)),
                           style: .buttonDetailRegularStyle,
                           color: isReady ? .white : .gray)
            }
        }
        .disabled(!isReady)
    }
}
