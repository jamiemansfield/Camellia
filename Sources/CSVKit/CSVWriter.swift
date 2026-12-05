import Camellia

/// An RFC 4180-style CSV writer backed by `ByteWriter`.
public struct CSVWriter: Sendable {
    private var writer: ByteWriter
    private let delimiter: UInt8
    private let lineEnding: CSVLineEnding

    private static let quote = UInt8(ascii: "\"")
    private static let cr = UInt8(ascii: "\r")
    private static let lf = UInt8(ascii: "\n")

    /// Creates a CSV writer with the given `delimiter` and `lineEnding`.
    public init(
        delimiter: UInt8 = UInt8(ascii: ","),
        lineEnding: CSVLineEnding = .lf
    ) {
        validateCSVDelimiter(delimiter)
        self.writer = ByteWriter()
        self.delimiter = delimiter
        self.lineEnding = lineEnding
    }

    /// The written CSV bytes.
    public var bytes: [UInt8] {
        writer.bytes
    }

    /// The written CSV contents decoded as UTF-8.
    public var string: String {
        String(decoding: writer.bytes, as: UTF8.self)
    }

    /// Writes a CSV record followed by the configured line ending.
    ///
    /// An empty record is written as a blank line.
    public mutating func writeRecord(_ record: [String]) {
        for (index, field) in record.enumerated() {
            if index > 0 {
                writer.writeU8(delimiter)
            }
            writeField(field)
        }

        switch lineEnding {
        case .lf:
            writer.writeU8(Self.lf)
        case .crlf:
            writer.writeU8(Self.cr)
            writer.writeU8(Self.lf)
        }
    }

    private mutating func writeField(_ field: String) {
        let needsQuoting = field.utf8.contains { byte in
            byte == delimiter || byte == Self.quote || byte == Self.cr || byte == Self.lf
        }

        guard needsQuoting else {
            writer.writeUTF8(field)
            return
        }

        writer.writeU8(Self.quote)
        for byte in field.utf8 {
            if byte == Self.quote {
                writer.writeU8(Self.quote)
            }
            writer.writeU8(byte)
        }
        writer.writeU8(Self.quote)
    }
}
