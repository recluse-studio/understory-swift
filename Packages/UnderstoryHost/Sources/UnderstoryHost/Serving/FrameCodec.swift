// Turns the bytes of a connection into whole messages and back, each with its length in front.
import Foundation
import NIOCore
import UnderstoryKit

enum FrameCodec {
    static func add(to line: ChannelPipeline.SynchronousOperations, limit: FrameSizeLimit) throws {
        try line.addHandler(ByteToMessageHandler(FrameReader(limit: limit)))
        try line.addHandler(MessageToByteHandler(FrameWriter()))
    }
}

private final class FrameReader: ByteToMessageDecoder {
    typealias InboundOut = ByteBuffer
    /// Raised once the device is welcome.
    private let limit: FrameSizeLimit

    init(limit: FrameSizeLimit) { self.limit = limit }

    func decode(context: ChannelHandlerContext, buffer: inout ByteBuffer) throws -> DecodingState {
        guard let length = buffer.getInteger(at: buffer.readerIndex, as: UInt32.self).map(Int.init) else {
            return .needMoreData
        }
        guard length <= limit.bytes else { throw ConnectionError.tooLarge }
        guard buffer.readableBytes >= 4 + length else { return .needMoreData }
        buffer.moveReaderIndex(forwardBy: 4)
        if let frame = buffer.readSlice(length: length) { context.fireChannelRead(wrapInboundOut(frame)) }
        return .continue
    }
}

private final class FrameWriter: MessageToByteEncoder {
    typealias OutboundIn = ByteBuffer

    func encode(data: ByteBuffer, out: inout ByteBuffer) throws {
        out.writeInteger(UInt32(data.readableBytes))
        out.writeImmutableBuffer(data)
    }
}

final class FrameSizeLimit: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Int

    init(_ value: Int) { self.value = value }

    var bytes: Int {
        get { lock.withLock { value } }
        set { lock.withLock { value = newValue } }
    }
}
