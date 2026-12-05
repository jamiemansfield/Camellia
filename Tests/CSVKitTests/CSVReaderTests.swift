import Testing
@testable import CSVKit

struct CSVReaderTests {
    @Test func readsBasicCSV() throws {
        let contents = """
            name,age,city
            Alice,30,London
            Bob,25,Paris

            """
        var reader = CSVReader(contents.utf8.span)

        #expect(try reader.readRecord() == ["name", "age", "city"])
        #expect(try reader.readRecord() == ["Alice", "30", "London"])
        #expect(try reader.readRecord() == ["Bob", "25", "Paris"])
        #expect(reader.isAtEnd == true)
    }

    @Test func emptyInputAndRepeatedReadsThrowEndOfInput() {
        let contents = ""
        var reader = CSVReader(contents.utf8.span)

        #expect(throws: CSVReaderError.endOfInput) {
            _ = try reader.readRecord()
        }
        #expect(throws: CSVReaderError.endOfInput) {
            _ = try reader.readRecord()
        }
    }

    @Test func handlesEmptyFieldsAndBlankRecords() throws {
        let contents = """
            ,a,

            ,

            """
        var reader = CSVReader(contents.utf8.span)

        #expect(try reader.readRecord() == ["", "a", ""])
        #expect(try reader.readRecord() == [""])
        #expect(try reader.readRecord() == ["", ""])
        #expect(reader.isAtEnd == true)
    }

    @Test func handlesQuotedFieldsAndEscapedQuotes() throws {
        let contents = "\"hello\",\"she said \"\"hi\"\"\",\"\"\n"
        var reader = CSVReader(contents.utf8.span)

        #expect(try reader.readRecord() == ["hello", "she said \"hi\"", ""])
        #expect(reader.isAtEnd == true)
    }

    @Test func handlesEmbeddedDelimitersAndMultilineQuotedFields() throws {
        let contents = "\"a,b\",\"line1\nline2\",\"line1\r\nline2\"\n"
        var reader = CSVReader(contents.utf8.span)

        #expect(try reader.readRecord() == ["a,b", "line1\nline2", "line1\r\nline2"])
        #expect(reader.isAtEnd == true)
    }

    @Test func handlesLFAndCRLFRecordEndingsAndMissingFinalNewline() throws {
        let contents = "a,b\r\nc,d\ne,f"
        var reader = CSVReader(contents.utf8.span)

        #expect(try reader.readRecord() == ["a", "b"])
        #expect(try reader.readRecord() == ["c", "d"])
        #expect(try reader.readRecord() == ["e", "f"])
        #expect(reader.isAtEnd == true)
    }

    @Test func exposesCursorStateAndReadsFinalUnterminatedRecord() throws {
        let contents = "a,b\nc"
        var reader = CSVReader(contents.utf8.span)

        #expect(reader.index == 0)
        #expect(reader.hasRemaining == true)
        #expect(reader.isAtEnd == false)

        #expect(try reader.readRecord() == ["a", "b"])
        #expect(reader.index == 4)
        #expect(reader.hasRemaining == true)

        #expect(try reader.readRecord() == ["c"])
        #expect(reader.index == contents.utf8.count)
        #expect(reader.hasRemaining == false)
        #expect(reader.isAtEnd == true)

        #expect(throws: CSVReaderError.endOfInput) {
            _ = try reader.readRecord()
        }
        #expect(reader.index == contents.utf8.count)
    }

    @Test(arguments: [
        ("a\rb,c\n", 1),
        ("\ra,b\n", 0),
        ("a\r", 1),
    ])
    func rejectsStandaloneCRInUnquotedFields(input: String, offset: Int) {
        var reader = CSVReader(input.utf8.span)

        #expect(throws: CSVReaderError.unexpectedCarriageReturn(offset: offset)) {
            _ = try reader.readRecord()
        }
    }

    @Test func rejectsStandaloneCRImmediatelyAfterClosingQuote() {
        let contents = "\"a\"\rb\n"
        var reader = CSVReader(contents.utf8.span)

        #expect(throws: CSVReaderError.unexpectedCarriageReturn(offset: 3)) {
            _ = try reader.readRecord()
        }
    }

    @Test func replacesMalformedUTF8() throws {
        let bytes: [UInt8] = [0x61, 0xFF, 0x62, UInt8(ascii: ","), 0x63, UInt8(ascii: "\n")]
        var reader = CSVReader(bytes.span)

        #expect(try reader.readRecord() == ["a\u{FFFD}b", "c"])
        #expect(reader.isAtEnd == true)
    }

    @Test func handlesDifferingFieldCounts() throws {
        let contents = """
            a,b
            c,d,e
            f

            """
        var reader = CSVReader(contents.utf8.span)

        #expect(try reader.readRecord() == ["a", "b"])
        #expect(try reader.readRecord() == ["c", "d", "e"])
        #expect(try reader.readRecord() == ["f"])
        #expect(reader.isAtEnd == true)
    }

    @Test func reportsUnexpectedQuoteErrorWithOffset() {
        let contents = "a,b\"c,d\n"
        var reader = CSVReader(contents.utf8.span)

        #expect(throws: CSVReaderError.unexpectedQuote(offset: 3)) {
            _ = try reader.readRecord()
        }
    }

    @Test func reportsUnterminatedQuotedFieldErrorWithOpeningOffset() {
        let contents = "a,\"hello\nworld"
        var reader = CSVReader(contents.utf8.span)

        #expect(throws: CSVReaderError.unterminatedQuotedField(offset: 2)) {
            _ = try reader.readRecord()
        }
    }

    @Test func reportsUnexpectedByteAfterQuoteErrorWithOffset() {
        let contents = "\"hello\"x,b\n"
        var reader = CSVReader(contents.utf8.span)

        #expect(throws: CSVReaderError.unexpectedByteAfterQuote(byte: UInt8(ascii: "x"), offset: 7)) {
            _ = try reader.readRecord()
        }
    }
}
