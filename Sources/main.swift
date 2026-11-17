import AppKit
import UniformTypeIdentifiers

// usage: Moodboard [--out board.png] [--title "summer"] photo1 photo2 ...
var args = Array(CommandLine.arguments.dropFirst())
func takeOption(_ name: String) -> String? {
    guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
    defer { args.removeSubrange(i...i + 1) }
    return args[i + 1]
}
let outPath = takeOption("--out")
let titleArg = takeOption("--title")
args.removeAll { $0.hasPrefix("-psn_") }   // Finder sometimes adds this

let maxPhotos = 24
let photos = Array(args.compactMap { loadPhoto(URL(fileURLWithPath: $0)) }.prefix(maxPhotos))
let swatches = extractPalette(photos)

func writePNG(_ image: CGImage, to url: URL) -> Bool {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return false }
    CGImageDestinationAddImage(dest, image, nil)
    return CGImageDestinationFinalize(dest)
}

// headless mode, handy for testing / README screenshots
if let outPath {
    guard !photos.isEmpty else { print("no readable photos"); exit(1) }
    let env = ProcessInfo.processInfo.environment
    let board = Board(photos: photos.shuffled(),
                      layout: Layout.allCases.first { "\($0)" == env["LAYOUT"] } ?? Layout.allCases.randomElement()!,
                      tone: tones.first { $0.name == env["TONE"] } ?? tones.randomElement()!,
                      swatches: swatches, title: titleArg ?? "mood board", seed: .random(in: 1...UInt64.max))
    exit(writePNG(board.render(), to: URL(fileURLWithPath: outPath)) ? 0 : 1)
}

// MARK: - pill buttons

final class Pill: NSButton {
    var fill = NSColor.clear { didSet { layer?.backgroundColor = fill.cgColor } }

    convenience init(_ title: String, key: String, mods: NSEvent.ModifierFlags = [], target: AnyObject, action: Selector) {
        self.init(frame: .zero)
        self.title = title
        self.target = target; self.action = action
        keyEquivalent = key; keyEquivalentModifierMask = mods
        isBordered = false; wantsLayer = true
        layer?.cornerRadius = 17
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: 34).isActive = true
        widthAnchor.constraint(greaterThanOrEqualToConstant: 96).isActive = true
    }

    func style(text: NSColor, fill: NSColor) {
        self.fill = fill
        attributedTitle = NSAttributedString(string: title.lowercased(), attributes: [
            .font: NSFont(name: "AvenirNext-Medium", size: 13) ?? .systemFont(ofSize: 13),
            .foregroundColor: text, .kern: 1.5,
        ])
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }

    // while the title is being typed, space / t / esc belong to the text, not the buttons
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if keyEquivalentModifierMask.isEmpty, window?.firstResponder is NSTextView { return false }
        return super.performKeyEquivalent(with: event)
    }
}

// MARK: - window

final class Controller: NSObject, NSApplicationDelegate, NSWindowDelegate, NSTextFieldDelegate {
    var window: NSWindow!
    let preview = NSImageView()
    let titleField = NSTextField()
    var seed = UInt64.random(in: 1...UInt64.max)
    var buttons: [Pill] = []
    var layoutIndex = Int.random(in: 0..<Layout.allCases.count)
    var toneIndex = 0
    var current: CGImage?

    func applicationDidFinishLaunching(_ n: Notification) {
        guard !photos.isEmpty else {
            let a = NSAlert()
            a.messageText = "no pictures found ♡"
            a.informativeText = "select a few photos in Finder, then press ⌃⇧M."
            NSApp.activate(ignoringOtherApps: true)
            a.runModal()
            NSApp.terminate(nil); return
        }

        let screen = NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1200, height: 900)
        let ph = min(screen.height * 0.82, 980)
        let pw = ph * Board.W / Board.H
        window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: pw + 56, height: ph + 160),
                          styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.delegate = self

        preview.imageScaling = .scaleProportionallyUpOrDown
        preview.wantsLayer = true
        preview.layer?.cornerRadius = 6
        preview.layer?.masksToBounds = true
        preview.translatesAutoresizingMaskIntoConstraints = false
        preview.addGestureRecognizer(NSClickGestureRecognizer(target: self, action: #selector(endEditing)))

        buttons = [
            Pill("discard", key: "\u{1b}", target: self, action: #selector(discard)),
            Pill("tone", key: "t", target: self, action: #selector(nextTone)),
            Pill("shuffle", key: " ", target: self, action: #selector(shuffle)),
            Pill("save ♡", key: "s", mods: .command, target: self, action: #selector(save)),
        ]
        titleField.stringValue = titleArg ?? UserDefaults.standard.string(forKey: "title") ?? "mood board"
        titleField.placeholderString = "name your board…"
        titleField.isBordered = false
        titleField.drawsBackground = false
        titleField.focusRingType = .none
        titleField.alignment = .center
        titleField.font = NSFont(name: "Didot-Italic", size: 22) ?? NSFont(name: "Georgia-Italic", size: 22)
        titleField.delegate = self
        titleField.toolTip = "click to rename your board"
        titleField.translatesAutoresizingMaskIntoConstraints = false

        let bar = NSStackView(views: buttons)
        bar.spacing = 10
        bar.translatesAutoresizingMaskIntoConstraints = false

        let v = window.contentView!
        v.addSubview(preview); v.addSubview(titleField); v.addSubview(bar)
        NSLayoutConstraint.activate([
            preview.topAnchor.constraint(equalTo: v.topAnchor, constant: 34),
            preview.centerXAnchor.constraint(equalTo: v.centerXAnchor),
            preview.widthAnchor.constraint(equalToConstant: pw),
            preview.heightAnchor.constraint(equalToConstant: ph),
            titleField.topAnchor.constraint(equalTo: preview.bottomAnchor, constant: 16),
            titleField.centerXAnchor.constraint(equalTo: v.centerXAnchor),
            titleField.widthAnchor.constraint(equalToConstant: 360),
            bar.topAnchor.constraint(equalTo: titleField.bottomAnchor, constant: 14),
            bar.centerXAnchor.constraint(equalTo: v.centerXAnchor),
        ])

        regenerate(reshuffle: true)
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(nil)   // keep space / t / esc working until you click the title
        NSApp.activate(ignoringOtherApps: true)
    }

    var order = photos
    func regenerate(reshuffle: Bool) {
        if reshuffle { order = photos.shuffled(); seed = .random(in: 1...UInt64.max) }
        let tone = tones[toneIndex]
        let board = Board(photos: order, layout: Layout.allCases[layoutIndex], tone: tone, swatches: swatches,
                          title: titleField.stringValue, seed: seed)
        let img = board.render()
        current = img
        preview.image = NSImage(cgImage: img, size: CGSize(width: Board.W, height: Board.H))

        let dark = tone.name == "mocha"
        window.backgroundColor = dark ? hex(0x2A231F) : tone.paper.blended(withFraction: 0.35, of: .white)!
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        titleField.textColor = tone.ink
        for b in buttons {
            let primary = b.action == #selector(save)
            b.style(text: primary ? tone.paper : tone.ink,
                    fill: primary ? tone.ink : tone.ink.withAlphaComponent(0.08))
        }
    }

    @objc func shuffle() {
        if editing { return }
        layoutIndex = (layoutIndex + 1) % Layout.allCases.count
        regenerate(reshuffle: true)
    }

    @objc func nextTone() {
        if editing { return }
        toneIndex = (toneIndex + 1) % tones.count
        regenerate(reshuffle: false)
    }

    @objc func endEditing() { window.makeFirstResponder(nil) }

    @objc func discard() { NSApp.terminate(nil) }

    // MARK: title editing
    var editing: Bool { window.firstResponder is NSTextView }

    func controlTextDidChange(_ n: Notification) {
        UserDefaults.standard.set(titleField.stringValue, forKey: "title")
        regenerate(reshuffle: false)
    }

    func control(_ c: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
        // return / esc just finish editing (esc should never throw the board away mid-typing)
        if sel == #selector(NSResponder.insertNewline(_:)) || sel == #selector(NSResponder.cancelOperation(_:)) {
            window.makeFirstResponder(nil); return true
        }
        return false
    }

    @objc func save() {
        guard let current else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        panel.nameFieldStringValue = "moodboard-\(f.string(from: Date())).png"
        panel.beginSheetModal(for: window) { resp in
            guard resp == .OK, let url = panel.url else { return }
            if writePNG(current, to: url) {
                NSWorkspace.shared.activateFileViewerSelecting([url])
                NSApp.terminate(nil)
            } else {
                NSAlert(error: CocoaError(.fileWriteUnknown)).beginSheetModal(for: self.window)
            }
        }
    }

    func windowWillClose(_ n: Notification) { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let controller = Controller()
app.delegate = controller
app.setActivationPolicy(.regular)
app.run()
