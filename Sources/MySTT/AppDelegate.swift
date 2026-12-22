import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private enum State {
        case loading
        case idle
        case recording
        case processing
        case postprocessing
        case failed(String)
    }

    private let dataFolder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".my-stt")
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let recorder = Recorder()
    private let hotkey = Hotkey()
    private let permissions = Permissions()
    private let worker = DispatchQueue(label: "mystt.transcribe", qos: .userInitiated)
    private var engine: Engine?
    private var spin: Timer?
    private var hideScore: DispatchWorkItem?
    private var lastTranscript: String?
    private var state = State.loading {
        didSet { render() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.delegate = self
        statusItem.menu = menu
        render()
        hotkey.key = UserDefaults.standard.string(forKey: "hotkey").flatMap(HotkeyKey.init(rawValue:)) ?? .rightCommand
        hotkey.onPress = { [weak self] in self?.startRecording() }
        hotkey.onRelease = { [weak self] in self?.finishRecording() }
        hotkey.onCancel = { [weak self] in self?.cancelRecording() }
        hotkey.start()
        permissions.onChange = { [weak self] in self?.hotkey.start() }
        permissions.check()
        Log.removeOld(in: ["logs", "recordings"].map { dataFolder.appendingPathComponent($0) })
        createDataFolder()
        loadEngine()
    }

    func applicationWillTerminate(_ notification: Notification) {
        Speaker.unmute()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle: statusText, action: nil, keyEquivalent: "")
        if !permissions.missing.isEmpty {
            menu.addItem(item("Grant Permissions…", #selector(showPermissions)))
        }
        menu.addItem(.separator())
        menu.addItem(submenu("Microphone", microphoneItems()))
        menu.addItem(submenu("Hotkey", hotkeyItems()))
        menu.addItem(postprocessItem())
        menu.addItem(spendingItem())
        menu.addItem(.separator())
        menu.addItem(copyLastItem())
        menu.addItem(.separator())
        menu.addItem(withTitle: "Sound Volume", action: nil, keyEquivalent: "")
        menu.addItem(volumeItem())
        menu.addItem(muteItem())
        menu.addItem(.separator())
        menu.addItem(launchAtLoginItem())
        menu.addItem(item("Open Data Folder", #selector(openDataFolder)))
        menu.addItem(item("Quit", #selector(NSApplication.terminate(_:)), target: NSApp, key: "q"))
    }

    private var statusText: String {
        switch state {
        case .loading: "Loading model…"
        case .idle: "Ready — hold \(hotkey.key.title) to dictate"
        case .recording: "Recording…"
        case .processing: "Transcribing…"
        case .postprocessing: "Postprocessing…"
        case .failed(let message): "Error: \(message)"
        }
    }

    private func render() {
        guard let button = statusItem.button else { return }
        spin?.invalidate()
        spin = nil
        hideScore?.cancel()
        hideScore = nil
        button.toolTip = statusText
        button.contentTintColor = nil
        switch state {
        case .loading:
            button.image = NSImage(systemSymbolName: "waveform", accessibilityDescription: statusText)
            button.contentTintColor = .secondaryLabelColor
        case .idle:
            button.image = NSImage(systemSymbolName: "waveform", accessibilityDescription: statusText)
        case .recording:
            button.image = pill("waveform", .systemRed)
        case .processing:
            button.image = pill("waveform", .systemBlue)
        case .postprocessing:
            let start = Date()
            button.image = pill("arrow.triangle.2.circlepath", .systemBlue)
            let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    button.image = self?.pill("arrow.triangle.2.circlepath", .systemBlue, angle: -Date().timeIntervalSince(start) * 360)
                }
            }
            RunLoop.main.add(timer, forMode: .common)
            spin = timer
        case .failed:
            button.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: statusText)
        }
    }

    private func pill(_ symbol: String, _ color: NSColor, angle: CGFloat = 0) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: 12, weight: .semibold).applying(.init(paletteColors: [.white]))
        guard let glyph = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(config) else { return nil }
        return pill(color) { rect in
            let transform = NSAffineTransform()
            transform.translateX(by: rect.midX, yBy: rect.midY)
            transform.rotate(byDegrees: angle)
            transform.concat()
            glyph.draw(in: NSRect(x: -glyph.size.width / 2, y: -glyph.size.height / 2, width: glyph.size.width, height: glyph.size.height))
        }
    }

    private func pill(_ color: NSColor, content: @escaping (NSRect) -> Void) -> NSImage {
        let image = NSImage(size: NSSize(width: 30, height: 18), flipped: false) { rect in
            color.setFill()
            NSBezierPath(roundedRect: rect, xRadius: 9, yRadius: 9).fill()
            content(rect)
            return true
        }
        image.accessibilityDescription = statusText
        return image
    }

    private func showScore(_ score: Int) {
        guard case .idle = state, let button = statusItem.button else { return }
        let color: NSColor = switch score {
        case 80...: .systemGreen
        case 50...: .systemOrange
        default: .systemRed
        }
        let label = NSAttributedString(string: "\(score)", attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold), .foregroundColor: NSColor.white])
        button.image = pill(color) { rect in
            let size = label.size()
            label.draw(at: NSPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2))
        }
        hideScore?.cancel()
        let hide = DispatchWorkItem { [weak self] in self?.render() }
        hideScore = hide
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: hide)
    }

    private func createDataFolder() {
        let config = dataFolder.appendingPathComponent("config.json")
        do {
            try FileManager.default.createDirectory(at: dataFolder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            guard !FileManager.default.fileExists(atPath: config.path), let template = Bundle.main.url(forResource: "config", withExtension: "json") else { return }
            try FileManager.default.copyItem(at: template, to: config)
        } catch {
            Log.write("Data folder not prepared: \(error)")
        }
    }

    private func loadEngine() {
        let models = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/models")
        worker.async {
            let started = Date()
            let result = Result {
                try Engine(asr: models.appendingPathComponent("en-ru-uk.tzf"), vad: models.appendingPathComponent("silero_vad.onnx"))
            }
            DispatchQueue.main.async {
                switch result {
                case .success(let engine):
                    Log.write("Model loaded in \(Log.milliseconds(since: started)) ms")
                    self.engine = engine
                    self.state = .idle
                case .failure(let error):
                    Log.write("Model failed to load: \(error)")
                    self.state = .failed("\(error)")
                }
            }
        }
    }

    private func startRecording() {
        guard case .idle = state else { return }
        do {
            try recorder.start(deviceUID: UserDefaults.standard.string(forKey: "microphone"))
            play("marimba_start")
            state = .recording
            muteAfterStartSound()
        } catch {
            Log.write("Recording failed to start: \(error)")
        }
    }

    private func finishRecording() {
        guard case .recording = state, let engine else { return }
        state = .processing
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            let samples = self.recorder.stop()
            Speaker.unmute()
            self.play("marimba_stop")
            self.worker.async {
                let config = Config.load(from: self.dataFolder.appendingPathComponent("config.json"))
                let started = Date()
                let raw = engine.transcribe(samples, languages: config.languages ?? "")
                Log.write(String(format: "Transcribed %.1f s of audio in %d ms: %@", Double(samples.count) / 16_000, Log.milliseconds(since: started), raw))
                let text = config.apply(to: raw)
                if text != raw {
                    Log.write("After replacements: \(text)")
                }
                DispatchQueue.main.async {
                    Task { @MainActor in
                        let final = await self.postprocess(text, with: config.postprocess)
                        if !final.isEmpty {
                            self.lastTranscript = final
                            Paster.paste(final)
                        }
                        if config.saveRecordings == true {
                            Recording.save(samples, transcript: text, final: final, in: self.dataFolder.appendingPathComponent("recordings"))
                        }
                        self.state = .idle
                        if final != text, let score = await Postprocessor.score(text, edited: final, with: config.postprocess) {
                            self.showScore(score)
                        }
                    }
                }
            }
        }
    }

    private func postprocess(_ text: String, with settings: Config.Postprocess?) async -> String {
        guard postprocessEnabled else {
            Log.write("Postprocess off in menu")
            return text
        }
        state = .postprocessing
        return await Postprocessor.process(text, with: settings) ?? text
    }

    private func cancelRecording() {
        guard case .recording = state else { return }
        Log.write("Recording cancelled")
        _ = recorder.stop()
        Speaker.unmute()
        play("marimba_stop")
        state = .idle
    }

    private var postprocessEnabled: Bool {
        UserDefaults.standard.object(forKey: "postprocess") as? Bool ?? true
    }

    private var muteEnabled: Bool {
        UserDefaults.standard.bool(forKey: "muteWhileRecording")
    }

    private var soundVolume: Float {
        UserDefaults.standard.object(forKey: "soundVolume") as? Float ?? 0.4
    }

    private func play(_ sound: String) {
        let sound = NSSound(named: sound)
        sound?.volume = soundVolume
        sound?.play()
    }

    private func muteAfterStartSound() {
        guard muteEnabled else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            guard case .recording = self.state else { return }
            Speaker.mute()
        }
    }

    private func muteItem() -> NSMenuItem {
        let menuItem = item("Mute Sound While Recording", #selector(toggleMute))
        menuItem.state = muteEnabled ? .on : .off
        return menuItem
    }

    private func launchAtLoginItem() -> NSMenuItem {
        let menuItem = item("Launch at Login", #selector(toggleLaunchAtLogin))
        menuItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        return menuItem
    }

    private func volumeItem() -> NSMenuItem {
        let slider = NSSlider(value: Double(soundVolume), minValue: 0, maxValue: 1, target: self, action: #selector(changeVolume(_:)))
        slider.isContinuous = false
        slider.frame = NSRect(x: 20, y: 2, width: 180, height: 20)
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 220, height: 24))
        container.addSubview(slider)
        let menuItem = NSMenuItem()
        menuItem.view = container
        return menuItem
    }

    private func postprocessItem() -> NSMenuItem {
        let menuItem = item("Postprocess with LLM", #selector(togglePostprocess))
        menuItem.state = postprocessEnabled ? .on : .off
        return menuItem
    }

    @MainActor private func spendingItem() -> NSMenuItem {
        let week = Spending.week
        let days = week.map { ($0.day.formatted(.dateTime.weekday().day().month()), $0.cost) }
        let total = ("Last 7 Days", week.map(\.cost).reduce(0, +))
        let items = (days + [total]).map { title, cost in
            NSMenuItem(title: String(format: "%@: $%.3f", title, cost), action: nil, keyEquivalent: "")
        }
        return submenu(String(format: "Spent Today: $%.3f", week[0].cost), items)
    }

    private func copyLastItem() -> NSMenuItem {
        let menuItem = item("Copy Last Transcript", #selector(copyLastTranscript))
        if lastTranscript == nil {
            menuItem.action = nil
        }
        return menuItem
    }

    private func microphoneItems() -> [NSMenuItem] {
        let selected = UserDefaults.standard.string(forKey: "microphone")
        let devices: [(title: String, uid: String?)] = [("System Default", nil)] + Microphone.all().map { ($0.name, $0.uid) }
        return devices.map { device in
            let menuItem = item(device.title, #selector(selectMicrophone(_:)))
            menuItem.representedObject = device.uid
            menuItem.state = device.uid == selected ? .on : .off
            return menuItem
        }
    }

    private func hotkeyItems() -> [NSMenuItem] {
        HotkeyKey.allCases.map { key in
            let menuItem = item(key.title, #selector(selectHotkey(_:)))
            menuItem.representedObject = key.rawValue
            menuItem.state = key == hotkey.key ? .on : .off
            return menuItem
        }
    }

    @objc private func changeVolume(_ sender: NSSlider) {
        UserDefaults.standard.set(sender.floatValue, forKey: "soundVolume")
        play("marimba_start")
    }

    @objc private func copyLastTranscript() {
        guard let lastTranscript else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lastTranscript, forType: .string)
    }

    @objc private func togglePostprocess() {
        UserDefaults.standard.set(!postprocessEnabled, forKey: "postprocess")
    }

    @objc private func toggleMute() {
        UserDefaults.standard.set(!muteEnabled, forKey: "muteWhileRecording")
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            Log.write("Launch at login not changed: \(error)")
        }
        if service.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    @objc private func selectMicrophone(_ sender: NSMenuItem) {
        UserDefaults.standard.set(sender.representedObject as? String, forKey: "microphone")
    }

    @objc private func selectHotkey(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let key = HotkeyKey(rawValue: raw) else { return }
        hotkey.key = key
        UserDefaults.standard.set(raw, forKey: "hotkey")
        render()
    }

    @objc private func openDataFolder() {
        try? FileManager.default.createDirectory(at: dataFolder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(dataFolder)
    }

    @objc private func showPermissions() {
        permissions.show()
    }

    private func item(_ title: String, _ action: Selector, target: AnyObject? = nil, key: String = "") -> NSMenuItem {
        let menuItem = NSMenuItem(title: title, action: action, keyEquivalent: key)
        menuItem.target = target ?? self
        return menuItem
    }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let menuItem = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: title)
        items.forEach(submenu.addItem)
        menuItem.submenu = submenu
        return menuItem
    }
}
