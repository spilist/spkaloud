func needsReview(interactive: Bool, newArea: Bool, newMic: Bool) -> Bool {
    interactive && (newArea || newMic)
}

func tracksReady(video: Bool, mic: Bool, audio: Bool) -> Bool {
    video && (!mic || audio)
}

func pointerArea<T>(app: Bool, window: Bool, screen: T?, verified: @autoclosure () -> T?) -> T? {
    (app || window) ? verified() : screen
}
