import GraderCore
import PhotosUI
import SwiftUI
import VisionKit

/// Two ways to photograph a page, as rows of a form. Gives back the text on it.
struct PageButtons: View {
    /// For UI tests, which have no camera.
    var sample: [String] = []
    let onText: (String) -> Void

    @State private var isScanning = false
    @State private var photos: [PhotosPickerItem] = []
    @State private var isReading = false
    @State private var problem: String?

    var body: some View {
        if isReading {
            HStack(spacing: 12) {
                ProgressView()
                Text("Reading the page on this iPhone…")
            }
        } else {
            if VNDocumentCameraViewController.isSupported {
                Button { isScanning = true } label: {
                    Label("Scan with the camera", systemImage: "doc.viewfinder")
                }
                .fullScreenCover(isPresented: $isScanning) {
                    DocumentCamera { result in
                        isScanning = false
                        switch result {
                        case .success(let pages): if !pages.isEmpty { read { pages } }
                        case .failure: problem = "The camera didn't work. Check that Grader may use it in the Settings app, or choose a photo."
                        }
                    }
                    .ignoresSafeArea()
                }
            }
            photoButton
        }
        if let problem {
            Text(problem).foregroundStyle(Theme.red)
        }
    }

    @ViewBuilder private var photoButton: some View {
        let label = Label("Choose photos", systemImage: "photo.on.rectangle")
        #if DEBUG
        if Demo.shared != nil {
            Button { read { [Demo.photo(of: sample)] } } label: { label }
        } else {
            photosPicker(label)
        }
        #else
        photosPicker(label)
        #endif
    }

    private func photosPicker(_ label: Label<Text, Image>) -> some View {
        PhotosPicker(selection: $photos, maxSelectionCount: 5, selectionBehavior: .ordered, matching: .images) { label }
            .onChange(of: photos) { _, chosen in
                guard !chosen.isEmpty else { return }
                photos = []
                read {
                    var pages: [Data] = []
                    for photo in chosen {
                        guard let page = try await photo.loadTransferable(type: Data.self) else { throw PageReader.NotAPhoto() }
                        pages.append(page)
                    }
                    return pages
                }
            }
    }

    private func read(_ pages: @escaping @MainActor () async throws -> [Data]) {
        isReading = true
        problem = nil
        Task {
            defer { isReading = false }
            do {
                let text = try await PageReader.text(in: try await pages())
                if text.isEmpty {
                    problem = "No text was found. Try again with more light and the whole page in view."
                } else {
                    onText(text)
                }
            } catch {
                problem = "That photo couldn't be read. Try another one."
            }
        }
    }
}

/// The system's document scanner, which finds the page and straightens it.
private struct DocumentCamera: UIViewControllerRepresentable {
    /// The pages, or none when the person cancels.
    let onFinish: (Result<[Data], Error>) -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let camera = VNDocumentCameraViewController()
        camera.delegate = context.coordinator
        return camera
    }

    func updateUIViewController(_ camera: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    @MainActor
    final class Coordinator: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
        private let onFinish: (Result<[Data], Error>) -> Void

        init(onFinish: @escaping (Result<[Data], Error>) -> Void) {
            self.onFinish = onFinish
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            onFinish(.success((0..<scan.pageCount).compactMap { scan.imageOfPage(at: $0).jpegData(compressionQuality: 0.9) }))
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onFinish(.success([]))
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            onFinish(.failure(error))
        }
    }
}
