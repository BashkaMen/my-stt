import AppKit

enum HotkeyKey: String, CaseIterable {
    case rightCommand
    case rightOption
    case function

    var title: String {
        switch self {
        case .rightCommand: "Right ⌘"
        case .rightOption: "Right ⌥"
        case .function: "Fn"
        }
    }

    var keyCode: UInt16 {
        switch self {
        case .rightCommand: 0x36
        case .rightOption: 0x3D
        case .function: 0x3F
        }
    }

    var flag: UInt64 {
        switch self {
        case .rightCommand: 0x10
        case .rightOption: 0x40
        case .function: 0x80_0000
        }
    }
}

final class Hotkey {
    private enum Phase {
        case up
        case held
        case combo
    }

    var key = HotkeyKey.rightCommand {
        didSet { phase = .up }
    }
    var onPress: () -> Void = {}
    var onRelease: () -> Void = {}
    var onCancel: () -> Void = {}
    private var phase = Phase.up
    private var monitors: [Any] = []

    func start() {
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown]
        monitors.forEach(NSEvent.removeMonitor)
        monitors = [
            NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in self?.handle(event) },
            NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
                self?.handle(event)
                return event
            },
        ].compactMap { $0 }
    }

    private func handle(_ event: NSEvent) {
        switch (event.type, phase) {
        case (.flagsChanged, _) where event.keyCode == key.keyCode:
            let down = (event.cgEvent?.flags.rawValue ?? 0) & key.flag != 0
            switch (down, phase) {
            case (true, .up):
                phase = .held
                onPress()
            case (false, .held):
                phase = .up
                onRelease()
            case (false, .combo):
                phase = .up
            default:
                break
            }
        case (_, .held):
            phase = .combo
            onCancel()
        default:
            break
        }
    }
}
