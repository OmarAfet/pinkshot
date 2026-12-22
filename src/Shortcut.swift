import AppKit
import Carbon.HIToolbox

/// A global shortcut, stored by physical key, so it works under an Arabic layout too.
struct Shortcut: Equatable {
	var keyCode: Int
	var modifiers: NSEvent.ModifierFlags

	static let standard = Shortcut(keyCode: kVK_ANSI_2, modifiers: [.command, .shift])
	private static let used: NSEvent.ModifierFlags = [.control, .option, .shift, .command]

	init(keyCode: Int, modifiers: NSEvent.ModifierFlags) {
		self.keyCode = keyCode
		self.modifiers = modifiers.intersection(Self.used)
	}

	static var saved: Shortcut {
		get {
			let store = UserDefaults.standard
			guard let key = store.object(forKey: "keyCode") as? Int,
				let flags = store.object(forKey: "modifiers") as? Int
			else { return standard }
			return Shortcut(keyCode: key, modifiers: .init(rawValue: UInt(flags)))
		}
		set {
			UserDefaults.standard.set(newValue.keyCode, forKey: "keyCode")
			UserDefaults.standard.set(Int(newValue.modifiers.rawValue), forKey: "modifiers")
		}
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

/// Registers the shortcut with the system. This needs no Accessibility permission.
@MainActor
final class HotKey {
	private var reference: EventHotKeyRef?
	private static var action: (@MainActor () -> Void)?

	init(action: @escaping @MainActor () -> Void) {
		Self.action = action
		var pressed = EventTypeSpec(
			eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
		InstallEventHandler(
			GetApplicationEventTarget(),
			{ _, _, _ in
				MainActor.assumeIsolated { HotKey.action?() }
				return noErr
			}, 1, &pressed, nil, nil)
	}

	@discardableResult
	func register(_ shortcut: Shortcut) -> Bool {
		unregister()
		let id = EventHotKeyID(signature: 0x504E_4B53, id: 1)
		let status = RegisterEventHotKey(
			UInt32(shortcut.keyCode), shortcut.carbonModifiers, id, GetApplicationEventTarget(), 0,
			&reference)
		return status == noErr
	}

	func unregister() {
		if let reference { UnregisterEventHotKey(reference) }
		reference = nil
	}
}

/// A small panel that takes the next key combination as the new shortcut.
@MainActor
final class ShortcutRecorder {
	private var panel: FloatingPanel?
	private let done: (Shortcut?) -> Void

	init(done: @escaping (Shortcut?) -> Void) {
		self.done = done
		let panel = FloatingPanel(size: NSSize(width: 340, height: 96))
		let label = NSTextField(
			wrappingLabelWithString: "Press the new shortcut\nInclude ⌘, ⌥ or ⌃. Esc cancels.")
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
