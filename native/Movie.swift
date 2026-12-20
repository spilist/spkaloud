import AVFoundation

func localMovie(_ path:String) -> AVURLAsset {
    AVURLAsset(url:URL(fileURLWithPath:path),options:[AVURLAssetReferenceRestrictionsKey:AVAssetReferenceRestrictions.forbidAll.rawValue])
}

func frameGenerator(_ asset:AVAsset,maximumSize:CGSize = .zero) -> AVAssetImageGenerator {
    let source = AVAssetImageGenerator(asset:asset)
    source.appliesPreferredTrackTransform = true
    source.maximumSize = maximumSize
    source.requestedTimeToleranceBefore = .zero
    source.requestedTimeToleranceAfter = .zero
    return source
}
