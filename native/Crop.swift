func fits(_ start: Int, _ length: Int, _ limit: Int) -> Bool {
    0 <= start && 16 <= length && length <= limit && start <= limit - length
}
