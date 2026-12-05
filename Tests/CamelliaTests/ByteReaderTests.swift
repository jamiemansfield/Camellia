import Testing
@testable import Camellia

@Test func lengthIsIndependentOfCursor() throws {
    let bytes: [UInt8] = [1, 2, 3, 4]
    var reader = ByteReader(bytes.span)

    #expect(reader.length == 4)

    try reader.advance(3)

    #expect(reader.length == 4)
    #expect(reader.remaining == 1)
}

@Test func remainingBytesTracksCursorWithoutConsuming() throws {
    let bytes: [UInt8] = [10, 20, 30]
    var reader = ByteReader(bytes.span)

    let initial = reader.remainingBytes
    #expect(initial.count == 3)
    #expect(initial[0] == 10)
    #expect(initial[1] == 20)
    #expect(initial[2] == 30)
    #expect(reader.index == 0)

    try reader.advance(2)

    let remaining = reader.remainingBytes
    #expect(remaining.count == 1)
    #expect(remaining[0] == 30)
    #expect(reader.index == 2)

    try reader.advance()

    let empty = reader.remainingBytes
    let isEmpty = empty.isEmpty
    #expect(isEmpty)
    #expect(reader.index == 3)
}

@Test func readsIntegersInBothByteOrders() throws {
    let bytes: [UInt8] = [
        0x34, 0x12,
        0x12, 0x34, 0x56, 0x78,
        0xef, 0xcd, 0xab, 0x89, 0x67, 0x45, 0x23, 0x01,
    ]
    var reader = ByteReader(bytes.span)

    #expect(try reader.readU16(endian: .little) == 0x1234)
    #expect(try reader.readU32(endian: .big) == 0x12345678)
    #expect(try reader.readU64(endian: .little) == 0x0123456789abcdef)

    let reachedEnd = reader.isAtEnd
    #expect(reachedEnd)
}

@Test func readsSignedIntegerBitPatterns() throws {
    let bytes: [UInt8] = [
        0xff,
        0xff, 0xfe,
        0x00, 0x00, 0x00, 0x80,
        0xfe, 0xfd, 0xfc, 0xfb, 0xfa, 0xf9, 0xf8, 0xf8,
    ]
    var reader = ByteReader(bytes.span)

    #expect(try reader.readI8() == -1)
    #expect(try reader.readI16(endian: .big) == -2)
    #expect(try reader.readI32(endian: .little) == .min)
    #expect(try reader.readI64(endian: .big) == -0x0102030405060708)
}

@Test func reportsEOFWithoutMovingCursor() throws {
    let bytes: [UInt8] = [1, 2, 3]
    var reader = ByteReader(bytes.span)

    #expect(throws: ByteReaderError.endOfInput(requested: 4, remaining: 3)) {
        try reader.readU32(endian: .big)
    }
    #expect(reader.index == 0)

    try reader.advance(2)

    #expect(throws: ByteReaderError.endOfInput(requested: 2, remaining: 1)) {
        try reader.advance(2)
    }
    #expect(reader.index == 2)

    _ = try reader.readU8()

    #expect(throws: ByteReaderError.endOfInput(requested: 1, remaining: 0)) {
        try reader.readU8()
    }
}

@Test func handlesZeroAndNegativeCounts() throws {
    let bytes: [UInt8] = [7]
    var reader = ByteReader(bytes.span)

    try reader.advance(0)
    let empty = try reader.readBytes(count: 0)
    let isEmpty = empty.isEmpty

    #expect(isEmpty)
    #expect(reader.index == 0)
    #expect(throws: ByteReaderError.negativeCount(-1)) { try reader.advance(-1) }
    #expect(throws: ByteReaderError.negativeCount(-2)) {
        _ = try reader.readBytes(count: -2)
    }
}

@Test func peeksUsingRelativeOffsets() throws {
    let bytes: [UInt8] = [10, 20, 30]
    var reader = ByteReader(bytes.span)

    #expect(reader.peekU8() == 10)
    #expect(reader.peekU8(offset: 2) == 30)
    #expect(reader.peekU8(offset: -1) == nil)
    #expect(reader.peekU8(offset: 3) == nil)
    #expect(reader.peekU8(offset: .max) == nil)

    try reader.advance()

    #expect(reader.peekU8() == 20)
}

@Test func peeksSignedBytesAndRejectsInvalidOffsets() throws {
    let bytes: [UInt8] = [0x7f, 0x80, 0xff]
    var reader = ByteReader(bytes.span)

    #expect(reader.peekI8() == 127)
    #expect(reader.peekI8(offset: 1) == -128)
    #expect(reader.peekI8(offset: 2) == -1)
    #expect(reader.peekI8(offset: -1) == nil)
    #expect(reader.peekI8(offset: 3) == nil)
    #expect(reader.peekI8(offset: .max) == nil)

    try reader.advance(2)

    #expect(reader.peekI8() == -1)
    #expect(reader.peekI8(offset: 1) == nil)
}

@Test func expectsUnsignedByteWithoutAdvancingOnMismatch() throws {
    let bytes: [UInt8] = [0x12, 0x34]
    var reader = ByteReader(bytes.span)

    try reader.expectU8(0x12)

    #expect(reader.index == 1)
    #expect(throws: ByteReaderError.byteMismatch(expected: 0xff, actual: 0x34)) {
        try reader.expectU8(0xff)
    }
    #expect(reader.index == 1)

    try reader.expectU8(0x34)

    #expect(reader.index == 2)
}

@Test func expectsSignedByteWithoutAdvancingOnMismatch() throws {
    let bytes: [UInt8] = [0xff, 0x80]
    var reader = ByteReader(bytes.span)

    try reader.expectI8(-1)

    #expect(reader.index == 1)
    #expect(throws: ByteReaderError.byteMismatch(expected: 0x7f, actual: 0x80)) {
        try reader.expectI8(127)
    }
    #expect(reader.index == 1)

    try reader.expectI8(-128)

    #expect(reader.index == 2)
}

@Test func expectationsReportEOF() throws {
    let bytes: [UInt8] = []
    var reader = ByteReader(bytes.span)

    #expect(throws: ByteReaderError.endOfInput(requested: 1, remaining: 0)) {
        try reader.expectU8(0)
    }
    #expect(throws: ByteReaderError.endOfInput(requested: 1, remaining: 0)) {
        try reader.expectI8(0)
    }
    #expect(reader.index == 0)
}

@Test func readBytesReturnsBorrowedSliceAndAdvances() throws {
    let bytes: [UInt8] = [1, 2, 3, 4]
    var reader = ByteReader(bytes.span)

    try reader.advance()
    let slice = try reader.readBytes(count: 2)

    #expect(slice.count == 2)
    #expect(slice[0] == 2)
    #expect(slice[1] == 3)
    #expect(reader.index == 3)
    #expect(reader.remaining == 1)

    let hasRemaining = reader.hasRemaining
    #expect(hasRemaining)
}

@Test func readBytesWhileMatchesEntireRemainingInput() {
    let bytes: [UInt8] = [1, 2, 3]
    var reader = ByteReader(bytes.span)

    let matched = reader.readBytes(while: { $0 < 4 })

    #expect(matched.count == 3)
    #expect(matched[0] == 1)
    #expect(matched[1] == 2)
    #expect(matched[2] == 3)
    #expect(reader.index == 3)
}

@Test func readBytesWhileStopsBeforeFirstNonmatchingByte() throws {
    let bytes: [UInt8] = [1, 2, 10, 3]
    var reader = ByteReader(bytes.span)

    let matched = reader.readBytes(while: { $0 < 10 })

    #expect(matched.count == 2)
    #expect(matched[0] == 1)
    #expect(matched[1] == 2)
    #expect(reader.index == 2)
    #expect(try reader.readU8() == 10)
    #expect(reader.index == 3)
}

@Test func readBytesWhileReturnsEmptyWithoutInitialMatch() throws {
    let bytes: [UInt8] = [10, 1, 2]
    var reader = ByteReader(bytes.span)

    let matched = reader.readBytes(while: { $0 < 10 })
    let isEmpty = matched.isEmpty

    #expect(isEmpty)
    #expect(reader.index == 0)
    #expect(try reader.readU8() == 10)
    #expect(reader.index == 1)
}

@Test func readBytesWhileReturnsEmptyAtEnd() {
    let bytes: [UInt8] = []
    var reader = ByteReader(bytes.span)

    let matched = reader.readBytes(while: { _ in true })
    let isEmpty = matched.isEmpty

    #expect(isEmpty)
    #expect(reader.index == 0)
}

@Test func readBytesWhileStartsAtCurrentCursor() throws {
    let bytes: [UInt8] = [0, 1, 2, 10]
    var reader = ByteReader(bytes.span)
    try reader.advance()

    let matched = reader.readBytes(while: { $0 < 10 })

    #expect(matched.count == 2)
    #expect(matched[0] == 1)
    #expect(matched[1] == 2)
    #expect(reader.index == 3)
    #expect(try reader.readU8() == 10)
    #expect(reader.index == 4)
}

@Test func readsIndividualLineEndingConventions() throws {
    let bytes = Array("lf\ncrlf\r\ncr\r".utf8)
    var reader = ByteReader(bytes.span)

    let lf = try reader.readLine()
    #expect(lf.count == 2)
    #expect(lf[0] == 0x6c)
    #expect(lf[1] == 0x66)
    #expect(reader.index == 3)

    let crlf = try reader.readLine()
    #expect(crlf.count == 4)
    #expect(crlf[0] == 0x63)
    #expect(crlf[3] == 0x66)
    #expect(reader.index == 9)

    let cr = try reader.readLine()
    #expect(cr.count == 2)
    #expect(cr[0] == 0x63)
    #expect(cr[1] == 0x72)
    #expect(reader.index == bytes.count)
    #expect(throws: ByteReaderError.endOfInput(requested: 1, remaining: 0)) {
        _ = try reader.readLine()
    }
}

@Test func readsMixedLineEndingsAndFinalUnterminatedLine() throws {
    let bytes = Array("one\ntwo\r\nthree\rfour".utf8)
    var reader = ByteReader(bytes.span)

    let one = try reader.readLine()
    #expect(one.count == 3)
    #expect(one[0] == 0x6f)
    #expect(one[2] == 0x65)
    #expect(reader.index == 4)
    let two = try reader.readLine()
    #expect(two.count == 3)
    #expect(two[0] == 0x74)
    #expect(two[2] == 0x6f)
    #expect(reader.index == 9)
    let three = try reader.readLine()
    #expect(three.count == 5)
    #expect(three[0] == 0x74)
    #expect(three[4] == 0x65)
    #expect(reader.index == 15)
    let four = try reader.readLine()
    #expect(four.count == 4)
    #expect(four[0] == 0x66)
    #expect(four[3] == 0x72)
    #expect(reader.index == bytes.count)
    #expect(throws: ByteReaderError.endOfInput(requested: 1, remaining: 0)) {
        _ = try reader.readLine()
    }
}

@Test func readLineHandlesEmptyInputAndSingleLines() throws {
    let emptyBytes: [UInt8] = []
    var emptyReader = ByteReader(emptyBytes.span)
    #expect(throws: ByteReaderError.endOfInput(requested: 1, remaining: 0)) {
        _ = try emptyReader.readLine()
    }
    #expect(emptyReader.index == 0)

    let unterminatedBytes = Array("line".utf8)
    var unterminatedReader = ByteReader(unterminatedBytes.span)
    let unterminated = try unterminatedReader.readLine()
    #expect(unterminated.count == 4)
    #expect(unterminated[0] == 0x6c)
    #expect(unterminated[3] == 0x65)
    #expect(unterminatedReader.index == unterminatedBytes.count)
    #expect(throws: ByteReaderError.endOfInput(requested: 1, remaining: 0)) {
        _ = try unterminatedReader.readLine()
    }

    let terminatedBytes = Array("line\n".utf8)
    var terminatedReader = ByteReader(terminatedBytes.span)
    let terminated = try terminatedReader.readLine()
    #expect(terminated.count == 4)
    #expect(terminated[0] == 0x6c)
    #expect(terminated[3] == 0x65)
    #expect(terminatedReader.index == terminatedBytes.count)
    #expect(throws: ByteReaderError.endOfInput(requested: 1, remaining: 0)) {
        _ = try terminatedReader.readLine()
    }
}

@Test func readLineHandlesEmptyLinesAndLeadingEmptyLine() throws {
    let bytes = Array("\n\r\n\rvalue".utf8)
    var reader = ByteReader(bytes.span)

    let first = try reader.readLine()
    let firstIsEmpty = first.isEmpty
    #expect(firstIsEmpty)
    #expect(reader.index == 1)

    let second = try reader.readLine()
    let secondIsEmpty = second.isEmpty
    #expect(secondIsEmpty)
    #expect(reader.index == 3)

    let third = try reader.readLine()
    let thirdIsEmpty = third.isEmpty
    #expect(thirdIsEmpty)
    #expect(reader.index == 4)

    let value = try reader.readLine()
    #expect(value.count == 5)
    #expect(value[0] == 0x76)
    #expect(value[4] == 0x65)
    #expect(reader.index == bytes.count)
    #expect(throws: ByteReaderError.endOfInput(requested: 1, remaining: 0)) {
        _ = try reader.readLine()
    }
}

@Test func readLineConsumesCRLFAsOneTerminatorAndContinuesReadingBytes() throws {
    let bytes = Array("\r\nnext\r\nZ".utf8)
    var reader = ByteReader(bytes.span)

    let empty = try reader.readLine()
    let isEmpty = empty.isEmpty
    #expect(isEmpty)
    #expect(reader.index == 2)

    let next = try reader.readLine()
    #expect(next.count == 4)
    #expect(next[0] == 0x6e)
    #expect(next[3] == 0x74)
    #expect(reader.index == 8)
    #expect(try reader.readU8() == 0x5a)
    #expect(reader.index == bytes.count)
}

@Test func slicesAbsoluteRangesWithoutMovingCursor() throws {
    let bytes: [UInt8] = [10, 20, 30, 40, 50]
    var reader = ByteReader(bytes.span)
    try reader.advance(2)

    let beforeCursor = try reader.slice(0..<2)
    #expect(beforeCursor.count == 2)
    #expect(beforeCursor[0] == 10)
    #expect(beforeCursor[1] == 20)

    let afterCursor = try reader.slice(3..<5)
    #expect(afterCursor.count == 2)
    #expect(afterCursor[0] == 40)
    #expect(afterCursor[1] == 50)
    #expect(reader.index == 2)
}

@Test func rejectsInvalidAbsoluteSlices() {
    let bytes: [UInt8] = [1, 2, 3]
    let reader = ByteReader(bytes.span)

    #expect(throws: ByteReaderError.invalidRange(-1..<1, length: 3)) {
        _ = try reader.slice(-1..<1)
    }
    #expect(throws: ByteReaderError.invalidRange(1..<4, length: 3)) {
        _ = try reader.slice(1..<4)
    }
}

@Test func readsUTF8AndConsumesBytes() throws {
    let bytes = Array("hello, 🌍".utf8)
    var reader = ByteReader(bytes.span)

    #expect(try reader.readUTF8(count: bytes.count) == "hello, 🌍")
    let reachedEnd = reader.isAtEnd
    #expect(reachedEnd)
}

@Test func readUTF8WhileReadsUntilDelimiterAndLeavesDelimiterUnconsumed() throws {
    let bytes = Array("hello:world".utf8)
    var reader = ByteReader(bytes.span)

    let result = reader.readUTF8(while: { $0 != UInt8(ascii: ":") })
    #expect(result == "hello")
    #expect(reader.index == 5)
    #expect(try reader.readU8() == UInt8(ascii: ":"))
}

@Test func readUTF8WhileReadsUntilEndOfInput() {
    let bytes = Array("hello".utf8)
    var reader = ByteReader(bytes.span)

    let result = reader.readUTF8(while: { _ in true })
    #expect(result == "hello")
    let reachedEnd = reader.isAtEnd
    #expect(reachedEnd)
}

@Test func readUTF8WhileReturnsEmptyOnImmediateFailure() throws {
    let bytes = Array(":hello".utf8)
    var reader = ByteReader(bytes.span)

    let result = reader.readUTF8(while: { $0 != UInt8(ascii: ":") })
    #expect(result == "")
    #expect(reader.index == 0)
    #expect(try reader.readU8() == UInt8(ascii: ":"))
}

@Test func readUTF8WhileReturnsEmptyOnEmptyInput() {
    let bytes: [UInt8] = []
    var reader = ByteReader(bytes.span)

    let result = reader.readUTF8(while: { _ in true })
    #expect(result == "")
    let reachedEnd = reader.isAtEnd
    #expect(reachedEnd)
}

@Test func readUTF8WhileDecodesMultibyteCharacters() throws {
    let bytes = Array("héllo 🌍!rest".utf8)
    var reader = ByteReader(bytes.span)

    let result = reader.readUTF8(while: { $0 != UInt8(ascii: "!") })
    #expect(result == "héllo 🌍")
    #expect(try reader.readU8() == UInt8(ascii: "!"))
}

@Test func readUTF8WhileReplacesMalformedUTF8() throws {
    let bytes: [UInt8] = [0x61, 0xFF, 0x62, UInt8(ascii: ":"), 0x63]
    var reader = ByteReader(bytes.span)

    let result = reader.readUTF8(while: { $0 != UInt8(ascii: ":") })
    #expect(result == "a\u{FFFD}b")
    #expect(reader.index == 3)
    #expect(try reader.readU8() == UInt8(ascii: ":"))
}

@Test func matchesAndConsumesUTF8WithoutAdvancingOnFailure() {
    let bytes = Array("FD payload".utf8)
    var reader = ByteReader(bytes.span)

    let matchedPrefix = reader.match("FD ")
    #expect(matchedPrefix)
    #expect(reader.index == 3)
    let matchedWrong = reader.match("wrong")
    #expect(!matchedWrong)
    #expect(reader.index == 3)
}

@Test func expectsUTF8WithoutAdvancingOnMismatch() throws {
    let bytes = Array("FD payload".utf8)
    var reader = ByteReader(bytes.span)

    try reader.expect("FD ")
    #expect(reader.index == 3)
    #expect(throws: ByteReaderError.byteMismatch(expected: 0x77, actual: 0x70)) {
        try reader.expect("wrong")
    }
    #expect(reader.index == 3)
}
