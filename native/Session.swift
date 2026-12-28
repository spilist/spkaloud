func rewindNote(_ ms:Int) -> Int {
    max(0, ms - 5000)
}

func noteVisible(_ start:Int, _ stop:Int, at cursor:Int) -> Bool {
    (start == cursor || cursor < stop)
}

func foldSample(same:Bool, marked:Bool, acted:Bool) -> Bool {
    same && !marked && !acted
}

func includeAudio(declared:Bool, silent:Bool) -> Bool {
    declared && !silent
}

func crossGap(_ cursor:Int64, _ samples:Int64, _ lo:Int64, _ hi:Int64) -> (Int64,Int64) {
    (max(cursor, hi), samples + (max(cursor, lo) - cursor))
}

func meterSlice(_ ticks:Int, _ width:Int) -> (index:Int, frames:Int) {
    (ticks / width, (width - ticks % width + 999) / 1000)
}

func shiftedPoint(_ mark:Int, _ delta:Int, within bounds:ClosedRange<Int>) -> Int {
    min(bounds.upperBound, max(bounds.lowerBound, mark + delta))
}

func playedCell(_ index:Int, _ length:Int, _ columns:Int) -> Range<Int> {
    let column = Int128(index), span = Int128(length), width = Int128(columns)
    return Int(((column * span) / width))..<Int((((((column * span) + span) - 1) / width) + 1))
}

func retryPlayback(paused:Bool, running:Bool, previous:Int?, now:Int?) -> Bool {
    (paused || running && now != nil && previous == now)
}

func playbackStep(moving:Bool, unmuted:Bool, selection:Range<Int>, previous:Int, now:Int) -> Bool {
    moving && unmuted && selection.lowerBound <= previous && previous < now && now <= selection.upperBound && now - previous <= 250
}

func badgeSafe(window:Bool, app:Bool, foreign:Bool) -> Bool {
    (window || app && foreign)
}

enum PlayableSound { case played, partial, unplayed, none }
func playableSound(played:Bool, pending:Bool) -> PlayableSound {
    (played ? (pending ? .partial : .played) : (pending ? .unplayed : .none))
}

enum MenuPhase { case preparing, saving, recording, idle }
func menuPhase(busy: Bool, active: Bool) -> MenuPhase {
    (busy ? (active ? .saving : .preparing) : (active ? .recording : .idle))
}

func canReview<T: Equatable>(idle: Bool, observed: T?, saved: T?) -> Bool {
    idle && observed != nil && observed == saved
}

func admitSample(screen: Bool, fresh: @autoclosure () -> Bool) -> Bool {
    (!screen || fresh())
}

func needsReview(interactive: Bool, newArea: Bool, newMic: Bool) -> Bool {
    interactive && (newArea || newMic)
}

func tracksReady(video: Bool, mic: Bool, audio: Bool) -> Bool {
    video && (!mic || audio)
}

func pointerArea<T>(app: Bool, window: Bool, screen: T?, verified: @autoclosure () -> T?) -> T? {
    (app || window) ? verified() : screen
}
