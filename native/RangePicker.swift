import AppKit

@MainActor enum RangePicker {
    static func layout(_ preview:URL, _ duration:Int, _ mic:Bool) -> (NSAlert,NSTextField,NSTextField,NSPopUpButton) {
        let prompt = appAlert(label("구간 내보내기","Export Range"),
            label("시작과 끝을 분:초로 입력하세요. 조작 기록에는 외부 앱이 보낸 데이터가 포함될 수 있습니다.","Enter start and end as minutes:seconds. Events may include data supplied by other apps."))
        let start = NSTextField(string:"0:00")
        let end = NSTextField(string:String(format:"%d:%02d.%03d",duration/60000,duration/1000%60,duration%1000))
        let type = NSPopUpButton()
        type.addItem(withTitle:label("영상과 조작 기록","Video & Events"))
        if mic { type.addItem(withTitle:label("음성만","Audio Only")) }
        let controls = NSStackView(views:[NSTextField(labelWithString:label("시작","Start")),start,NSTextField(labelWithString:label("끝","End")),end,type])
        for field in [start,end] { field.widthAnchor.constraint(equalToConstant:94).isActive = true }
        let stack = NSStackView()
        stack.orientation = .vertical
        if let image = NSImage(contentsOf:preview) {
            let view = NSImageView(image:image)
            let scale = min(540/image.size.width,300/image.size.height)
            view.widthAnchor.constraint(equalToConstant:image.size.width*scale).isActive = true
            view.heightAnchor.constraint(equalToConstant:image.size.height*scale).isActive = true
            stack.addArrangedSubview(view)
        }
        stack.addArrangedSubview(controls)
        stack.frame.size = stack.fittingSize
        prompt.accessoryView = stack
        prompt.addButton(withTitle:label("내보내기…","Export…"))
        prompt.addButton(withTitle:label("취소","Cancel")).keyEquivalent = "\u{1b}"
        prompt.window.initialFirstResponder = start
        return (prompt,start,end,type)
    }

    static func choose(_ preview:URL, _ duration:Int, _ mic:Bool, _ id:String) -> [String]? {
        let (prompt,start,end,type) = layout(preview,duration,mic)
        NSApp.activate(ignoringOtherApps:true)
        guard prompt.runModal() == .alertFirstButtonReturn else { return nil }
        let audio = type.indexOfSelectedItem == 1
        let save = NSSavePanel()
        save.nameFieldStringValue = id + (audio ? ".wav" : "-clip")
        save.title = audio ? label("음성 파일 저장","Save Audio") : label("새 폴더에 저장","Save to New Folder")
        guard save.runModal() == .OK, let path = save.url?.path else { return nil }
        return [audio ? "audio" : "clip",id,start.stringValue,end.stringValue,path]
    }
}
