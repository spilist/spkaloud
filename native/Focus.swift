import AppKit

@MainActor func bringForward(_ panel:NSPanel? = nil) {
    #if FIXTURE
    panel?.alphaValue = 0
    panel?.ignoresMouseEvents = true
    panel?.orderBack(nil)
    #else
    NSApp.activate(ignoringOtherApps:true)
    panel?.makeKeyAndOrderFront(nil)
    #endif
}
