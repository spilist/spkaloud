import AppKit
import ScreenCaptureKit

struct StartPermit {
    private init() {}

    @MainActor static func request(interactive:Bool,newArea:Bool,newMic:Bool,
        prepare:() async throws -> Void,confirm:() -> Bool) async throws -> Self {
        if needsReview(interactive:interactive,newArea:newArea,newMic:newMic) {
            try await prepare()
            guard confirm() else { throw Cancelled() }
        }
        return Self()
    }
}

final class Preparation: NSObject, SCStreamOutput {
    func stream(_ stream:SCStream,didOutputSampleBuffer sample:CMSampleBuffer,of type:SCStreamOutputType) {}

    @MainActor static func check(_ filter:SCContentFilter,_ config:SCStreamConfiguration) async throws {
        let discard = Preparation()
        config.captureMicrophone = false
        let stream = SCStream(filter:filter,configuration:config,delegate:nil)
        try stream.addStreamOutput(discard,type:.screen,sampleHandlerQueue:.global())
        try await stream.startCapture()
        try await stream.stopCapture()
    }
}

@MainActor final class StartBar: NSPanel {
    @objc private func start() { NSApp.stopModal(withCode:.OK) }
    override func cancelOperation(_ sender:Any?) { NSApp.stopModal(withCode:.cancel) }
    override var canBecomeKey: Bool { true }

    static func build(voice:Bool) -> StartBar {
        let panel = StartBar(contentRect:.zero,styleMask:[.titled,.fullSizeContentView],backing:.buffered,defer:false)
        panel.hidesOnDeactivate = false
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        let cancel = NSButton(title:label("취소","Cancel"),target:panel,action:#selector(cancelOperation(_:)))
        cancel.keyEquivalent = "\u{1b}"
        let start = NSButton(title:label("녹화 시작","Start Recording"),target:panel,action:#selector(start))
        start.bezelColor = .systemRed
        let status = NSTextField(labelWithString:voice ? label("마이크 포함","With Mic") : label("화면만","Screen Only"))
        let row = NSStackView(views:[status,cancel,start])
        row.edgeInsets = NSEdgeInsets(top:12,left:18,bottom:12,right:14)
        row.spacing = 12
        let size = row.fittingSize
        panel.contentView = row
        panel.setContentSize(size)
        return panel
    }

    static func confirm(voice:Bool) -> Bool {
        guard let screen = NSScreen.main else { return false }
        let panel = build(voice:voice)
        panel.setFrameOrigin(NSPoint(x:screen.visibleFrame.midX-panel.frame.width/2,y:screen.visibleFrame.minY+48))
        defer { panel.orderOut(nil) }
        return NSApp.runModal(for:panel) == .OK
    }
}
