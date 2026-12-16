import Cocoa
import UniformTypeIdentifiers

/// Share extension. It shows no interface: it hands the PDF to the PrintShare
/// app and closes at once, so the app you are sharing from is never blocked.
@objc(ShareViewController)
final class ShareViewController: NSViewController {

    override var nibName: NSNib.Name? { nil }

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 1, height: 1))
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let pdfType = UTType.pdf.identifier
        let fileType = UTType.fileURL.identifier

        let providers = (extensionContext?.inputItems as? [NSExtensionItem])?
            .flatMap { $0.attachments ?? [] } ?? []

        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(pdfType) }) {
            provider.loadDataRepresentation(forTypeIdentifier: pdfType) { data, _ in
                DispatchQueue.main.async { self.handOff(data) }
            }
        } else if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(fileType) }) {
            provider.loadItem(forTypeIdentifier: fileType, options: nil) { item, _ in
                var data: Data?
                if let url = item as? URL {
                    data = try? Data(contentsOf: url)
                } else if let raw = item as? Data,
                          let url = URL(dataRepresentation: raw, relativeTo: nil) {
                    data = try? Data(contentsOf: url)
                }
                DispatchQueue.main.async { self.handOff(data) }
            }
        } else {
            finish()
        }
    }

    private func handOff(_ data: Data?) {
        defer { finish() }
        guard let data, !data.isEmpty,
              let name = HandOff.writePrivateFile(data),
              let url = HandOff.url(forFileName: name) else { return }
        // Close the Share menu at once (staying open longer makes macOS dim the
        // window), and launch PrintShare without bringing it to the front: it
        // activates itself once, when the print dialog appears.
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        NSWorkspace.shared.open(url, configuration: configuration, completionHandler: nil)
    }

    private var finished = false

    private func finish() {
        guard !finished else { return }
        finished = true
        extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
    }
}
