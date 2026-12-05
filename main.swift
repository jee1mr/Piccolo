import AppKit

final class Canvas: NSView {
    var welcome = true { didSet { needsDisplay = true } }
    private var hovering = false { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        if welcome {
            NSGradient(starting: NSColor(srgbRed: 0.13, green: 0.21, blue: 0.21, alpha: 1),
                       ending: NSColor(srgbRed: 0.06, green: 0.09, blue: 0.10, alpha: 1))?.draw(in: bounds, angle: -65)
        } else {
            NSColor(white: 0.065, alpha: 1).setFill()
            bounds.fill()
        }
        if hovering {
            NSColor.systemMint.setStroke()
            let outline = NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 5), xRadius: 9, yRadius: 9)
            outline.lineWidth = 2
            outline.stroke()
        }
    }
    override func draggingExited(_ sender: NSDraggingInfo?) { hovering = false }
    override func draggingEnded(_ sender: NSDraggingInfo) { hovering = false }
    var receive: (([URL]) -> Void)?
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { hovering = true; return .copy }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        hovering = false
        let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        receive?(urls)
        return !urls.isEmpty
    }
}

final class Viewer: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 620),
        styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
    private let canvas = Canvas()
    private let welcome = NSStackView()
    private let hint = NSTextField(labelWithString: "Drop photos or a folder here to begin.")
    private let footer = NSView()
    private let filename = NSTextField(labelWithString: "")
    private let picture = PhotoView()
    private let message = NSTextField(labelWithString: "Open photos or drop a folder here")
    private let status = NSTextField(labelWithString: "")
    private let play = NSButton()
    private let previous = NSButton()
    private let next = NSButton()
    private let scan = DispatchQueue(label: "image-list", qos: .userInitiated)
    private let decode = OperationQueue()
    private var files = [URL]()
    private var index = 0
    private var generation = 0
    private var timer: Timer?
    private var playing = false
    private var resolved = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        decode.maxConcurrentOperationCount = 1
        decode.qualityOfService = .userInitiated
        window.title = "Piccolo"
        window.minSize = NSSize(width: 540, height: 300)
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.titlebarSeparatorStyle = .none
        window.backgroundColor = NSColor(srgbRed: 0.105, green: 0.14, blue: 0.14, alpha: 1)
        canvas.registerForDraggedTypes([.fileURL])
        canvas.receive = { [weak self] in self?.add($0) }
        window.collectionBehavior.insert(.fullScreenPrimary)
        picture.setAccessibilityRole(.image)
        picture.setAccessibilityElement(true)
        message.textColor = .secondaryLabelColor

        let mark = SlideMark()
        let heading = NSTextField(labelWithString: "Piccolo")
        heading.font = .systemFont(ofSize: 34, weight: .semibold)
        hint.font = .systemFont(ofSize: 14)
        hint.textColor = .secondaryLabelColor
        let start = NSButton(title: "Open Photos…", target: self, action: #selector(choose))
        start.bezelStyle = .rounded
        start.controlSize = .large
        start.bezelColor = NSColor(srgbRed: 0.18, green: 0.41, blue: 0.37, alpha: 1)
        welcome.orientation = .vertical
        welcome.alignment = .centerX
        welcome.spacing = 6
        for view in [mark, heading, hint, start] { welcome.addArrangedSubview(view) }
        welcome.setCustomSpacing(12, after: mark)
        welcome.setCustomSpacing(19, after: hint)

        let open = NSButton()
        for (button, symbol, label, action) in [
            (open, "folder", "Open photos or folders", #selector(choose)),
            (previous, "chevron.left", "Previous photo", #selector(back)),
            (next, "chevron.right", "Next photo", #selector(forward)),
            (play, "play.fill", "Play slideshow", #selector(toggle))
        ] {
            button.target = self
            button.action = action
            button.title = ""
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
            button.imagePosition = .imageOnly
            button.bezelStyle = .texturedRounded
            button.setAccessibilityLabel(label)
            button.toolTip = label
            button.widthAnchor.constraint(equalToConstant: 38).isActive = true
            button.heightAnchor.constraint(equalToConstant: 30).isActive = true
        }
        filename.font = .systemFont(ofSize: 14, weight: .semibold)
        filename.lineBreakMode = .byTruncatingMiddle
        filename.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        status.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        status.textColor = .secondaryLabelColor
        let info = NSStackView(views: [filename, status])
        info.orientation = .vertical
        info.alignment = .leading
        info.spacing = 2
        let transport = NSStackView(views: [previous, play, next])
        transport.spacing = 4
        let root = NSView()
        for (parent, child) in [(root, canvas), (canvas, picture), (canvas, message), (canvas, welcome),
                                (root, footer), (footer, info), (footer, transport), (footer, open)] {
            child.translatesAutoresizingMaskIntoConstraints = false
            parent.addSubview(child)
        }
        let footerHeight = footer.heightAnchor.constraint(equalToConstant: 62)
        barHeight = footerHeight
        NSLayoutConstraint.activate([
            footerHeight, footer.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            footer.leadingAnchor.constraint(equalTo: root.leadingAnchor), footer.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            canvas.topAnchor.constraint(equalTo: root.topAnchor), canvas.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            canvas.trailingAnchor.constraint(equalTo: root.trailingAnchor), canvas.bottomAnchor.constraint(equalTo: footer.topAnchor),
            picture.topAnchor.constraint(equalTo: canvas.topAnchor), picture.bottomAnchor.constraint(equalTo: canvas.bottomAnchor),
            picture.leadingAnchor.constraint(equalTo: canvas.leadingAnchor), picture.trailingAnchor.constraint(equalTo: canvas.trailingAnchor),
            message.centerXAnchor.constraint(equalTo: canvas.centerXAnchor), message.centerYAnchor.constraint(equalTo: canvas.centerYAnchor),
            welcome.centerXAnchor.constraint(equalTo: canvas.centerXAnchor), welcome.centerYAnchor.constraint(equalTo: canvas.centerYAnchor),
            mark.widthAnchor.constraint(equalToConstant: 108), mark.heightAnchor.constraint(equalToConstant: 108),
            transport.centerXAnchor.constraint(equalTo: footer.centerXAnchor), transport.centerYAnchor.constraint(equalTo: footer.centerYAnchor),
            info.leadingAnchor.constraint(equalTo: footer.leadingAnchor, constant: 20), info.centerYAnchor.constraint(equalTo: footer.centerYAnchor),
            info.trailingAnchor.constraint(lessThanOrEqualTo: transport.leadingAnchor, constant: -14),
            open.trailingAnchor.constraint(equalTo: footer.trailingAnchor, constant: -20), open.centerYAnchor.constraint(equalTo: footer.centerYAnchor)])
        window.contentView = root
        window.center()
        let menu = NSMenu()
        func section(_ title: String) -> NSMenu {
            let submenu = NSMenu(title: title)
            menu.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = submenu
            return submenu
        }
        func command(_ menu: NSMenu, _ title: String, _ action: Selector, _ key: String,
                     _ modifiers: NSEvent.ModifierFlags = .command, target: AnyObject? = nil) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
            item.keyEquivalentModifierMask = modifiers
            item.target = target
        }
        let application = section("Piccolo")
        command(application, "Hide Piccolo", #selector(NSApplication.hide(_:)), "h", target: NSApp)
        command(application, "Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option], target: NSApp)
        command(application, "Show All", #selector(NSApplication.unhideAllApplications(_:)), "", target: NSApp)
        application.addItem(.separator())
        command(application, "Quit Piccolo", #selector(NSApplication.terminate(_:)), "q", target: NSApp)

        let file = section("File")
        command(file, "Open Photos or Folders…", #selector(choose), "o", target: self)
        command(file, "Clear Photos", #selector(clear), "", target: self)
        file.addItem(.separator())
        command(file, "Close Window", #selector(NSWindow.performClose(_:)), "w")

        let edit = section("Edit")
        command(edit, "Undo", Selector(("undo:")), "z")
        command(edit, "Redo", Selector(("redo:")), "z", [.command, .shift])
        edit.addItem(.separator())
        command(edit, "Cut", #selector(NSText.cut(_:)), "x")
        command(edit, "Copy", #selector(NSText.copy(_:)), "c")
        command(edit, "Paste", #selector(NSText.paste(_:)), "v")
        command(edit, "Select All", #selector(NSResponder.selectAll(_:)), "a")

        let view = section("View")
        command(view, "Previous Photo", #selector(back), "\u{f702}", [], target: self)
        command(view, "Next Photo", #selector(forward), "\u{f703}", [], target: self)
        command(view, "Play or Pause Slideshow", #selector(toggle), " ", [], target: self)
        view.addItem(.separator())
        command(view, "Enter Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f", [.control, .command])

        let windows = section("Window")
        command(windows, "Minimize", #selector(NSWindow.performMiniaturize(_:)), "m")
        command(windows, "Zoom", #selector(NSWindow.performZoom(_:)), "")
        NSApp.mainMenu = menu
        NSApp.windowsMenu = windows
        controls()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func application(_ sender: NSApplication, open urls: [URL]) { add(urls) }
    @objc private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.beginSheetModal(for: window) { if $0 == .OK { self.add(panel.urls) } }
    }
    private var collectionID = 0
    private func add(_ urls: [URL]) {
        let id = collectionID
        scan.async {
            let added = Images.collect(urls)
            DispatchQueue.main.async {
                guard id == self.collectionID else { return }
                guard let first = added.first else {
                    if self.files.isEmpty { self.hint.stringValue = "No supported photos found. Try another folder." }
                    else { self.status.stringValue = "No supported photos found" }
                    return
                }
                var known = Set(self.files)
                self.files.append(contentsOf: added.filter { known.insert($0).inserted })
                self.index = self.files.firstIndex(of: first) ?? 0
                self.show()
                self.window.makeKeyAndOrderFront(nil)
            }
        }
    }
    @objc private func clear() {
        collectionID += 1
        generation += 1
        decode.cancelAllOperations()
        files.removeAll()
        index = 0
        playing = false
        timer?.invalidate()
        picture.image = nil
        hint.stringValue = "Drop photos or a folder here to begin."
        message.isHidden = false
        window.title = "Piccolo"
        controls()
    }
    private var barHeight: NSLayoutConstraint?
    private func controls() {
        previous.isEnabled = files.count > 1
        next.isEnabled = previous.isEnabled
        play.isEnabled = previous.isEnabled
        let empty = files.isEmpty
        canvas.welcome = empty
        welcome.isHidden = !empty
        footer.isHidden = empty
        barHeight?.constant = empty ? 0 : 62
        if empty { message.isHidden = true }
        let label = playing ? "Pause slideshow" : "Play slideshow"
        play.image = NSImage(systemSymbolName: playing ? "pause.fill" : "play.fill", accessibilityDescription: label)
        play.toolTip = label + " (Space)"
        play.setAccessibilityLabel(label)
        filename.stringValue = empty ? "" : files[index].lastPathComponent
        status.stringValue = empty ? "" : "\(index + 1) of \(files.count)"

    }
    @objc private func back() { step(-1) }
    @objc private func forward() { step(1) }
    private func step(_ delta: Int) {
        guard files.count > 1 else { return }
        index = (index + delta + files.count) % files.count
        show()
    }
    @objc private func toggle() {
        guard files.count > 1 else { return }
        playing.toggle()
        controls()
        schedule()
    }
    private func schedule() {
        timer?.invalidate()
        if playing && resolved {
            timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: false) { [weak self] _ in self?.forward() }
        }
    }
    private var requestedPixels = 0
    private func previewPixels() -> Int {
        window.contentView?.layoutSubtreeIfNeeded()
        let size = picture.convertToBacking(picture.bounds).size
        return min(3072, Int(ceil(max(size.width, size.height, 1))))
    }
    private func refreshResolution() {
        guard !files.isEmpty, previewPixels() > requestedPixels else { return }
        loadPreview()
    }
    func windowDidResize(_ notification: Notification) {
        if !window.inLiveResize { refreshResolution() }
    }
    func windowDidEndLiveResize(_ notification: Notification) { refreshResolution() }
    func windowDidEnterFullScreen(_ notification: Notification) { refreshResolution() }
    func windowDidChangeBackingProperties(_ notification: Notification) { refreshResolution() }
    private func show() {
        timer?.invalidate()
        resolved = false
        let url = files[index]
        controls()
        window.title = url.lastPathComponent
        picture.image = nil
        message.stringValue = "Loading…"
        message.isHidden = false
        picture.setAccessibilityLabel(url.lastPathComponent)
        loadPreview()
    }
    private func loadPreview() {
        generation += 1
        let id = generation, url = files[index]
        let pixels = previewPixels()
        requestedPixels = pixels
        decode.cancelAllOperations()
        decode.addOperation {
            let preview = Images.preview(url, pixels: pixels)
            DispatchQueue.main.async {
                guard self.generation == id else { return }
                if let cg = preview {
                    self.picture.image = cg
                    self.message.isHidden = true
                } else if self.picture.image == nil { self.message.stringValue = "This photo could not be opened" }
                if !self.resolved {
                    self.resolved = true
                    self.schedule()
                }
            }
        }
    }
}

let app = NSApplication.shared
let viewer = Viewer()
app.setActivationPolicy(.regular)
app.delegate = viewer
app.run()
