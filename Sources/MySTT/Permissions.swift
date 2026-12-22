import ApplicationServices
import AVFoundation
import SwiftUI

enum Permission: CaseIterable {
    case microphone
    case accessibility

    static var missing: [Permission] {
        allCases.filter { !$0.isGranted }
    }

    var title: String {
        switch self {
        case .microphone: "Microphone"
        case .accessibility: "Accessibility"
        }
    }

    var reason: String {
        switch self {
        case .microphone: "To hear what you dictate. Audio never leaves your Mac."
        case .accessibility: "To notice the hotkey and paste the text into other apps."
        }
    }

    var symbol: String {
        switch self {
        case .microphone: "mic.fill"
        case .accessibility: "accessibility"
        }
    }

    var isGranted: Bool {
        switch self {
        case .microphone: AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        case .accessibility: AXIsProcessTrusted()
        }
    }

    func request() {
        switch self {
        case .microphone where AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { _ in }
        case .microphone:
            openSettings("Privacy_Microphone")
        case .accessibility:
            AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
            openSettings("Privacy_Accessibility")
        }
    }

    private func openSettings(_ section: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(section)") else { return }
        NSWorkspace.shared.open(url)
    }
}

final class Permissions: ObservableObject {
    @Published var missing = Permission.missing
    var onChange: () -> Void = {}
    private var window: NSWindow?
    private var timer: Timer?

    func check() {
        guard !missing.isEmpty else { return }
        show()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.refresh() }
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func refresh() {
        let current = Permission.missing
        guard current != missing else { return }
        missing = current
        onChange()
        if current.isEmpty {
            timer?.invalidate()
            show()
        }
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: PermissionsView(permissions: self) { [weak self] in self?.window?.close() }))
        window.title = "MySTT"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}

struct PermissionsView: View {
    @ObservedObject var permissions: Permissions
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text(permissions.missing.isEmpty ? "All set" : "MySTT needs your permission")
                    .font(.title2.bold())
                Text(permissions.missing.isEmpty ? "Hold the hotkey, speak and release it." : "Dictation starts working once both are allowed.")
                    .foregroundStyle(.secondary)
            }
            ForEach(Permission.allCases, id: \.self, content: row)
            HStack {
                if permissions.missing.contains(.accessibility) {
                    Text("Already turned on? Remove MySTT from the list with −, then add it again.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(permissions.missing.isEmpty ? "Done" : "Later", action: close)
            }
        }
        .padding(24)
        .frame(width: 480)
    }

    private func row(_ permission: Permission) -> some View {
        HStack(spacing: 14) {
            Image(systemName: permission.symbol)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(permission.title).font(.headline)
                Text(permission.reason)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if permissions.missing.contains(permission) {
                Button("Allow…", action: permission.request)
                    .buttonStyle(.borderedProminent)
            } else {
                Label("Allowed", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
        }
    }
}
