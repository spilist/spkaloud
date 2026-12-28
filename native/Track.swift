import AppKit

struct Tick: Decodable {
    enum Kind:String { case action, drag, host, annotation }
    final class Note: Decodable, Sendable {
        let ms:Int
        let rect:[Double]?
        let untilMs:Int?
        let markedMs:Int?
        let text:String?
    }

    let ms:Int
    let kind:Kind
    let name:String?
    let note:Note?

    private enum Key:CodingKey { case ms, kind, name }

    init(from decoder:Decoder) throws {
        let fields = try decoder.container(keyedBy:Key.self)
        ms = try fields.decode(Int.self,forKey:.ms)
        kind = Kind(rawValue:try fields.decode(String.self,forKey:.kind)) ?? .action
        name = kind == .host ? try fields.decodeIfPresent(String.self,forKey:.name) : nil
        note = kind == .annotation ? try Note(from:decoder) : nil
    }
}

@MainActor final class Track: NSView {
    let duration:Int
    var sound:SoundProgress
    var selection:Range<Int> { start..<end }
    var start = 0
    var end:Int
    var cursor = 0 {
        didSet {
            if span < duration && !(origin..<origin+span).contains(cursor) {
                origin = max(0,min(duration-span,cursor-span/2))
                rebuild()
            }
        }
    }
    var changed:(()->Void)?
    private let ticks:[Tick]
    private let step:Int
    private let levels:[Int?]
    private let changes:[Int]
    let notes:[Tick.Note]
    private let latestEnds:[Int]
    private var continuedNoteEnd = 0
    private var handle:(edge:Int, mark:Int, x:CGFloat)?
    private(set) var origin = 0
    private(set) var span:Int
    var viewport:Range<Int> { origin..<origin+span }
    var hover:((Int?,CGFloat)->Void)?
    private var visibleTicks:[Tick] = []
    private var visibleChanges:[Int] = []
    private var peaks:[NSRect] = []
    private var missing:[NSRect] = []
    private var usable:CGFloat = 1
    private func timeDelta(_ dx:CGFloat) -> Int { Int((dx/usable*CGFloat(span)).rounded()) }
    private func point(_ x:CGFloat) -> Int { origin + timeDelta(x-8) }
    override var acceptsFirstResponder:Bool { true }

    init(_ summary:Response,_ duration:Int,_ position:ReviewPosition?) {
        self.duration = duration
        sound = SoundProgress(summary,duration)
        if let position { sound.restore(position.played) }
        origin = position?.viewport.lowerBound ?? 0
        span = position?.viewport.count ?? duration
        start = position?.selection.lowerBound ?? 0
        end = position?.selection.upperBound ?? duration
        cursor = min(duration-1,max(0,summary.focusMs ?? position?.cursor ?? 0))
        ticks = summary.ticks ?? []
        notes = ticks.compactMap(\.note)
        var latest = 0
        latestEnds = notes.map { note in
            latest = max(latest,note.untilMs ?? note.ms)
            return latest
        }
        step = max(1,summary.intervalMs ?? 1000)
        levels = summary.levels ?? []
        changes = (summary.changes ?? []).compactMap { $0.count == 2 ? $0[0] : nil }.sorted()
        super.init(frame:.zero)
        setAccessibilityLabel(label("구간 선택. I로 시작, O로 끝 설정","Selection. I sets start, O sets end"))
    }

    required init?(coder:NSCoder) { nil }

    private func x(_ ms:Int) -> CGFloat { 8 + CGFloat(ms-origin)/CGFloat(span)*usable }

    override func setFrameSize(_ size:NSSize) {
        super.setFrameSize(size)
        usable = max(1,bounds.width-16)
        rebuild()
    }

    var currentNote:Tick.Note? {
        var i = notes.lowerBound(cursor+1) { $0.ms }
        while i > 0 {
            i -= 1
            let note = notes[i]
            if noteVisible(note.ms,note.untilMs ?? note.ms,at:cursor) { return note }
            if latestEnds[i] <= cursor { break }
        }
        return nil
    }

    private func visible<T>(_ items:[T], _ time:(T)->Int) -> ArraySlice<T> {
        items[items.lowerBound(origin,time)..<items.lowerBound(origin+span,time)]
    }

    private func rebuild() {
        clearHover()
        let firstNote = notes.lowerBound(origin) { $0.ms }
        continuedNoteEnd = firstNote == 0 ? 0 : latestEnds[firstNote-1]
        var points = [Int](repeating:-1,count:2*(Int((8+usable)/4)+1))
        visibleTicks.removeAll(keepingCapacity:true)
        for i in visible(ticks,{ $0.ms }).indices {
            if ticks[i].kind == .annotation {
                visibleTicks.append(ticks[i])
                continue
            }
            let col = Int(x(ticks[i].ms)/4)*2 + (ticks[i].kind == .host ? 1 : 0)
            let index = points[col]
            if index < 0 {
                points[col] = visibleTicks.count
                visibleTicks.append(ticks[i])
            } else if visibleTicks[index].kind == .drag {
                visibleTicks[index] = ticks[i]
            }
        }
        visibleChanges.removeAll(keepingCapacity:true)
        for ms in visible(changes,{ $0 }) {
            let col = Int(x(ms))
            if visibleChanges.last != col { visibleChanges.append(col) }
        }
        let firstGap = sound.gaps.lowerBound(origin+1) { $0.upperBound }
        let lastGap = sound.gaps.lowerBound(origin+span) { $0.lowerBound }
        missing.removeAll(keepingCapacity:true)
        for gap in sound.gaps[firstGap..<lastGap] {
            let part = gap.clamped(to:origin..<origin+span)
            let left = x(part.lowerBound)
            let bar = NSRect(x:left,y:21,width:max(2,x(part.upperBound)-left),height:30)
            if let last = missing.last, last.maxX >= bar.minX {
                missing[missing.count-1] = last.union(bar)
            } else {
                missing.append(bar)
            }
        }
        peaks.removeAll(keepingCapacity:true)
        let first = min(levels.count,origin/step)
        let limit = min(levels.count,(origin+span-1)/step+1)
        var column = -1, peak = Int.min
        for i in first..<limit {
            guard let level = levels[i] else { continue }
            let col = Int(x(max(origin,i*step)))
            if col == column {
                if level <= peak { continue }
                peaks.removeLast()
            }
            column = col
            peak = level
            let h = max(1,min(26,26*CGFloat(pow(10,Double(level)/40))))
            let right = x(min(origin+span,(i+1)*step))
            let w = max(1,right-CGFloat(col)-1)
            peaks.append(NSRect(x:CGFloat(col),y:37-h/2,width:w,height:h))
        }
        needsDisplay = true
    }

    func zoom(_ factor:CGFloat, at position:CGFloat) {
        let fraction = min(1,max(0,(position-8)/usable))
        let width = factor == 0 ? duration : min(duration,max(1000,Int(CGFloat(span)/max(0.25,factor))))
        origin = max(0,min(duration-width,origin+Int(CGFloat(span-width)*fraction)))
        span = width
        rebuild()
    }

    override func magnify(with event:NSEvent) {
        zoom(1+event.magnification,at:convert(event.locationInWindow,from:nil).x)
    }

    override func scrollWheel(with event:NSEvent) {
        let dx = event.scrollingDeltaX, dy = event.scrollingDeltaY
        if abs(dy)>abs(dx) {
            zoom(exp(max(-1,min(1,dy/100))),at:convert(event.locationInWindow,from:nil).x)
        } else {
            origin = max(0,min(duration-span,origin-Int(dx*CGFloat(span)/usable)))
            rebuild()
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect:.zero,options:[.activeInKeyWindow,.inVisibleRect,.mouseMoved,.mouseEnteredAndExited],owner:self,userInfo:nil))
    }

    private func hit(_ p:NSPoint) -> Tick? {
        guard abs(p.y-15)<7 else { return nil }
        let matches = visibleTicks.lazy.filter { abs(self.x($0.ms)-p.x)<=6 }
        func distance(_ tick:Tick) -> CGFloat {
            abs(x(tick.ms)-p.x) + (tick.kind == .annotation ? 0 : tick.kind == .host ? 7 : 14)
        }
        return matches.min { distance($0)<distance($1) }
    }

    var baseHint:String?
    override func mouseMoved(with event:NSEvent) {
        let p = convert(event.locationInWindow,from:nil)
        let tick = hit(p)
        let ms = tick?.ms ?? max(0,min(duration-1,point(p.x)))
        if p.y >= 21, let gap = sound.gap(at:ms) {
            toolTip = label("녹음 누락 ","Recording gap ")+clockLabel(gap.lowerBound)+" – "+clockLabel(gap.upperBound)
        } else {
            toolTip = (tick?.name ?? tick?.note?.text).map { clockLabel(ms)+" · "+$0 } ?? baseHint
        }
        hover?(ms,p.x)
    }
    private func clearHover() {
        toolTip = baseHint
        hover?(nil,0)
    }
    override func mouseExited(with event:NSEvent) { clearHover() }

    private func drawPlayed() {
        guard sound.played.intersects(integersIn:origin..<origin+span) else { return }
        NSColor.controlAccentColor.setFill()
        let columns = Int(usable)
        var left = 0, state = SoundProgress.TimelineState.unplayed
        for column in 0...columns {
            let next:SoundProgress.TimelineState
            if column == columns { next = .unplayed }
            else {
                let cell = playedCell(column,span,columns)
                next = sound.timelineState(in:(origin+cell.lowerBound)..<(origin+cell.upperBound))
            }
            if next == state { continue }
            if state != .unplayed {
                NSRect(x:CGFloat(left)+8,y:21,width:CGFloat(column-left),height:state == .played ? 3 : 1).fill()
            }
            left = column
            state = next
        }
    }

    override func draw(_ rect:NSRect) {
        NSColor.controlAccentColor.withAlphaComponent(0.1).setFill()
        NSRect(x:x(start),y:0,width:x(end)-x(start),height:bounds.height).fill()
        NSColor.secondaryLabelColor.setFill()
        for bar in peaks { bar.fill() }
        drawPlayed()
        NSColor.windowBackgroundColor.setFill()
        for gap in missing { gap.fill() }
        NSColor.tertiaryLabelColor.setFill()
        for col in visibleChanges { NSRect(x:CGFloat(col),y:1,width:1,height:5).fill() }
        if span < duration {
            NSColor.labelColor.setFill()
            NSRect(x:8+usable*CGFloat(origin)/CGFloat(duration),y:0,width:max(2,usable*CGFloat(span)/CGFloat(duration)),height:2).fill()
        }
        NSColor.controlAccentColor.setFill()
        for tick in visibleTicks where tick.kind != .annotation {
            let point = x(tick.ms)
            if tick.kind == .drag { NSRect(x:point,y:13,width:2,height:4).fill() }
            else if tick.kind == .host { NSRect(x:point-1,y:10,width:2,height:10).fill() }
            else { NSBezierPath(ovalIn:NSRect(x:point-2.5,y:12,width:5,height:5)).fill() }
        }
        for ms in [start,end] { NSBezierPath(roundedRect:NSRect(x:x(ms)-4,y:0,width:8,height:bounds.height),xRadius:3,yRadius:3).fill() }
        NSColor.systemRed.setFill()
        for gap in missing { NSRect(x:gap.minX,y:21,width:gap.width,height:3).fill() }
        NSColor.systemOrange.setFill()
        func noteBar(_ start:Int,_ end:Int) {
            guard end > start else { return }
            NSRect(x:x(start),y:14,width:x(min(end,origin+span))-x(start),height:2).fill()
        }
        noteBar(origin,continuedNoteEnd)
        for tick in visibleTicks where tick.kind == .annotation {
            if let until = tick.note?.untilMs { noteBar(tick.ms,until) }
            NSRect(x:x(tick.ms)-4,y:11,width:8,height:8).fill()
        }
        NSColor.labelColor.setFill()
        NSRect(x:x(cursor)-0.8,y:0,width:1.6,height:bounds.height).fill()
    }

    override func mouseDown(with event:NSEvent) {
        clearHover()
        window?.makeFirstResponder(self)
        let p = convert(event.locationInWindow,from:nil)
        let a = abs(x(start)-p.x), b = abs(x(end)-p.x)
        handle = nil
        if let tick = hit(p), min(a,b) > 8 || tick.kind == .annotation {
            select(tick.ms)
        } else if min(a,b) <= 8 {
            let (edge,mark) = a < b ? (-1,start) : (1,end)
            handle = (edge,mark,p.x)
            select(mark,edge)
        } else { select(point(p.x)) }
    }

    override func mouseDragged(with event:NSEvent) {
        let p = convert(event.locationInWindow,from:nil)
        if let handle {
            select(handle.mark,handle.edge,by:timeDelta(p.x-handle.x))
        } else { select(point(p.x)) }
    }

    override func mouseUp(with event:NSEvent) { handle = nil }

    func select(_ ms:Int,_ edge:Int = 0,by delta:Int = 0) {
        if edge < 0 { start = shiftedPoint(ms,delta,within:0...end-1); cursor = start }
        else if edge > 0 { end = shiftedPoint(ms,delta,within:start+1...duration); cursor = end-1 }
        else { cursor = shiftedPoint(ms,delta,within:0...duration-1) }
        needsDisplay = true
        changed?()
    }

    override func keyDown(with event:NSEvent) {
        switch event.keyCode {
        case 123,124:
            let edge = event.modifierFlags.contains(.option) ? -1 : event.modifierFlags.contains(.shift) ? 1 : 0
            select(edge < 0 ? start : edge > 0 ? end : cursor,edge,by:event.keyCode == 123 ? -100 : 100)
        case 53: window?.performClose(nil)
        case 34: select(cursor,-1)
        case 31: select(cursor+1,1)
        default: super.keyDown(with:event)
        }
    }
}
