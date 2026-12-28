// DDC/CI 규격의 메시지. 앞의 0x51은 IOKit이 붙이므로 체크섬에만 넣음
enum DDCMessage {
    static let replyLength = 11

    static func read(_ feature: UInt8) -> [UInt8] { withChecksum([0x82, 0x01, feature]) }

    static func write(_ value: Int, to feature: UInt8) -> [UInt8] {
        withChecksum([0x84, 0x03, feature, UInt8(truncatingIfNeeded: value >> 8), UInt8(truncatingIfNeeded: value)])
    }

    static func value(of feature: UInt8, inReply reply: [UInt8]) -> Int? {
        guard reply.count == replyLength, reply.dropLast().reduce(0x50, ^) == reply.last else { return nil }
        let isReplyToRead = reply[2] == 0x02, isSupported = reply[3] == 0
        guard isReplyToRead, isSupported, reply[4] == feature else { return nil }
        return Int(reply[8]) << 8 | Int(reply[9])
    }

    private static func withChecksum(_ message: [UInt8]) -> [UInt8] { message + [message.reduce(0x6E ^ 0x51, ^)] }
}
