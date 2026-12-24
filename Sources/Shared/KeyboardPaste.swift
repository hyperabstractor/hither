import Foundation

/// One tap on the keyboard device's paste control. A kind-4 frame on the keyboard connection
/// carries the destination from kbinfo, a receipt number and one clipboard item. Only the item
/// travels on to the Mac, in the same format as Send Clipboard.
public struct KeyboardPaste {
    public static let frameLimit = Clip.limit + 128
    public let target: UUID
    public let seq: UInt32
    public let clip: Clip

    public init(target: UUID, seq: UInt32, clip: Clip) {
        self.target = target
        self.seq = seq
        self.clip = clip
    }

    public func encoded() -> Data {
        var data = Data(target.uuidString.utf8)
        data.put(seq)
        data.append(clip.encoded())
        return data
    }

    public init?(decoding data: Data) {
        guard (40...Self.frameLimit).contains(data.count) else { return nil }
        var r = Reader(data)
        guard let id = UUID(uuidString: String(decoding: r.bytes(36), as: UTF8.self)) else { return nil }
        let number = r.u32()
        guard let item = Clip(decoding: r.rest()), !item.files, item.parts.count == 1,
              (1...Clip.limit).contains(item.size),
              ["public.utf8-plain-text", "public.png", "public.jpeg"].contains(item.parts[0].type) else { return nil }
        self.init(target: id, seq: number, clip: item)
    }
}
