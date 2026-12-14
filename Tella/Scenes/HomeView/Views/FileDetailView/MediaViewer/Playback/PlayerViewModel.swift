//
//  Copyright © 2022 HORIZONTAL.
//  Licensed under MIT (https://github.com/Horizontal-org/Tella-iOS/blob/develop/LICENSE)
//



import AVFoundation
import Combine

final class PlayerViewModel: ObservableObject {
    
    let player = AVPlayer()
    
    @Published var isPlaying = false
    @Published var shouldSeekVideo = false
    @Published var currentPosition: Double = .zero
    @Published var videoDuration: Double?
    @Published var currentFile: VaultFileDB?
    @Published var videoIsReady = false

    /// Sends a video that can't be played (damaged or unsupported). The video stops.
    let videoCannotPlay = PassthroughSubject<String, Never>()
    
    private var cancellable: Set<AnyCancellable> = []
    private var timeObserver: Any?
    private var itemStatusCancellable: AnyCancellable?
    /// Changes with each `setCurrentItem(_:)` call, so a late decryption doesn't play.
    private var itemLoadID = UUID()
    
    var mainAppModel: MainAppModel
    
    var isSeekInProgress = false {
        didSet {
            self.player.pause()
        }
    }
    
    var formattedCurrentPosition : String {
        return self.currentPosition.timeString()
    }
    
    var formattedVideoDuration : String {
        return self.videoDuration?.timeString() ?? ""
    }
    
    var isAtStart: Bool {
        currentPosition <= 0
    }
    
    /// The last position can fall just short of the duration.
    var isAtEnd: Bool {
        videoDuration.map { currentPosition >= $0 - 0.1 } ?? false
    }
    
    var currentVideoURL : URL?
    
    
    deinit {
        if let timeObserver = timeObserver {
            player.removeTimeObserver(timeObserver)
        }
    }
        
    /// Starts with no video; `play(_:)` loads one.
    init(mainAppModel: MainAppModel) {
        self.mainAppModel = mainAppModel
        observePlayer()
    }
        
    private func observePlayer() {
        $shouldSeekVideo
            .receive(on: DispatchQueue.main)
            .dropFirst()
            .filter({ $0 == false })
            .sink(receiveValue: { [weak self] _ in
                guard let self = self else { return }
                
                let targetTime = CMTime(seconds: self.currentPosition ,
                                        preferredTimescale: 600)
                self.player.seek(to: targetTime) { _ in
                    self.isSeekInProgress = false
                    self.player.play()
                    
                }
            })
            .store(in: &cancellable)
        
        player.publisher(for: \.timeControlStatus)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                switch status {
                case .playing:
                    self?.isPlaying = true
                case .paused:
                    self?.isPlaying = false
                case .waitingToPlayAtSpecifiedRate:
                    break
                @unknown default:
                    break
                }
            }
            .store(in: &cancellable)
        
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: nil) { [weak self] time in
            guard let self = self else { return }
            if self.isSeekInProgress == false {
                self.currentPosition = time.seconds
            }
        }
    }
    
    func setCurrentItem(_ file: VaultFileDB?) {
        
        let loadID = UUID()
        itemLoadID = loadID
        itemStatusCancellable = nil

        videoIsReady = false
        self.currentPosition = .zero
        self.videoDuration = nil
        self.player.pause()
        self.player.replaceCurrentItem(with: nil)
        
        guard let file = file else { return }
        
        Task {
            let videoURL = await self.mainAppModel.vaultManager.loadVaultFileToURLAsync(file: file,
                                                                                      withSubFolder: true,
                                                                                      subFolderName: nil)
            await MainActor.run {
                guard loadID == self.itemLoadID else {
                    if let videoURL {
                        self.mainAppModel.vaultManager.deleteFilesInBackground([videoURL])
                    }
                    return
                }
                guard let videoURL else {
                    self.cannotPlay(file)
                    return
                }
                self.currentVideoURL = videoURL
                let playerItem = AVPlayerItem(url:videoURL)
                self.player.replaceCurrentItem(with: playerItem)
                self.player.play()
                self.observeStatus(of: playerItem, file: file)
            }
        }
    }
            
    private func observeStatus(of playerItem: AVPlayerItem, file: VaultFileDB) {
        itemStatusCancellable = playerItem.publisher(for: \.status)
            .receive(on: DispatchQueue.main)
            .sink(receiveValue: { [weak self] status in
                switch status {
                case .readyToPlay:
                    self?.videoIsReady = true
                    // Unknown for some videos, which the slider can't handle.
                    let duration = playerItem.asset.duration
                    self?.videoDuration = duration.isNumeric ? duration.seconds : nil
                case .failed:
                    self?.cannotPlay(file)
                default:
                    break
                }
            })
    }

    private func cannotPlay(_ file: VaultFileDB) {
        stop()
        if let fileID = file.id {
            videoCannotPlay.send(fileID)
        }
    }

    /// Loads and plays `file` unless it's already current, deleting the previous decrypted copy.
    func play(_ file: VaultFileDB) {
        guard file != currentFile else { return }
        let previousURLs = [player.currentItem?.url].compactMap { $0 }
        currentFile = file
        setCurrentItem(file)
        mainAppModel.vaultManager.deleteFilesInBackground(previousURLs)
    }

    /// Stops and deletes the current video's decrypted copy.
    func stop() {
        let previousURLs = [player.currentItem?.url].compactMap { $0 }
        currentFile = nil
        currentVideoURL = nil
        setCurrentItem(nil)
        mainAppModel.vaultManager.deleteFilesInBackground(previousURLs)
    }
    
    func playVideo()  {
        
        if isAtEnd {
            seekVideo(to: 0.0)
        } else {
            self.player.play()
        }
    }
    
    func rewind() {
        seekVideo(to: self.currentPosition - 10)
    }
    
    func fastForward() {
        seekVideo(to: self.currentPosition + 10)
    }
    
    private func seekVideo(to position: Double) {
        
        self.isSeekInProgress = true
        // Stay within the video.
        self.currentPosition = min(max(position, 0), videoDuration ?? .infinity)
        
        let targetTime = CMTime(seconds: self.currentPosition ,
                                preferredTimescale: 600)
        self.player.seek(to: targetTime) { _ in
            self.isSeekInProgress = false
            self.player.play()
        }
    }
}


extension AVPlayerItem {
    var url: URL? {
        return (asset as? AVURLAsset)?.url
    }
}
