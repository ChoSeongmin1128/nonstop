public enum HelperReply: Codable, Hashable, Sendable {
    case status(NonstopStatus)
    case history([HistoryEntry])
    case failed(HelperFailure)
}
