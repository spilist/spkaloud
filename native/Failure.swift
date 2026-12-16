import AppKit
import ScreenCaptureKit

struct Failure: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

struct Cancelled: Error {}

enum CaptureIssue: Int32, LocalizedError {
    case screen = 20
    case microphone = 21
    case display = 22
    case storage = 23
    case failed = 24
    case interrupted = 25

    static func classify(_ error: Error) -> CaptureIssue? {
        if let issue = error as? CaptureIssue { return issue }
        let reason = error as NSError
        if reason.domain == SCStreamErrorDomain && reason.code == SCStreamError.Code.userDeclined.rawValue { return .screen }
        if reason.domain == NSCocoaErrorDomain && reason.code == NSFileWriteOutOfSpaceError { return .storage }
        return nil
    }

    var errorDescription: String? {
        switch self {
        case .screen: return label("화면 기록을 시작할 수 없습니다", "Screen recording is unavailable")
        case .microphone: return label("마이크 접근이 꺼져 있습니다", "Microphone access is off")
        case .display: return label("화면이 변경됐습니다. 다시 선택하세요.", "Display changed. Select it again.")
        case .failed: return label("녹화를 시작하지 못했습니다", "Recording couldn’t start")
        case .interrupted: return label("녹화가 중단됐습니다. 녹화 폴더를 확인하세요.", "Recording interrupted. Check the recordings folder.")
        case .storage: return label("저장 공간이 부족합니다", "Not enough disk space")
        }
    }
}

@MainActor func appAlert(_ title:String, _ detail:String) -> NSAlert {
    let alert = NSAlert()
    let folder = Bundle.main.executableURL!.deletingLastPathComponent()
    for url in [folder.deletingLastPathComponent().appendingPathComponent("Resources/spkaloud.icns"),folder.appendingPathComponent("spkaloud.icns")] {
        if let image = NSImage(contentsOf:url) {
            alert.icon = image
            break
        }
    }
    alert.messageText = title
    alert.informativeText = detail
    return alert
}

func captureExit(_ error:Error) -> Never {
    if error is Cancelled { exit(2) }
    let issue = CaptureIssue.classify(error)
    FileHandle.standardError.write(Data(((issue ?? error).localizedDescription+"\n").utf8))
    exit(issue?.rawValue ?? 1)
}
