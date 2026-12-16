func needsReview(interactive: Bool, newArea: Bool, newMic: Bool) -> Bool {
    interactive && (newArea || newMic)
}

func tracksReady(video: Bool, mic: Bool, audio: Bool) -> Bool {
    video && (!mic || audio)
}
