/// Line ending sequence used when writing CSV records.
public enum CSVLineEnding: Sendable {
    /// Unix line feed (`\n`).
    case lf
    /// Windows carriage return + line feed (`\r\n`).
    case crlf
}

internal func validateCSVDelimiter(_ delimiter: UInt8) {
    precondition(delimiter < 0x80, "CSV delimiter must be an ASCII byte")
    precondition(delimiter != 0x00, "CSV delimiter must not be NUL")
    precondition(delimiter != UInt8(ascii: "\""), "CSV delimiter must not be a double quote")
    precondition(delimiter != UInt8(ascii: "\r"), "CSV delimiter must not be CR")
    precondition(delimiter != UInt8(ascii: "\n"), "CSV delimiter must not be LF")
}
