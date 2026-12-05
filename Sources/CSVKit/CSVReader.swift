import Camellia

/// A non-escapable, RFC 4180-style CSV reader backed by `ByteReader`.
///
/// LF and CRLF terminate records. Standalone CR bytes are valid only within quoted
/// fields. Blank lines (`\n` or `\r\n`) are parsed as a single-field record
/// containing an empty string (`[""]`).
public struct CSVReader: ~Escapable {
    private var reader: ByteReader
    private let delimiter: UInt8

    private static let quote = UInt8(ascii: "\"")
    private static let cr = UInt8(ascii: "\r")
    private static let lf = UInt8(ascii: "\n")

    /// Creates a CSV reader over `source` using `delimiter`.
    @_lifetime(copy source)
    public init(
        _ source: Span<UInt8>,
        delimiter: UInt8 = UInt8(ascii: ",")
    ) {
        validateCSVDelimiter(delimiter)
        self.reader = ByteReader(source)
        self.delimiter = delimiter
    }

    /// The current zero-based byte offset in the input.
    public var index: Int {
        reader.index
    }

    /// Whether unread input remains.
    public var hasRemaining: Bool {
        reader.hasRemaining
    }

    /// Whether the reader has reached the end of input.
    public var isAtEnd: Bool {
        reader.isAtEnd
    }

    /// Reads the next CSV record.
    public mutating func readRecord() throws(CSVReaderError) -> [String] {
        guard !reader.isAtEnd else {
            throw .endOfInput
        }

        var fields: [String] = []

        while true {
            let field = if reader.peekU8() == Self.quote {
                try readQuotedField()
            } else {
                try readUnquotedField()
            }
            fields.append(field)

            if reader.peekU8() == delimiter {
                try! reader.advance()
                continue
            }

            if reader.match("\r\n") || reader.match("\n") {
                return fields
            }

            if reader.isAtEnd {
                return fields
            }

            preconditionFailure("CSV field reader stopped before a valid boundary")
        }
    }

    private mutating func readUnquotedField() throws(CSVReaderError) -> String {
        let result = reader.readUTF8 { byte in
            byte != delimiter && byte != Self.quote && byte != Self.lf && byte != Self.cr
        }

        switch reader.peekU8() {
        case Self.quote:
            throw .unexpectedQuote(offset: reader.index)
        case Self.cr where reader.peekU8(offset: 1) != Self.lf:
            throw .unexpectedCarriageReturn(offset: reader.index)
        default:
            return result
        }
    }

    private mutating func readQuotedField() throws(CSVReaderError) -> String {
        let openingOffset = reader.index
        try! reader.expectU8(Self.quote)

        var result = reader.readUTF8 { $0 != Self.quote }

        while true {
            guard !reader.isAtEnd else {
                throw .unterminatedQuotedField(offset: openingOffset)
            }

            // Consume the quote we stopped at.
            try! reader.advance()

            if reader.peekU8() == Self.quote {
                try! reader.advance()
                result.append("\"")
                result += reader.readUTF8 { $0 != Self.quote }
                continue
            }

            // Closing quote reached; verify the following byte is a valid boundary.
            if let next = reader.peekU8() {
                if next == Self.cr && reader.peekU8(offset: 1) != Self.lf {
                    throw .unexpectedCarriageReturn(offset: reader.index)
                }

                let isCRLF = next == Self.cr
                if next != delimiter && next != Self.lf && !isCRLF {
                    throw .unexpectedByteAfterQuote(byte: next, offset: reader.index)
                }
            }

            return result
        }
    }
}
