import AVFoundation

func localMovie(_ path:String) -> AVURLAsset {
    AVURLAsset(url:URL(fileURLWithPath:path),options:[AVURLAssetReferenceRestrictionsKey:AVAssetReferenceRestrictions.forbidAll.rawValue])
}

func videoComposition(_ source:AVAssetTrack,_ range:CMTimeRange) async throws -> AVMutableComposition {
    let composition = AVMutableComposition()
    guard let video = composition.addMutableTrack(withMediaType:.video,preferredTrackID:kCMPersistentTrackID_Invalid) else { throw Failure("Missing screen track") }
    video.preferredTransform = try await source.load(.preferredTransform)
    try video.insertTimeRange(range,of:source,at:.zero)
    return composition
}

func frameGenerator(_ asset:AVAsset,maximumSize:CGSize = .zero) -> AVAssetImageGenerator {
    let source = AVAssetImageGenerator(asset:asset)
    source.appliesPreferredTrackTransform = true
    source.maximumSize = maximumSize
    source.requestedTimeToleranceBefore = .zero
    source.requestedTimeToleranceAfter = .zero
    return source
}
