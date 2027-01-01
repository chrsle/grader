import GraderCore
import UIKit
import XCTest
@testable import Grader

/// Real text recognition, on pages drawn here.
@MainActor
final class PageReaderTests: XCTestCase {
    private let lines = ["1. 3 + 4 = 7", "2. 12 x 5 = 60", "3. 48 / 6 = 8"]

    func testReadsAnswersOffAPage() async throws {
        let text = try await PageReader.text(in: [Demo.photo(of: lines)])
        XCTAssertEqual(QuestionParser.parse(text).map(\.answer), ["7", "60", "8"], "read: \(text)")
    }

    /// iPhone photos are stored sideways, with a note saying which way is up.
    func testReadsASidewaysPhoto() async throws {
        let upright = try XCTUnwrap(UIImage(data: Demo.photo(of: lines)))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let turned = UIGraphicsImageRenderer(size: CGSize(width: upright.size.height, height: upright.size.width), format: format).image { context in
            // A quarter turn left, which the .right orientation undoes.
            context.cgContext.translateBy(x: 0, y: upright.size.width)
            context.cgContext.rotate(by: -.pi / 2)
            upright.draw(at: .zero)
        }
        let photo = UIImage(cgImage: try XCTUnwrap(turned.cgImage), scale: 1, orientation: .right)
        let text = try await PageReader.text(in: [try XCTUnwrap(photo.jpegData(compressionQuality: 0.9))])
        XCTAssertEqual(QuestionParser.parse(text).map(\.answer), ["7", "60", "8"], "read: \(text)")
    }

    func testRefusesAFileThatIsNotAPhoto() async {
        do {
            _ = try await PageReader.text(in: [Data("hello".utf8)])
            XCTFail("should have thrown")
        } catch {}
    }
}
