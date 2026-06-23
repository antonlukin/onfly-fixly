import XCTest
@testable import onfly_fixly

final class ParsingTests: XCTestCase {
    func testParseContentExtractsMessage() throws {
        let json = """
        {"choices":[{"message":{"role":"assistant","content":"Hello, world."}}]}
        """.data(using: .utf8)!
        let content = try OpenAIClient.parseContent(from: json)
        XCTAssertEqual(content, "Hello, world.")
    }

    func testParseContentEmptyChoicesThrows() {
        let json = #"{"choices":[]}"#.data(using: .utf8)!
        XCTAssertThrowsError(try OpenAIClient.parseContent(from: json))
    }

    func testParseErrorMessage() {
        let json = """
        {"error":{"message":"Invalid API key","type":"auth"}}
        """.data(using: .utf8)!
        XCTAssertEqual(OpenAIClient.parseErrorMessage(from: json), "Invalid API key")
    }

    func testTransferEdgeWhitespacePreservesLeadingAndTrailing() {
        let original = "  hello wrld \n"
        let corrected = "Hello world"
        let result = TextActionPipeline.transferEdgeWhitespace(from: original, to: corrected)
        XCTAssertEqual(result, "  Hello world \n")
    }

    func testTransferEdgeWhitespaceNoEdges() {
        let result = TextActionPipeline.transferEdgeWhitespace(from: "hi", to: "Hi")
        XCTAssertEqual(result, "Hi")
    }
}
