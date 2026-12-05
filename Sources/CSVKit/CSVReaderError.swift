/// Errors thrown by `CSVReader` when parsing malformed CSV input.
public enum CSVReaderError: Error, Equatable, Sendable {
    /// An attempt was made to read a record at the end of input.
    case endOfInput
    /// A double quote was encountered inside an unquoted field at `offset`.
    case unexpectedQuote(offset: Int)
    /// A standalone carriage return was encountered outside a quoted field at `offset`.
    case unexpectedCarriageReturn(offset: Int)
    /// End of input was reached before a quoted field starting at `offset` was closed.
    case unterminatedQuotedField(offset: Int)
    /// An invalid byte was encountered immediately after a closing quote at `offset`.
    case unexpectedByteAfterQuote(byte: UInt8, offset: Int)
}
