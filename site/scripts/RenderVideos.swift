import AppKit
import Foundation

struct Palette {
    static let paper = NSColor(srgbRed: 0.957, green: 0.953, blue: 0.937, alpha: 1)
    static let desktop = NSColor(srgbRed: 0.902, green: 0.916, blue: 0.941, alpha: 1)
    static let menuBar = NSColor(srgbRed: 0.835, green: 0.858, blue: 0.898, alpha: 1)
    static let white = NSColor.white
    static let cardBorder = NSColor(srgbRed: 0.808, green: 0.831, blue: 0.875, alpha: 1)
    static let ink = NSColor(srgbRed: 0.086, green: 0.098, blue: 0.125, alpha: 1)
    static let secondary = NSColor(srgbRed: 0.310, green: 0.341, blue: 0.396, alpha: 1)
    static let muted = NSColor(srgbRed: 0.502, green: 0.537, blue: 0.596, alpha: 1)
    static let red = NSColor(srgbRed: 0.788, green: 0.212, blue: 0.173, alpha: 1)
    static let blue = NSColor(srgbRed: 0.086, green: 0.408, blue: 0.890, alpha: 1)
    static let amber = NSColor(srgbRed: 0.851, green: 0.467, blue: 0.024, alpha: 1)
    static let green = NSColor(srgbRed: 0.118, green: 0.569, blue: 0.306, alpha: 1)
    static let track = NSColor(srgbRed: 0.816, green: 0.824, blue: 0.839, alpha: 1)
    static let terminalBg = NSColor(srgbRed: 0.098, green: 0.112, blue: 0.140, alpha: 1)
    static let terminalText = NSColor(srgbRed: 0.918, green: 0.933, blue: 0.961, alpha: 1)
}

enum LocaleCode: String {
    case en
    case ko
}

struct LoadedAssets {
    let beforeFrame: CGImage
    let afterFrame: CGImage
    let actionFrame: CGImage
    let playheadFrame: CGImage
    let overviewSheet: CGImage
    let controlsEn: CGImage
    let controlsKo: CGImage
    let realComparison: CGImage

    func controls(_ locale: LocaleCode) -> CGImage {
        locale == .ko ? controlsKo : controlsEn
    }
}

struct StepBanner {
    let title: String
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

    func drawFullFrameShell(step: StepBanner, activeIndex: Int, stepCount: Int, barStatus: String, barRed: Bool, micLevel: Double, savedCheck: Bool = false) {
        fillRect(CGRect(x: 0, y: 0, width: width, height: height), color: Palette.desktop)
        fillRect(CGRect(x: 0, y: height - 44, width: width, height: 44), color: Palette.menuBar)

        let pillW: CGFloat = barStatus.isEmpty ? 46 : max(144, CGFloat(barStatus.count) * 9.5 + 58)
        let pillX = (CGFloat(width) - pillW) / 2
        let pillY = CGFloat(height) - 36
        fillRect(
            CGRect(x: pillX, y: pillY, width: pillW, height: 28),
            color: NSColor(srgbRed: 0.745, green: 0.780, blue: 0.835, alpha: 0.92),
            radius: 7
        )
        if savedCheck {
            drawText(
                "✓  " + barStatus,
                in: CGRect(x: pillX + 10, y: pillY + 4, width: pillW - 20, height: 20),
                font: .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold),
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

        let barRect = CGRect(x: 36, y: 16, width: CGFloat(width) - 72, height: 48)
        card(barRect, fill: Palette.paper, radius: 12, shadow: false)

        drawMark(at: CGPoint(x: barRect.minX + 14, y: barRect.minY + 14), scale: 1.05, filled: true, level: 0.72, color: Palette.red)
        drawText(
            step.title,
            in: CGRect(x: barRect.minX + 46, y: barRect.minY + 13, width: 520, height: 24),
            font: .systemFont(ofSize: 16.5, weight: .bold),
            color: Palette.ink
        )
        drawText(
            step.badge,
            in: CGRect(x: barRect.maxX - 380, y: barRect.minY + 14, width: 220, height: 22),
            font: .monospacedSystemFont(ofSize: 13.5, weight: .semibold),
            color: Palette.red,
            align: .right
        )

        let totalW: CGFloat = 128
        let gap: CGFloat = 6
        let segW = (totalW - gap * CGFloat(stepCount - 1)) / CGFloat(stepCount)
        for i in 0..<stepCount {
            let x = barRect.maxX - 144 + CGFloat(i) * (segW + gap)
            fillRect(CGRect(x: x, y: barRect.midY - 2.5, width: segW, height: 5), color: i <= activeIndex ? Palette.red : Palette.track, radius: 2.5)
        }
    }

    func drawWaveform(in rect: CGRect, phase: Double, color: NSColor) {
        let count = 36
        let step = rect.width / CGFloat(count)
        for i in 0..<count {
            let wave = 0.22 + 0.78 * abs(sin(Double(i) * 0.52 + phase * 5.0) * cos(Double(i) * 0.27 - phase * 2.1))
            let barH = max(4, rect.height * CGFloat(wave))
            let x = rect.minX + CGFloat(i) * step + step * 0.25
            let y = rect.midY - barH / 2
            fillRect(CGRect(x: x, y: y, width: max(2.5, step * 0.42), height: barH), color: color, radius: 1.5)
        }
    }
}

func renderAnnotate(_ canvas: Canvas, t: Double, locale: LocaleCode, assets: LoadedAssets) {
    let steps: [StepBanner] = locale == .ko
        ? [
            StepBanner(title: "⌃⌥A로 화면 멈추기 (마이크는 계속 녹음)", badge: "메모 ⌃⌥A"),
            StepBanner(title: "← / → 키로 최대 5초 전 장면 고르기", badge: "← 1.800 s"),
            StepBanner(title: "문제 영역에 네모를 그리고 짧은 메모 입력", badge: "Return ↵"),
            StepBanner(title: "디스크 동기화 완료 · 영상과 별도 기록", badge: "savedAnnotationMs"),
        ]
        : [
            StepBanner(title: "Freeze the frame with ⌃⌥A while mic keeps recording", badge: "Note ⌃⌥A"),
            StepBanner(title: "Step back up to 5 seconds with ← / →", badge: "← 1.800 s"),
            StepBanner(title: "Drag a box over the bug and press Return", badge: "Return ↵"),
            StepBanner(title: "Synced to disk · stored separately from the movie", badge: "savedAnnotationMs"),
        ]

    let idx = t < 2.0 ? 0 : (t < 4.2 ? 1 : (t < 6.4 ? 2 : 3))
    let timerText = idx == 0 ? "00:04 · ⌃⌥A" : (idx == 3 ? (locale == .ko ? "저장됨" : "Saved") : "00:05 · ⌃⌥A")
    canvas.drawFullFrameShell(
        step: steps[idx],
        activeIndex: idx,
        stepCount: 4,
        barStatus: timerText,
        barRed: true,
        micLevel: 0.45 + 0.45 * abs(sin(t * 4.5)),
        savedCheck: idx == 3
    )

    let stageRect = CGRect(x: 96, y: 132, width: 928, height: 432)
    let showingEarlier = t >= 2.6
    canvas.card(stageRect, fill: Palette.white, radius: 14)
    canvas.drawImage(showingEarlier ? assets.beforeFrame : assets.afterFrame, in: stageRect.insetBy(dx: 5, dy: 5), radius: 10)

    if idx >= 1 && idx <= 2 {
        let stripRect = CGRect(x: 300, y: 78, width: 520, height: 42)
        canvas.card(stripRect, fill: Palette.white, radius: 10)
        let activeDot = showingEarlier ? 1 : 2
        for i in 0..<5 {
            let cx = stripRect.minX + 148 + CGFloat(i) * 44
            let isSelected = i == activeDot
            canvas.fillRect(
                CGRect(x: cx - (isSelected ? 7.5 : 4.5), y: stripRect.midY - (isSelected ? 7.5 : 4.5), width: isSelected ? 15 : 9, height: isSelected ? 15 : 9),
                color: isSelected ? Palette.amber : Palette.track,
                radius: isSelected ? 7.5 : 4.5
            )
        }
        canvas.drawText(
            showingEarlier ? "←  1.800 s" : "2.200 s  →",
            in: CGRect(x: stripRect.minX + 18, y: stripRect.minY + 11, width: 112, height: 22),
            font: .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold),
            color: Palette.ink
        )
        canvas.drawWaveform(in: CGRect(x: stripRect.maxX - 116, y: stripRect.minY + 11, width: 96, height: 20), phase: t, color: Palette.red)
    }

    if idx >= 2 {
        let progress = idx == 2 ? easeInOut((t - 4.2) / 1.0) : 1.0
        let boxW = CGFloat(210 * progress)
        let boxH = CGFloat(84 * progress)
        let box = CGRect(x: stageRect.maxX - 234, y: stageRect.maxY - 104, width: max(14, boxW), height: max(14, boxH))
        canvas.fillRect(box, color: Palette.amber.withAlphaComponent(0.16), radius: 9)
        canvas.strokeRect(box, color: Palette.amber, lineWidth: 3.5, radius: 9)

        if t >= 5.0 {
            let noteRect = CGRect(x: stageRect.minX + 32, y: stageRect.minY + 28, width: 560, height: 54)
            canvas.card(noteRect, fill: Palette.white, radius: 11)
            let noteText = locale == .ko ? "18장 미리보기를 닫았는데 1장으로 돌아감" : "Closed slide 18 preview, jumped back to slide 1"
            canvas.drawText(
                noteText,
                in: CGRect(x: noteRect.minX + 18, y: noteRect.minY + 16, width: noteRect.width - 100, height: 24),
                font: .systemFont(ofSize: 15.5, weight: .medium),
                color: Palette.ink
            )
            let retRect = CGRect(x: noteRect.maxX - 76, y: noteRect.minY + 12, width: 62, height: 30)
            canvas.fillRect(retRect, color: idx == 3 ? Palette.green : Palette.blue, radius: 7)
            canvas.drawText(
                idx == 3 ? "✓" : "↵",
                in: CGRect(x: retRect.minX, y: retRect.minY + 5, width: retRect.width, height: 20),
                font: .systemFont(ofSize: 15, weight: .bold),
                color: Palette.white,
                align: .center
            )
        }
    }
}

func renderReview(_ canvas: Canvas, t: Double, locale: LocaleCode, assets: LoadedAssets) {
    let steps: [StepBanner] = locale == .ko
        ? [
            StepBanner(title: "미재생 소리로 선택 구간 안에서 이어 듣기", badge: "spka open"),
            StepBanner(title: "긴 녹화는 1분 화면판 + ±2초 문맥 음성으로 한 번에 검토", badge: "spka review --all"),
            StepBanner(title: "미리보기를 닫자 18장에서 첫 장으로 돌아갑니다", badge: "1.958 → 2.000 s"),
            StepBanner(title: "원래 녹화에서 질문이 끝나는 부분까지 확인", badge: "0–5000 ms"),
        ]
        : [
            StepBanner(title: "Continue from the first unplayed sound in the selection", badge: "spka open"),
            StepBanner(title: "Review long sessions as 1-min sheets + ±2s audio", badge: "spka review --all"),
            StepBanner(title: "Closing the preview takes you from slide 18 back to slide 1", badge: "1.958 → 2.000 s"),
            StepBanner(title: "Listen through the end of the original question", badge: "0–5000 ms"),
        ]

    let idx = t < 2.2 ? 0 : (t < 4.5 ? 1 : (t < 6.4 ? 2 : 3))
    canvas.drawFullFrameShell(step: steps[idx], activeIndex: idx, stepCount: 4, barStatus: "", barRed: false, micLevel: 0.5)

    if idx == 0 {
        let previewRect = CGRect(x: 136, y: 292, width: 848, height: 276)
        canvas.card(previewRect, fill: Palette.white, radius: 13)
        canvas.drawImage(assets.playheadFrame, in: CGRect(x: 146, y: 302, width: 456, height: 256), radius: 9)
        let title = locale == .ko ? "미재생 소리" : "Unplayed sound"
        let explanation = locale == .ko
            ? "파란 밑줄은 재생한 구간입니다.\n버튼을 누르면 아직 재생하지 않은\n첫 소리부터 이어집니다."
            : "The blue line shows playback so far.\nPress the button to continue from\nthe first remaining sound."
        canvas.drawText(title, in: CGRect(x: 630, y: 462, width: 338, height: 42), font: .systemFont(ofSize: 24, weight: .bold), color: Palette.ink)
        canvas.drawText(explanation, in: CGRect(x: 630, y: 352, width: 338, height: 100), font: .systemFont(ofSize: 17, weight: .medium), color: Palette.secondary, lineSpacing: 8)

        let controlsRect = CGRect(x: 136, y: 80, width: 848, height: 199)
        canvas.card(controlsRect, fill: Palette.white, radius: 13)
        canvas.drawImage(assets.controls(locale), in: controlsRect.insetBy(dx: 8, dy: 8), radius: 8, border: nil)
        let move = CGFloat(easeInOut(min(1, t / 1.4)))
        drawCursor(canvas, at: CGPoint(x: 482 + move * 395, y: 229 - move * 50))
    } else if idx == 1 {
        let sheetRect = CGRect(x: 108, y: 162, width: 904, height: 406)
        canvas.card(sheetRect, fill: Palette.white, radius: 14)
        canvas.drawImage(assets.overviewSheet, in: sheetRect.insetBy(dx: 12, dy: 12), radius: 9, border: nil)

        let cmdRect = CGRect(x: 108, y: 80, width: 904, height: 68)
        canvas.card(cmdRect, fill: Palette.terminalBg, radius: 11, shadow: false)
        canvas.drawText(
            "$ spka review \"$ID\" --all --out pages\n0–5000 ms    sheet.png  +  voice.wav  +  page.json",
            in: cmdRect.insetBy(dx: 18, dy: 12),
            font: .monospacedSystemFont(ofSize: 13.5, weight: .medium),
            color: Palette.terminalText,
            lineSpacing: 6
        )
    } else {
        let leftRect = CGRect(x: 72, y: 242, width: 472, height: 326)
        let rightRect = CGRect(x: 576, y: 242, width: 472, height: 326)
        canvas.card(leftRect, fill: Palette.white, radius: 13)
        canvas.card(rightRect, fill: Palette.white, radius: 13)
        canvas.drawImage(assets.actionFrame, in: CGRect(x: leftRect.minX + 8, y: leftRect.minY + 46, width: leftRect.width - 16, height: 268), radius: 8)
        canvas.drawImage(assets.playheadFrame, in: CGRect(x: rightRect.minX + 8, y: rightRect.minY + 46, width: rightRect.width - 16, height: 268), radius: 8)
        canvas.drawText("1.958 s · closePreview", in: CGRect(x: leftRect.minX + 16, y: leftRect.minY + 14, width: 440, height: 22), font: .monospacedDigitSystemFont(ofSize: 14, weight: .semibold), color: Palette.ink)
        canvas.drawText("2.000 s · editor slide 1", in: CGRect(x: rightRect.minX + 16, y: rightRect.minY + 14, width: 440, height: 22), font: .monospacedDigitSystemFont(ofSize: 14, weight: .semibold), color: Palette.red)

        let audioCard = CGRect(x: 72, y: 80, width: 976, height: 146)
        canvas.card(audioCard, fill: Palette.white, radius: 13)
        let selected = idx == 2 ? 458..<3458 : 0..<5000
        let command = idx == 2 ? "spka around \"$ID\" 1958 --out incident" : "spka audio \"$ID\" 0 5000 voice.wav"
        let heading = "\(command)    ·    \(selected.lowerBound)–\(selected.upperBound) ms"
        canvas.drawText(heading, in: CGRect(x: 94, y: 190, width: 932, height: 22), font: .monospacedDigitSystemFont(ofSize: 15, weight: .semibold), color: Palette.secondary)
        let rail = CGRect(x: 96, y: 150, width: 928, height: 14)
        let unit = rail.width / 5000
        canvas.fillRect(rail, color: Palette.track, radius: 7)
        canvas.fillRect(CGRect(x: rail.minX + unit * CGFloat(selected.lowerBound), y: rail.minY, width: unit * CGFloat(selected.count), height: rail.height), color: Palette.blue, radius: 7)
        let excerpt = locale == .ko ? "앞뒤 1.5초만 들으면 질문의 끝부분이 잘립니다." : "The three-second excerpt cuts off the end of the question."
        let quote = locale == .ko ? "“18장에서 미리보기를 닫았는데, 왜 첫 장으로 돌아가죠?”" : "“I closed the preview on slide eighteen. Why am I back on slide one?”"
        canvas.drawText(idx == 2 ? excerpt : quote, in: CGRect(x: 94, y: 100, width: 932, height: 26), font: .systemFont(ofSize: 17, weight: .medium), color: Palette.ink)
    }
}

func renderShare(_ canvas: Canvas, t: Double, locale: LocaleCode, assets: LoadedAssets) {
    let steps: [StepBanner] = locale == .ko
        ? [
            StepBanner(title: "파란 손잡이로 필요한 구간만 선택 (원본 불변)", badge: "0:00.9 – 0:03.6"),
            StepBanner(title: "공유할 화면, 음성, 조작 기록을 확인하고 저장 형식 선택", badge: "900–3600 ms"),
            StepBanner(title: "저장 및 검토 요청 복사…", badge: "업로드 0바이트"),
        ]
        : [
            StepBanner(title: "Drag blue handles to keep only the needed seconds", badge: "0:00.9 – 0:03.6"),
            StepBanner(title: "Choose which tracks to include in the excerpt", badge: "900–3600 ms"),
            StepBanner(title: "Save & Copy Request…", badge: "0 bytes uploaded"),
        ]

    let idx = t < 2.5 ? 0 : (t < 5.0 ? 1 : 2)
    canvas.drawFullFrameShell(step: steps[idx], activeIndex: idx, stepCount: 3, barStatus: "", barRed: false, micLevel: 0.4)

    let controlsRect = CGRect(x: 96, y: 350, width: 928, height: 220)
    canvas.card(controlsRect, fill: Palette.white, radius: 14)
    canvas.drawImage(assets.controls(locale), in: controlsRect.insetBy(dx: 10, dy: 10), radius: 9, border: nil)

    if idx < 2 {
        if idx == 0 {
            let move = CGFloat(easeInOut(min(1, t / 1.8)))
            drawCursor(canvas, at: CGPoint(x: 283 + move * 466, y: 497))
        }
        let options: [(title: String, kind: String, file: String)] = [
            (locale == .ko ? "영상과 소리" : "Video + Sound", "video", "cut.mp4"),
            (locale == .ko ? "무음 영상" : "Silent Video", "silent", "silent.mp4"),
            (locale == .ko ? "소리만" : "Audio Only", "audio", "voice.wav"),
            (locale == .ko ? "영상과 조작 기록" : "Movie + Events", "clip", "excerpt")
        ]
        let menu = CGRect(x: 96, y: 84, width: 928, height: 250)
        canvas.card(menu, fill: Palette.white, radius: 14)
        for (i, option) in options.enumerated() {
            let row = CGRect(x: menu.minX + 14, y: menu.maxY - 62 - CGFloat(i) * 56, width: menu.width - 28, height: 46)
            let active = option.kind == "video"
            if active { canvas.fillRect(row, color: Palette.blue, radius: 9) }
            let command = "spka \(option.kind) \"$ID\" 900 3600 \(option.file)"
            canvas.drawText(option.title, in: CGRect(x: row.minX + 20, y: row.minY + 12, width: 265, height: 24),
                            font: .systemFont(ofSize: 17, weight: active ? .semibold : .regular), color: active ? .white : Palette.ink)
            canvas.drawText(command, in: CGRect(x: row.minX + 314, y: row.minY + 12, width: 560, height: 24),
                            font: .monospacedSystemFont(ofSize: 16.5, weight: .medium), color: active ? .white : Palette.ink)
        }
        if idx == 1 {
            let move = CGFloat(easeInOut(min(1, (t - 2.5) / 1.8)))
            drawCursor(canvas, at: CGPoint(x: 204 + move * 596, y: 394))
        }
    } else {
        let clipCard = CGRect(x: 96, y: 84, width: 928, height: 258)
        canvas.card(clipCard, fill: Palette.white, radius: 14)
        let badgeRect = CGRect(x: clipCard.minX + 26, y: clipCard.maxY - 56, width: 240, height: 32)
        canvas.fillRect(badgeRect, color: Palette.green.withAlphaComponent(0.14), radius: 16)
        canvas.drawText(
            locale == .ko ? "✓ 클립보드에 복사됨" : "✓ Copied to clipboard",
            in: CGRect(x: badgeRect.minX + 14, y: badgeRect.minY + 6, width: 212, height: 22),
            font: .systemFont(ofSize: 14.5, weight: .semibold),
            color: Palette.green
        )
        let promptText = locale == .ko
            ? "이 영상만 로컬에서 검토해 달라는 요청\n이 Mac의 spka 실행 경로\n저장한 영상 경로\n\n붙여 넣기 전에 에이전트가 파일을 어디서 처리하는지 확인하세요."
            : "A request to review only this movie offline\nThe path to spka on this Mac\nThe path to the saved movie\n\nCheck where your agent processes files before pasting."
        canvas.drawText(
            promptText,
            in: CGRect(x: clipCard.minX + 26, y: clipCard.minY + 26, width: clipCard.width - 52, height: 160),
            font: .monospacedSystemFont(ofSize: 15, weight: .regular),
            color: Palette.ink,
            lineSpacing: 8
        )
    }
}

func renderVerify(_ canvas: Canvas, t: Double, locale: LocaleCode, assets: LoadedAssets) {
    let steps: [StepBanner] = locale == .ko
        ? [
            StepBanner(title: "같은 동작(closePreview)으로 서로 다른 타이밍 자동 정렬", badge: "1958 ms ↔ 1420 ms"),
            StepBanner(title: "동작 순간과 직후 결과를 나란히 대조하는 comparison.html", badge: "pair/comparison.html"),
            StepBanner(title: "답글·적용 상태와 실제 픽셀 변화를 분리해 최종 확인", badge: "hostReport + frames"),
        ]
        : [
            StepBanner(title: "Align two recordings on the same action across different times", badge: "1958 ms ↔ 1420 ms"),
            StepBanner(title: "Real comparison.html: aligned action + outcome side by side", badge: "pair/comparison.html"),
            StepBanner(title: "Separate host claims from observed pixel evidence", badge: "hostReport + frames"),
        ]

    let idx = t < 2.2 ? 0 : (t < 6.0 ? 1 : 2)
    canvas.drawFullFrameShell(step: steps[idx], activeIndex: idx, stepCount: 3, barStatus: "", barRed: false, micLevel: 0.4)

    if idx == 0 {
        let termRect = CGRect(x: 136, y: 120, width: 848, height: 410)
        canvas.card(termRect, fill: Palette.terminalBg, radius: 16, shadow: false)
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
        canvas.drawText(cmd, in: termRect.insetBy(dx: 34, dy: 38), font: .monospacedSystemFont(ofSize: 17.5, weight: .medium), color: Palette.terminalText, lineSpacing: 10)
    } else if idx == 1 {
        let browserRect = CGRect(x: 72, y: 80, width: 976, height: 492)
        canvas.card(browserRect, fill: Palette.white, radius: 14)
        canvas.fillRect(CGRect(x: browserRect.minX, y: browserRect.maxY - 36, width: browserRect.width, height: 36), color: Palette.paper, radius: 12)
        canvas.drawText(
            "file:///.../pair/comparison.html",
            in: CGRect(x: browserRect.minX + 18, y: browserRect.maxY - 27, width: 500, height: 18),
            font: .monospacedSystemFont(ofSize: 13, weight: .medium),
            color: Palette.secondary
        )
        let viewport = CGRect(x: browserRect.minX + 10, y: browserRect.minY + 10, width: browserRect.width - 20, height: browserRect.height - 50)
        canvas.drawImage(assets.realComparison, in: viewport, radius: 7, border: Palette.cardBorder)
    } else {
        let cardRect = CGRect(x: 72, y: 204, width: 976, height: 368)
        canvas.card(cardRect, fill: Palette.white, radius: 14)
        canvas.drawImage(assets.realComparison, in: cardRect.insetBy(dx: 10, dy: 10), radius: 8, border: Palette.cardBorder)

        let statusBar = CGRect(x: 72, y: 80, width: 976, height: 108)
        canvas.card(statusBar, fill: Palette.white, radius: 14)
        let badges: [(String, NSColor)] = [("unverified", Palette.muted), ("applied", Palette.blue), ("confirmed", Palette.green)]
        for (i, pair) in badges.enumerated() {
            let pill = CGRect(x: statusBar.minX + 24 + CGFloat(i) * 136, y: statusBar.maxY - 44, width: 120, height: 28)
            canvas.fillRect(pill, color: pair.1.withAlphaComponent(0.16), radius: 14)
            canvas.drawText(pair.0, in: CGRect(x: pill.minX, y: pill.minY + 5, width: pill.width, height: 20), font: .monospacedSystemFont(ofSize: 13, weight: .bold), color: pair.1, align: .center)
        }
        let verdict = locale == .ko
            ? "답글만으로 수정 완료를 추정하지 않습니다. 실제 프레임으로 확인하세요."
            : "A host reply alone never proves a fix. Confirm it in the frames."
        canvas.drawText(verdict, in: CGRect(x: statusBar.minX + 24, y: statusBar.minY + 18, width: statusBar.width - 48, height: 26), font: .systemFont(ofSize: 15.5, weight: .semibold), color: Palette.ink)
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
    {"id":"2026-12-20-00-00-00-000","bytes":\(bytes),"durationMs":4000,"microphone":false,"scope":"window","input":"off","droppedVideo":0,"version":"0.5.0"}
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
        guard args.count == 9 else {
            fputs("Usage: RenderVideos OUT_DIR BEFORE_PNG AFTER_PNG OVERVIEW_PNG CONTROLS_EN_PNG CONTROLS_KO_PNG REAL_COMPARISON_PNG INCIDENT_DIR\n", stderr)
            exit(2)
        }
        let outDir = URL(fileURLWithPath: args[1])
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        let incident = URL(fileURLWithPath: args[8])
        let assets = LoadedAssets(
            beforeFrame: try loadImage(args[2]),
            afterFrame: try loadImage(args[3]),
            actionFrame: try loadImage(incident.appendingPathComponent("1958.png").path),
            playheadFrame: try loadImage(incident.appendingPathComponent("2000.png").path),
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
