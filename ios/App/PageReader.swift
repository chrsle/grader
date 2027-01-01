import CoreGraphics
import Foundation
import GraderCore
import ImageIO
import Vision

/// Turns photos of pages into text. All of it happens on this iPhone.
enum PageReader {
    struct NotAPhoto: Error {}

    static func text(in pages: [Data]) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            try pages.map(read).filter { !$0.isEmpty }.joined(separator: "\n")
        }.value
    }

    private static func read(_ page: Data) throws -> String {
        guard let source = CGImageSourceCreateWithData(page as CFData, nil), CGImageSourceGetCount(source) > 0 else { throw NotAPhoto() }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let orientation = (properties?[kCGImagePropertyOrientation] as? NSNumber)
            .flatMap { CGImagePropertyOrientation(rawValue: $0.uint32Value) } ?? .up

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        // The default skips anything under a 32nd of the page, which is most handwriting.
        request.minimumTextHeight = 0.01
        // Language correction turns sums into words.
        request.usesLanguageCorrection = false
        #if targetEnvironment(simulator)
        request.usesCPUOnly = true
        #endif
        try VNImageRequestHandler(data: page, orientation: orientation).perform([request])
        return TextRows.join((request.results ?? []).compactMap { found in
            guard let text = found.topCandidates(1).first?.string else { return nil }
            let box = found.boundingBox // measured from the bottom of the page
            return TextBox(text: text, x: box.minX, y: 1 - box.maxY, height: box.height)
        })
    }
}
