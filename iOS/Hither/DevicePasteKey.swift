import Shared
import UIKit
import UniformTypeIdentifiers

/// The system paste control receives the tap and supplies just the items the user chose to paste.
/// Keep the source label behind the control so the entire key, including the label, is tappable.
final class DevicePasteKey: UIView {
    var onPaste: (NSItemProvider) -> Void = { _ in }
    private let source = UILabel()

    init() {
        super.init(frame: .zero)
        pasteConfiguration = UIPasteConfiguration(acceptableTypeIdentifiers: [
            UTType.plainText.identifier, UTType.url.identifier, UTType.image.identifier
        ])
        backgroundColor = .tertiarySystemFill
        layer.cornerRadius = 14
        layer.cornerCurve = .continuous
        let device = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        source.text = device
        source.font = .systemFont(ofSize: 13, weight: .medium)
        source.textAlignment = .center
        source.isAccessibilityElement = false
        addSubview(source)

        let config = UIPasteControl.Configuration()
        config.displayMode = .iconOnly
        config.baseBackgroundColor = .clear
        config.baseForegroundColor = .systemBlue
        let paste = UIPasteControl(configuration: config)
        paste.target = self
        paste.accessibilityLabel = "Paste from \(device)"
        paste.frame = bounds
        paste.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(paste)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        source.isHidden = bounds.height < 58
        source.frame = CGRect(x: 0, y: bounds.midY + 11, width: bounds.width, height: 16)
    }

    override func paste(itemProviders: [NSItemProvider]) {
        if let item = itemProviders.first { onPaste(item) }
    }

    /// Load just one representation. In particular, never turn a multiline paste into Return keystrokes.
    static func load(_ item: NSItemProvider, completion: @escaping (Clip?) -> Void) {
        func finish(_ type: String, _ data: Data?) {
            let clip = data.map { Clip([(type, $0)]) }
            DispatchQueue.main.async { completion(clip) }
        }
        if item.canLoadObject(ofClass: UIImage.self) {
            item.loadObject(ofClass: UIImage.self) { object, _ in
                guard let image = object as? UIImage else { return finish(Clip.png, nil) }
                if let png = image.pngData(), png.count <= Clip.limit { finish(Clip.png, png) }
                else { finish(Clip.jpeg, image.jpegData(compressionQuality: 0.9)) }
            }
        } else if item.canLoadObject(ofClass: NSURL.self), !item.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            item.loadObject(ofClass: NSURL.self) { object, _ in
                finish(Clip.plainText, (object as? URL).map { Data($0.absoluteString.utf8) })
            }
        } else {
            item.loadObject(ofClass: NSString.self) { object, _ in
                finish(Clip.plainText, (object as? String).map { Data($0.utf8) })
            }
        }
    }
}
