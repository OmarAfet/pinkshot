import AppKit
import Carbon.HIToolbox

/// What a shortcut does. The number identifies it to the system.
enum Action: UInt32, CaseIterable {
	/// Select an area, then draw on it.
	case draw = 1
	/// Select an area and copy it at once.
	case quick = 2

	var title: String {
		switch self {
		case .draw: "Draw"
		case .quick: "Copy without drawing"
		}
	}

	fileprivate var keyCodeSetting: String {
		switch self {
		case .draw: "keyCode"
		case .quick: "quickKeyCode"
		}
	}

	fileprivate var modifiersSetting: String {
		switch self {
		case .draw: "modifiers"
		case .quick: "quickModifiers"
		}
	}

	var standard: Shortcut {
		switch self {
		case .draw: Shortcut(keyCode: kVK_ANSI_2, modifiers: [.command, .shift])
		case .quick: Shortcut(keyCode: kVK_ANSI_1, modifiers: [.command, .shift])
		}
	}

	var shortcut: Shortcut {
		get {
			let store = UserDefaults.standard
			guard let key = store.object(forKey: keyCodeSetting) as? Int,
				let flags = store.object(forKey: modifiersSetting) as? Int
			else { return standard }
			return Shortcut(keyCode: key, modifiers: .init(rawValue: UInt(flags)))
		}
		nonmutating set {
			UserDefaults.standard.set(newValue.keyCode, forKey: keyCodeSetting)
			UserDefaults.standard.set(Int(newValue.modifiers.rawValue), forKey: modifiersSetting)
		}
	}
}

/// A global shortcut, stored by physical key, so it works under an Arabic layout too.
struct Shortcut: Equatable {
	var keyCode: Int
	var modifiers: NSEvent.ModifierFlags

	private static let used: NSEvent.ModifierFlags = [.control, .option, .shift, .command]

	init(keyCode: Int, modifiers: NSEvent.ModifierFlags) {
		self.keyCode = keyCode
		self.modifiers = modifiers.intersection(Self.used)
	}

	/// Without one of these three keys, a global shortcut would take a key you type with.
	var isUsable: Bool { !modifiers.isDisjoint(with: [.command, .control, .option]) }

	var carbonModifiers: UInt32 {
		var flags = 0
		if modifiers.contains(.command) { flags |= cmdKey }
		if modifiers.contains(.shift) { flags |= shiftKey }
		if modifiers.contains(.option) { flags |= optionKey }
		if modifiers.contains(.control) { flags |= controlKey }
		return UInt32(flags)
	}

	var label: String {
		var text = ""
		if modifiers.contains(.control) { text += "⌃" }
		if modifiers.contains(.option) { text += "⌥" }
		if modifiers.contains(.shift) { text += "⇧" }
		if modifiers.contains(.command) { text += "⌘" }
		return text + keyName
	}

	private var keyName: String {
		let named = [
			kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫",
			kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
			kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
			kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
		]
		if let name = named[keyCode] { return name }
		guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
			let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
		else { return "key \(keyCode)" }
		let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
		var dead: UInt32 = 0
		var length = 0
		var characters = [UniChar](repeating: 0, count: 4)
		data.withUnsafeBytes { bytes in
			guard let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return }
			UCKeyTranslate(
				layout, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
				OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, 4, &length, &characters)
		}
		let name = String(utf16CodeUnits: characters, count: length).uppercased()
		return name.isEmpty ? "key \(keyCode)" : name
	}
}

/// Registers the shortcuts with the system. This needs no Accessibility permission.
@MainActor
final class HotKeys {
	private var references: [Action: EventHotKeyRef] = [:]
	private static var pressed: (@MainActor (Action) -> Void)?

	init(pressed handler: @escaping @MainActor (Action) -> Void) {
		Self.pressed = handler
		var pressed = EventTypeSpec(
			eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
		InstallEventHandler(
			GetApplicationEventTarget(),
			{ _, event, _ in
				var id = EventHotKeyID()
				GetEventParameter(
					event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
					MemoryLayout<EventHotKeyID>.size, nil, &id)
				guard let action = Action(rawValue: id.id) else { return OSStatus(eventNotHandledErr) }
				MainActor.assumeIsolated { HotKeys.pressed?(action) }
				return noErr
			}, 1, &pressed, nil, nil)
	}

	@discardableResult
	func register(_ shortcut: Shortcut, for action: Action) -> Bool {
		if let old = references.removeValue(forKey: action) { UnregisterEventHotKey(old) }
		var reference: EventHotKeyRef?
		let id = EventHotKeyID(signature: 0x504E_4B53, id: action.rawValue)
		let status = RegisterEventHotKey(
			UInt32(shortcut.keyCode), shortcut.carbonModifiers, id, GetApplicationEventTarget(), 0,
			&reference)
		references[action] = reference
		return status == noErr
	}

	func unregisterAll() {
		for reference in references.values { UnregisterEventHotKey(reference) }
		references = [:]
	}
}

/// A small panel that takes the next key combination as the new shortcut.
@MainActor
final class ShortcutRecorder {
	private var panel: FloatingPanel?
	private let done: (Shortcut?) -> Void

	init(for action: Action, done: @escaping (Shortcut?) -> Void) {
		self.done = done
		let panel = FloatingPanel(size: NSSize(width: 340, height: 96))
		let label = NSTextField(
			wrappingLabelWithString: "\(action.title): press the new shortcut\nInclude ⌘, ⌥ or ⌃. Esc cancels.")
		label.alignment = .center
		label.frame = NSRect(x: 20, y: 28, width: 300, height: 40)
		panel.contentView?.addSubview(label)
		panel.onKey = { [weak self] event in self?.take(event) }
		panel.center()
		panel.makeKeyAndOrderFront(nil)
		self.panel = panel
	}

	private func take(_ event: NSEvent) {
		let shortcut = Shortcut(keyCode: Int(event.keyCode), modifiers: event.modifierFlags)
		if shortcut.isUsable {
			finish(shortcut)
		} else if event.keyCode == UInt16(kVK_Escape) {
			finish(nil)
		} else {
			NSSound.beep()
		}
	}

	private func finish(_ shortcut: Shortcut?) {
		panel?.close()
		panel = nil
		done(shortcut)
	}
}
