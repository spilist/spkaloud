import ScreenCaptureKit

extension Target {
    @MainActor func resolve(
        pick: @MainActor (SCContentSharingPickerMode) async throws -> SCContentFilter,
        drag: @MainActor () async throws -> Area,
        lookup: @MainActor () async throws -> SCShareableContent
    ) async throws -> Selection {
        switch self {
        case .app:
            return Selection(filter:try await pick(.singleApplication))
        case .window:
            return Selection(filter:try await pick(.singleWindow))
        case .display:
            return Selection(filter:try await pick(.singleDisplay))
        case .region:
            let area = try await drag()
            return try Selection.cropped(area, in:await lookup())
        }
    }
}
