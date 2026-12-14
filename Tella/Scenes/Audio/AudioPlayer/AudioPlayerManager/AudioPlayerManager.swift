//
//  Copyright © 2022 HORIZONTAL. 
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//


import AVFoundation

protocol AudioManager {
    
    func initPlayer(data: Data?)  
    func playRecord()
    func pauseRecord()
    
}

class AudioPlayerManager: AudioManager {
    
    var audioPlayer = AudioPlayer()
    
    func initPlayer(data: Data?)    {
        guard let audioData = data else { return }
        self.audioPlayer.initPlayer(audio: audioData)
    }

    func playRecord() {
        
        self.audioPlayer.startPlaying()
        
    }
    func pauseRecord() {
        self.audioPlayer.pausePlayback()
    }
}
