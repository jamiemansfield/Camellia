import Testing
@testable import CSVKit

struct CSVWriterTests {
    @Test func writesBasicCSV() {
        var writer = CSVWriter()
        writer.writeRecord(["name", "age", "city"])
        writer.writeRecord(["Alice", "30", "London"])

        #expect(writer.string == "name,age,city\nAlice,30,London\n")
    }

    @Test func roundTripsSingleEmptyFieldRecord() throws {
        var writer = CSVWriter()
        writer.writeRecord([""])
        writer.writeRecord(["a"])
        #expect(writer.string == "\na\n")

        let bytes = writer.bytes
        var reader = CSVReader(bytes.span)
        #expect(try reader.readRecord() == [""])
        #expect(try reader.readRecord() == ["a"])
        #expect(reader.isAtEnd == true)
    }

    @Test(arguments: [CSVLineEnding.lf, .crlf])
    func writesZeroFieldRecords(lineEnding: CSVLineEnding) {
        var writer = CSVWriter(lineEnding: lineEnding)
        writer.writeRecord([])

        switch lineEnding {
        case .lf:
            #expect(writer.string == "\n")
        case .crlf:
            #expect(writer.string == "\r\n")
        }
    }

    @Test func writesMultipleConsecutiveEmptyAndSingleEmptyFieldRecords() throws {
        var writer = CSVWriter()
        writer.writeRecord([])
        writer.writeRecord([])
        writer.writeRecord([""])
        #expect(writer.string == "\n\n\n")

        let bytes = writer.bytes
        var reader = CSVReader(bytes.span)
        #expect(try reader.readRecord() == [""])
        #expect(try reader.readRecord() == [""])
        #expect(try reader.readRecord() == [""])
        #expect(reader.isAtEnd == true)
    }

    @Test func preservesWhitespaceAndEmbeddedCRLF() throws {
        var writer = CSVWriter(lineEnding: .crlf)
        writer.writeRecord(["  spaced  ", "a\r\nb", "\tindented"])
        #expect(writer.string == "  spaced  ,\"a\r\nb\",\tindented\r\n")

        let bytes = writer.bytes
        var reader = CSVReader(bytes.span)
        #expect(try reader.readRecord() == ["  spaced  ", "a\r\nb", "\tindented"])
        #expect(reader.isAtEnd == true)
    }

    @Test func preservesStandaloneCRWithinQuotedFields() throws {
        var writer = CSVWriter()
        writer.writeRecord(["a\rb", "c"])
        #expect(writer.string == "\"a\rb\",c\n")

        let quotedBytes = writer.bytes
        var quotedReader = CSVReader(quotedBytes.span)
        #expect(try quotedReader.readRecord() == ["a\rb", "c"])
        #expect(quotedReader.isAtEnd == true)
    }

    @Test func roundTripsFieldsContainingCarriageReturns() throws {
        let records = [["standalone\rCR", "LF\ninside", "CRLF\r\ninside"]]
        var writer = CSVWriter()
        writer.writeRecord(records[0])

        let bytes = writer.bytes
        var reader = CSVReader(bytes.span)
        #expect(try reader.readRecord() == records[0])
        #expect(reader.isAtEnd == true)
    }

    @Test func handlesUnicodeAndMultibyteUTF8() throws {
        var writer = CSVWriter()
        writer.writeRecord(["héllo", "🌍,🚀", "日本語"])

        let bytes = writer.bytes
        var reader = CSVReader(bytes.span)
        #expect(try reader.readRecord() == ["héllo", "🌍,🚀", "日本語"])
        #expect(reader.isAtEnd == true)
    }

    @Test func supportsCustomDelimiters() throws {
        for delimiter in [UInt8(ascii: "\t"), UInt8(ascii: ";")] {
            var writer = CSVWriter(delimiter: delimiter)
            writer.writeRecord(["a", "b,c", "d"])

            let bytes = writer.bytes
            var reader = CSVReader(bytes.span, delimiter: delimiter)
            #expect(try reader.readRecord() == ["a", "b,c", "d"])
            #expect(reader.isAtEnd == true)
        }
    }

    @Test func roundTripsComplexRecords() throws {
        let records: [[String]] = [
            ["id", "notes", "tags"],
            ["1", "line1\nline2", "a,b"],
            ["2", "said \"hello\"", ""],
            [""],
            ["3", "  leading and trailing  ", "🌍"],
        ]

        var writer = CSVWriter(lineEnding: .crlf)
        for record in records {
            writer.writeRecord(record)
        }

        let bytes = writer.bytes
        var reader = CSVReader(bytes.span)
        var decoded: [[String]] = []
        while reader.hasRemaining {
            decoded.append(try reader.readRecord())
        }

        #expect(decoded == records)
    }

    @Test func roundTripsDeterministicFieldCorpus() throws {
        let fields = [
            "", "plain", ",", "a,b", "\"", "said \"hello\"",
            " leading", "trailing ", "\t", "line\nfeed", "carriage\rreturn",
            "windows\r\nline", "é", "日本語", "🌍",
        ]

        var records: [[String]] = []
        for index in fields.indices {
            records.append([fields[index]])
            records.append([fields[index], fields[(index + 1) % fields.count]])
        }

        var writer = CSVWriter()
        for record in records {
            writer.writeRecord(record)
        }

        let bytes = writer.bytes
        var reader = CSVReader(bytes.span)
        var decoded: [[String]] = []
        while reader.hasRemaining {
            decoded.append(try reader.readRecord())
        }

        #expect(decoded == records)
    }

    @Test func readWriteRereadPreservesLogicalRecords() throws {
        let contents = "\"a\",\"b\"\r\n\"line\nfeed\",\"said \"\"hi\"\"\""
        var firstReader = CSVReader(contents.utf8.span)
        var records: [[String]] = []
        while firstReader.hasRemaining {
            records.append(try firstReader.readRecord())
        }

        var writer = CSVWriter()
        for record in records {
            writer.writeRecord(record)
        }

        let output = writer.bytes
        var secondReader = CSVReader(output.span)
        var reread: [[String]] = []
        while secondReader.hasRemaining {
            reread.append(try secondReader.readRecord())
        }

        #expect(reread == records)
    }
}
