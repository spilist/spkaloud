import AVFoundation

func localMovie(_ path:String) -> AVURLAsset {
    AVURLAsset(url:URL(fileURLWithPath:path),options:[AVURLAssetReferenceRestrictionsKey:AVAssetReferenceRestrictions.forbidAll.rawValue])
}
