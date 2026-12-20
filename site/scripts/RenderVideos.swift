import AppKit
import Foundation

struct Palette {
    static let paper = NSColor(srgbRed: 0.957, green: 0.953, blue: 0.937, alpha: 1)
    static let desktop = NSColor(srgbRed: 0.875, green: 0.894, blue: 0.925, alpha: 1)
    static let menuBar = NSColor(srgbRed: 0.808, green: 0.835, blue: 0.878, alpha: 1)
    static let white = NSColor.white
    static let cardBorder = NSColor(srgbRed: 0.820, green: 0.843, blue: 0.882, alpha: 1)
    static let ink = NSColor(srgbRed: 0.086, green: 0.098, blue: 0.125, alpha: 1)
    static let secondary = NSColor(srgbRed: 0.310, green: 0.341, blue: 0.396, alpha: 1)
    static let muted = NSColor(srgbRed: 0.502, green: 0.537, blue: 0.596, alpha: 1)
    static let red = NSColor(srgbRed: 0.788, green: 0.212, blue: 0.173, alpha: 1)
    static let blue = NSColor(srgbRed: 0.086, green: 0.408, blue: 0.890, alpha: 1)
    static let amber = NSColor(srgbRed: 0.851, green: 0.467, blue: 0.024, alpha: 1)
    static let green = NSColor(srgbRed: 0.118, green: 0.569, blue: 0.306, alpha: 1)
    static let track = NSColor(srgbRed: 0.816, green: 0.824, blue: 0.839, alpha: 1)
    static let terminalBg = NSColor(srgbRed: 0.106, green: 0.118, blue: 0.145, alpha: 1)
    static let terminalText = NSColor(srgbRed: 0.918, green: 0.933, blue: 0.961, alpha: 1)
    static let terminalMuted = NSColor(srgbRed: 0.553, green: 0.600, blue: 0.678, alpha: 1)
}

enum LocaleCode: String {
    case en
    case ko
}

struct LoadedAssets {
    let beforeFrame: CGImage
    let afterFrame: CGImage
    let overviewSheet: CGImage
    let controlsEn: CGImage
    let controlsKo: CGImage
    let realComparison: CGImage

    func controls(_ locale: LocaleCode) -> CGImage {
        locale == .ko ? controlsKo : controlsEn
    }
}

struct StepCaption {
    let title: String
    let body: String
    let badge: String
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
            ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 16, color: NSColor.black.withAlphaComponent(0.10).cgColor)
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

    func drawMark(at point: CGPoint, scale: CGFloat, filled: Bool, level: Double = 0.75, color: NSColor = Palette.red) {
        ctx.saveGState()
        ctx.translateBy(x: point.x, y: point.y)
        ctx.scaleBy(x: scale, y: scale)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        Mark.draw(ctx, filled: filled, level: level, color: color.cgColor)
        ctx.endTransparencyLayer()
        ctx.restoreGState()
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

    func drawShell(step: StepCaption, activeIndex: Int, stepCount: Int, barStatus: String, barRed: Bool, micLevel: Double, savedCheck: Bool = false) {
        fillRect(CGRect(x: 0, y: 0, width: 424, height: height), color: Palette.paper)
        fillRect(CGRect(x: 424, y: 0, width: width - 424, height: height), color: Palette.desktop)
        fillRect(CGRect(x: 424, y: height - 48, width: width - 424, height: 48), color: Palette.menuBar)

        drawMark(at: CGPoint(x: 40, y: CGFloat(height) - 66), scale: 1.45, filled: true, level: 0.72, color: Palette.red)
        drawText(
            "spkaloud",
            in: CGRect(x: 76, y: CGFloat(height) - 70, width: 220, height: 28),
            font: .systemFont(ofSize: 19, weight: .bold),
            color: Palette.ink
        )

        drawText(
            step.title,
            in: CGRect(x: 40, y: 244, width: 344, height: 112),
            font: .systemFont(ofSize: 33, weight: .bold),
            color: Palette.ink,
            lineSpacing: 3
        )
        drawText(
            step.body,
            in: CGRect(x: 40, y: 152, width: 344, height: 92),
            font: .systemFont(ofSize: 17.5, weight: .regular),
            color: Palette.secondary,
            lineSpacing: 5
        )
        drawText(
            step.badge,
            in: CGRect(x: 40, y: 84, width: 344, height: 40),
            font: .monospacedSystemFont(ofSize: 16.5, weight: .semibold),
            color: Palette.red
        )

        let totalW: CGFloat = 344
        let gap: CGFloat = 10
        let segW = (totalW - gap * CGFloat(stepCount - 1)) / CGFloat(stepCount)
        for i in 0..<stepCount {
            let x = 40 + CGFloat(i) * (segW + gap)
            fillRect(CGRect(x: x, y: 42, width: segW, height: 4), color: i <= activeIndex ? Palette.red : Palette.track, radius: 2)
        }

        let pillW: CGFloat = barStatus.isEmpty ? 46 : max(136, CGFloat(barStatus.count) * 9.5 + 58)
        let pillX = 424 + (CGFloat(width - 424) - pillW) / 2
        let pillY = CGFloat(height) - 38
        fillRect(
            CGRect(x: pillX, y: pillY, width: pillW, height: 28),
            color: NSColor(srgbRed: 0.725, green: 0.761, blue: 0.816, alpha: 0.9),
            radius: 7
        )
        if savedCheck {
            drawText(
                "✓  " + barStatus,
                in: CGRect(x: pillX + 10, y: pillY + 4, width: pillW - 20, height: 20),
                font: .monospacedDigitSystemFont(ofSize: 14, weight: .bold),
                color: Palette.green,
                align: .center
            )
        } else {
            drawMark(
                at: CGPoint(x: pillX + 12, y: pillY + 5),
                scale: 1.0,
                filled: barRed,
                level: micLevel,
                color: barRed ? Palette.red : Palette.ink
            )
            if !barStatus.isEmpty {
                drawText(
                    barStatus,
                    in: CGRect(x: pillX + 38, y: pillY + 5, width: pillW - 46, height: 20),
                    font: .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold),
                    color: barRed ? Palette.red : Palette.ink
                )
            }
        }
    }

    func drawWaveform(in rect: CGRect, phase: Double, color: NSColor) {
        let count = 24
        let step = rect.width / CGFloat(count)
        for i in 0..<count {
            let wave = 0.25 + 0.75 * abs(sin(Double(i) * 0.58 + phase * 5.2) * cos(Double(i) * 0.29 - phase * 2.1))
            let barH = max(4, rect.height * CGFloat(wave))
            let x = rect.minX + CGFloat(i) * step + step * 0.25
            let y = rect.midY - barH / 2
            fillRect(CGRect(x: x, y: y, width: max(2.5, step * 0.42), height: barH), color: color, radius: 1.5)
        }
    }
}

func renderAnnotate(_ canvas: Canvas, t: Double, locale: LocaleCode, assets: LoadedAssets) {
    let steps: [StepCaption] = locale == .ko
        ? [
            StepCaption(title: "장면 멈추기", body: "녹화 중 ⌃⌥A를 누르면\n현재 화면이 멈추고\n마이크는 계속 녹음됩니다.", badge: "메모 ⌃⌥A"),
            StepCaption(title: "최대 5초 되돌리기", body: "문제가 방금 지나갔다면\n← / → 키로 직전 장면을\n다시 고릅니다.", badge: "←  1.800 s"),
            StepCaption(title: "영역 표시와 메모", body: "문제 부분에 네모를 그리고\n짧은 메모를 남긴 뒤\nReturn을 누릅니다.", badge: "Return ↵"),
            StepCaption(title: "디스크에 저장 완료", body: "메모가 로그에 기록되면\n메뉴 막대에 체크 표시가 뜨고\n영상과 별도로 남습니다.", badge: "savedAnnotationMs: 1800"),
        ]
        : [
            StepCaption(title: "Freeze the frame", body: "Press ⌃⌥A while recording.\nThe picture holds still while\nyour microphone stays on.", badge: "Note ⌃⌥A"),
            StepCaption(title: "Step back 5 seconds", body: "If the moment just passed,\nuse ← / → before drawing\nto pick an earlier preview.", badge: "←  1.800 s"),
            StepCaption(title: "Mark and note", body: "Drag a rectangle over the bug,\nadd a short note if useful,\nand press Return.", badge: "Return ↵"),
            StepCaption(title: "Saved to disk", body: "A brief checkmark confirms\nthe note synced to the log,\nseparate from the movie.", badge: "savedAnnotationMs: 1800"),
        ]

    let idx = t < 2.0 ? 0 : (t < 4.2 ? 1 : (t < 6.4 ? 2 : 3))
    let timerText = idx == 0 ? "00:04 · ⌃⌥A" : (idx == 3 ? (locale == .ko ? "저장됨" : "Saved") : "00:05 · ⌃⌥A")
    canvas.drawShell(
        step: steps[idx],
        activeIndex: idx,
        stepCount: 4,
        barStatus: timerText,
        barRed: true,
        micLevel: 0.45 + 0.45 * abs(sin(t * 4.5)),
        savedCheck: idx == 3
    )

    let stageRect = CGRect(x: 462, y: 102, width: 620, height: 348)
    let showingEarlier = t >= 2.6
    canvas.card(stageRect, fill: Palette.white, radius: 12)
    canvas.drawImage(showingEarlier ? assets.beforeFrame : assets.afterFrame, in: stageRect.insetBy(dx: 4, dy: 4), radius: 9)

    if idx >= 1 && idx <= 2 {
        let stripRect = CGRect(x: 572, y: 46, width: 400, height: 40)
        canvas.card(stripRect, fill: Palette.white, radius: 10)
        let activeDot = showingEarlier ? 1 : 2
        for i in 0..<4 {
            let cx = stripRect.minX + 128 + CGFloat(i) * 44
            let isSelected = i == activeDot
            canvas.fillRect(
                CGRect(x: cx - (isSelected ? 7 : 4.5), y: stripRect.midY - (isSelected ? 7 : 4.5), width: isSelected ? 14 : 9, height: isSelected ? 14 : 9),
                color: isSelected ? Palette.amber : Palette.track,
                radius: isSelected ? 7 : 4.5
            )
        }
        canvas.drawText(
            showingEarlier ? "←  1.800 s" : "2.200 s  →",
            in: CGRect(x: stripRect.minX + 14, y: stripRect.minY + 10, width: 104, height: 22),
            font: .monospacedDigitSystemFont(ofSize: 13, weight: .semibold),
            color: Palette.ink
        )
        canvas.drawWaveform(in: CGRect(x: stripRect.maxX - 96, y: stripRect.minY + 10, width: 80, height: 20), phase: t, color: Palette.red)
    }

    if idx >= 2 {
        let progress = idx == 2 ? easeInOut((t - 4.2) / 1.0) : 1.0
        let boxW = CGFloat(146 * progress)
        let boxH = CGFloat(66 * progress)
        let box = CGRect(x: stageRect.maxX - 168, y: stageRect.maxY - 82, width: max(12, boxW), height: max(12, boxH))
        canvas.fillRect(box, color: Palette.amber.withAlphaComponent(0.14), radius: 8)
        canvas.strokeRect(box, color: Palette.amber, lineWidth: 3, radius: 8)

        if t >= 5.0 {
            let noteRect = CGRect(x: stageRect.minX + 24, y: stageRect.minY + 20, width: 452, height: 50)
            canvas.card(noteRect, fill: Palette.white, radius: 10)
            let noteText = locale == .ko ? "18장 미리보기를 닫았는데 1장으로 돌아감" : "Closed slide 18 preview, jumped back to slide 1"
            canvas.drawText(
                noteText,
                in: CGRect(x: noteRect.minX + 16, y: noteRect.minY + 14, width: noteRect.width - 90, height: 24),
                font: .systemFont(ofSize: 14.5, weight: .medium),
                color: Palette.ink
            )
            let retRect = CGRect(x: noteRect.maxX - 72, y: noteRect.minY + 11, width: 58, height: 28)
            canvas.fillRect(retRect, color: idx == 3 ? Palette.green : Palette.blue, radius: 6)
            canvas.drawText(
                idx == 3 ? "✓" : "↵",
                in: CGRect(x: retRect.minX, y: retRect.minY + 4, width: retRect.width, height: 20),
                font: .systemFont(ofSize: 14, weight: .bold),
                color: Palette.white,
                align: .center
            )
        }
    }
}

func renderReview(_ canvas: Canvas, t: Double, locale: LocaleCode, assets: LoadedAssets) {
    let steps: [StepCaption] = locale == .ko
        ? [
            StepCaption(title: "타임라인 훑어보기", body: "음량 파형, 주황색 메모 표시,\n파란 조작 점 위를 훑으며\n문제 시점을 바로 찾습니다.", badge: "spka open \"$ID\""),
            StepCaption(title: "한 번에 페이지 검토", body: "긴 녹화는 1분 단위 화면판과\n앞뒤 2초 문맥 음성으로\n빠짐없이 살핍니다.", badge: "spka review --all"),
            StepCaption(title: "한 시점 자세히 보기", body: "후보 시각 앞뒤 프레임과\n이벤트·영역 확대(--crop)를\n한 번에 추출합니다.", badge: "spka around 1958"),
            StepCaption(title: "추측 대신 원음 확인", body: "정적인 화면의 음성 구간과\n누락 구간을 구분해\n놓친 피드백을 줄입니다.", badge: "voice.wav / FLAC"),
        ]
        : [
            StepCaption(title: "Scan the timeline", body: "Hover across audio peaks,\norange note squares and blue\naction dots to find the moment.", badge: "spka open \"$ID\""),
            StepCaption(title: "Review in one pass", body: "Split long sessions into\none-minute contact sheets\nwith overlapping audio.", badge: "spka review --all"),
            StepCaption(title: "Inspect one moment", body: "Pull before/after frames,\nnearby notes and optional\n--crop zoom for any instant.", badge: "spka around 1958"),
            StepCaption(title: "Listen, never guess", body: "Flag speech over a still screen\nand distinguish capture gaps\nfrom quiet moments.", badge: "voice.wav / FLAC"),
        ]

    let idx = t < 2.2 ? 0 : (t < 4.5 ? 1 : (t < 6.4 ? 2 : 3))
    canvas.drawShell(step: steps[idx], activeIndex: idx, stepCount: 4, barStatus: "", barRed: false, micLevel: 0.5)

    if idx == 0 {
        let previewRect = CGRect(x: 472, y: 204, width: 600, height: 242)
        canvas.card(previewRect, fill: Palette.white, radius: 12)
        canvas.drawImage(t < 1.2 ? assets.beforeFrame : assets.afterFrame, in: previewRect.insetBy(dx: 4, dy: 4), radius: 9)

        let controlsRect = CGRect(x: 472, y: 44, width: 600, height: 140)
        canvas.card(controlsRect, fill: Palette.white, radius: 12)
        canvas.drawImage(assets.controls(locale), in: controlsRect.insetBy(dx: 6, dy: 8), radius: 8, border: nil)

        let playX = controlsRect.minX + 120 + CGFloat(easeInOut(t / 2.2)) * 340
        canvas.fillRect(CGRect(x: playX, y: controlsRect.maxY - 62, width: 2.5, height: 52), color: Palette.red)
        canvas.fillRect(CGRect(x: controlsRect.minX + 266, y: controlsRect.maxY - 62, width: 10, height: 10), color: Palette.amber, radius: 2)
    } else if idx == 1 {
        let sheetRect = CGRect(x: 462, y: 128, width: 620, height: 320)
        canvas.card(sheetRect, fill: Palette.white, radius: 12)
        canvas.drawImage(assets.overviewSheet, in: sheetRect.insetBy(dx: 10, dy: 12), radius: 8, border: nil)

        let cmdRect = CGRect(x: 462, y: 44, width: 620, height: 68)
        canvas.card(cmdRect, fill: Palette.terminalBg, radius: 10, shadow: false)
        canvas.drawText(
            "$ spka review \"$ID\" --all --out pages\n{\"pageMs\":[0,5000], \"sheet\":\"sheet.png\", \"audio\":\"voice.wav\"}",
            in: cmdRect.insetBy(dx: 16, dy: 12),
            font: .monospacedSystemFont(ofSize: 13, weight: .medium),
            color: Palette.terminalText,
            lineSpacing: 6
        )
    } else {
        let leftRect = CGRect(x: 462, y: 204, width: 298, height: 242)
        let rightRect = CGRect(x: 784, y: 204, width: 298, height: 242)
        canvas.card(leftRect, fill: Palette.white, radius: 12)
        canvas.card(rightRect, fill: Palette.white, radius: 12)
        canvas.drawImage(assets.beforeFrame, in: CGRect(x: leftRect.minX + 6, y: leftRect.minY + 42, width: leftRect.width - 12, height: 184), radius: 7)
        canvas.drawImage(assets.afterFrame, in: CGRect(x: rightRect.minX + 6, y: rightRect.minY + 42, width: rightRect.width - 12, height: 184), radius: 7)
        canvas.drawText("1.958 s · closePreview", in: CGRect(x: leftRect.minX + 12, y: leftRect.minY + 12, width: 274, height: 22), font: .monospacedDigitSystemFont(ofSize: 13, weight: .semibold), color: Palette.ink)
        canvas.drawText("2.200 s · editor slide 1", in: CGRect(x: rightRect.minX + 12, y: rightRect.minY + 12, width: 274, height: 22), font: .monospacedDigitSystemFont(ofSize: 13, weight: .semibold), color: Palette.red)

        if idx == 2 {
            let cropBox = CGRect(x: rightRect.minX + 16, y: rightRect.minY + 62, width: 150, height: 134)
            canvas.strokeRect(cropBox, color: Palette.blue, lineWidth: 2.5, radius: 6)
        }

        let audioCard = CGRect(x: 462, y: 44, width: 620, height: 140)
        canvas.card(audioCard, fill: Palette.white, radius: 12)
        let heading = locale == .ko ? "음성 발췌 · 458–3458 ms · audio: true · log: present" : "Audio excerpt · 458–3458 ms · audio: true · log: present"
        canvas.drawText(heading, in: CGRect(x: audioCard.minX + 18, y: audioCard.maxY - 34, width: 584, height: 22), font: .monospacedDigitSystemFont(ofSize: 13, weight: .semibold), color: Palette.secondary)
        canvas.drawWaveform(in: CGRect(x: audioCard.minX + 20, y: audioCard.minY + 52, width: 580, height: 42), phase: t, color: idx == 3 ? Palette.red : Palette.blue)
        let quote = locale == .ko ? "“18장에서 미리보기를 닫았는데, 왜 첫 장으로 돌아가죠?”" : "“I closed the preview on slide eighteen. Why am I back on slide one?”"
        canvas.drawText(quote, in: CGRect(x: audioCard.minX + 18, y: audioCard.minY + 14, width: 584, height: 26), font: .systemFont(ofSize: 14.5, weight: .medium), color: Palette.ink)
    }
}

func renderShare(_ canvas: Canvas, t: Double, locale: LocaleCode, assets: LoadedAssets) {
    let steps: [StepCaption] = locale == .ko
        ? [
            StepCaption(title: "원본은 Mac에 보관", body: "필요한 구간만 파란 손잡이로\n골라냅니다. 원본 파일은\n건드리지 않습니다.", badge: "0:00.900 – 0:03.600"),
            StepCaption(title: "전달할 범위 선택", body: "영상+소리, 무음 영상, 음성만,\n영상+조작 기록 중 받는 대상에\n맞는 트랙만 고릅니다.", badge: "spka clip / silent"),
            StepCaption(title: "에이전트에 바로 전달", body: "저장 후 로컬 경로와 요청문이\n클립보드에 복사됩니다.\n클라우드 업로드는 없습니다.", badge: "로컬 경로만 복사"),
        ]
        : [
            StepCaption(title: "Keep the original local", body: "Drag the blue handles to trim\nonly the relevant interval.\nThe original stays untouched.", badge: "0:00.900 – 0:03.600"),
            StepCaption(title: "Choose what leaves", body: "Pick Video + Sound, Silent,\nAudio Only, or Movie + Events\nwith timestamps rebased to 0.", badge: "spka clip / silent"),
            StepCaption(title: "Paste to your agent", body: "Copies a concise review prompt\nand local file path — never\nuploads or phones home.", badge: "Local path only"),
        ]

    let idx = t < 2.5 ? 0 : (t < 5.0 ? 1 : 2)
    canvas.drawShell(step: steps[idx], activeIndex: idx, stepCount: 3, barStatus: "", barRed: false, micLevel: 0.4)

    let controlsRect = CGRect(x: 462, y: 288, width: 620, height: 158)
    canvas.card(controlsRect, fill: Palette.white, radius: 12)
    canvas.drawImage(assets.controls(locale), in: controlsRect.insetBy(dx: 8, dy: 10), radius: 8, border: nil)

    if idx == 0 {
        let shrink = easeInOut(t / 2.2)
        let leftX = controlsRect.minX + 28 + CGFloat(shrink * 94)
        let rightX = controlsRect.maxX - 28 - CGFloat(shrink * 150)
        canvas.fillRect(CGRect(x: leftX, y: controlsRect.maxY - 70, width: rightX - leftX, height: 56), color: Palette.blue.withAlphaComponent(0.12), radius: 4)
        canvas.fillRect(CGRect(x: leftX, y: controlsRect.maxY - 72, width: 5, height: 60), color: Palette.blue, radius: 2.5)
        canvas.fillRect(CGRect(x: rightX - 5, y: controlsRect.maxY - 72, width: 5, height: 60), color: Palette.blue, radius: 2.5)
    }

    if idx == 1 {
        let menuRect = CGRect(x: 462, y: 54, width: 290, height: 212)
        canvas.card(menuRect, fill: Palette.white, radius: 12)
        let options = locale == .ko
            ? ["영상과 소리", "무음 영상", "소리만 (WAV)", "영상과 조작 기록"]
            : ["Video + Sound", "Silent Video", "Audio Only (WAV)", "Movie + Events"]
        let selectedOption = min(3, Int(((t - 2.5) / 2.5) * 4))
        for (i, label) in options.enumerated() {
            let row = CGRect(x: menuRect.minX + 10, y: menuRect.maxY - 52 - CGFloat(i) * 46, width: menuRect.width - 20, height: 38)
            if i == selectedOption {
                canvas.fillRect(row, color: Palette.blue, radius: 8)
            }
            canvas.drawText(
                label,
                in: CGRect(x: row.minX + 14, y: row.minY + 8, width: row.width - 28, height: 22),
                font: .systemFont(ofSize: 15, weight: i == selectedOption ? .semibold : .regular),
                color: i == selectedOption ? Palette.white : Palette.ink
            )
        }

        let infoRect = CGRect(x: 772, y: 54, width: 310, height: 212)
        canvas.card(infoRect, fill: Palette.terminalBg, radius: 12, shadow: false)
        let infoText = locale == .ko
            ? "$ spka clip \"$ID\" 1550 2000 cut\n\n• 발췌 시작 시각 0ms로 재정렬\n• 전송 session ID 제거\n• 영상만 열면 주변 로그 제외"
            : "$ spka clip \"$ID\" 1550 2000 cut\n\n• Rebased to 0 ms start\n• Session ID stripped\n• Movie file alone omits logs"
        canvas.drawText(infoText, in: infoRect.insetBy(dx: 16, dy: 18), font: .monospacedSystemFont(ofSize: 13.5, weight: .medium), color: Palette.terminalText, lineSpacing: 7)
    } else if idx == 2 {
        let clipCard = CGRect(x: 462, y: 54, width: 620, height: 212)
        canvas.card(clipCard, fill: Palette.white, radius: 12)
        let badgeRect = CGRect(x: clipCard.minX + 20, y: clipCard.maxY - 46, width: 220, height: 28)
        canvas.fillRect(badgeRect, color: Palette.green.withAlphaComponent(0.14), radius: 14)
        canvas.drawText(
            locale == .ko ? "✓ 클립보드에 복사됨" : "✓ Copied to clipboard",
            in: CGRect(x: badgeRect.minX + 12, y: badgeRect.minY + 5, width: 196, height: 20),
            font: .systemFont(ofSize: 13.5, weight: .semibold),
            color: Palette.green
        )
        let promptText = locale == .ko
            ? "~/Movies/spkaloud/excerpt-0.9s-3.6s/\n\n불편을 말한 곳의 직전과 직후를 비교해 줘.\n말한 내용, 화면에서 본 사실, 추측을 구분하고\n소리를 못 들었다면 알려 줘."
            : "~/Movies/spkaloud/excerpt-0.9s-3.6s/\n\nFind where I described a problem. Compare the screen\nbefore and after. Separate what I said from what you\nsaw and what you inferred. Tell me if you missed audio."
        canvas.drawText(
            promptText,
            in: CGRect(x: clipCard.minX + 20, y: clipCard.minY + 20, width: clipCard.width - 40, height: 130),
            font: .monospacedSystemFont(ofSize: 13.5, weight: .regular),
            color: Palette.ink,
            lineSpacing: 6
        )
    }
}

func renderVerify(_ canvas: Canvas, t: Double, locale: LocaleCode, assets: LoadedAssets) {
    let steps: [StepCaption] = locale == .ko
        ? [
            StepCaption(title: "같은 동작 시각 맞추기", body: "서로 다른 시각에 일어난\n같은 이벤트(closePreview)로\n수정 전후를 자동 정렬합니다.", badge: "1958 ms ↔ 1420 ms"),
            StepCaption(title: "실제 comparison.html", body: "동작 순간과 직후 결과 화면을\n한눈에 나란히 대조합니다.\n버그(01/24) vs 수정(18/24).", badge: "pair/comparison.html"),
            StepCaption(title: "주장과 화면 사실 구분", body: "외부 앱의 답글·적용·확인\n상태와 실제 픽셀 변화를\n따로 검증합니다.", badge: "hostReport + frames"),
        ]
        : [
            StepCaption(title: "Align the same action", body: "Match two recordings on one\nshared event (closePreview),\neven at different timestamps.", badge: "1958 ms ↔ 1420 ms"),
            StepCaption(title: "Real comparison.html", body: "Shows both the aligned action\nand the outcome right after:\n01 / 24 (bug) vs 18 / 24 (fixed).", badge: "pair/comparison.html"),
            StepCaption(title: "Separate claim from fact", body: "Distinguish unverified replies\nfrom applied changes — then\nconfirm with actual pixels.", badge: "hostReport + frames"),
        ]

    let idx = t < 2.4 ? 0 : (t < 6.0 ? 1 : 2)
    canvas.drawShell(step: steps[idx], activeIndex: idx, stepCount: 3, barStatus: "", barRed: false, micLevel: 0.4)

    if idx == 0 {
        let termRect = CGRect(x: 462, y: 112, width: 620, height: 308)
        canvas.card(termRect, fill: Palette.terminalBg, radius: 14, shadow: false)
        let cmd = """
        $ spka compare "$BEFORE" "$AFTER" \\
            --event closePreview --out pair

        {
          "alignment": "closePreview",
          "beforeMs": 1958,
          "afterMs": 1420,
          "manifest": "pair/comparison.json",
          "page": "pair/comparison.html"
        }
        """
        canvas.drawText(cmd, in: termRect.insetBy(dx: 22, dy: 24), font: .monospacedSystemFont(ofSize: 14.5, weight: .medium), color: Palette.terminalText, lineSpacing: 7)
    } else if idx == 1 {
        let browserRect = CGRect(x: 454, y: 42, width: 636, height: 410)
        canvas.card(browserRect, fill: Palette.white, radius: 12)
        canvas.fillRect(CGRect(x: browserRect.minX, y: browserRect.maxY - 34, width: browserRect.width, height: 34), color: Palette.paper, radius: 10)
        canvas.drawText(
            "file:///.../pair/comparison.html",
            in: CGRect(x: browserRect.minX + 16, y: browserRect.maxY - 26, width: 420, height: 18),
            font: .monospacedSystemFont(ofSize: 12, weight: .medium),
            color: Palette.secondary
        )
        let viewport = CGRect(x: browserRect.minX + 8, y: browserRect.minY + 8, width: browserRect.width - 16, height: browserRect.height - 46)
        canvas.drawImage(assets.realComparison, in: viewport, radius: 6, border: Palette.cardBorder)
    } else {
        let cardRect = CGRect(x: 454, y: 158, width: 636, height: 292)
        canvas.card(cardRect, fill: Palette.white, radius: 12)
        canvas.drawImage(assets.realComparison, in: cardRect.insetBy(dx: 8, dy: 8), radius: 7, border: Palette.cardBorder)

        let statusBar = CGRect(x: 454, y: 42, width: 636, height: 100)
        canvas.card(statusBar, fill: Palette.white, radius: 12)
        let badges: [(String, NSColor)] = [("unverified", Palette.muted), ("applied", Palette.blue), ("confirmed", Palette.green)]
        for (i, pair) in badges.enumerated() {
            let pill = CGRect(x: statusBar.minX + 18 + CGFloat(i) * 116, y: statusBar.maxY - 40, width: 104, height: 26)
            canvas.fillRect(pill, color: pair.1.withAlphaComponent(0.16), radius: 13)
            canvas.drawText(pair.0, in: CGRect(x: pill.minX, y: pill.minY + 4, width: pill.width, height: 18), font: .monospacedSystemFont(ofSize: 12, weight: .bold), color: pair.1, align: .center)
        }
        let verdict = locale == .ko
            ? "답글만으로 수정 완료를 추정하지 않습니다. 실제 프레임으로 확인하세요."
            : "A host reply alone never proves a fix. Confirm it in the frames."
        canvas.drawText(verdict, in: CGRect(x: statusBar.minX + 18, y: statusBar.minY + 14, width: statusBar.width - 36, height: 24), font: .systemFont(ofSize: 13.5, weight: .semibold), color: Palette.ink)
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
        canvas.drawText("18 / 24", in: CGRect(x: slide.minX + 34, y: slide.minY + 62, width: 240, height: 44), font: .monospacedDigitSystemFont(ofSize: 34, weight: .bold), color: Palette.blue)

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
        canvas.drawText("18 / 24", in: CGRect(x: slide.minX + 34, y: slide.minY + 62, width: 240, height: 44), font: .monospacedDigitSystemFont(ofSize: 34, weight: .bold), color: Palette.blue)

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
        "-f", "lavfi", "-i", "sine=frequency=523:sample_rate=48000:duration=4",
        "-af", "volume=enable='between(t,0,1.35)':volume=0,volume=enable='between(t,1.35,1.65)':volume=0.08,volume=enable='between(t,1.65,4)':volume=0",
        "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p",
        "-c:a", "aac", "-b:a", "48k", "-shortest", "-movflags", "+faststart",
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
    {"id":"2026-12-20-00-00-00-000","bytes":\(bytes),"durationMs":4000,"microphone":true,"scope":"window","input":"off","droppedVideo":0,"version":"0.5.0"}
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
    let height = 520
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
        guard args.count == 8 else {
            fputs("Usage: RenderVideos OUT_DIR BEFORE_PNG AFTER_PNG OVERVIEW_PNG CONTROLS_EN_PNG CONTROLS_KO_PNG REAL_COMPARISON_PNG\n", stderr)
            exit(2)
        }
        let outDir = URL(fileURLWithPath: args[1])
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        let assets = LoadedAssets(
            beforeFrame: try loadImage(args[2]),
            afterFrame: try loadImage(args[3]),
            overviewSheet: try loadImage(args[4]),
            controlsEn: try loadImage(args[5]),
            controlsKo: try loadImage(args[6]),
            realComparison: try loadImage(args[7])
        )
        for locale in [LocaleCode.en, LocaleCode.ko] {
            let suffix = locale.rawValue
            try encodeVideo(name: "annotate-\(suffix)", duration: 8.0, fps: 12, outDir: outDir, posterTime: 5.4) { canvas, t in
                renderAnnotate(canvas, t: t, locale: locale, assets: assets)
            }
            try encodeVideo(name: "review-\(suffix)", duration: 8.0, fps: 12, outDir: outDir, posterTime: 3.2) { canvas, t in
                renderReview(canvas, t: t, locale: locale, assets: assets)
            }
            try encodeVideo(name: "share-\(suffix)", duration: 7.5, fps: 12, outDir: outDir, posterTime: 3.8) { canvas, t in
                renderShare(canvas, t: t, locale: locale, assets: assets)
            }
            try encodeVideo(name: "verify-\(suffix)", duration: 8.0, fps: 12, outDir: outDir, posterTime: 4.0) { canvas, t in
                renderVerify(canvas, t: t, locale: locale, assets: assets)
            }
        }
    }
}
