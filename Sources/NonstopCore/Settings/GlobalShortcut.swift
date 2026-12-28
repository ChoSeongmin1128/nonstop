public struct GlobalShortcut: Codable, Hashable, Sendable {
    public enum Modifier: String, Codable, CaseIterable, Sendable {
        case control, option, shift, command

        public var symbol: String {
            switch self {
            case .control: "⌃"
            case .option: "⌥"
            case .shift: "⇧"
            case .command: "⌘"
            }
        }
    }

    public var virtualKeyCode: UInt16
    public var modifiers: Set<Modifier>

    public init(virtualKeyCode: UInt16, modifiers: Set<Modifier>) {
        self.virtualKeyCode = virtualKeyCode
        self.modifiers = modifiers
    }

    public var modifierSymbols: String { Modifier.allCases.filter(modifiers.contains).map(\.symbol).joined() }
}
