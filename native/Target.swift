enum Target: String, CaseIterable {
    case app, window, display, region

    var title: String { name + "…" }

    var name: String {
        switch self {
        case .app: return label("앱","Application")
        case .window: return label("윈도우","Window")
        case .display: return label("전체 화면","Entire Screen")
        case .region: return label("선택 영역","Selected Portion")
        }
    }
}
