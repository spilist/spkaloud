import AppKit
import Foundation

struct Palette {
    static let paper = NSColor(srgbRed: 0.957, green: 0.953, blue: 0.937, alpha: 1)
    static let desktop = NSColor(srgbRed: 0.902, green: 0.916, blue: 0.941, alpha: 1)
    static let white = NSColor.white
    static let cardBorder = NSColor(srgbRed: 0.808, green: 0.831, blue: 0.875, alpha: 1)
    static let ink = NSColor(srgbRed: 0.086, green: 0.098, blue: 0.125, alpha: 1)
    static let secondary = NSColor(srgbRed: 0.310, green: 0.341, blue: 0.396, alpha: 1)
    static let red = NSColor(srgbRed: 0.788, green: 0.212, blue: 0.173, alpha: 1)
    static let blue = NSColor(srgbRed: 0.086, green: 0.408, blue: 0.890, alpha: 1)
    static let amber = NSColor(srgbRed: 0.851, green: 0.467, blue: 0.024, alpha: 1)
}

enum LocaleCode: String {
    case en
    case ko
}

struct LoadedAssets {
    struct Times: Decodable {
        let beforeMs, afterMs, laterOffsetMs: Int
    }

    let times: Times
    let preview: CGImage
    let editor: CGImage
    let action: CGImage
    let next: CGImage
    let playhead: CGImage
    let beforeResult: CGImage
    let afterAction: CGImage
    let afterResult: CGImage
    let controls: CGImage
    let controlsSilent: CGImage
    let controlsChoose: CGImage
    let controlsSave: CGImage
    let controlsAction: CGImage
    let controlsNext: CGImage

    init(demo: URL, frames: URL, locale: LocaleCode) throws {
        func control(_ name: String) throws -> CGImage {
            try loadImage(frames.appendingPathComponent("\(name)-\(locale.rawValue).png").path)
        }
        preview = try loadImage(demo.appendingPathComponent("before-1800.png").path)
        editor = try loadImage(demo.appendingPathComponent("after-2200.png").path)
        let report = try Data(contentsOf: demo.appendingPathComponent("compare/comparison.json"))
        times = try JSONDecoder().decode(Times.self, from: report)
        action = try loadImage(demo.appendingPathComponent("compare/before/\(times.beforeMs).png").path)
        next = try loadImage(frames.appendingPathComponent("next.png").path)
        beforeResult = try loadImage(demo.appendingPathComponent("compare/before/\(times.beforeMs + times.laterOffsetMs).png").path)
        afterAction = try loadImage(demo.appendingPathComponent("compare/after/\(times.afterMs).png").path)
        afterResult = try loadImage(demo.appendingPathComponent("compare/after/\(times.afterMs + times.laterOffsetMs).png").path)
        controls = try control("controls")
        controlsSilent = try control("silent")
        controlsChoose = try control("choose")
        controlsSave = try control("save")
        playhead = try loadImage(demo.appendingPathComponent("compare/before/2000.png").path)
        controlsAction = try control("action")
        controlsNext = try control("next")
    }
}

func loadImage(_ path: String) throws -> CGImage {
    let url = URL(fileURLWithPath: path)
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, nil)
    else {
        throw NSError(domain: "RenderVideos", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing image: \(path)"])
    }
    return image
}

func clamp01(_ v: Double) -> Double {
    min(1, max(0, v))
}

func easeInOut(_ t: Double) -> Double {
    let x = clamp01(t)
    return x * x * (3 - 2 * x)
}

struct Canvas {
    let ctx: CGContext
    let width: Int
    let height: Int

    func fillRect(_ rect: CGRect, color: NSColor, radius: CGFloat = 0) {
        ctx.saveGState()
        ctx.setFillColor(color.cgColor)
        if radius > 0 {
            ctx.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
            ctx.fillPath()
        } else {
            ctx.fill(rect)
        }
        ctx.restoreGState()
    }

    func strokeRect(_ rect: CGRect, color: NSColor, lineWidth: CGFloat, radius: CGFloat = 0) {
        ctx.saveGState()
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(lineWidth)
        if radius > 0 {
            ctx.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
            ctx.strokePath()
        } else {
            ctx.stroke(rect)
        }
        ctx.restoreGState()
    }

    func card(_ rect: CGRect, fill: NSColor = Palette.white, radius: CGFloat = 14, shadow: Bool = true) {
        ctx.saveGState()
        let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        if shadow {
            ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 18, color: NSColor.black.withAlphaComponent(0.10).cgColor)
        }
        ctx.setFillColor(fill.cgColor)
        ctx.addPath(path)
        ctx.fillPath()
        ctx.restoreGState()
        strokeRect(rect, color: Palette.cardBorder, lineWidth: 1, radius: radius)
    }

    func drawImage(_ image: CGImage, in rect: CGRect, radius: CGFloat = 0, border: NSColor? = Palette.cardBorder) {
        ctx.saveGState()
        if radius > 0 {
            ctx.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
            ctx.clip()
        }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: rect)
        ctx.restoreGState()
        if let border {
            strokeRect(rect, color: border, lineWidth: 1, radius: radius)
        }
    }

    func drawText(
        _ text: String,
        in rect: CGRect,
        font: NSFont,
        color: NSColor,
        align: NSTextAlignment = .left,
        lineSpacing: CGFloat = 4
    ) {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.lineSpacing = lineSpacing
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style,
        ]
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSAttributedString(string: text, attributes: attrs).draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading])
        NSGraphicsContext.restoreGraphicsState()
    }

    func title(_ title: String, key: String = "") {
        fillRect(CGRect(x: 0, y: 0, width: width, height: height), color: Palette.paper)
        drawText(title, in: CGRect(x: 40, y: 552, width: key.isEmpty ? 1040 : 852, height: 46),
                 font: .systemFont(ofSize: 29, weight: .semibold), color: Palette.ink)
        if !key.isEmpty {
            let badge = CGRect(x: 912, y: 558, width: 168, height: 46)
            card(badge, radius: 10, shadow: false)
            drawText(key, in: badge.insetBy(dx: 3, dy: 8), font: .systemFont(ofSize: 22, weight: .medium),
                     color: Palette.ink, align: .center)
        }
    }

    func controls(_ image: CGImage) {
        let panel = CGRect(x: 48, y: 28, width: 1024, height: 225.28)
        card(panel.insetBy(dx: -6, dy: -4), radius: 12)
        drawImage(image, in: panel, radius: 8, border: nil)
    }
}

func renderGuide(_ canvas: Canvas, t: Double, locale: LocaleCode, assets: LoadedAssets) {
    let ko = locale == .ko
    let recording = (3.0..<9.0).contains(t)
    let title: String
    let key: String
    let heading: String
    let tip: String
    let rows: [String]
    let selection: Int
    switch t {
    case ..<3:
        title = ko ? "메뉴 막대의 말풍선을 클릭합니다." : "Click the speech bubble in the menu bar."
        key = ""
        heading = ko ? "윈도우…" : "Window…"
        tip = ko ? "보여 줄 창 하나를 고르세요.\n말로 설명하려면 마이크를 켜세요." : "Choose one window to show.\nTurn on Microphone to narrate."
        rows = ko ? ["앱…", "윈도우…", "전체 화면…", "선택 영역…", "✓ 마이크"] :
                    ["Application…", "Window…", "Entire Screen…", "Selected Portion…", "✓ Microphone"]
        selection = 1
    case ..<6:
        title = ko ? "타이머가 시작되면 문제를 보여 주세요." : "When the timer starts, show what went wrong."
        key = ""
        heading = ko ? "기대했던 동작을 말하세요." : "Say what you expected."
        tip = ko ? "“미리보기를 닫아도 18장에\n머물러야 하는데 첫 장으로 돌아가요.”" :
                   "“I closed the preview on slide 18.\nWhy am I back on slide one?”"
        rows = []
        selection = 0
    case ..<9:
        title = ko ? "메뉴나 단축키로 녹화를 끝냅니다." : "Stop from the menu or use the shortcut."
        key = "⌃⌥S"
        heading = ko ? "녹화 중지" : "Stop Recording"
        tip = ko ? "녹화가 Mac에 저장됩니다." : "Your recording is saved on this Mac."
        rows = ko ? ["이 장면에 메모…", "녹화 중지"] : ["Add Note…", "Stop Recording"]
        selection = 1
    default:
        title = ko ? "방금 녹화한 영상을 엽니다." : "Open the recording you just made."
        key = ""
        heading = ko ? "녹화 검토…" : "Review Recording…"
        tip = ko ? "보내기 전에 재생해 보고\n필요한 부분만 저장하세요." :
                   "Play it back, then save just the\npart you want to share."
        rows = ko ? ["원본 검토 요청 복사", "녹화 검토…", "최근 녹화", "영상 또는 폴더 열기…"] :
                    ["Copy Original Review Request", "Review Recording…", "Recent Recordings", "Open Movie or Folder…"]
        selection = 1
    }
    canvas.title(title, key: key)
    let desktop = CGRect(x: 538, y: 56, width: 540, height: 456)
    canvas.fillRect(desktop, color: Palette.desktop, radius: 20)
    canvas.fillRect(CGRect(x: 552, y: 445, width: 512, height: 54), color: .white, radius: 12)
    let origin = recording ? 736.0 : 792.0
    let context = canvas.ctx
    context.saveGState()
    context.translateBy(x: origin, y: 457)
    context.scaleBy(x: 1.65, y: 1.65)
    Mark.draw(context, filled: recording, level: 0.6 + 0.4 * sin(t * 5), color: (recording ? Palette.red : Palette.ink).cgColor)
    context.restoreGState()
    if recording {
        let time = String(format: "00:%02d", Int(t) - 3)
        canvas.drawText(time, in: CGRect(x: 782, y: 453, width: 248, height: 36),
                        font: .monospacedDigitSystemFont(ofSize: 25, weight: .semibold), color: Palette.red)
    }
    if rows.isEmpty {
        let frame = CGRect(x: 568, y: 120, width: 480, height: 270)
        canvas.card(frame)
        canvas.drawImage(t < 4.5 ? assets.action : assets.editor, in: frame, radius: 12)
    } else {
        let height = CGFloat(rows.count * 58 + 22)
        let menu = CGRect(x: 596, y: 435 - height, width: 424, height: height)
        canvas.card(menu, radius: 18)
        for (index, item) in rows.enumerated() {
            let active = index == selection
            let row = CGRect(x: 606, y: 370 - index * 58, width: 404, height: 52)
            if active { canvas.fillRect(row, color: Palette.blue, radius: 10) }
            canvas.drawText(item, in: row.insetBy(dx: 15, dy: 10),
                            font: .systemFont(ofSize: 23, weight: .medium), color: active ? .white : Palette.ink)
        }
        let cursor = easeInOut((t.truncatingRemainder(dividingBy: 3) - 0.2) / 1.1)
        drawCursor(canvas, at: CGPoint(x: origin + 25 + 98 * cursor, y: 467 - 132 * cursor))
    }
    canvas.drawText(heading, in: CGRect(x: 48, y: 298, width: 480, height: 70),
                    font: .systemFont(ofSize: 36, weight: .bold), color: Palette.ink)
    canvas.drawText(tip, in: CGRect(x: 48, y: 188, width: 470, height: 106),
                    font: .systemFont(ofSize: 23, weight: .regular), color: Palette.secondary, lineSpacing: 9)
}

func renderAnnotate(_ canvas: Canvas, t: Double, locale: LocaleCode, assets: LoadedAssets) {
    let ko = locale == .ko
    switch t {
    case ..<2:
        canvas.title(ko ? "메모를 열어도 켜 둔 마이크는 계속 녹음합니다." : "Open a note. If the mic is on, it keeps recording.", key: "⌃⌥A")
    case ..<4:
        canvas.title(ko ? "최대 5초 전까지 돌아갈 수 있습니다." : "Go back up to five seconds.", key: "←   →")
    case ..<6.5:
        canvas.title(ko ? "표시할 곳에 네모를 그립니다." : "Draw a box around the detail.")
    default:
        canvas.title(ko ? "메모를 저장합니다." : "Save the note.", key: "Return ↵")
    }
    let earlier = t >= 2.6
    let frame = CGRect(x: 120, y: 34, width: 880, height: 495)
    canvas.card(frame)
    canvas.drawImage(earlier ? assets.preview : assets.editor, in: frame, radius: 14)
    if t >= 2 && t < 4 {
        let position = earlier ? "00:01.800" : "00:02.200"
        canvas.fillRect(CGRect(x: 469, y: 446, width: 182, height: 52), color: Palette.ink, radius: 10)
        canvas.drawText(position, in: CGRect(x: 472, y: 455, width: 176, height: 33),
                        font: .monospacedDigitSystemFont(ofSize: 23, weight: .semibold), color: .white, align: .center)
    }
    if t >= 4 {
        let progress = CGFloat(easeInOut((t - 4) / 1.2))
        let box = CGRect(x: 229, y: 210 - 82 * progress, width: 228 * progress, height: 82 * progress)
        canvas.fillRect(box, color: Palette.amber.withAlphaComponent(0.08), radius: 6)
        canvas.strokeRect(box, color: Palette.amber, lineWidth: 4, radius: 6)
        if t < 5.4 {
            drawCursor(canvas, at: CGPoint(x: box.maxX, y: box.minY))
        } else {
            let note = ko ? "닫아도 18장에 머물러야 해요." : "I expected to stay on slide 18."
            let input = CGRect(x: 224, y: 58, width: 480, height: 55)
            canvas.card(input, radius: 9)
            canvas.drawText(note, in: input.insetBy(dx: 16, dy: 12),
                            font: .systemFont(ofSize: 22, weight: .medium), color: Palette.ink)
        }
    }
}

func renderReview(_ canvas: Canvas, t: Double, locale: LocaleCode, assets: LoadedAssets) {
    let ko = locale == .ko
    let next = t >= 3.8
    if t < 3 {
        canvas.title(ko ? "타임라인에서 미리보기를 닫은 지점을 선택합니다." : "Select the moment the preview closes.")
    } else if t < 5.4 {
        canvas.title(ko ? "오른쪽 화살표를 눌러 0.1초 앞으로 이동합니다." : "Step forward by a tenth of a second.", key: "→")
    } else {
        canvas.title(ko ? "18장에서 첫 장으로 돌아간 게 보입니다." : "The editor has jumped from slide 18 to slide 1.")
    }

    let frame = CGRect(x: 52, y: 276, width: 448, height: 252)
    canvas.card(frame)
    canvas.drawImage(next ? assets.next : assets.action, in: frame, radius: 10)
    let note = next ? (ko ? "첫 장으로 이동" : "Back on slide 1") : (ko ? "18장에서 닫기" : "Closing on slide 18")
    canvas.drawText(note, in: CGRect(x: 550, y: 398, width: 506, height: 58),
                    font: .systemFont(ofSize: 37, weight: .semibold), color: Palette.ink)
    canvas.drawText(next ? "00:02.058" : "00:01.958", in: CGRect(x: 552, y: 342, width: 480, height: 48),
                    font: .monospacedDigitSystemFont(ofSize: 30, weight: .medium), color: Palette.secondary)
    canvas.controls(next ? assets.controlsNext : assets.controlsAction)
    if t < 3 {
        drawCursor(canvas, at: CGPoint(x: 454, y: 192))
    }
}

func renderShare(_ canvas: Canvas, t: Double, locale: LocaleCode, assets: LoadedAssets) {
    let ko = locale == .ko
    let title: String
    let controls: CGImage
    let heading: String
    let note: String
    switch t {
    case ..<2.5:
        title = ko ? "양쪽 손잡이로 보낼 구간을 고릅니다." : "Drag the handles to select what to send."
        controls = assets.controls
        heading = ko ? "길이 2.7초" : "2.7 seconds"
        note = "00:00.900 – 00:03.600"
    case ..<5:
        title = ko ? "목소리를 빼려면 무음 영상을 고르세요." : "Choose Silent Video to leave out your voice."
        controls = t < 3.1 ? assets.controlsChoose : assets.controlsSilent
        heading = ko ? "무음 영상" : "Silent Video"
        note = ko ? "화면만 담긴 MP4" : "MP4 with no audio"
    default:
        title = ko ? "저장한 파일을 확인한 뒤 보내세요." : "Check the saved file before sending it."
        controls = assets.controlsSave
        heading = ko ? "저장…" : "Save…"
        note = ko ? "원본은 그대로 남습니다." : "The original stays on your Mac."
    }
    canvas.title(title)
    let frame = CGRect(x: 52, y: 276, width: 448, height: 252)
    canvas.card(frame)
    canvas.drawImage(assets.playhead, in: frame, radius: 10)
    canvas.drawText(heading, in: CGRect(x: 550, y: 398, width: 506, height: 58),
                    font: .systemFont(ofSize: 37, weight: .semibold), color: Palette.ink)
    canvas.drawText(note, in: CGRect(x: 550, y: 342, width: 520, height: 48),
                    font: .monospacedDigitSystemFont(ofSize: 26, weight: .regular), color: Palette.secondary)
    canvas.controls(controls)
    if t < 2.5 {
        let handle = t < 1.25 ? 248 : 774
        drawCursor(canvas, at: CGPoint(x: handle, y: 204))
    }
}

func renderVerify(_ canvas: Canvas, t: Double, locale: LocaleCode, assets: LoadedAssets) {
    let ko = locale == .ko
    let result = t >= 3.5
    let action = ko ? "두 녹화 모두 18장에서 미리보기를 닫습니다." : "Both previews close on slide 18."
    let outcome = ko ? "수정 후에는 닫아도 18장에 머뭅니다." : "After the fix, the editor stays on slide 18."
    canvas.title(result ? outcome : action)

    let labels = ko ? ["동작 순간", "직후 화면"] : ["At the action", "Just after"]
    for (i, title) in labels.enumerated() {
        let active = i == (result ? 1 : 0)
        let rect = CGRect(x: 364 + i * 198, y: 456, width: 192, height: 60)
        canvas.fillRect(rect, color: active ? Palette.ink : .white, radius: 10)
        canvas.drawText(title, in: rect.insetBy(dx: 4, dy: 15), font: .systemFont(ofSize: 22, weight: .semibold),
                        color: active ? .white : Palette.ink, align: .center)
    }
    for i in 0...1 {
        let before = i == 0
        let frame = CGRect(x: 36 + i * 536, y: 69, width: 512, height: 288)
        let image = before ? (result ? assets.beforeResult : assets.action) : (result ? assets.afterResult : assets.afterAction)
        let title = before ? (ko ? "수정 전" : "Before") : (ko ? "수정 후" : "After")
        let ms = (before ? assets.times.beforeMs : assets.times.afterMs) + (result ? assets.times.laterOffsetMs : 0)
        let time = String(format: "%02d:%02d.%03d", ms / 60000, ms / 1000 % 60, ms % 1000)
        canvas.drawText(title, in: CGRect(x: frame.minX, y: 370, width: 180, height: 40),
                        font: .systemFont(ofSize: 27, weight: .bold), color: Palette.ink)
        canvas.drawText((ko ? "녹화 시점 " : "Position ") + time, in: CGRect(x: frame.maxX - 296, y: 373, width: 296, height: 35),
                        font: .monospacedDigitSystemFont(ofSize: 21, weight: .regular), color: Palette.secondary, align: .right)
        canvas.card(frame, radius: 10)
        canvas.drawImage(image, in: frame, radius: 10)
    }
    if t > 2.3 && t < 4.1 {
        drawCursor(canvas, at: CGPoint(x: 474 + 186 * easeInOut(t - 2.3), y: 470))
    }
}

func drawCursor(_ canvas: Canvas, at point: CGPoint) {
    let c = canvas.ctx
    c.saveGState()
    c.translateBy(x: point.x, y: point.y)
    let path = CGMutablePath()
    path.move(to: CGPoint(x: 0, y: 0))
    path.addLine(to: CGPoint(x: 0, y: -22))
    path.addLine(to: CGPoint(x: 6, y: -16))
    path.addLine(to: CGPoint(x: 11, y: -25))
    path.addLine(to: CGPoint(x: 14, y: -23))
    path.addLine(to: CGPoint(x: 9, y: -14))
    path.addLine(to: CGPoint(x: 16, y: -14))
    path.closeSubpath()
    c.setFillColor(Palette.ink.cgColor)
    c.setStrokeColor(Palette.white.cgColor)
    c.setLineWidth(1.5)
    c.addPath(path)
    c.drawPath(using: .fillStroke)
    c.restoreGState()
}

func renderFixedSampleFrame(_ canvas: Canvas, t: Double) {
    let w: CGFloat = 640
    let h: CGFloat = 360
    canvas.fillRect(CGRect(x: 0, y: 0, width: w, height: h), color: NSColor(srgbRed: 0.933, green: 0.949, blue: 0.969, alpha: 1))
    canvas.fillRect(CGRect(x: 0, y: h - 46, width: w, height: 46), color: Palette.white)
    canvas.fillRect(CGRect(x: 0, y: h - 47, width: w, height: 1), color: Palette.cardBorder)
    canvas.drawText("spkaloud   /   SAMPLE", in: CGRect(x: 200, y: h - 32, width: 240, height: 20), font: .monospacedSystemFont(ofSize: 13, weight: .regular), color: Palette.secondary, align: .center)

    let inEditor = t >= 1.50
    if !inEditor {
        canvas.drawText("Preview", in: CGRect(x: 22, y: h - 34, width: 140, height: 22), font: .systemFont(ofSize: 17, weight: .bold), color: Palette.ink)
        let clicked = t >= 1.32
        let closeBtn = CGRect(x: w - 64, y: h - 38, width: 42, height: 30)
        canvas.fillRect(closeBtn, color: clicked ? Palette.red : Palette.desktop, radius: 8)
        canvas.drawText("×", in: CGRect(x: closeBtn.minX, y: closeBtn.minY + 1, width: closeBtn.width, height: 28), font: .systemFont(ofSize: 21, weight: .semibold), color: clicked ? Palette.white : Palette.ink, align: .center)

        let slide = CGRect(x: 64, y: 28, width: 472, height: 262)
        canvas.card(slide, fill: Palette.white, radius: 12, shadow: false)
        canvas.drawText("User feedback", in: CGRect(x: slide.minX + 34, y: slide.maxY - 90, width: 380, height: 42), font: .systemFont(ofSize: 32, weight: .bold), color: Palette.ink)
        canvas.fillRect(CGRect(x: slide.minX + 34, y: slide.maxY - 104, width: 52, height: 4), color: Palette.blue, radius: 2)
        canvas.drawText("18 / 24", in: CGRect(x: slide.minX + 34, y: slide.minY + 48, width: 240, height: 44), font: .monospacedDigitSystemFont(ofSize: 34, weight: .bold), color: Palette.blue)

        let p = easeInOut(t / 1.30)
        drawCursor(canvas, at: CGPoint(x: 340 + CGFloat(p * 255), y: 185 + CGFloat(p * 155)))
    } else {
        canvas.drawText("Editor", in: CGRect(x: 22, y: h - 34, width: 140, height: 22), font: .systemFont(ofSize: 17, weight: .bold), color: Palette.ink)
        let slides = [("17", false), ("18", true), ("19", false)]
        for (i, item) in slides.enumerated() {
            let thumb = CGRect(x: 16, y: h - 134 - CGFloat(i) * 86, width: 108, height: 74)
            canvas.card(thumb, fill: item.1 ? Palette.blue : Palette.white, radius: 9, shadow: false)
            canvas.drawText(item.0, in: CGRect(x: thumb.minX, y: thumb.minY + 22, width: thumb.width, height: 28), font: .systemFont(ofSize: 18, weight: .bold), color: item.1 ? Palette.white : Palette.secondary, align: .center)
        }
        let slide = CGRect(x: 142, y: 28, width: 472, height: 262)
        canvas.card(slide, fill: Palette.white, radius: 12, shadow: false)
        canvas.drawText("User feedback", in: CGRect(x: slide.minX + 34, y: slide.maxY - 90, width: 380, height: 42), font: .systemFont(ofSize: 32, weight: .bold), color: Palette.ink)
        canvas.fillRect(CGRect(x: slide.minX + 34, y: slide.maxY - 104, width: 52, height: 4), color: Palette.blue, radius: 2)
        canvas.drawText("18 / 24", in: CGRect(x: slide.minX + 34, y: slide.minY + 48, width: 240, height: 44), font: .monospacedDigitSystemFont(ofSize: 34, weight: .bold), color: Palette.blue)

        drawCursor(canvas, at: CGPoint(x: 560, y: 332))
    }
}

func generateFixedSample(outDir: URL) throws {
    try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    let mp4URL = outDir.appendingPathComponent("recording.mp4")
    let width = 640
    let height = 360
    let fps = 10
    let totalFrames = 40

    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = [
        "ffmpeg", "-y", "-v", "error",
        "-f", "rawvideo", "-pixel_format", "rgba",
        "-video_size", "\(width)x\(height)",
        "-framerate", "\(fps)",
        "-i", "pipe:0",
        "-an",
        "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p",
        "-movflags", "+faststart",
        mp4URL.path,
    ]
    let pipe = Pipe()
    process.standardInput = pipe
    try process.run()

    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let bytesPerRow = width * 4
    var buffer = Data(count: bytesPerRow * height)
    for frame in 0..<totalFrames {
        let t = Double(frame) / Double(fps)
        buffer.withUnsafeMutableBytes { raw in
            let ctx = CGContext(
                data: raw.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            renderFixedSampleFrame(Canvas(ctx: ctx, width: width, height: height), t: t)
        }
        pipe.fileHandleForWriting.write(buffer)
    }
    pipe.fileHandleForWriting.closeFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw NSError(domain: "RenderVideos", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: "ffmpeg failed for fixed sample"])
    }

    let events = """
    {"ms":20,"kind":"preview","data":{"slide":18}}
    {"ms":1420,"kind":"closePreview","data":{}}
    {"ms":1540,"kind":"editor","data":{"slide":18}}
    """ + "\n"
    try events.write(to: outDir.appendingPathComponent("events.jsonl"), atomically: true, encoding: .utf8)

    let bytes = try FileManager.default.attributesOfItem(atPath: mp4URL.path)[.size] as? Int ?? 0
    let manifest = """
    {"id":"2026-12-20-00-00-00-000","bytes":\(bytes),"durationMs":4000,"microphone":false,"scope":"window","input":"off","droppedVideo":0}
    """
    try manifest.write(to: outDir.appendingPathComponent("manifest.json"), atomically: true, encoding: .utf8)
}

func encodeVideo(
    name: String,
    duration: Double,
    fps: Int,
    outDir: URL,
    posterTime: Double,
    drawFrame: (Canvas, Double) -> Void
) throws {
    let width = 1120
    let height = 630
    let totalFrames = Int((duration * Double(fps)).rounded())
    let posterIndex = min(totalFrames - 1, Int((posterTime * Double(fps)).rounded()))
    let mp4URL = outDir.appendingPathComponent("\(name).mp4")
    let posterURL = outDir.appendingPathComponent("\(name).png")

    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = [
        "ffmpeg", "-y", "-v", "error",
        "-f", "rawvideo", "-pixel_format", "rgba",
        "-video_size", "\(width)x\(height)",
        "-framerate", "\(fps)",
        "-i", "pipe:0",
        "-an",
        "-c:v", "libx264", "-preset", "slow", "-crf", "21",
        "-pix_fmt", "yuv420p", "-movflags", "+faststart",
        mp4URL.path,
    ]
    let pipe = Pipe()
    process.standardInput = pipe
    try process.run()

    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let bytesPerRow = width * 4
    var buffer = Data(count: bytesPerRow * height)

    for frame in 0..<totalFrames {
        let seconds = Double(frame) / Double(fps)
        buffer.withUnsafeMutableBytes { raw in
            let ctx = CGContext(
                data: raw.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            drawFrame(Canvas(ctx: ctx, width: width, height: height), seconds)
            if frame == posterIndex, let cg = ctx.makeImage() {
                let rep = NSBitmapImageRep(cgImage: cg)
                if let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: posterURL)
                }
            }
        }
        pipe.fileHandleForWriting.write(buffer)
    }

    pipe.fileHandleForWriting.closeFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw NSError(domain: "RenderVideos", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: "ffmpeg failed for \(name)"])
    }
}

@main struct RenderVideos {
    static func main() throws {
        let args = CommandLine.arguments
        if args.count == 3 && args[1] == "--fixed-sample" {
            try generateFixedSample(outDir: URL(fileURLWithPath: args[2]))
            return
        }
        guard args.count == 4 else {
            fputs("Usage: RenderVideos OUT_DIR DEMO_DIR FRAME_DIR\n", stderr)
            exit(2)
        }
        let outDir = URL(fileURLWithPath: args[1])
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        for locale in [LocaleCode.en, LocaleCode.ko] {
            let assets = try LoadedAssets(demo: URL(fileURLWithPath: args[2]), frames: URL(fileURLWithPath: args[3]), locale: locale)
            let suffix = locale.rawValue
            try encodeVideo(name: "guide-\(suffix)", duration: 12, fps: 12, outDir: outDir, posterTime: 1.7) { canvas, t in
                renderGuide(canvas, t: t, locale: locale, assets: assets)
            }
            try encodeVideo(name: "annotate-\(suffix)", duration: 8.0, fps: 12, outDir: outDir, posterTime: 5.6) { canvas, t in
                renderAnnotate(canvas, t: t, locale: locale, assets: assets)
            }
            try encodeVideo(name: "review-\(suffix)", duration: 8.0, fps: 12, outDir: outDir, posterTime: 1.2) { canvas, t in
                renderReview(canvas, t: t, locale: locale, assets: assets)
            }
            try encodeVideo(name: "share-\(suffix)", duration: 7.5, fps: 12, outDir: outDir, posterTime: 3.8) { canvas, t in
                renderShare(canvas, t: t, locale: locale, assets: assets)
            }
            try encodeVideo(name: "verify-\(suffix)", duration: 8.0, fps: 12, outDir: outDir, posterTime: 5.3) { canvas, t in
                renderVerify(canvas, t: t, locale: locale, assets: assets)
            }
        }
    }
}
